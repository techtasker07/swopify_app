-- Dojah Verification System Migration
-- Run this in your Supabase SQL Editor

-- Update verification_requests table to support all Dojah verification types
ALTER TABLE verification_requests 
DROP CONSTRAINT IF EXISTS verification_requests_verification_type_check;

ALTER TABLE verification_requests 
ADD CONSTRAINT verification_requests_verification_type_check 
CHECK (verification_type IN ('bvn', 'nin', 'phone', 'business', 'drivers_license'));

-- Remove old column if exists
ALTER TABLE verification_requests 
DROP COLUMN IF EXISTS verification_number;

-- Add verification columns to profiles table
ALTER TABLE profiles 
ADD COLUMN IF NOT EXISTS bvn_verified BOOLEAN DEFAULT FALSE,
ADD COLUMN IF NOT EXISTS nin_verified BOOLEAN DEFAULT FALSE,
ADD COLUMN IF NOT EXISTS phone_verified BOOLEAN DEFAULT FALSE,
ADD COLUMN IF NOT EXISTS business_verified BOOLEAN DEFAULT FALSE,
ADD COLUMN IF NOT EXISTS verification_status TEXT DEFAULT 'unverified',
ADD COLUMN IF NOT EXISTS verified_at TIMESTAMPTZ;

-- Update the trigger function to handle all verification types
CREATE OR REPLACE FUNCTION update_profile_verification_status()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.status = 'verified' THEN
    CASE NEW.verification_type
      WHEN 'bvn' THEN
        UPDATE profiles 
        SET 
          bvn_verified = TRUE,
          verification_status = 'verified',
          verified_at = NEW.verified_at,
          updated_at = NOW()
        WHERE id = NEW.user_id;
      
      WHEN 'nin' THEN
        UPDATE profiles 
        SET 
          nin_verified = TRUE,
          verification_status = 'verified',
          verified_at = NEW.verified_at,
          updated_at = NOW()
        WHERE id = NEW.user_id;
      
      WHEN 'phone' THEN
        UPDATE profiles 
        SET 
          phone_verified = TRUE,
          updated_at = NOW()
        WHERE id = NEW.user_id;
      
      WHEN 'business' THEN
        UPDATE profiles 
        SET 
          business_verified = TRUE,
          verification_status = 'verified',
          verified_at = NEW.verified_at,
          updated_at = NOW()
        WHERE id = NEW.user_id;
      
      ELSE
        -- For other types like drivers_license
        UPDATE profiles 
        SET 
          verification_status = 'verified',
          verified_at = NEW.verified_at,
          updated_at = NOW()
        WHERE id = NEW.user_id;
    END CASE;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Recreate the trigger
DROP TRIGGER IF EXISTS on_verification_status_change ON verification_requests;
CREATE TRIGGER on_verification_status_change
  AFTER INSERT OR UPDATE OF status ON verification_requests
  FOR EACH ROW
  WHEN (NEW.status = 'verified')
  EXECUTE FUNCTION update_profile_verification_status();

-- Update the pending verification check function
CREATE OR REPLACE FUNCTION has_pending_verification(p_user_id UUID, p_type TEXT)
RETURNS BOOLEAN AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM verification_requests
    WHERE user_id = p_user_id 
    AND verification_type = p_type 
    AND status = 'pending'
    AND created_at > NOW() - INTERVAL '30 minutes'
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Create a view for easy verification status checking
CREATE OR REPLACE VIEW user_verification_status AS
SELECT 
  p.id as user_id,
  p.display_name,
  p.email,
  p.bvn_verified,
  p.nin_verified,
  p.phone_verified,
  p.business_verified,
  p.verification_status,
  p.verified_at,
  COUNT(DISTINCT vr.id) FILTER (WHERE vr.status = 'verified') as total_verifications,
  COUNT(DISTINCT vr.id) FILTER (WHERE vr.status = 'pending') as pending_verifications,
  COUNT(DISTINCT vr.id) FILTER (WHERE vr.status = 'failed') as failed_verifications
FROM profiles p
LEFT JOIN verification_requests vr ON p.id = vr.user_id
GROUP BY p.id, p.display_name, p.email, p.bvn_verified, p.nin_verified, 
         p.phone_verified, p.business_verified, p.verification_status, p.verified_at;

-- Verification System Migration for NIN and CAC
-- Run this in your Supabase SQL Editor

-- Create verification_requests table
CREATE TABLE IF NOT EXISTS verification_requests (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  verification_type TEXT NOT NULL CHECK (verification_type IN ('NIN', 'CAC')),
  verification_number TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'verified', 'failed', 'expired')),
  dojah_reference TEXT,
  verification_data JSONB,
  error_message TEXT,
  verified_at TIMESTAMPTZ,
  expires_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Add verification columns to profiles table
ALTER TABLE profiles 
ADD COLUMN IF NOT EXISTS nin_verified BOOLEAN DEFAULT FALSE,
ADD COLUMN IF NOT EXISTS nin_verification_date TIMESTAMPTZ,
ADD COLUMN IF NOT EXISTS cac_verified BOOLEAN DEFAULT FALSE,
ADD COLUMN IF NOT EXISTS cac_verification_date TIMESTAMPTZ,
ADD COLUMN IF NOT EXISTS cac_number TEXT,
ADD COLUMN IF NOT EXISTS nin_number TEXT;

-- Create index for faster queries
CREATE INDEX IF NOT EXISTS idx_verification_requests_user_id ON verification_requests(user_id);
CREATE INDEX IF NOT EXISTS idx_verification_requests_status ON verification_requests(status);
CREATE INDEX IF NOT EXISTS idx_verification_requests_type ON verification_requests(verification_type);

-- Enable RLS
ALTER TABLE verification_requests ENABLE ROW LEVEL SECURITY;

-- RLS Policies for verification_requests
CREATE POLICY "Users can view their own verification requests"
  ON verification_requests FOR SELECT
  USING (auth.uid() = user_id);

CREATE POLICY "Users can insert their own verification requests"
  ON verification_requests FOR INSERT
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update their own verification requests"
  ON verification_requests FOR UPDATE
  USING (auth.uid() = user_id);

-- Function to update verification status in profiles
CREATE OR REPLACE FUNCTION update_profile_verification_status()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.status = 'verified' THEN
    IF NEW.verification_type = 'NIN' THEN
      UPDATE profiles 
      SET 
        nin_verified = TRUE,
        nin_verification_date = NEW.verified_at,
        nin_number = NEW.verification_number,
        updated_at = NOW()
      WHERE id = NEW.user_id;
    ELSIF NEW.verification_type = 'CAC' THEN
      UPDATE profiles 
      SET 
        cac_verified = TRUE,
        cac_verification_date = NEW.verified_at,
        cac_number = NEW.verification_number,
        updated_at = NOW()
      WHERE id = NEW.user_id;
    END IF;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger to auto-update profile when verification succeeds
CREATE TRIGGER on_verification_status_change
  AFTER INSERT OR UPDATE OF status ON verification_requests
  FOR EACH ROW
  WHEN (NEW.status = 'verified')
  EXECUTE FUNCTION update_profile_verification_status();

-- Function to check if user has pending verification
CREATE OR REPLACE FUNCTION has_pending_verification(p_user_id UUID, p_type TEXT)
RETURNS BOOLEAN AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM verification_requests
    WHERE user_id = p_user_id 
    AND verification_type = p_type 
    AND status = 'pending'
    AND created_at > NOW() - INTERVAL '10 minutes'
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

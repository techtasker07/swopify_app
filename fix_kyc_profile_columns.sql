-- Fix KYC Profile Columns Migration
-- Adds missing columns to the profiles table for KYC functionality

-- Add missing columns to profiles table for personal accounts
ALTER TABLE profiles 
ADD COLUMN IF NOT EXISTS date_of_birth DATE,
ADD COLUMN IF NOT EXISTS gender VARCHAR(50),
ADD COLUMN IF NOT EXISTS user_type VARCHAR(20) DEFAULT 'personal',
ADD COLUMN IF NOT EXISTS kyc_completed BOOLEAN DEFAULT FALSE,
ADD COLUMN IF NOT EXISTS kyc_completed_at TIMESTAMP WITH TIME ZONE;

-- Add location_text column for simple string location storage (KYC form compatibility)
-- Keep the existing location JSONB column for advanced location features
ALTER TABLE profiles 
ADD COLUMN IF NOT EXISTS location_text VARCHAR(255);

-- Add business-specific columns
ALTER TABLE profiles 
ADD COLUMN IF NOT EXISTS business_name VARCHAR(255),
ADD COLUMN IF NOT EXISTS business_type VARCHAR(50),
ADD COLUMN IF NOT EXISTS year_established INTEGER,
ADD COLUMN IF NOT EXISTS business_email VARCHAR(255),
ADD COLUMN IF NOT EXISTS website VARCHAR(500),
ADD COLUMN IF NOT EXISTS business_description TEXT,
ADD COLUMN IF NOT EXISTS verification_status VARCHAR(50) DEFAULT 'unverified',
ADD COLUMN IF NOT EXISTS verification_expires_at TIMESTAMP WITH TIME ZONE;

-- Add constraints for the new columns
ALTER TABLE profiles 
ADD CONSTRAINT IF NOT EXISTS valid_gender CHECK (gender IS NULL OR gender IN ('Male', 'Female', 'Other', 'Prefer not to say')),
ADD CONSTRAINT IF NOT EXISTS valid_user_type CHECK (user_type IN ('personal', 'business')),
ADD CONSTRAINT IF NOT EXISTS valid_business_type CHECK (business_type IS NULL OR business_type IN ('individual', 'small_business', 'enterprise')),
ADD CONSTRAINT IF NOT EXISTS valid_verification_status CHECK (verification_status IN ('unverified', 'pending', 'verified', 'rejected')),
ADD CONSTRAINT IF NOT EXISTS valid_year_established CHECK (year_established IS NULL OR (year_established >= 1900 AND year_established <= EXTRACT(YEAR FROM CURRENT_DATE)));

-- Update existing profiles to have default user_type if null
UPDATE profiles 
SET user_type = 'personal' 
WHERE user_type IS NULL;

-- Create indexes for better performance
CREATE INDEX IF NOT EXISTS idx_profiles_user_type ON profiles(user_type);
CREATE INDEX IF NOT EXISTS idx_profiles_kyc_completed ON profiles(kyc_completed);
CREATE INDEX IF NOT EXISTS idx_profiles_gender ON profiles(gender);
CREATE INDEX IF NOT EXISTS idx_profiles_business_type ON profiles(business_type);
CREATE INDEX IF NOT EXISTS idx_profiles_verification_status ON profiles(verification_status);

-- Add comments to document the changes
COMMENT ON COLUMN profiles.date_of_birth IS 'User date of birth for KYC verification';
COMMENT ON COLUMN profiles.gender IS 'User gender selection from KYC form';
COMMENT ON COLUMN profiles.user_type IS 'Account type: personal or business';
COMMENT ON COLUMN profiles.kyc_completed IS 'Whether user has completed KYC process';
COMMENT ON COLUMN profiles.kyc_completed_at IS 'Timestamp when KYC was completed';
COMMENT ON COLUMN profiles.location_text IS 'Simple text location for KYC form compatibility';
COMMENT ON COLUMN profiles.business_name IS 'Business name for business accounts';
COMMENT ON COLUMN profiles.business_type IS 'Type of business: individual, small_business, enterprise';
COMMENT ON COLUMN profiles.year_established IS 'Year the business was established';
COMMENT ON COLUMN profiles.business_email IS 'Business contact email';
COMMENT ON COLUMN profiles.website IS 'Business website URL';
COMMENT ON COLUMN profiles.business_description IS 'Description of business services/products';
COMMENT ON COLUMN profiles.verification_status IS 'Business verification status';
COMMENT ON COLUMN profiles.verification_expires_at IS 'When business verification expires';
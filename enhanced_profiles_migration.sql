-- =============================================
-- Enhanced User Profiles Migration for Swopify
-- This script adds new fields to the profiles table for comprehensive user profiles
-- =============================================

-- Add new columns to the profiles table
-- Personal Information
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS first_name VARCHAR(100);
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS last_name VARCHAR(100);
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS date_of_birth DATE;
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS gender VARCHAR(20);

-- Professional Information
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS profession VARCHAR(100);
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS company VARCHAR(100);
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS website TEXT;

-- Social and Communication
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS social_links JSONB DEFAULT '{}'; -- {facebook: "url", instagram: "url", etc.}
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS languages_spoken TEXT[] DEFAULT '{}';
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS timezone VARCHAR(50);

-- Settings and Preferences
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS preferences JSONB DEFAULT '{}'; -- General user preferences
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS privacy_settings JSONB DEFAULT '{}'; -- Privacy settings
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS account_status VARCHAR(20) DEFAULT 'active'; -- active, suspended, deactivated

-- Add constraints for new fields
ALTER TABLE profiles ADD CONSTRAINT valid_gender 
    CHECK (gender IS NULL OR gender IN ('Male', 'Female', 'Non-binary', 'Prefer not to say'));

ALTER TABLE profiles ADD CONSTRAINT valid_account_status 
    CHECK (account_status IN ('active', 'suspended', 'deactivated'));

ALTER TABLE profiles ADD CONSTRAINT valid_date_of_birth 
    CHECK (date_of_birth IS NULL OR date_of_birth <= CURRENT_DATE - INTERVAL '13 years');

-- Add indexes for performance
CREATE INDEX IF NOT EXISTS idx_profiles_first_name ON profiles(first_name);
CREATE INDEX IF NOT EXISTS idx_profiles_last_name ON profiles(last_name);
CREATE INDEX IF NOT EXISTS idx_profiles_profession ON profiles(profession);
CREATE INDEX IF NOT EXISTS idx_profiles_company ON profiles(company);
CREATE INDEX IF NOT EXISTS idx_profiles_gender ON profiles(gender);
CREATE INDEX IF NOT EXISTS idx_profiles_account_status ON profiles(account_status);
CREATE INDEX IF NOT EXISTS idx_profiles_languages_spoken ON profiles USING GIN(languages_spoken);
CREATE INDEX IF NOT EXISTS idx_profiles_social_links ON profiles USING GIN(social_links);

-- Update the function to calculate profile completion percentage
CREATE OR REPLACE FUNCTION get_profile_completion_percentage(uid UUID)
RETURNS INTEGER AS $$
DECLARE
    completion_percentage INTEGER;
    filled_fields INTEGER := 0;
    total_fields INTEGER := 15; -- Adjust based on essential fields
BEGIN
    SELECT 
        CASE WHEN display_name IS NOT NULL AND display_name != '' THEN 1 ELSE 0 END +
        CASE WHEN bio IS NOT NULL AND bio != '' THEN 1 ELSE 0 END +
        CASE WHEN profile_image_url IS NOT NULL THEN 1 ELSE 0 END +
        CASE WHEN phone_number IS NOT NULL AND phone_number != '' THEN 1 ELSE 0 END +
        CASE WHEN location IS NOT NULL THEN 1 ELSE 0 END +
        CASE WHEN interests IS NOT NULL AND array_length(interests, 1) > 0 THEN 1 ELSE 0 END +
        CASE WHEN trade_preferences IS NOT NULL AND array_length(trade_preferences, 1) > 0 THEN 1 ELSE 0 END +
        CASE WHEN first_name IS NOT NULL AND first_name != '' THEN 1 ELSE 0 END +
        CASE WHEN last_name IS NOT NULL AND last_name != '' THEN 1 ELSE 0 END +
        CASE WHEN profession IS NOT NULL AND profession != '' THEN 1 ELSE 0 END +
        CASE WHEN date_of_birth IS NOT NULL THEN 1 ELSE 0 END +
        CASE WHEN gender IS NOT NULL AND gender != '' THEN 1 ELSE 0 END +
        CASE WHEN languages_spoken IS NOT NULL AND array_length(languages_spoken, 1) > 0 THEN 1 ELSE 0 END +
        CASE WHEN website IS NOT NULL AND website != '' THEN 1 ELSE 0 END +
        CASE WHEN social_links IS NOT NULL AND jsonb_typeof(social_links) = 'object' AND social_links != '{}' THEN 1 ELSE 0 END
    INTO filled_fields
    FROM profiles
    WHERE id = uid;
    
    completion_percentage := (filled_fields * 100 / total_fields);
    
    RETURN completion_percentage;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Create function to update user social links
CREATE OR REPLACE FUNCTION update_user_social_links(
    uid UUID,
    new_social_links JSONB
)
RETURNS BOOLEAN AS $$
BEGIN
    UPDATE profiles 
    SET 
        social_links = new_social_links,
        updated_at = NOW()
    WHERE id = uid;
    
    RETURN FOUND;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Create function to update user preferences
CREATE OR REPLACE FUNCTION update_user_preferences(
    uid UUID,
    new_preferences JSONB
)
RETURNS BOOLEAN AS $$
BEGIN
    UPDATE profiles 
    SET 
        preferences = new_preferences,
        updated_at = NOW()
    WHERE id = uid;
    
    RETURN FOUND;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Create function to update privacy settings
CREATE OR REPLACE FUNCTION update_privacy_settings(
    uid UUID,
    new_privacy_settings JSONB
)
RETURNS BOOLEAN AS $$
BEGIN
    UPDATE profiles 
    SET 
        privacy_settings = new_privacy_settings,
        updated_at = NOW()
    WHERE id = uid;
    
    RETURN FOUND;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Create function to search profiles with enhanced fields
CREATE OR REPLACE FUNCTION search_user_profiles(
    search_query TEXT,
    limit_count INTEGER DEFAULT 20
)
RETURNS TABLE(
    id UUID,
    email VARCHAR,
    display_name VARCHAR,
    first_name VARCHAR,
    last_name VARCHAR,
    username VARCHAR,
    bio TEXT,
    profile_image_url TEXT,
    profession VARCHAR,
    company VARCHAR,
    location JSONB,
    interests TEXT[],
    languages_spoken TEXT[],
    account_status VARCHAR,
    average_rating NUMERIC,
    total_ratings INTEGER,
    created_at TIMESTAMP WITH TIME ZONE
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        p.id,
        p.email,
        p.display_name,
        p.first_name,
        p.last_name,
        p.username,
        p.bio,
        p.profile_image_url,
        p.profession,
        p.company,
        p.location,
        p.interests,
        p.languages_spoken,
        p.account_status,
        p.average_rating,
        p.total_ratings,
        p.created_at
    FROM profiles p
    WHERE 
        p.account_status = 'active' AND
        (
            p.display_name ILIKE '%' || search_query || '%' OR
            p.first_name ILIKE '%' || search_query || '%' OR
            p.last_name ILIKE '%' || search_query || '%' OR
            p.username ILIKE '%' || search_query || '%' OR
            p.profession ILIKE '%' || search_query || '%' OR
            p.company ILIKE '%' || search_query || '%'
        )
    ORDER BY p.average_rating DESC, p.total_ratings DESC
    LIMIT limit_count;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Add RLS (Row Level Security) policies for enhanced profile fields if needed
-- Note: These policies should be customized based on your privacy requirements

-- Policy for viewing basic profile information (public)
CREATE POLICY IF NOT EXISTS "Public profiles viewable by everyone" ON profiles
    FOR SELECT USING (account_status = 'active');

-- Policy for users to update their own profiles
CREATE POLICY IF NOT EXISTS "Users can update own profiles" ON profiles
    FOR UPDATE USING (auth.uid() = id);

-- Create a view for public profile information (without sensitive data)
CREATE OR REPLACE VIEW public_profiles AS
SELECT 
    id,
    display_name,
    first_name,
    last_name,
    username,
    bio,
    profile_image_url,
    profession,
    company,
    location,
    interests,
    trade_preferences,
    languages_spoken,
    average_rating,
    total_ratings,
    successful_trades,
    badges,
    kyc_verified,
    is_premium,
    created_at
FROM profiles
WHERE account_status = 'active' AND is_active = true;

-- Grant appropriate permissions
GRANT SELECT ON public_profiles TO authenticated;
GRANT SELECT ON public_profiles TO anon;

-- Comment on new columns for documentation
COMMENT ON COLUMN profiles.first_name IS 'User''s first name';
COMMENT ON COLUMN profiles.last_name IS 'User''s last name';
COMMENT ON COLUMN profiles.date_of_birth IS 'User''s date of birth (must be at least 13 years old)';
COMMENT ON COLUMN profiles.gender IS 'User''s gender identity';
COMMENT ON COLUMN profiles.profession IS 'User''s profession or job title';
COMMENT ON COLUMN profiles.company IS 'User''s company or organization';
COMMENT ON COLUMN profiles.website IS 'User''s personal or professional website';
COMMENT ON COLUMN profiles.social_links IS 'JSON object containing social media links';
COMMENT ON COLUMN profiles.languages_spoken IS 'Array of languages the user speaks';
COMMENT ON COLUMN profiles.timezone IS 'User''s timezone preference';
COMMENT ON COLUMN profiles.preferences IS 'JSON object containing user preferences';
COMMENT ON COLUMN profiles.privacy_settings IS 'JSON object containing privacy settings';
COMMENT ON COLUMN profiles.account_status IS 'Account status: active, suspended, or deactivated';

-- Update the updated_at trigger to work with new fields
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Ensure the trigger exists
DROP TRIGGER IF EXISTS update_profiles_updated_at ON profiles;
CREATE TRIGGER update_profiles_updated_at
    BEFORE UPDATE ON profiles
    FOR EACH ROW
    EXECUTE PROCEDURE update_updated_at_column();

-- Migration completion message
DO $$
BEGIN
    RAISE NOTICE 'Enhanced profiles migration completed successfully!';
    RAISE NOTICE 'New fields added: first_name, last_name, date_of_birth, gender, profession, company, website, social_links, languages_spoken, timezone, preferences, privacy_settings, account_status';
    RAISE NOTICE 'New functions created: get_profile_completion_percentage, update_user_social_links, update_user_preferences, update_privacy_settings, search_user_profiles';
    RAISE NOTICE 'New view created: public_profiles';
END $$;

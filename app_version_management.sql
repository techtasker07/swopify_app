-- App Version Management System
-- This table stores information about app versions and controls update notifications

CREATE TABLE IF NOT EXISTS app_versions (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  version_number VARCHAR(20) NOT NULL UNIQUE, -- e.g., "1.2.3"
  version_code INTEGER NOT NULL UNIQUE, -- e.g., 123 (for comparison)
  release_date TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  download_url TEXT NOT NULL, -- URL to download from swopify.co
  release_notes TEXT,
  is_critical_update BOOLEAN DEFAULT FALSE, -- Force update if true
  is_active BOOLEAN DEFAULT TRUE, -- Whether to show update prompt
  minimum_supported_version VARCHAR(20), -- Oldest version that can still run
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Table to track user update dismissals
CREATE TABLE IF NOT EXISTS user_update_dismissals (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  version_number VARCHAR(20) NOT NULL,
  dismissed_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  UNIQUE(user_id, version_number)
);

-- Insert initial version (replace with your current version)
INSERT INTO app_versions (
  version_number, 
  version_code, 
  download_url, 
  release_notes,
  is_active
) VALUES (
  '1.0.0', 
  1,
  'https://swopify.co/downloads/swopify-app.apk',
  'Initial release of Swopify',
  FALSE -- Set to FALSE for current version, TRUE only for newer versions
) ON CONFLICT (version_number) DO NOTHING;

-- Enable RLS
ALTER TABLE app_versions ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_update_dismissals ENABLE ROW LEVEL SECURITY;

-- RLS Policies
CREATE POLICY "Anyone can read app versions" ON app_versions
  FOR SELECT USING (true);

CREATE POLICY "Users can manage their own dismissals" ON user_update_dismissals
  FOR ALL USING (auth.uid() = user_id);

-- Function to get latest version info
CREATE OR REPLACE FUNCTION get_latest_app_version()
RETURNS TABLE (
  version_number VARCHAR(20),
  version_code INTEGER,
  download_url TEXT,
  release_notes TEXT,
  is_critical_update BOOLEAN
) AS $$
BEGIN
  RETURN QUERY
  SELECT 
    av.version_number,
    av.version_code,
    av.download_url,
    av.release_notes,
    av.is_critical_update
  FROM app_versions av
  WHERE av.is_active = TRUE
  ORDER BY av.version_code DESC
  LIMIT 1;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
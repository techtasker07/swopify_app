# App Update System Implementation Guide

This guide explains how to use the database-controlled app update notification system for Swopify.

## Overview

The system allows you to:
- Control update notifications from your database
- Prompt users when new versions are available
- Direct users to download from swopify.co
- Handle critical updates that require immediate attention
- Track user dismissals to avoid spam

## Database Setup

1. **Run the SQL migration:**
   ```bash
   # Execute the app_version_management.sql file in your Supabase dashboard
   ```

2. **The system creates two tables:**
   - `app_versions`: Stores version information and controls notifications
   - `user_update_dismissals`: Tracks which versions users have dismissed

## How to Deploy a New Version

### Step 1: Build and Upload Your App

1. **Build your Flutter app:**
   ```bash
   # For Windows
   flutter build windows --release
   
   # For macOS
   flutter build macos --release
   
   # For Linux
   flutter build linux --release
   ```

2. **Upload to your website:**
   - Upload the built executable to `swopify.co/downloads/`
   - Use a consistent naming pattern: `swopify-v1.2.3.exe`

### Step 2: Update Database

1. **Insert new version record:**
   ```sql
   INSERT INTO app_versions (
     version_number,
     version_code,
     download_url,
     release_notes,
     is_critical_update,
     is_active
   ) VALUES (
     '1.2.3',                    -- Version number (semantic versioning)
     123,                        -- Version code (integer for comparison)
     'https://swopify.co/downloads/swopify-v1.2.3.exe',
     'Bug fixes and new features:\n• Fixed time banking crash\n• Improved performance\n• New B2B features',
     false,                      -- Set to true for critical updates
     true                        -- Set to true to show update prompts
   );
   ```

2. **Deactivate old version notifications:**
   ```sql
   UPDATE app_versions 
   SET is_active = false 
   WHERE version_number = '1.2.2';  -- Previous version
   ```

### Step 3: Version Code Guidelines

The `version_code` should be an integer that increases with each version:
- Version 1.0.0 = 100
- Version 1.0.1 = 101
- Version 1.1.0 = 110
- Version 1.2.3 = 123
- Version 2.0.0 = 200

## Update Types

### Regular Updates
- `is_critical_update = false`
- Users can dismiss the notification
- Shows again after 24 hours if not dismissed
- Users can choose "Later" to postpone

### Critical Updates
- `is_critical_update = true`
- Cannot be dismissed
- Shows immediately when app starts
- Forces user attention for security/stability fixes

## Managing Updates

### Check Active Updates
```sql
SELECT * FROM app_versions 
WHERE is_active = true 
ORDER BY version_code DESC;
```

### Disable Update Notifications
```sql
UPDATE app_versions 
SET is_active = false 
WHERE version_number = '1.2.3';
```

### View User Dismissals
```sql
SELECT 
  ud.version_number,
  COUNT(*) as dismissal_count,
  MAX(ud.dismissed_at) as last_dismissed
FROM user_update_dismissals ud
GROUP BY ud.version_number
ORDER BY ud.version_number DESC;
```

## User Experience

### First-time Check
- Runs 2 seconds after app startup
- Shows dialog if update is available
- Respects user dismissals and timing

### Manual Check
- Available in Settings > App Information > Check for Updates
- Always shows current status
- Bypasses dismissal and timing restrictions

### Update Dialog Features
- Shows version number and release notes
- Direct download link to swopify.co
- Different behavior for critical vs regular updates
- Tracks dismissals to avoid spam

## Testing

### Test Update Flow
1. **Set current version in database:**
   ```sql
   INSERT INTO app_versions (version_number, version_code, download_url, is_active)
   VALUES ('999.0.0', 99900, 'https://swopify.co/downloads/test.exe', true);
   ```

2. **Run app and verify update prompt appears**

3. **Test dismissal:**
   - Dismiss update and restart app
   - Verify it doesn't show again immediately

4. **Test critical update:**
   ```sql
   UPDATE app_versions 
   SET is_critical_update = true 
   WHERE version_number = '999.0.0';
   ```

### Reset Test Data
```sql
DELETE FROM user_update_dismissals WHERE version_number = '999.0.0';
DELETE FROM app_versions WHERE version_number = '999.0.0';
```

## Troubleshooting

### Update Not Showing
1. Check if version is active: `SELECT * FROM app_versions WHERE is_active = true`
2. Verify version_code is higher than current app version
3. Check if user dismissed it: `SELECT * FROM user_update_dismissals WHERE user_id = 'USER_ID'`
4. Ensure 24 hours have passed since last check (for non-critical updates)

### Download Link Issues
1. Verify URL is accessible: Test download link manually
2. Check CORS settings if hosting on different domain
3. Ensure file permissions allow public download

## Security Considerations

1. **HTTPS Only:** Always use HTTPS for download URLs
2. **File Integrity:** Consider adding checksums to verify downloads
3. **Signed Executables:** Sign your executables for Windows/macOS
4. **Rate Limiting:** The system includes built-in rate limiting (24-hour intervals)

## Automation Ideas

You can automate the deployment process:

```bash
#!/bin/bash
# deploy-update.sh

VERSION=$1
VERSION_CODE=$2
RELEASE_NOTES=$3

# Build app
flutter build windows --release --build-name=$VERSION --build-number=$VERSION_CODE

# Upload to server (customize for your hosting)
scp build/windows/runner/Release/* user@swopify.co:/var/www/downloads/

# Update database
psql -h your-supabase-host -d postgres -c "
INSERT INTO app_versions (version_number, version_code, download_url, release_notes, is_active)
VALUES ('$VERSION', $VERSION_CODE, 'https://swopify.co/downloads/swopify-v$VERSION.exe', '$RELEASE_NOTES', true);

UPDATE app_versions SET is_active = false WHERE version_number != '$VERSION';
"
```

This system gives you complete control over when and how users are notified about updates, while providing a smooth user experience.
# Apply Chat Media Migration

## The Issue
Your chat media (images and voice notes) may not be displaying properly because the database migration hasn't been applied yet. The current schema is missing the `media_type` column and proper constraints.

## Solution: Apply the Migration

### Option 1: Run the Migration SQL (Recommended)
Execute the `chat_media_migration.sql` file in your Supabase SQL editor:

1. Open your Supabase dashboard
2. Go to SQL Editor
3. Copy and paste the contents of `chat_media_migration.sql`
4. Click "Run"

### Option 2: Manual Steps
If you prefer to run individual commands:

```sql
-- Add media_type column
ALTER TABLE messages ADD COLUMN IF NOT EXISTS media_type VARCHAR(50);

-- Update message_type constraint
ALTER TABLE messages DROP CONSTRAINT IF EXISTS valid_message_type;
ALTER TABLE messages ADD CONSTRAINT valid_message_type CHECK (
    message_type IN ('text', 'image', 'video', 'voice', 'file', 'trade_offer', 'system')
);

-- Add media_type constraint
ALTER TABLE messages ADD CONSTRAINT valid_media_type CHECK (
    media_type IS NULL OR media_type IN ('image', 'video', 'voice', 'audio')
);

-- Create index for performance
CREATE INDEX IF NOT EXISTS idx_messages_media_type ON messages(media_type) WHERE media_type IS NOT NULL;

-- Create chat-media bucket
INSERT INTO storage.buckets (id, name, public)
VALUES ('chat-media', 'chat-media', false)
ON CONFLICT (id) DO NOTHING;
```

## After Migration
Once the migration is applied:

✅ **New media uploads will work immediately**
- Images will display as soon as they're sent
- Voice notes will play correctly
- No manual "Fix Media URLs" needed

✅ **Existing media will be updated**
- The migration includes policies for the storage bucket
- Signed URLs will be generated automatically

## Test It
1. Apply the migration
2. Open any chat conversation
3. Send an image or record a voice note
4. It should display/play immediately without any manual fixes

## Why This Fixes Everything
The migration adds:
- `media_type` column for proper media classification
- Updated constraints to allow media message types
- Storage bucket with proper security policies
- Indexes for better performance

After this, your media will work seamlessly without users needing to manually fix URLs.
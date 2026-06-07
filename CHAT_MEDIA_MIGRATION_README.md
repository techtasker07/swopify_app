# Chat Media Support Migration

This migration adds comprehensive support for media messages in the chat system, including images, videos, and voice notes.

## Overview

The chat system now supports:
- **Text messages** - Regular text communication
- **Image sharing** - Photos from gallery or camera
- **Video sharing** - Video files from gallery
- **Voice notes** - Recorded audio messages with playback

## Database Changes

### Messages Table Updates

1. **Added `media_type` column**:
   ```sql
   ALTER TABLE messages ADD COLUMN IF NOT EXISTS media_type VARCHAR(50);
   ```

2. **Updated constraints**:
   - Extended `message_type` constraint to include media types
   - Added `media_type` constraint for specific media types

3. **Added index** for efficient media message queries:
   ```sql
   CREATE INDEX idx_messages_media_type ON messages(media_type) WHERE media_type IS NOT NULL;
   ```

### Storage Bucket

1. **Created `chat-media` bucket** for private media storage
2. **Implemented RLS policies** ensuring only conversation participants can access media
3. **Added upload/update/delete policies** for authenticated users

## Migration Steps

### 1. Apply the Migration

Run the `chat_media_migration.sql` script in your Supabase SQL editor:

```sql
-- Execute the entire chat_media_migration.sql file
```

### 2. Verify the Changes

Check that the new columns and constraints were added:

```sql
-- Check messages table structure
\d messages

-- Check storage buckets
SELECT * FROM storage.buckets WHERE id = 'chat-media';

-- Check storage policies
SELECT * FROM pg_policies WHERE tablename = 'objects' AND schemaname = 'storage';
```

### 3. Test the Functionality

1. **Send a text message** - Should work as before
2. **Send an image** - Should upload to chat-media bucket and display in chat
3. **Send a video** - Should upload and show video player
4. **Record voice note** - Should upload audio and show playback controls

## Code Changes Required

The Flutter app code is already updated to support media messages. The key components:

### Database Service (`lib/services/database_service.dart`)
- `sendMessage()` method accepts `mediaUrl` and `mediaType` parameters
- Media messages are stored with appropriate metadata

### Chat Screen (`lib/screens/chat_screen.dart`)
- Media picker for images and videos
- Voice recording functionality
- Media message display with appropriate UI components
- File upload to Supabase storage

### Message Bubble (`AdvancedMessageBubble`)
- Handles different media types (image, video, voice)
- Displays appropriate UI for each media type
- Includes playback controls for voice messages

## Storage Structure

Media files are organized in the `chat-media` bucket:

```
chat-media/
├── {conversation_id}/
│   ├── image_{timestamp}.jpg
│   ├── video_{timestamp}.mp4
│   └── voice_{timestamp}.m4a
```

## Security

- **Private bucket**: Media is not publicly accessible
- **RLS policies**: Only conversation participants can view media
- **User-scoped uploads**: Files are organized by conversation and user

## Performance Considerations

- **Indexed queries**: Media messages can be efficiently filtered
- **Lazy loading**: Images and videos load on demand
- **Compression**: Images are compressed before upload
- **Caching**: Media URLs are cached for better performance

## Rollback Plan

If needed, the migration can be rolled back:

```sql
-- Remove the media_type column
ALTER TABLE messages DROP COLUMN IF EXISTS media_type;

-- Remove the storage bucket (be careful - this deletes all media!)
DELETE FROM storage.buckets WHERE id = 'chat-media';

-- Note: Storage objects will need manual cleanup if bucket is deleted
```

## Testing Checklist

- [ ] Text messages work correctly
- [ ] Image upload and display
- [ ] Video upload and playback
- [ ] Voice recording and playback
- [ ] Media access restricted to conversation participants
- [ ] Storage policies prevent unauthorized access
- [ ] Migration doesn't break existing functionality

## Support

For issues with this migration:
1. Check Supabase logs for errors
2. Verify RLS policies are correctly applied
3. Ensure storage bucket permissions are set
4. Test with different media types and file sizes
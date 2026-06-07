-- =============================================
-- COMPLETE FIX FOR CHAT MEDIA WEB ISSUES
-- Run this in your Supabase SQL Editor
-- =============================================

-- 1. Ensure media_type column exists
ALTER TABLE messages ADD COLUMN IF NOT EXISTS media_type VARCHAR(50);

-- 2. Update message_type constraint to include all media types
ALTER TABLE messages DROP CONSTRAINT IF EXISTS valid_message_type;
ALTER TABLE messages ADD CONSTRAINT valid_message_type CHECK (
    message_type IN ('text', 'image', 'video', 'voice', 'file', 'trade_offer', 'system')
);

-- 3. Add media_type constraint
ALTER TABLE messages DROP CONSTRAINT IF EXISTS valid_media_type;
ALTER TABLE messages ADD CONSTRAINT valid_media_type CHECK (
    media_type IS NULL OR media_type IN ('image', 'video', 'voice', 'audio')
);

-- 4. Create index for performance
CREATE INDEX IF NOT EXISTS idx_messages_media_type ON messages(media_type) WHERE media_type IS NOT NULL;

-- 5. Ensure chat-media bucket exists and is PRIVATE
INSERT INTO storage.buckets (id, name, public)
VALUES ('chat-media', 'chat-media', false)
ON CONFLICT (id) DO UPDATE SET public = false;

-- 6. Drop existing policies to avoid conflicts
DROP POLICY IF EXISTS "Users can view chat media in their conversations" ON storage.objects;
DROP POLICY IF EXISTS "Authenticated users can upload chat media" ON storage.objects;
DROP POLICY IF EXISTS "Users can update their own chat media" ON storage.objects;
DROP POLICY IF EXISTS "Users can delete their own chat media" ON storage.objects;

-- 7. Create comprehensive storage policies for PRIVATE bucket
CREATE POLICY "Users can view chat media in their conversations" ON storage.objects FOR SELECT USING (
    bucket_id = 'chat-media' AND
    EXISTS (
        SELECT 1 FROM messages m
        JOIN conversations c ON c.id = m.conversation_id
        WHERE m.media_url LIKE '%' || name || '%' AND auth.uid() = ANY(c.participants)
    )
);

CREATE POLICY "Authenticated users can upload chat media" ON storage.objects FOR INSERT WITH CHECK (
    bucket_id = 'chat-media' AND auth.role() = 'authenticated'
);

CREATE POLICY "Users can update their own chat media" ON storage.objects FOR UPDATE USING (
    bucket_id = 'chat-media' AND auth.uid()::text = (storage.foldername(name))[1]
);

CREATE POLICY "Users can delete their own chat media" ON storage.objects FOR DELETE USING (
    bucket_id = 'chat-media' AND auth.uid()::text = (storage.foldername(name))[1]
);

-- 8. Verify setup
SELECT 'SUCCESS: chat-media bucket configured as PRIVATE' as status
WHERE EXISTS (
    SELECT 1 FROM storage.buckets 
    WHERE id = 'chat-media' AND public = false
);

SELECT 'SUCCESS: media_type column exists' as status
WHERE EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'messages' AND column_name = 'media_type'
);

-- 9. Clean up any existing public URLs in messages (optional)
-- This will force regeneration of signed URLs for existing media
UPDATE messages 
SET media_url = NULL 
WHERE media_url LIKE '%/storage/v1/object/public/chat-media/%';

COMMENT ON TABLE messages IS 'Updated for chat media support with private storage bucket';
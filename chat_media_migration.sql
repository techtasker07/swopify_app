-- =============================================
-- Chat Media Support Migration
-- Adds media_type column to messages table for chat functionality
-- =============================================

-- Add media_type column to messages table
ALTER TABLE messages ADD COLUMN IF NOT EXISTS media_type VARCHAR(50);

-- Update the message_type constraint to include media types
ALTER TABLE messages DROP CONSTRAINT IF EXISTS valid_message_type;
ALTER TABLE messages ADD CONSTRAINT valid_message_type CHECK (
    message_type IN ('text', 'image', 'video', 'voice', 'file', 'trade_offer', 'system')
);

-- Update the media_type constraint
ALTER TABLE messages ADD CONSTRAINT valid_media_type CHECK (
    media_type IS NULL OR media_type IN ('image', 'video', 'voice', 'audio')
);

-- Create index for media messages
CREATE INDEX IF NOT EXISTS idx_messages_media_type ON messages(media_type) WHERE media_type IS NOT NULL;

-- Update existing media messages to have proper message_type
UPDATE messages
SET message_type = COALESCE(media_type, 'text')
WHERE message_type = 'text' AND media_url IS NOT NULL AND media_type IS NOT NULL;

-- =============================================
-- Storage Bucket for Chat Media
-- =============================================

-- Create chat-media storage bucket if it doesn't exist
INSERT INTO storage.buckets (id, name, public)
VALUES ('chat-media', 'chat-media', false)
ON CONFLICT (id) DO NOTHING;

-- Storage policies for chat media (private - only conversation participants can access)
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

-- =============================================
-- Comments for Documentation
-- =============================================

COMMENT ON COLUMN messages.media_type IS 'Specific media type for media messages (image, video, voice, audio)';
COMMENT ON COLUMN messages.message_type IS 'General message type including media types for backward compatibility';

-- =============================================
-- Migration Complete
-- =============================================

-- Vacuum and analyze for optimal performance
VACUUM ANALYZE messages;
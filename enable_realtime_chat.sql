-- Enable Real-Time for Chat Messages
-- Run this in Supabase SQL Editor

-- Enable real-time replication for messages table
ALTER PUBLICATION supabase_realtime ADD TABLE messages;

-- Optional: Enable for conversations table (for conversation list updates)
ALTER PUBLICATION supabase_realtime ADD TABLE conversations;

-- Verify real-time is enabled
SELECT schemaname, tablename 
FROM pg_publication_tables 
WHERE pubname = 'supabase_realtime' 
AND tablename IN ('messages', 'conversations');

-- Expected output: Should show both tables listed

-- Check RLS policies for messages
SELECT policyname, cmd, qual
FROM pg_policies
WHERE tablename = 'messages';

-- If no SELECT policy exists, add one:
-- CREATE POLICY "Users can read messages in their conversations"
-- ON messages FOR SELECT
-- USING (
--   EXISTS (
--     SELECT 1 FROM conversations
--     WHERE conversations.id = messages.conversation_id
--     AND (conversations.user1_id = auth.uid() OR conversations.user2_id = auth.uid())
--   )
-- );

-- Add index for better performance (if not exists)
CREATE INDEX IF NOT EXISTS idx_messages_conversation_created 
ON messages(conversation_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_messages_sender 
ON messages(sender_id);

-- Test query (replace with your conversation ID)
-- SELECT * FROM messages WHERE conversation_id = 'YOUR_CONVERSATION_ID' ORDER BY created_at DESC LIMIT 10;

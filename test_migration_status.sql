-- Test if the chat media migration has been applied
-- Run this in your Supabase SQL Editor to check migration status

-- Check if media_type column exists
SELECT column_name, data_type, is_nullable
FROM information_schema.columns 
WHERE table_name = 'messages' 
AND column_name = 'media_type';

-- Check current message_type constraint
SELECT conname, consrc
FROM pg_constraint 
WHERE conname = 'valid_message_type';

-- Check if chat-media bucket exists
SELECT id, name, public
FROM storage.buckets 
WHERE id = 'chat-media';

-- Check storage policies for chat-media bucket
SELECT policyname, cmd, qual
FROM pg_policies 
WHERE tablename = 'objects' 
AND policyname LIKE '%chat%media%';
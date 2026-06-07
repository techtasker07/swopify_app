-- =============================================
-- SIMPLE STORAGE FIX - FOLDER-BASED SECURITY
-- Uses conversation ID as folder name for natural security
-- =============================================

-- Drop all existing policies
DROP POLICY IF EXISTS "Users can view chat media in their conversations" ON storage.objects;
DROP POLICY IF EXISTS "Authenticated users can upload chat media" ON storage.objects;
DROP POLICY IF EXISTS "Users can update their own chat media" ON storage.objects;
DROP POLICY IF EXISTS "Users can delete their own chat media" ON storage.objects;

-- Create simple, working policies based on folder structure
-- Files are stored as: conversationId/filename
-- So we can check if user is participant in that conversation

-- 1. Upload policy - allow authenticated users to upload
CREATE POLICY "Allow authenticated uploads to chat-media" ON storage.objects FOR INSERT WITH CHECK (
    bucket_id = 'chat-media' AND 
    auth.role() = 'authenticated'
);

-- 2. View policy - allow users to view media in conversations they're part of
CREATE POLICY "Allow viewing chat media for participants" ON storage.objects FOR SELECT USING (
    bucket_id = 'chat-media' AND 
    auth.role() = 'authenticated' AND
    EXISTS (
        SELECT 1 FROM conversations c
        WHERE c.id::text = (storage.foldername(name))[1]
        AND auth.uid() = ANY(c.participants)
    )
);

-- 3. Update policy - allow participants to update media in their conversations
CREATE POLICY "Allow updating chat media for participants" ON storage.objects FOR UPDATE USING (
    bucket_id = 'chat-media' AND 
    auth.role() = 'authenticated' AND
    EXISTS (
        SELECT 1 FROM conversations c
        WHERE c.id::text = (storage.foldername(name))[1]
        AND auth.uid() = ANY(c.participants)
    )
);

-- 4. Delete policy - allow participants to delete media in their conversations
CREATE POLICY "Allow deleting chat media for participants" ON storage.objects FOR DELETE USING (
    bucket_id = 'chat-media' AND 
    auth.role() = 'authenticated' AND
    EXISTS (
        SELECT 1 FROM conversations c
        WHERE c.id::text = (storage.foldername(name))[1]
        AND auth.uid() = ANY(c.participants)
    )
);

-- Ensure bucket is private
UPDATE storage.buckets SET public = false WHERE id = 'chat-media';

-- Test query to verify setup
SELECT 
    'SUCCESS: Folder-based storage policies created' as status,
    b.public as is_public,
    count(p.*) as policy_count
FROM storage.buckets b
LEFT JOIN pg_policies p ON p.tablename = 'objects' AND p.policyname LIKE '%chat%media%'
WHERE b.id = 'chat-media'
GROUP BY b.public;
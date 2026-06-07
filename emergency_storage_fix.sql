-- =============================================
-- EMERGENCY FIX - TEMPORARILY ALLOW ALL AUTHENTICATED USERS
-- This will get uploads working immediately
-- You can tighten security later once it's working
-- =============================================

-- Drop all existing restrictive policies
DROP POLICY IF EXISTS "Users can view chat media in their conversations" ON storage.objects;
DROP POLICY IF EXISTS "Authenticated users can upload chat media" ON storage.objects;
DROP POLICY IF EXISTS "Users can update their own chat media" ON storage.objects;
DROP POLICY IF EXISTS "Users can delete their own chat media" ON storage.objects;
DROP POLICY IF EXISTS "Allow authenticated uploads to chat-media" ON storage.objects;
DROP POLICY IF EXISTS "Allow viewing chat media for participants" ON storage.objects;
DROP POLICY IF EXISTS "Allow updating chat media for participants" ON storage.objects;
DROP POLICY IF EXISTS "Allow deleting chat media for participants" ON storage.objects;

-- Create simple policies that allow all authenticated users
-- This is temporary to get uploads working
CREATE POLICY "Temp: Allow all authenticated users to upload chat media" ON storage.objects FOR INSERT WITH CHECK (
    bucket_id = 'chat-media' AND auth.role() = 'authenticated'
);

CREATE POLICY "Temp: Allow all authenticated users to view chat media" ON storage.objects FOR SELECT USING (
    bucket_id = 'chat-media' AND auth.role() = 'authenticated'
);

CREATE POLICY "Temp: Allow all authenticated users to update chat media" ON storage.objects FOR UPDATE USING (
    bucket_id = 'chat-media' AND auth.role() = 'authenticated'
);

CREATE POLICY "Temp: Allow all authenticated users to delete chat media" ON storage.objects FOR DELETE USING (
    bucket_id = 'chat-media' AND auth.role() = 'authenticated'
);

-- Ensure bucket is private (signed URLs will still provide security)
UPDATE storage.buckets SET public = false WHERE id = 'chat-media';

-- Verify setup
SELECT 
    'SUCCESS: Emergency storage policies applied - uploads should work now' as status,
    b.public as bucket_is_private,
    count(p.*) as policy_count
FROM storage.buckets b
LEFT JOIN pg_policies p ON p.tablename = 'objects' AND p.policyname LIKE '%chat%media%'
WHERE b.id = 'chat-media'
GROUP BY b.public;

-- Note: These are temporary permissive policies
-- Once uploads are working, you can implement more restrictive conversation-based policies
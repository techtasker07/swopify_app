-- Check if notifications table exists
SELECT table_name, table_schema 
FROM information_schema.tables 
WHERE table_name = 'notifications';

-- If it exists, check its structure
\d notifications;

-- Check current real-time publications
SELECT schemaname, tablename 
FROM pg_publication_tables 
WHERE pubname = 'supabase_realtime';
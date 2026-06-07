-- Check if the time_banking_requests table has the required columns
SELECT column_name, data_type, is_nullable
FROM information_schema.columns 
WHERE table_name = 'time_banking_requests' 
ORDER BY ordinal_position;

-- Check if there are any existing time banking requests
SELECT COUNT(*) as total_requests FROM time_banking_requests;

-- Check the current RLS policies on time_banking_requests
SELECT schemaname, tablename, policyname, permissive, roles, cmd, qual
FROM pg_policies 
WHERE tablename = 'time_banking_requests';
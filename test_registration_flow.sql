-- Test script to verify registration flow works correctly
-- This script helps debug profile creation issues

-- 1. Check if the profiles table has the correct structure
SELECT column_name, data_type, is_nullable, column_default
FROM information_schema.columns 
WHERE table_name = 'profiles' 
AND table_schema = 'public'
ORDER BY ordinal_position;

-- 2. Check if the trigger exists and is active
SELECT 
    trigger_name,
    event_manipulation,
    event_object_table,
    action_statement,
    action_timing
FROM information_schema.triggers 
WHERE trigger_name = 'on_auth_user_created';

-- 3. Check if the handle_new_user function exists
SELECT 
    routine_name,
    routine_type,
    routine_definition
FROM information_schema.routines 
WHERE routine_name = 'handle_new_user';

-- 4. Check for any existing profiles that might cause conflicts
SELECT COUNT(*) as total_profiles FROM profiles;

-- 5. Check the last few profiles created
SELECT id, email, display_name, created_at 
FROM profiles 
ORDER BY created_at DESC 
LIMIT 5;

-- 6. Check for any duplicate emails in profiles
SELECT email, COUNT(*) as count
FROM profiles 
GROUP BY email 
HAVING COUNT(*) > 1;

-- 7. Check auth.users table structure
SELECT column_name, data_type 
FROM information_schema.columns 
WHERE table_name = 'users' 
AND table_schema = 'auth'
ORDER BY ordinal_position;
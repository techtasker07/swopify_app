# Real-time Notifications Fix Guide

## Problem
```
Error in notification stream: RealtimeSubscribeException(status:RealtimeSubscribeStatus.channelError, details: null)
```

This error occurs because real-time is not enabled for the notifications table in Supabase.

## Solution Steps

### Method 1: Supabase Dashboard (Recommended)

1. **Go to Supabase Dashboard**
   - Visit [supabase.com](https://supabase.com)
   - Sign in and select your project

2. **Navigate to Database → Replication**
   - Click "Database" in the left sidebar
   - Click "Replication" 

3. **Enable Real-time for Notifications**
   - Find the `supabase_realtime` publication
   - Click on it to view tables
   - Look for `notifications` table
   - If not present, click "Add table" and select `notifications`
   - Click "Save"

### Method 2: SQL Editor

1. **Check if notifications table exists**
   ```sql
   SELECT table_name FROM information_schema.tables 
   WHERE table_name = 'notifications';
   ```

2. **If table doesn't exist, create it**
   - Run the SQL from `create_notifications_table.sql`

3. **If table exists, enable real-time**
   ```sql
   ALTER PUBLICATION supabase_realtime ADD TABLE notifications;
   ```

4. **Verify real-time is enabled**
   ```sql
   SELECT schemaname, tablename 
   FROM pg_publication_tables 
   WHERE pubname = 'supabase_realtime' 
   AND tablename = 'notifications';
   ```

### Method 3: Check Current Setup

Run this query to see what tables currently have real-time enabled:

```sql
SELECT schemaname, tablename 
FROM pg_publication_tables 
WHERE pubname = 'supabase_realtime'
ORDER BY tablename;
```

## After Enabling Real-time

1. **Restart your Flutter app** - Close and reopen the app completely
2. **Clear app cache** (optional) - Uninstall and reinstall if issues persist
3. **Test notifications** - Try triggering a notification to verify it works

## Verification

The error should disappear and you should see successful real-time connections in your app logs.

## Common Issues

### Issue: Table doesn't exist
**Solution**: Create the notifications table using the provided SQL

### Issue: Permission denied
**Solution**: Make sure you're running the SQL as a database admin or service role

### Issue: Still getting errors after enabling
**Solution**: 
- Restart the app completely
- Check if RLS policies are properly configured
- Verify the table structure matches your app's expectations

## Testing Real-time

After fixing, you can test real-time notifications by:

1. Opening your app
2. Inserting a test notification via SQL:
   ```sql
   INSERT INTO notifications (user_id, title, message, type)
   VALUES (
     (SELECT id FROM auth.users LIMIT 1),
     'Test Notification',
     'This is a test real-time notification',
     'info'
   );
   ```
3. The notification should appear in your app immediately

## Prevention

To avoid this issue in the future:
- Always enable real-time when creating new tables that need it
- Document which tables require real-time in your project
- Include real-time setup in your deployment scripts
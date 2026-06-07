# Fix Supabase Real-Time Error

## Error Message
```
RealtimeSubscribeException(status: RealtimeSubscribeStatus.channelError, details: null)
```

## What This Means

This error means **real-time is not enabled** for the `notifications` table in your Supabase database. This is a configuration issue, not a subscription/payment issue.

## ✅ Solution (Choose One)

### Method 1: Enable via Supabase Dashboard (Recommended)

This is the easiest method:

1. **Open Supabase Dashboard**
   - Go to https://supabase.com
   - Open your project

2. **Navigate to Replication Settings**
   - Click **Database** in the left sidebar
   - Click **Replication** tab

3. **Enable Real-Time for Notifications**
   - Find `notifications` in the table list
   - Toggle the switch to **ON** (enable)
   - The switch should turn green/blue

4. **Save Changes**
   - Click **Save** or **Apply** if prompted
   - Changes take effect immediately

5. **Restart Your App**
   - Stop the Flutter app (press `q` in terminal)
   - Run `flutter run` again
   - Error should be gone!

### Method 2: Enable via SQL

If you prefer using SQL:

1. **Open Supabase SQL Editor**
   - Go to your Supabase dashboard
   - Click **SQL Editor** in the left sidebar

2. **Run This SQL**
   ```sql
   -- Enable real-time for notifications table
   ALTER PUBLICATION supabase_realtime ADD TABLE notifications;
   ```

3. **Verify It Worked**
   ```sql
   -- Check if notifications table is in real-time publication
   SELECT schemaname, tablename 
   FROM pg_publication_tables 
   WHERE pubname = 'supabase_realtime' 
   AND tablename = 'notifications';
   ```
   
   You should see `notifications` in the results.

4. **Restart Your App**
   - Stop the Flutter app
   - Run `flutter run` again

## Verify the Fix

After enabling real-time, you should see these logs instead:

```
NotificationService: Starting to listen for user [user-id]
```

No more `channelError`!

## Test Real-Time Notifications

Once fixed, test it:

1. **Insert a test notification** in Supabase SQL Editor:
   ```sql
   INSERT INTO notifications (user_id, type, title, message, popup_shown, is_read)
   VALUES ('YOUR_USER_ID', 'message', 'Test', 'Real-time works!', false, false);
   ```

2. **You should see**:
   - Notification sound plays
   - Popup appears in app
   - Console logs show notification received

## Common Questions

### Q: Do I need a paid Supabase plan?
**A:** No! Real-time is included in the free tier. You just need to enable it.

### Q: Will this cost money?
**A:** No, Supabase free tier includes:
- Real-time for up to 2 concurrent connections
- 2GB database
- 1GB file storage
- 50,000 monthly active users

### Q: What if I have multiple tables?
**A:** Enable real-time for each table you want to stream:
```sql
ALTER PUBLICATION supabase_realtime ADD TABLE notifications;
ALTER PUBLICATION supabase_realtime ADD TABLE messages;
ALTER PUBLICATION supabase_realtime ADD TABLE trades;
```

### Q: Can I disable real-time later?
**A:** Yes, just toggle it off in the dashboard or run:
```sql
ALTER PUBLICATION supabase_realtime DROP TABLE notifications;
```

## Troubleshooting

### Still Getting Error After Enabling?

1. **Wait a moment**: Changes can take 5-10 seconds to propagate
2. **Restart app**: Stop and restart Flutter app
3. **Check table name**: Make sure it's exactly `notifications` (lowercase)
4. **Check RLS policies**: Ensure user can SELECT from notifications table

### Check RLS Policies

Run this to verify:
```sql
-- Check if user can read notifications
SELECT * FROM notifications WHERE user_id = 'YOUR_USER_ID' LIMIT 1;
```

If this fails, you need to add RLS policies:
```sql
-- Allow users to read their own notifications
CREATE POLICY "Users can read own notifications"
ON notifications FOR SELECT
USING (auth.uid() = user_id);
```

### Verify Real-Time is Enabled

```sql
-- List all tables with real-time enabled
SELECT schemaname, tablename 
FROM pg_publication_tables 
WHERE pubname = 'supabase_realtime';
```

Should show `notifications` in the list.

## Alternative: Polling (If Real-Time Not Needed)

If you don't want to use real-time, you can switch to polling:

1. Remove real-time subscription
2. Use a timer to check for new notifications every 30 seconds
3. Less efficient but works without real-time

However, real-time is better for instant notifications!

## Summary

✅ **The Fix**: Enable real-time for `notifications` table in Supabase Dashboard
✅ **No Cost**: Free tier includes real-time
✅ **Takes 1 minute**: Just toggle a switch
✅ **Instant Results**: Works immediately after restart

## Quick Fix Checklist

- [ ] Open Supabase Dashboard
- [ ] Go to Database → Replication
- [ ] Enable real-time for `notifications` table
- [ ] Restart Flutter app
- [ ] Verify error is gone
- [ ] Test with a notification insert

## Need More Help?

If you're still having issues:

1. Check Supabase project status (not paused)
2. Verify API keys are correct in `.env`
3. Check internet connection
4. Review Supabase logs in dashboard
5. Check browser/app console for other errors

---

**Note**: This is a one-time setup. Once enabled, real-time will work for all users automatically.

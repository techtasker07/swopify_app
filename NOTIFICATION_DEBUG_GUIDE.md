# Notification System Debugging Guide

## Issue: Notifications Not Showing

### Step-by-Step Debugging Process

## 1. Check Browser Console

Open browser DevTools (F12) and look for these log messages:

### Expected Logs on App Start:
```
MainLayout: Initializing notification service for user [user-id]
NotificationProvider: Initializing for user [user-id]
NotificationService: Starting to listen for user [user-id]
```

### If You Don't See These Logs:
- **Problem**: Notification service not initializing
- **Solution**: Check if user is logged in properly

## 2. Verify User is Logged In

### Check Console for:
```
MainLayout: No user found, skipping notification service initialization
```

### If You See This:
- User is not logged in
- Login first, then check again

## 3. Test Notification Creation

### Insert a Test Notification:

```sql
-- Replace YOUR_USER_ID with your actual user ID
INSERT INTO notifications (user_id, type, title, message, popup_shown, is_read, created_at)
VALUES (
  'YOUR_USER_ID',
  'trade_request',
  'Test Notification',
  'This is a test message',
  false,
  false,
  NOW()
);
```

### Expected Console Logs After Insert:
```
NotificationService: New notification detected - [notification-id]
NotificationService: Showing popup for notification [notification-id]
NotificationProvider: Received notification [notification-id]
NotificationService: Marked notification [notification-id] as shown
```

## 4. Common Issues & Solutions

### Issue 1: No Logs at All
**Problem**: Service not initialized

**Check**:
1. Open browser console
2. Refresh the page
3. Look for initialization logs

**Solution**:
- Ensure you're logged in
- Check `lib/widgets/main_layout.dart` line ~138
- Verify `_initializeNotificationService()` is called

### Issue 2: "Already listening" Message
**Problem**: Service initialized but not receiving notifications

**Console Shows**:
```
NotificationService: Already listening for user [user-id]
```

**Solution**:
1. Check if notification was inserted correctly
2. Verify `popup_shown` is `false`
3. Check `user_id` matches logged-in user

### Issue 3: Stream Error
**Console Shows**:
```
NotificationService: Stream error - [error]
```

**Possible Causes**:
- Supabase real-time not enabled
- RLS policies blocking access
- Network connection issue

**Solution**:
1. Go to Supabase Dashboard
2. Database → Replication
3. Enable real-time for `notifications` table
4. Check RLS policies allow SELECT for user

### Issue 4: Notification Shows Multiple Times
**Problem**: Duplicate popups

**Solution**:
- Clear browser cache
- Reload page
- Check `popup_shown` field is being updated

### Issue 5: Sound Not Playing
**Problem**: Popup shows but no sound

**Console Shows**:
```
NotificationService: Asset sound not found, using fallback
NotificationService: All sound playback failed
```

**Solution**:
- This is expected if no sound file exists
- Fallback online sound should play
- Check browser audio permissions
- Ensure device volume is up

## 5. Manual Testing Steps

### Test 1: Basic Notification
```sql
INSERT INTO notifications (user_id, type, title, message, popup_shown, is_read)
VALUES ('YOUR_USER_ID', 'message', 'Test', 'Hello', false, false);
```

**Expected**: Popup appears within 1-2 seconds

### Test 2: Different Types
```sql
-- Trade Request (Blue)
INSERT INTO notifications (user_id, type, title, message, popup_shown, is_read)
VALUES ('YOUR_USER_ID', 'trade_request', 'Trade', 'New trade', false, false);

-- Trade Accepted (Green)
INSERT INTO notifications (user_id, type, title, message, popup_shown, is_read)
VALUES ('YOUR_USER_ID', 'trade_accepted', 'Accepted', 'Trade accepted', false, false);

-- Time Banking (Orange)
INSERT INTO notifications (user_id, type, title, message, popup_shown, is_read)
VALUES ('YOUR_USER_ID', 'time_banking', 'Help', 'Help needed', false, false);
```

**Expected**: Each shows with different color

### Test 3: Rapid Notifications
```sql
INSERT INTO notifications (user_id, type, title, message, popup_shown, is_read)
SELECT 
  'YOUR_USER_ID',
  'message',
  'Test ' || generate_series,
  'Message ' || generate_series,
  false,
  false
FROM generate_series(1, 3);
```

**Expected**: 3 popups appear sequentially

## 6. Database Verification

### Check Notification Table Structure:
```sql
SELECT column_name, data_type, is_nullable
FROM information_schema.columns
WHERE table_name = 'notifications'
ORDER BY ordinal_position;
```

**Required Columns**:
- `id` (uuid or bigint)
- `user_id` (uuid)
- `type` (text)
- `title` (text)
- `message` (text)
- `popup_shown` (boolean)
- `is_read` (boolean)
- `created_at` (timestamp)
- `metadata` (jsonb, optional)

### Check Real-Time is Enabled:
```sql
SELECT schemaname, tablename, rowsecurity
FROM pg_tables
WHERE tablename = 'notifications';
```

### Check RLS Policies:
```sql
SELECT policyname, permissive, roles, cmd, qual
FROM pg_policies
WHERE tablename = 'notifications';
```

**Required**: Policy allowing SELECT for authenticated users

## 7. Network Debugging

### Check WebSocket Connection:
1. Open DevTools → Network tab
2. Filter by "WS" (WebSocket)
3. Look for Supabase realtime connection
4. Should show "101 Switching Protocols"

### If No WebSocket:
- Supabase real-time not enabled
- Network blocking WebSocket
- Check Supabase project status

## 8. Code Verification

### Check These Files:

**lib/services/notification_service.dart**
- Line ~28: `startListening()` method exists
- Line ~48: `_handleNotifications()` processes correctly
- Line ~115: `showNotificationPopup()` creates overlay

**lib/widgets/main_layout.dart**
- Line ~138: `_initializeNotificationService()` called in `initState()`
- Line ~145: User check exists
- Line ~147: NotificationProvider initialized

**lib/screens/notifications_screen.dart**
- Should work independently of popup system

## 9. Quick Fix Checklist

✅ User is logged in
✅ Browser console is open
✅ Notification inserted with `popup_shown = false`
✅ `user_id` matches logged-in user
✅ Supabase real-time enabled
✅ RLS policies allow access
✅ WebSocket connection active
✅ No JavaScript errors in console

## 10. Advanced Debugging

### Add Temporary Debug Logs:

In `lib/services/notification_service.dart`, add to `_handleNotifications()`:

```dart
void _handleNotifications(List<Map<String, dynamic>> notifications) {
  print('DEBUG: Received ${notifications.length} notifications');
  
  for (final notification in notifications) {
    final notificationId = notification['id'].toString();
    final popupShown = notification['popup_shown'] as bool? ?? false;
    
    print('DEBUG: Notification $notificationId - popup_shown: $popupShown');
    print('DEBUG: Already processed: ${_processedNotificationIds.contains(notificationId)}');
    
    // ... rest of code
  }
}
```

### Check Notification Provider Context:

In `lib/services/notification_service.dart`, add to `NotificationProvider.initialize()`:

```dart
Future<void> initialize(BuildContext context, String userId) async {
  print('DEBUG: Context mounted: ${context.mounted}');
  print('DEBUG: Current user ID: $_currentUserId');
  print('DEBUG: New user ID: $userId');
  
  // ... rest of code
}
```

## 11. Reset Everything

If nothing works, try a complete reset:

```sql
-- 1. Clear all notifications
DELETE FROM notifications WHERE user_id = 'YOUR_USER_ID';

-- 2. Insert fresh test notification
INSERT INTO notifications (user_id, type, title, message, popup_shown, is_read)
VALUES ('YOUR_USER_ID', 'message', 'Fresh Test', 'Testing', false, false);
```

Then:
1. Clear browser cache (Ctrl+Shift+Delete)
2. Close all browser tabs
3. Restart browser
4. Open app
5. Login
6. Check console logs
7. Insert notification

## 12. Get Your User ID

If you don't know your user ID:

```sql
-- Find by email
SELECT id, email FROM auth.users WHERE email = 'your-email@example.com';

-- Or check profiles table
SELECT id, email, full_name FROM profiles LIMIT 10;
```

## 13. Success Indicators

When working correctly, you should see:

✅ Console logs showing initialization
✅ WebSocket connection in Network tab
✅ Popup appears within 1-2 seconds of insert
✅ Sound plays (or fallback message)
✅ Popup auto-dismisses after 6 seconds
✅ Badge count updates
✅ `popup_shown` set to `true` in database

## 14. Still Not Working?

### Last Resort Checks:

1. **Restart Flutter App**
   ```bash
   # Stop current process
   # Then run:
   flutter clean
   flutter pub get
   flutter run -d chrome
   ```

2. **Check Supabase Status**
   - Go to Supabase dashboard
   - Check project is active
   - Verify API keys are correct

3. **Verify Environment**
   - Check `.env` file has correct Supabase URL and key
   - Restart app after any `.env` changes

4. **Test with Different User**
   - Create new test account
   - Login with test account
   - Try notification again

## Contact Support

If you've tried everything and it still doesn't work, provide:
- Browser console logs (full output)
- Network tab screenshot (WebSocket section)
- SQL query used to insert notification
- User ID being tested
- Supabase project region

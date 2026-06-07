# Notification System Testing Guide

## Quick Test Steps

### 1. Start the Application
```bash
flutter run -d chrome
```

### 2. Login to Your Account
- Make sure you're logged in with a valid user account
- Note your user ID (you can find it in the profile or settings)

### 3. Test Notification Alert

#### Option A: Using Supabase Dashboard
1. Go to your Supabase project dashboard
2. Navigate to Table Editor → `notifications`
3. Click "Insert row"
4. Fill in the fields:
   - `user_id`: Your logged-in user ID
   - `type`: `trade_request` (or any other type)
   - `title`: `Test Notification`
   - `message`: `This is a test notification`
   - `popup_shown`: `false`
   - `is_read`: `false`
   - `metadata`: `{}`
5. Click "Save"

#### Option B: Using SQL Editor
1. Open Supabase SQL Editor
2. Copy your user ID
3. Run this query (replace `YOUR_USER_ID`):
```sql
INSERT INTO notifications (user_id, type, title, message, popup_shown, is_read)
VALUES ('YOUR_USER_ID', 'trade_request', 'Test Alert', 'Testing notification system', false, false);
```

### 4. Expected Behavior

When you insert a notification, you should see:

✅ **Sound Alert**
- A notification sound plays immediately
- If local sound file doesn't exist, fallback online sound plays

✅ **Visual Popup**
- Animated popup slides in from the top
- Shows notification icon, title, and message
- Color-coded based on notification type
- Has a close button (X)

✅ **Auto-Dismiss**
- Popup automatically disappears after 6 seconds
- Or you can manually close it

✅ **Badge Update**
- Notification badge count increases
- Visible in the navigation bar

✅ **Navigation**
- Tap the popup to go to notifications screen
- See the notification in the list

## Testing Different Notification Types

### Trade Request (Blue)
```sql
INSERT INTO notifications (user_id, type, title, message, popup_shown, is_read)
VALUES ('YOUR_USER_ID', 'trade_request', 'New Trade Request', 'Someone wants to trade!', false, false);
```

### Trade Accepted (Green)
```sql
INSERT INTO notifications (user_id, type, title, message, popup_shown, is_read)
VALUES ('YOUR_USER_ID', 'trade_accepted', 'Trade Accepted', 'Your trade was accepted!', false, false);
```

### Time Banking (Orange)
```sql
INSERT INTO notifications (user_id, type, title, message, popup_shown, is_read)
VALUES ('YOUR_USER_ID', 'time_banking_request', 'Help Needed', 'Someone needs your help', false, false);
```

### Message (Teal)
```sql
INSERT INTO notifications (user_id, type, title, message, popup_shown, is_read)
VALUES ('YOUR_USER_ID', 'message', 'New Message', 'You have a new message', false, false);
```

## Troubleshooting

### No Sound Playing?

**Check 1: Device Volume**
- Ensure your device volume is turned up
- Check browser sound settings

**Check 2: Browser Permissions**
- Chrome may block autoplay audio
- Check browser console for errors
- Allow audio in browser settings

**Check 3: Console Logs**
- Open browser DevTools (F12)
- Look for "NotificationService" logs
- Check for audio playback errors

### No Popup Appearing?

**Check 1: User Logged In**
```
Look for: "NotificationProvider: Initializing for user..."
```

**Check 2: Real-time Connection**
```
Look for: "NotificationService: Starting to listen for user..."
```

**Check 3: Notification Received**
```
Look for: "NotificationService: New notification detected"
```

**Check 4: Database Field**
- Ensure `popup_shown` is `false`
- Check `user_id` matches logged-in user

### Notification Shows Multiple Times?

**Solution:**
- The system tracks shown notifications
- Check if `popup_shown` is being set to `true`
- Clear browser cache and reload

### Sound Plays But No Popup?

**Check:**
- Browser console for errors
- Ensure context is mounted
- Check overlay is available

## Advanced Testing

### Test Rapid Notifications
Insert multiple notifications quickly:
```sql
INSERT INTO notifications (user_id, type, title, message, popup_shown, is_read)
SELECT 
  'YOUR_USER_ID',
  'trade_request',
  'Test ' || generate_series,
  'Notification ' || generate_series,
  false,
  false
FROM generate_series(1, 5);
```

### Test After App Resume
1. Minimize the browser/app
2. Insert a notification
3. Return to the app
4. Should see notification immediately

### Test Badge Count
1. Insert 3 unread notifications
2. Check badge shows "3"
3. Mark one as read
4. Badge should update to "2"

## Console Log Reference

### Successful Flow
```
NotificationProvider: Initializing for user abc123
NotificationService: Starting to listen for user abc123
NotificationService: New notification detected - xyz789
NotificationService: Showing popup for notification xyz789
NotificationService: Marked notification xyz789 as shown
```

### Error Indicators
```
NotificationService: Asset sound not found, using fallback
NotificationService: All sound playback failed
NotificationProvider: Context not available or not mounted
NotificationService: Stream error - [error details]
```

## Performance Testing

### Memory Check
- Open DevTools → Performance
- Monitor memory usage during notifications
- Should remain stable

### Network Check
- Open DevTools → Network
- Watch for Supabase real-time connection
- Should see WebSocket connection active

## Success Criteria

✅ Sound plays within 1 second of notification creation
✅ Popup appears smoothly with animation
✅ Badge count updates immediately
✅ No duplicate notifications
✅ Auto-dismiss works correctly
✅ Manual dismiss works
✅ Navigation to notifications screen works
✅ No memory leaks after multiple notifications
✅ Works after app resume

## Need Help?

Check these files:
- `lib/services/notification_service.dart` - Main service
- `lib/widgets/main_layout.dart` - Initialization
- `NOTIFICATION_SYSTEM_IMPLEMENTATION.md` - Full documentation
- Browser console logs - Real-time debugging

# Notification Popup Testing Guide

## Quick Start

### Step 1: Apply Database Migration

Run this SQL in your Supabase SQL Editor:

```sql
-- Add popup_shown column if it doesn't exist
ALTER TABLE notifications 
ADD COLUMN IF NOT EXISTS popup_shown BOOLEAN DEFAULT FALSE;

-- Add performance index
CREATE INDEX IF NOT EXISTS idx_notifications_popup_shown 
ON notifications(user_id, popup_shown, created_at DESC) 
WHERE popup_shown = FALSE;

-- Mark old notifications as already shown (prevent spam on first launch)
UPDATE notifications 
SET popup_shown = TRUE 
WHERE created_at < NOW() - INTERVAL '1 hour';
```

### Step 2: Verify Setup

Run the verification script:
```bash
# In Supabase SQL Editor, run:
# verify_notification_popup_setup.sql
```

Expected output:
- ✅ `popup_shown` column exists with type `boolean`
- ✅ `idx_notifications_popup_shown` index exists
- ✅ Statistics show notifications with popup tracking

### Step 3: Restart Your App

1. Stop the app completely
2. Rebuild and run:
   ```bash
   flutter clean
   flutter pub get
   flutter run
   ```

### Step 4: Test Notification Popup

#### Test Scenario 1: Trade Request Notification
1. **Setup**: Have two user accounts (User A and User B)
2. **Action**: User A sends a trade request to User B
3. **Expected Result**: 
   - User B sees a popup immediately at the top of the screen
   - Popup shows trade request details
   - Blue color theme (trade request)
   - "NEW" badge visible
   - Auto-dismisses after 5 seconds

#### Test Scenario 2: Manual Dismiss
1. **Action**: When popup appears, click the X button
2. **Expected Result**: 
   - Popup dismisses immediately with animation
   - Notification remains in notifications screen

#### Test Scenario 3: Tap to Navigate
1. **Action**: When popup appears, tap anywhere on the popup (except X)
2. **Expected Result**: 
   - Popup dismisses
   - App navigates to notifications screen
   - Notification is visible in the list

#### Test Scenario 4: Auto-Dismiss
1. **Action**: When popup appears, don't interact with it
2. **Expected Result**: 
   - After exactly 5 seconds, popup auto-dismisses
   - Smooth slide-up animation

#### Test Scenario 5: No Duplicate Popups
1. **Action**: 
   - Trigger a notification
   - Wait for popup to appear and dismiss
   - Close and restart the app
2. **Expected Result**: 
   - Same notification does NOT show popup again
   - Notification still visible in notifications screen

#### Test Scenario 6: Multiple Notifications
1. **Action**: Trigger multiple notifications quickly
2. **Expected Result**: 
   - Each notification shows its own popup
   - Popups appear one at a time (not stacked)
   - Each auto-dismisses after 5 seconds

## Debug Checklist

### If Popup Doesn't Appear

1. **Check Console Logs**:
   ```
   Look for these messages:
   - "MainLayout: Initializing notification service for user {id}"
   - "NotificationService: Starting to listen for user {id}"
   - "NotificationService: Received X notifications"
   - "NotificationService: New notification detected - ID: {id}"
   - "NotificationService: Showing popup for notification {id}"
   ```

2. **Verify Database**:
   ```sql
   -- Check if notification was created with popup_shown = false
   SELECT id, type, title, popup_shown, created_at 
   FROM notifications 
   WHERE user_id = 'YOUR_USER_ID'
   ORDER BY created_at DESC 
   LIMIT 5;
   ```

3. **Check User Login**:
   - Ensure user is logged in
   - Check if `authProvider.user` is not null
   - Verify user ID matches notification user_id

4. **Verify Column Exists**:
   ```sql
   SELECT column_name 
   FROM information_schema.columns 
   WHERE table_name = 'notifications' 
   AND column_name = 'popup_shown';
   ```

### If Popup Shows Multiple Times

1. **Check Database**:
   ```sql
   -- Verify popup_shown is being updated
   SELECT id, popup_shown, created_at 
   FROM notifications 
   WHERE id = 'NOTIFICATION_ID';
   ```

2. **Check Logs**:
   - Look for "NotificationService: New notification detected" appearing multiple times for same ID
   - This shouldn't happen if implementation is correct

3. **Clear Cache**:
   ```dart
   // The _shownNotificationIds set should prevent duplicates
   // If issues persist, check if service is being reinitialized
   ```

### If Popup Doesn't Auto-Dismiss

1. **Check Timer**:
   - Verify Timer is created in `showNotificationPopup()`
   - Check console for "Auto-dismissing popup after 5 seconds"

2. **Check Overlay**:
   - Ensure overlayEntry.mounted is true
   - Verify no errors in console during dismiss

## Manual Testing Commands

### Create Test Notification (SQL)
```sql
-- Replace USER_ID with actual user ID
INSERT INTO notifications (
    user_id,
    type,
    title,
    message,
    popup_shown,
    is_read,
    created_at
) VALUES (
    'USER_ID',
    'trade_request',
    'Test Notification',
    'This is a test notification to verify popup functionality',
    false,
    false,
    NOW()
);
```

### Check Notification Status
```sql
SELECT 
    id,
    type,
    title,
    popup_shown,
    is_read,
    created_at,
    AGE(NOW(), created_at) as age
FROM notifications
WHERE user_id = 'USER_ID'
ORDER BY created_at DESC
LIMIT 10;
```

### Reset Notification Popup Status (for re-testing)
```sql
-- Mark notification as not shown to test popup again
UPDATE notifications
SET popup_shown = false
WHERE id = 'NOTIFICATION_ID';
```

### Clear All Popup Tracking (for fresh testing)
```sql
-- WARNING: This will cause all notifications to show popups again
UPDATE notifications
SET popup_shown = false
WHERE user_id = 'USER_ID';
```

## Expected Behavior Summary

| Action | Expected Result | Duration |
|--------|----------------|----------|
| New notification arrives | Popup appears at top | Immediate |
| Popup animation | Slide down + fade in | 300ms |
| Popup display | Visible with content | 5 seconds |
| Auto-dismiss | Slide up + fade out | 300ms |
| Tap popup | Navigate to notifications | Immediate |
| Tap X button | Dismiss popup | Immediate |
| App restart | No duplicate popups | N/A |

## Notification Types & Colors

| Type | Color | Icon |
|------|-------|------|
| trade_request | Blue | swap_horiz |
| trade_accepted | Green | check_circle |
| trade_completed | Purple | done_all |
| trade_rejected | Red | cancel |
| time_banking | Orange | access_time |
| message | Green | message |
| default | Grey | notifications |

## Success Criteria

✅ Popup appears within 1 second of notification creation
✅ Popup shows correct title, message, and sender info
✅ Popup has correct color based on notification type
✅ Popup auto-dismisses after exactly 5 seconds
✅ Popup can be manually dismissed with X button
✅ Tapping popup navigates to notifications screen
✅ Same notification never shows popup twice
✅ No errors in console logs
✅ Smooth animations (slide + fade)
✅ Works across app restarts

## Troubleshooting Common Issues

### Issue: "Could not find the 'popup_shown' column"
**Solution**: Run the database migration script

### Issue: Popup shows for old notifications
**Solution**: Run the UPDATE query to mark old notifications as shown

### Issue: Popup doesn't show for new notifications
**Solution**: 
1. Check if notification was created with `popup_shown = false`
2. Verify notification service is initialized
3. Check console logs for errors

### Issue: Multiple popups stack on top of each other
**Solution**: Current implementation shows one at a time. If stacking occurs, check if multiple NotificationProvider instances are created.

## Performance Considerations

- **Database Query**: Filtered at database level with `eq('user_id', userId)`
- **Index**: `idx_notifications_popup_shown` speeds up queries
- **Memory**: In-memory set `_shownNotificationIds` prevents duplicates
- **Network**: Real-time stream uses Supabase's efficient WebSocket connection

## Next Steps After Testing

1. Monitor console logs for any errors
2. Gather user feedback on popup timing and appearance
3. Consider adding sound/vibration (optional)
4. Test with high notification volume
5. Verify performance on low-end devices

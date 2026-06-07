# Notification Popup - Quick Reference Card

## 🚀 Setup (Run Once)

### Database Migration
```sql
-- Copy and paste into Supabase SQL Editor
ALTER TABLE notifications ADD COLUMN IF NOT EXISTS popup_shown BOOLEAN DEFAULT FALSE;
CREATE INDEX IF NOT EXISTS idx_notifications_popup_shown ON notifications(user_id, popup_shown, created_at DESC) WHERE popup_shown = FALSE;
UPDATE notifications SET popup_shown = TRUE WHERE created_at < NOW() - INTERVAL '1 hour';
```

### Restart App
```bash
flutter clean && flutter pub get && flutter run
```

## ✅ What You Get

| Feature | Status |
|---------|--------|
| Immediate popup on new notification | ✅ |
| Shows once per notification | ✅ |
| Auto-dismiss after 5 seconds | ✅ |
| Manual dismiss with X button | ✅ |
| Tap to view notifications | ✅ |
| Persists across app restarts | ✅ |
| Color-coded by type | ✅ |
| Smooth animations | ✅ |

## 🎨 Popup Appearance

```
┌─────────────────────────────────────┐
│ [🔵] New Trade Request      [NEW] │
│      John wants to trade with you  │
│      👤 John Doe                   │
│      Tap to view all notifications │
│                                [X] │
└─────────────────────────────────────┘
```

## 🎯 User Actions

| Action | Result |
|--------|--------|
| Tap popup body | → Navigate to notifications screen |
| Tap X button | → Dismiss popup |
| Wait 5 seconds | → Auto-dismiss |

## 🐛 Quick Debug

### Check if working:
```sql
-- Run in Supabase SQL Editor
SELECT column_name FROM information_schema.columns 
WHERE table_name = 'notifications' AND column_name = 'popup_shown';
-- Should return: popup_shown
```

### Test notification:
```sql
-- Replace YOUR_USER_ID with actual user ID
INSERT INTO notifications (user_id, type, title, message, popup_shown, is_read, created_at)
VALUES ('YOUR_USER_ID', 'trade_request', 'Test Popup', 'This is a test', false, false, NOW());
```

### Check logs:
Look for these in console:
- ✅ `NotificationService: Starting to listen for user {id}`
- ✅ `NotificationService: New notification detected - ID: {id}`
- ✅ `NotificationService: Showing popup for notification {id}`

## 🎨 Color Codes

| Type | Color |
|------|-------|
| trade_request | 🔵 Blue |
| trade_accepted | 🟢 Green |
| trade_completed | 🟣 Purple |
| trade_rejected | 🔴 Red |
| time_banking | 🟠 Orange |
| message | 🟢 Green |

## 📁 Files Changed

- ✏️ `lib/services/notification_service.dart` - Enhanced popup logic
- ✏️ `lib/widgets/main_layout.dart` - Context management
- 📄 `fix_notification_popup_tracking.sql` - Database migration (existing)

## 📚 Documentation

- **Full Details**: `NOTIFICATION_PROMPT_BUBBLE_IMPLEMENTATION.md`
- **Testing Guide**: `NOTIFICATION_POPUP_TESTING_GUIDE.md`
- **Summary**: `NOTIFICATION_POPUP_SUMMARY.md`
- **Verification**: `verify_notification_popup_setup.sql`

## ⚡ Common Issues

| Problem | Solution |
|---------|----------|
| Popup not showing | Run database migration |
| Shows multiple times | Check if `popup_shown` column exists |
| Old notifications popup | Run UPDATE query to mark as shown |
| No console logs | Check if user is logged in |

## 🎯 Success Checklist

- [ ] Database migration applied
- [ ] App restarted
- [ ] Test notification created
- [ ] Popup appears at top
- [ ] Auto-dismisses after 5 seconds
- [ ] Tapping navigates to notifications
- [ ] No duplicate on app restart
- [ ] Console logs show activity

## 📞 Need Help?

1. Check console logs for errors
2. Run `verify_notification_popup_setup.sql`
3. Review `NOTIFICATION_POPUP_TESTING_GUIDE.md`
4. Verify database migration was applied

---

**Status**: ✅ Ready to use after database migration
**Version**: 1.0
**Last Updated**: 2026-02-15

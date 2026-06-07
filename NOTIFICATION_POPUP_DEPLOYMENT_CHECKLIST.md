# Notification Popup - Deployment Checklist

## Pre-Deployment Checklist

### 1. Database Setup
- [ ] Open Supabase SQL Editor
- [ ] Run the migration script:
  ```sql
  ALTER TABLE notifications ADD COLUMN IF NOT EXISTS popup_shown BOOLEAN DEFAULT FALSE;
  CREATE INDEX IF NOT EXISTS idx_notifications_popup_shown ON notifications(user_id, popup_shown, created_at DESC) WHERE popup_shown = FALSE;
  UPDATE notifications SET popup_shown = TRUE WHERE created_at < NOW() - INTERVAL '1 hour';
  ```
- [ ] Verify column exists:
  ```sql
  SELECT column_name FROM information_schema.columns 
  WHERE table_name = 'notifications' AND column_name = 'popup_shown';
  ```
- [ ] Expected result: `popup_shown` row returned

### 2. Code Verification
- [ ] Verify `lib/services/notification_service.dart` has been updated
- [ ] Verify `lib/widgets/main_layout.dart` has been updated
- [ ] Run diagnostics: `flutter analyze`
- [ ] Expected result: No errors

### 3. Build & Test
- [ ] Clean build:
  ```bash
  flutter clean
  flutter pub get
  ```
- [ ] Build app:
  ```bash
  flutter build apk  # For Android
  # OR
  flutter build ios  # For iOS
  ```
- [ ] Expected result: Build succeeds

## Testing Checklist

### 4. Functional Testing

#### Test 1: Basic Popup Display
- [ ] Login with test account
- [ ] Trigger a notification (e.g., trade request)
- [ ] Expected: Popup appears at top within 1 second
- [ ] Expected: Popup shows correct title and message
- [ ] Expected: Popup has correct color for notification type
- [ ] Expected: "NEW" badge is visible

#### Test 2: Auto-Dismiss
- [ ] Trigger a notification
- [ ] Wait without interacting
- [ ] Expected: Popup auto-dismisses after exactly 5 seconds
- [ ] Expected: Smooth slide-up animation

#### Test 3: Manual Dismiss
- [ ] Trigger a notification
- [ ] Click the X button
- [ ] Expected: Popup dismisses immediately
- [ ] Expected: Smooth animation

#### Test 4: Tap to Navigate
- [ ] Trigger a notification
- [ ] Tap anywhere on popup (except X)
- [ ] Expected: Popup dismisses
- [ ] Expected: Navigate to notifications screen
- [ ] Expected: Notification visible in list

#### Test 5: No Duplicates
- [ ] Trigger a notification
- [ ] Wait for popup to appear and dismiss
- [ ] Close app completely
- [ ] Reopen app
- [ ] Expected: Same notification does NOT show popup again
- [ ] Expected: Notification still in notifications screen

#### Test 6: Multiple Notifications
- [ ] Trigger 3 notifications quickly
- [ ] Expected: Each shows its own popup
- [ ] Expected: Popups appear one at a time
- [ ] Expected: Each auto-dismisses after 5 seconds

### 5. Console Log Verification
- [ ] Check for initialization log:
  ```
  MainLayout: Initializing notification service for user {id}
  ```
- [ ] Check for listening log:
  ```
  NotificationService: Starting to listen for user {id}
  ```
- [ ] Check for detection log:
  ```
  NotificationService: New notification detected - ID: {id}
  ```
- [ ] Check for display log:
  ```
  NotificationService: Showing popup for notification {id}
  ```
- [ ] Expected: All logs present, no errors

### 6. Database Verification
- [ ] Run verification query:
  ```sql
  SELECT id, type, title, popup_shown, created_at 
  FROM notifications 
  WHERE user_id = 'TEST_USER_ID'
  ORDER BY created_at DESC 
  LIMIT 5;
  ```
- [ ] Expected: Recent notifications have `popup_shown = true`
- [ ] Expected: Old notifications (>1 hour) have `popup_shown = true`

## Performance Testing

### 7. Performance Checks
- [ ] Test on low-end device
- [ ] Expected: Popup appears within 1 second
- [ ] Expected: Animations are smooth (60fps)
- [ ] Expected: No lag or stuttering

### 8. Network Testing
- [ ] Test with slow network connection
- [ ] Expected: Popup still appears (may take longer)
- [ ] Expected: No crashes or errors

### 9. Edge Cases
- [ ] Test with app in background
- [ ] Expected: Popup appears when app returns to foreground
- [ ] Test with multiple users logged in (different devices)
- [ ] Expected: Each user sees only their notifications
- [ ] Test with 10+ notifications at once
- [ ] Expected: System handles gracefully

## User Acceptance Testing

### 10. User Experience
- [ ] Popup is noticeable but not intrusive
- [ ] Text is readable
- [ ] Colors are appropriate
- [ ] Animations are smooth
- [ ] Tap targets are large enough
- [ ] Works on different screen sizes

### 11. Accessibility
- [ ] Text contrast is sufficient
- [ ] Font size is readable
- [ ] Tap targets are at least 44x44 points
- [ ] Works with system font scaling

## Documentation Review

### 12. Documentation
- [ ] `NOTIFICATION_POPUP_SUMMARY.md` reviewed
- [ ] `NOTIFICATION_POPUP_TESTING_GUIDE.md` reviewed
- [ ] `NOTIFICATION_PROMPT_BUBBLE_IMPLEMENTATION.md` reviewed
- [ ] `NOTIFICATION_POPUP_QUICK_REFERENCE.md` reviewed
- [ ] `notification_popup_flow_diagram.md` reviewed

## Deployment

### 13. Pre-Production
- [ ] All tests passed
- [ ] No console errors
- [ ] Database migration applied
- [ ] Code reviewed
- [ ] Documentation complete

### 14. Production Deployment
- [ ] Apply database migration to production:
  ```sql
  ALTER TABLE notifications ADD COLUMN IF NOT EXISTS popup_shown BOOLEAN DEFAULT FALSE;
  CREATE INDEX IF NOT EXISTS idx_notifications_popup_shown ON notifications(user_id, popup_shown, created_at DESC) WHERE popup_shown = FALSE;
  UPDATE notifications SET popup_shown = TRUE WHERE created_at < NOW() - INTERVAL '1 hour';
  ```
- [ ] Deploy app update
- [ ] Monitor logs for errors
- [ ] Test with real users

### 15. Post-Deployment Monitoring
- [ ] Check error logs (first 24 hours)
- [ ] Monitor user feedback
- [ ] Check database performance
- [ ] Verify popup_shown column is being updated
- [ ] Monitor notification delivery times

## Rollback Plan

### 16. If Issues Occur
- [ ] Revert app to previous version
- [ ] Keep database migration (safe to keep)
- [ ] Investigate issues
- [ ] Fix and redeploy

### 17. Database Rollback (if needed)
```sql
-- Only if absolutely necessary
DROP INDEX IF EXISTS idx_notifications_popup_shown;
ALTER TABLE notifications DROP COLUMN IF EXISTS popup_shown;
```

## Success Metrics

### 18. Key Performance Indicators
- [ ] Popup appears within 1 second: ✅ / ❌
- [ ] No duplicate popups: ✅ / ❌
- [ ] Auto-dismiss works: ✅ / ❌
- [ ] Navigation works: ✅ / ❌
- [ ] No console errors: ✅ / ❌
- [ ] User satisfaction: ✅ / ❌

## Sign-Off

### 19. Approval
- [ ] Developer tested: _________________ Date: _______
- [ ] QA tested: _________________ Date: _______
- [ ] Product owner approved: _________________ Date: _______
- [ ] Ready for production: ✅ / ❌

## Notes

### Issues Found:
```
[List any issues found during testing]
```

### Resolutions:
```
[List how issues were resolved]
```

### Additional Comments:
```
[Any additional notes or observations]
```

---

**Deployment Status**: ⬜ Not Started | ⬜ In Progress | ⬜ Complete
**Date**: _________________
**Deployed By**: _________________

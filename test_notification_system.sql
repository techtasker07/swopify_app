-- Test Notification System
-- Run these queries to test the new notification alert system

-- 1. Check current notifications for a user
-- Replace 'YOUR_USER_ID' with actual user ID
SELECT id, type, title, message, popup_shown, is_read, created_at
FROM notifications
WHERE user_id = 'YOUR_USER_ID'
ORDER BY created_at DESC
LIMIT 10;

-- 2. Insert a test trade request notification
-- Replace 'YOUR_USER_ID' with actual user ID
INSERT INTO notifications (user_id, type, title, message, popup_shown, is_read, metadata)
VALUES (
  'YOUR_USER_ID',
  'trade_request',
  'New Trade Request',
  'John Doe wants to trade with you!',
  false,
  false,
  '{"trade_id": "123", "sender_name": "John Doe"}'::jsonb
);

-- 3. Insert a test time banking notification
INSERT INTO notifications (user_id, type, title, message, popup_shown, is_read, metadata)
VALUES (
  'YOUR_USER_ID',
  'time_banking_request',
  'Time Banking Request',
  'Someone needs your help with gardening',
  false,
  false,
  '{"request_id": "456", "sender_name": "Jane Smith"}'::jsonb
);

-- 4. Insert a test message notification
INSERT INTO notifications (user_id, type, title, message, popup_shown, is_read, metadata)
VALUES (
  'YOUR_USER_ID',
  'message',
  'New Message',
  'You have a new message from Sarah',
  false,
  false,
  '{"sender_name": "Sarah"}'::jsonb
);

-- 5. Insert a test trade accepted notification
INSERT INTO notifications (user_id, type, title, message, popup_shown, is_read, metadata)
VALUES (
  'YOUR_USER_ID',
  'trade_accepted',
  'Trade Accepted!',
  'Your trade request has been accepted',
  false,
  false,
  '{"trade_id": "789"}'::jsonb
);

-- 6. Reset popup_shown for testing (to re-show notifications)
-- Use this to test the same notification multiple times
UPDATE notifications
SET popup_shown = false
WHERE user_id = 'YOUR_USER_ID'
AND id = 'NOTIFICATION_ID_HERE';

-- 7. Check notification statistics
SELECT 
  type,
  COUNT(*) as total,
  SUM(CASE WHEN popup_shown THEN 1 ELSE 0 END) as shown,
  SUM(CASE WHEN is_read THEN 1 ELSE 0 END) as read
FROM notifications
WHERE user_id = 'YOUR_USER_ID'
GROUP BY type;

-- 8. Clean up test notifications (optional)
-- DELETE FROM notifications
-- WHERE user_id = 'YOUR_USER_ID'
-- AND title LIKE '%Test%';

-- 9. Get unread notification count
SELECT COUNT(*) as unread_count
FROM notifications
WHERE user_id = 'YOUR_USER_ID'
AND is_read = false;

-- 10. Mark all notifications as read (for testing)
-- UPDATE notifications
-- SET is_read = true
-- WHERE user_id = 'YOUR_USER_ID';

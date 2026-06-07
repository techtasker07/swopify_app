-- =============================================
-- VERIFY NOTIFICATION POPUP SETUP
-- Run this to check if the notification popup system is properly configured
-- =============================================

-- 1. Check if popup_shown column exists
SELECT 
    column_name, 
    data_type, 
    is_nullable, 
    column_default,
    CASE 
        WHEN column_name = 'popup_shown' THEN '✅ Column exists'
        ELSE '❌ Column missing'
    END as status
FROM information_schema.columns 
WHERE table_name = 'notifications' 
AND column_name IN ('is_read', 'popup_shown', 'user_id', 'created_at')
ORDER BY column_name;

-- 2. Check if index exists
SELECT 
    indexname,
    indexdef,
    CASE 
        WHEN indexname = 'idx_notifications_popup_shown' THEN '✅ Index exists'
        ELSE 'ℹ️ Other index'
    END as status
FROM pg_indexes 
WHERE tablename = 'notifications'
AND indexname LIKE '%popup%';

-- 3. Check notification statistics
SELECT 
    COUNT(*) as total_notifications,
    COUNT(*) FILTER (WHERE popup_shown = true) as popups_shown,
    COUNT(*) FILTER (WHERE popup_shown = false) as popups_pending,
    COUNT(*) FILTER (WHERE is_read = true) as read_notifications,
    COUNT(*) FILTER (WHERE is_read = false) as unread_notifications
FROM notifications;

-- 4. Check recent notifications (last 24 hours)
SELECT 
    id,
    user_id,
    type,
    title,
    popup_shown,
    is_read,
    created_at,
    CASE 
        WHEN popup_shown = false AND created_at > NOW() - INTERVAL '1 hour' 
            THEN '⚠️ Should show popup'
        WHEN popup_shown = false AND created_at <= NOW() - INTERVAL '1 hour' 
            THEN 'ℹ️ Old notification'
        ELSE '✅ Popup shown'
    END as popup_status
FROM notifications
WHERE created_at > NOW() - INTERVAL '24 hours'
ORDER BY created_at DESC
LIMIT 10;

-- 5. If popup_shown column doesn't exist, run this:
-- (Uncomment the lines below if needed)

/*
ALTER TABLE notifications 
ADD COLUMN IF NOT EXISTS popup_shown BOOLEAN DEFAULT FALSE;

CREATE INDEX IF NOT EXISTS idx_notifications_popup_shown 
ON notifications(user_id, popup_shown, created_at DESC) 
WHERE popup_shown = FALSE;

UPDATE notifications 
SET popup_shown = TRUE 
WHERE created_at < NOW() - INTERVAL '1 hour';

COMMENT ON COLUMN notifications.popup_shown IS 'Tracks whether the in-app popup notification has been displayed to prevent duplicate popups';
*/

-- 6. Test query (what the app uses)
-- Replace 'YOUR_USER_ID' with an actual user ID to test
/*
SELECT 
    id,
    user_id,
    type,
    title,
    message,
    popup_shown,
    is_read,
    created_at,
    metadata
FROM notifications
WHERE user_id = 'YOUR_USER_ID'
AND popup_shown = false
ORDER BY created_at DESC;
*/

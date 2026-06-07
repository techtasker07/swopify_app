-- =============================================
-- FIX NOTIFICATION POPUP TRACKING
-- This migration adds a field to track whether notification popups have been shown
-- to prevent repeated popup displays on app refresh/relaunch
-- =============================================

-- Add popup_shown field to notifications table
ALTER TABLE notifications 
ADD COLUMN IF NOT EXISTS popup_shown BOOLEAN DEFAULT FALSE;

-- Add index for better performance when querying unshown notifications
CREATE INDEX IF NOT EXISTS idx_notifications_popup_shown 
ON notifications(user_id, popup_shown, created_at DESC) 
WHERE popup_shown = FALSE;

-- Update existing notifications to mark them as already shown
-- (to prevent showing old notifications as popups after migration)
UPDATE notifications 
SET popup_shown = TRUE 
WHERE created_at < NOW() - INTERVAL '1 hour';

-- Add comment for documentation
COMMENT ON COLUMN notifications.popup_shown IS 'Tracks whether the in-app popup notification has been displayed to prevent duplicate popups';

-- Verify the changes
SELECT 
    column_name, 
    data_type, 
    is_nullable, 
    column_default
FROM information_schema.columns 
WHERE table_name = 'notifications' 
AND column_name IN ('is_read', 'popup_shown')
ORDER BY column_name;
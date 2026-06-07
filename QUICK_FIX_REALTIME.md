# Quick Fix: Real-Time Error

## The Problem
```
RealtimeSubscribeException(status: RealtimeSubscribeStatus.channelError)
```

## The Solution (2 Minutes)

### Step 1: Open Supabase Dashboard
Go to https://supabase.com → Your Project

### Step 2: Enable Real-Time
1. Click **Database** (left sidebar)
2. Click **Replication** (top tabs)
3. Find `notifications` table
4. Toggle switch to **ON** ✅
5. Click **Save** (if prompted)

### Step 3: Restart App
```bash
# In your terminal, press 'q' to quit
# Then run:
flutter run
```

## Done! ✅

The error should be gone. Real-time notifications will now work.

---

## Alternative: SQL Method

If you prefer SQL:

```sql
ALTER PUBLICATION supabase_realtime ADD TABLE notifications;
```

Run this in Supabase SQL Editor, then restart your app.

---

## Verify It Works

Insert a test notification:
```sql
INSERT INTO notifications (user_id, type, title, message, popup_shown, is_read)
VALUES ('YOUR_USER_ID', 'message', 'Test', 'It works!', false, false);
```

You should see a popup with sound! 🔔

---

**Note**: This is FREE. No subscription needed. Just a one-time configuration.

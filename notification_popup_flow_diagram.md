# Notification Popup Flow Diagram

## System Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                         USER ACTIONS                             │
│  (Trade Request, Message, Accept Trade, Complete Trade, etc.)   │
└────────────────────────────┬────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────┐
│                    SUPABASE DATABASE                             │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │ INSERT INTO notifications (                               │  │
│  │   user_id: 'user-123',                                   │  │
│  │   type: 'trade_request',                                 │  │
│  │   title: 'New Trade Request',                            │  │
│  │   message: 'John wants to trade',                        │  │
│  │   popup_shown: false,  ← KEY FIELD                       │  │
│  │   is_read: false,                                        │  │
│  │   created_at: NOW()                                      │  │
│  │ )                                                         │  │
│  └──────────────────────────────────────────────────────────┘  │
└────────────────────────────┬────────────────────────────────────┘
                             │
                             │ Real-time Stream (WebSocket)
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────┐
│              NOTIFICATION SERVICE (Flutter App)                  │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │ startListening(userId)                                   │  │
│  │   ↓                                                       │  │
│  │ Stream detects new notification                          │  │
│  │   ↓                                                       │  │
│  │ Check: popup_shown == false?                             │  │
│  │   ↓ YES                                                   │  │
│  │ Check: Not in _shownNotificationIds?                     │  │
│  │   ↓ YES                                                   │  │
│  │ Add to _shownNotificationIds (memory cache)              │  │
│  │   ↓                                                       │  │
│  │ Emit to notificationStream                               │  │
│  │   ↓                                                       │  │
│  │ Mark as shown: UPDATE popup_shown = true                 │  │
│  └──────────────────────────────────────────────────────────┘  │
└────────────────────────────┬────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────┐
│              NOTIFICATION PROVIDER (State Manager)               │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │ Listen to notificationStream                             │  │
│  │   ↓                                                       │  │
│  │ Receive notification event                               │  │
│  │   ↓                                                       │  │
│  │ Check: context.mounted?                                  │  │
│  │   ↓ YES                                                   │  │
│  │ Call showNotificationPopup(context, notification)        │  │
│  └──────────────────────────────────────────────────────────┘  │
└────────────────────────────┬────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────┐
│                    NOTIFICATION POPUP (UI)                       │
│  ┌──────────────────────────────────────────────────────────┐  │
│  │ Create OverlayEntry                                      │  │
│  │   ↓                                                       │  │
│  │ Insert into Overlay (top of screen)                      │  │
│  │   ↓                                                       │  │
│  │ Animate: Slide down + Fade in (300ms)                    │  │
│  │   ↓                                                       │  │
│  │ Display popup with:                                      │  │
│  │   - Color-coded icon                                     │  │
│  │   - Title & message                                      │  │
│  │   - "NEW" badge                                          │  │
│  │   - Sender info                                          │  │
│  │   - X dismiss button                                     │  │
│  │   ↓                                                       │  │
│  │ Start 5-second timer                                     │  │
│  └──────────────────────────────────────────────────────────┘  │
└────────────────────────────┬────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────┐
│                      USER INTERACTION                            │
│                                                                   │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────────────┐  │
│  │ Tap Popup    │  │ Tap X Button │  │ Wait 5 Seconds       │  │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────────────┘  │
│         │                 │                  │                   │
│         ▼                 ▼                  ▼                   │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────────────┐  │
│  │ Remove       │  │ Remove       │  │ Auto-remove          │  │
│  │ Overlay      │  │ Overlay      │  │ Overlay              │  │
│  │    ↓         │  │    ↓         │  │    ↓                 │  │
│  │ Navigate to  │  │ Stay on      │  │ Stay on              │  │
│  │ Notifications│  │ Current      │  │ Current              │  │
│  │ Screen       │  │ Screen       │  │ Screen               │  │
│  └──────────────┘  └──────────────┘  └──────────────────────┘  │
└─────────────────────────────────────────────────────────────────┘
```

## State Tracking

```
┌─────────────────────────────────────────────────────────────────┐
│                    DUPLICATE PREVENTION                          │
│                                                                   │
│  Database Level (Persistent)                                     │
│  ┌────────────────────────────────────────────────────────────┐ │
│  │ popup_shown: boolean                                       │ │
│  │   - false: Popup should be shown                           │ │
│  │   - true:  Popup already shown (skip)                      │ │
│  │   - Persists across app restarts                           │ │
│  └────────────────────────────────────────────────────────────┘ │
│                            ↕                                      │
│  Memory Level (Session)                                          │
│  ┌────────────────────────────────────────────────────────────┐ │
│  │ _shownNotificationIds: Set<String>                         │ │
│  │   - Prevents duplicates in current session                 │ │
│  │   - Cleared when service stops                             │ │
│  │   - Fast in-memory lookup                                  │ │
│  └────────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────┘
```

## Lifecycle Flow

```
┌─────────────────────────────────────────────────────────────────┐
│                      APP LIFECYCLE                               │
│                                                                   │
│  App Launch                                                      │
│      ↓                                                            │
│  User Login                                                      │
│      ↓                                                            │
│  MainLayout.initState()                                          │
│      ↓                                                            │
│  _initializeNotificationService()                                │
│      ↓                                                            │
│  NotificationProvider.initialize(context, userId)                │
│      ↓                                                            │
│  NotificationService.startListening(userId)                      │
│      ↓                                                            │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │ LISTENING FOR NOTIFICATIONS                             │    │
│  │ (Real-time stream active)                               │    │
│  │                                                          │    │
│  │ New notification arrives → Show popup                   │    │
│  │ New notification arrives → Show popup                   │    │
│  │ New notification arrives → Show popup                   │    │
│  │ ...                                                      │    │
│  └─────────────────────────────────────────────────────────┘    │
│      ↓                                                            │
│  User Logout / App Close                                         │
│      ↓                                                            │
│  NotificationProvider.dispose()                                  │
│      ↓                                                            │
│  NotificationService.stopListening()                             │
│      ↓                                                            │
│  Clean up resources                                              │
└─────────────────────────────────────────────────────────────────┘
```

## Database Query Flow

```
┌─────────────────────────────────────────────────────────────────┐
│                    REAL-TIME QUERY                               │
│                                                                   │
│  Supabase.from('notifications')                                  │
│      .stream(primaryKey: ['id'])                                 │
│      .eq('user_id', userId)           ← Filter by user           │
│      .order('created_at', DESC)       ← Newest first             │
│      .listen((data) {                                            │
│          for (notification in data) {                            │
│              if (popup_shown == false &&  ← Not shown yet        │
│                  !_shownNotificationIds.contains(id)) {          │
│                  showPopup(notification);                        │
│                  markAsShown(id);                                │
│              }                                                    │
│          }                                                        │
│      })                                                           │
│                                                                   │
│  Index Used: idx_notifications_popup_shown                       │
│  Performance: O(log n) lookup with index                         │
└─────────────────────────────────────────────────────────────────┘
```

## Animation Timeline

```
┌─────────────────────────────────────────────────────────────────┐
│                    POPUP ANIMATION                               │
│                                                                   │
│  0ms                                                              │
│  ├─ Popup created (off-screen, above viewport)                   │
│  │                                                                │
│  0-300ms                                                          │
│  ├─ Slide down animation (Offset: -1 → 0)                        │
│  ├─ Fade in animation (Opacity: 0 → 1)                           │
│  │  Curve: easeOutBack (bouncy effect)                           │
│  │                                                                │
│  300ms                                                            │
│  ├─ Popup fully visible                                          │
│  │                                                                │
│  300ms - 5000ms                                                   │
│  ├─ Popup displayed (user can interact)                          │
│  │                                                                │
│  5000ms                                                           │
│  ├─ Auto-dismiss triggered                                       │
│  │                                                                │
│  5000-5300ms                                                      │
│  ├─ Slide up animation (Offset: 0 → -1)                          │
│  ├─ Fade out animation (Opacity: 1 → 0)                          │
│  │  Curve: easeOut                                               │
│  │                                                                │
│  5300ms                                                           │
│  └─ Popup removed from overlay                                   │
└─────────────────────────────────────────────────────────────────┘
```

## Error Handling

```
┌─────────────────────────────────────────────────────────────────┐
│                    ERROR SCENARIOS                               │
│                                                                   │
│  Database Connection Lost                                        │
│      ↓                                                            │
│  onError callback triggered                                      │
│      ↓                                                            │
│  Log error to console                                            │
│      ↓                                                            │
│  Stream automatically reconnects (Supabase handles this)         │
│                                                                   │
│  ─────────────────────────────────────────────────────────────  │
│                                                                   │
│  Context Not Mounted                                             │
│      ↓                                                            │
│  Check: context.mounted?                                         │
│      ↓ NO                                                         │
│  Skip popup display                                              │
│      ↓                                                            │
│  Log warning to console                                          │
│                                                                   │
│  ─────────────────────────────────────────────────────────────  │
│                                                                   │
│  Marking Popup as Shown Fails                                    │
│      ↓                                                            │
│  Catch exception                                                 │
│      ↓                                                            │
│  Log error to console                                            │
│      ↓                                                            │
│  Popup still shows (user experience not affected)                │
│      ↓                                                            │
│  May show again on app restart (acceptable fallback)             │
└─────────────────────────────────────────────────────────────────┘
```

## Performance Optimization

```
┌─────────────────────────────────────────────────────────────────┐
│                    OPTIMIZATION STRATEGIES                       │
│                                                                   │
│  1. Database Level                                               │
│     ├─ Filter by user_id at query level (not in app)            │
│     ├─ Index on (user_id, popup_shown, created_at)              │
│     └─ Partial index (WHERE popup_shown = FALSE)                │
│                                                                   │
│  2. Network Level                                                │
│     ├─ WebSocket connection (not polling)                        │
│     ├─ Only changed rows transmitted                             │
│     └─ Automatic reconnection on disconnect                      │
│                                                                   │
│  3. Memory Level                                                 │
│     ├─ In-memory Set for O(1) duplicate check                    │
│     ├─ Broadcast stream (multiple listeners supported)           │
│     └─ Cleared on service stop (no memory leak)                  │
│                                                                   │
│  4. UI Level                                                     │
│     ├─ Overlay (no widget tree rebuild)                          │
│     ├─ Hardware-accelerated animations                           │
│     └─ Single popup at a time (no stacking)                      │
└─────────────────────────────────────────────────────────────────┘
```

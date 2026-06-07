# Time Banking Request Flow

## Visual Flow Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                    USER A (Requester)                           │
└─────────────────────────────────────────────────────────────────┘
                              │
                              │ 1. Creates Request
                              ▼
                    ┌──────────────────┐
                    │   New Request    │
                    │  status: 'open'  │
                    │  provider_id: NULL│
                    └──────────────────┘
                              │
                              │ Appears in User A's
                              │ "My Requests" tab
                              │
        ┌─────────────────────┼─────────────────────┐
        │                     │                     │
        ▼                     ▼                     ▼
┌──────────────┐      ┌──────────────┐      ┌──────────────┐
│   USER B     │      │   USER C     │      │   USER D     │
│  (Viewer)    │      │  (Viewer)    │      │  (Viewer)    │
└──────────────┘      └──────────────┘      └──────────────┘
        │                     │                     │
        │ All see request in "Available" tab       │
        │                     │                     │
        │ 2. User B clicks    │                     │
        │    "Offer Help"     │                     │
        ▼                     │                     │
┌──────────────┐              │                     │
│   USER B     │              │                     │
│  (Provider)  │              │                     │
└──────────────┘              │                     │
        │                     │                     │
        │ Request updated:    │                     │
        │ status: 'accepted'  │                     │
        │ provider_id: User B │                     │
        ▼                     ▼                     ▼
┌──────────────┐      ┌──────────────┐      ┌──────────────┐
│ Appears in   │      │ Disappears   │      │ Disappears   │
│ User B's     │      │ from User C's│      │ from User D's│
│ "Accepted"   │      │ "Available"  │      │ "Available"  │
│ tab          │      │ tab          │      │ tab          │
└──────────────┘      └──────────────┘      └──────────────┘
        │
        │ 3. User A marks as completed
        ▼
┌──────────────────┐
│  Request Updated │
│ status: 'completed'│
│ completed_at: NOW│
└──────────────────┘
        │
        ├─────────────────────┬─────────────────────┐
        │                     │                     │
        ▼                     ▼                     ▼
┌──────────────┐      ┌──────────────┐      ┌──────────────┐
│   USER A     │      │   USER B     │      │ Transaction  │
│  (Requester) │      │  (Provider)  │      │   Records    │
└──────────────┘      └──────────────┘      └──────────────┘
        │                     │                     │
        │ Appears in          │ Disappears from     │ • User B: +2 hrs
        │ "History" tab       │ "Accepted" tab      │   (earned)
        │                     │                     │ • User A: -2 hrs
        │ Time: -2 hours      │ Time: +2 hours      │   (spent)
        ▼                     ▼                     ▼
```

## Tab Views by User Role

### User A (Requester)

| Tab | Before Acceptance | After Acceptance | After Completion |
|-----|------------------|------------------|------------------|
| **Available** | ❌ Not shown (own request) | ❌ Not shown | ❌ Not shown |
| **My Requests** | ✅ Shows request (open) | ❌ Not shown (accepted) | ❌ Not shown |
| **Accepted** | ❌ Not shown (not provider) | ❌ Not shown | ❌ Not shown |
| **History** | ❌ Not shown (not completed) | ❌ Not shown | ✅ Shows request |

### User B (Provider - after accepting)

| Tab | Before Acceptance | After Acceptance | After Completion |
|-----|------------------|------------------|------------------|
| **Available** | ✅ Shows request | ❌ Not shown (accepted) | ❌ Not shown |
| **My Requests** | ❌ Not shown (not requester) | ❌ Not shown | ❌ Not shown |
| **Accepted** | ❌ Not shown (not accepted yet) | ✅ Shows request | ❌ Not shown |
| **History** | ❌ Not shown | ❌ Not shown | ❌ Not shown |

### User C/D (Other Users)

| Tab | Before Acceptance | After Acceptance | After Completion |
|-----|------------------|------------------|------------------|
| **Available** | ✅ Shows request | ❌ Not shown (accepted by B) | ❌ Not shown |
| **My Requests** | ❌ Not shown (not requester) | ❌ Not shown | ❌ Not shown |
| **Accepted** | ❌ Not shown (not provider) | ❌ Not shown | ❌ Not shown |
| **History** | ❌ Not shown | ❌ Not shown | ❌ Not shown |

## Status Transitions

```
┌──────────┐
│  'open'  │ ← Initial status when request is created
└──────────┘   • provider_id = NULL
      │        • Visible in "Available" tab for all users (except requester)
      │        • Visible in "My Requests" tab for requester
      │
      │ User clicks "Offer Help"
      ▼
┌──────────┐
│'accepted'│ ← Status after someone offers help
└──────────┘   • provider_id = User who offered help
      │        • Visible in "Accepted" tab for provider only
      │        • Not visible in any tab for requester (until completed)
      │
      │ Requester marks as completed
      ▼
┌──────────┐
│'completed'│ ← Final status
└──────────┘   • completed_at timestamp set
               • Visible in "History" tab for requester
               • Time credits transferred
               • Transactions recorded
```

## Database State Examples

### Example 1: New Request
```json
{
  "id": 1,
  "title": "Help with grocery shopping",
  "status": "open",
  "requester_id": "uuid-user-a",
  "requester_name": "Alice",
  "provider_id": null,
  "provider_name": null,
  "hours_requested": 2,
  "created_at": "2024-01-15T10:00:00Z"
}
```

### Example 2: Accepted Request
```json
{
  "id": 1,
  "title": "Help with grocery shopping",
  "status": "accepted",
  "requester_id": "uuid-user-a",
  "requester_name": "Alice",
  "provider_id": "uuid-user-b",
  "provider_name": "Bob",
  "provider_message": "I'm available this afternoon!",
  "hours_requested": 2,
  "created_at": "2024-01-15T10:00:00Z",
  "updated_at": "2024-01-15T11:00:00Z"
}
```

### Example 3: Completed Request
```json
{
  "id": 1,
  "title": "Help with grocery shopping",
  "status": "completed",
  "requester_id": "uuid-user-a",
  "requester_name": "Alice",
  "provider_id": "uuid-user-b",
  "provider_name": "Bob",
  "provider_message": "I'm available this afternoon!",
  "hours_requested": 2,
  "created_at": "2024-01-15T10:00:00Z",
  "updated_at": "2024-01-15T14:00:00Z",
  "completed_at": "2024-01-15T14:00:00Z"
}
```

### Corresponding Transactions
```json
[
  {
    "user_id": "uuid-user-b",
    "transaction_type": "earned",
    "hours": 2,
    "description": "Completed time banking request: Help with grocery shopping",
    "related_user_id": "uuid-user-a",
    "related_user_name": "Alice"
  },
  {
    "user_id": "uuid-user-a",
    "transaction_type": "spent",
    "hours": 2,
    "description": "Time banking request completed: Help with grocery shopping",
    "related_user_id": "uuid-user-b",
    "related_user_name": "Bob"
  }
]
```

## Key Implementation Details

### 1. Available Tab Query
```dart
// Shows: status='open' AND provider_id IS NULL AND requester_id != current_user
databaseService.getTimeBankingRequests()
  .where((request) => request['requester_id'] != currentUserId)
```

### 2. My Requests Tab Query
```dart
// Shows: requester_id = current_user AND status='open'
databaseService.getTimeBankingRequests(
  userId: currentUserId, 
  isRequester: true
).where((request) => request['status'] == 'open')
```

### 3. Accepted Tab Query
```dart
// Shows: provider_id = current_user AND status='accepted'
databaseService.getTimeBankingRequests(
  userId: currentUserId, 
  isProvider: true
).where((request) => request['status'] == 'accepted')
```

### 4. History Tab Query
```dart
// Shows: requester_id = current_user AND status='completed'
databaseService.getTimeBankingRequests(
  userId: currentUserId, 
  isRequester: true,
  statusFilter: 'completed'
)
```

## RLS Policy Logic

```sql
-- Users can view:
-- 1. Their own requests (as requester or provider)
-- 2. All open requests with no provider assigned

CREATE POLICY "Users can view time banking requests" 
ON time_banking_requests FOR SELECT USING (
    auth.uid() = requester_id OR 
    auth.uid() = provider_id OR 
    (status = 'open' AND provider_id IS NULL)
);
```

This ensures:
- ✅ Requesters can always see their own requests
- ✅ Providers can see requests they've accepted
- ✅ Everyone can see available (open) requests
- ❌ Users cannot see other people's accepted/completed requests

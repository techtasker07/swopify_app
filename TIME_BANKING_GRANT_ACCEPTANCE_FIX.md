# Time Banking Grant Acceptance Fix

## Problem
When users clicked "Grant Acceptance" in the time request details screen, they encountered a PostgreSQL error:
```
Error completing request: PostgrestException(message: Could not find the 'related_user_name' column of 'time_banking_transactions' in the schema cache, code: PGRST204, details: , hint: null)
```

## Root Cause
The `_grantAcceptance()` method was trying to insert `related_user_name` field into the `time_banking_transactions` table, but this column doesn't exist in the database schema.

Looking at the database schema:
```sql
CREATE TABLE time_banking_transactions (
    id SERIAL PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    transaction_type VARCHAR(20) NOT NULL, -- 'earned', 'spent'
    hours DECIMAL(6,2) NOT NULL,
    description TEXT NOT NULL,
    related_request_id INTEGER REFERENCES time_banking_requests(id) ON DELETE SET NULL,
    related_user_id UUID REFERENCES profiles(id) ON DELETE SET NULL, -- The other party in the transaction
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    -- NOTE: No 'related_user_name' column exists
);
```

## Solution
Removed the `related_user_name` field from the transaction creation calls in the `_grantAcceptance()` method.

### Before (Causing Error):
```dart
await databaseService.createTimeBankingTransaction({
  'user_id': widget.request['provider_id'],
  'transaction_type': 'earned',
  'hours': widget.request['hours_requested'],
  'description': 'Completed time banking request: ${widget.request['title']}',
  'related_user_id': widget.request['requester_id'],
  'related_user_name': widget.request['requester_name'], // ❌ This column doesn't exist
});
```

### After (Fixed):
```dart
await databaseService.createTimeBankingTransaction({
  'user_id': widget.request['provider_id'],
  'transaction_type': 'earned',
  'hours': widget.request['hours_requested'],
  'description': 'Completed time banking request: ${widget.request['title']}',
  'related_user_id': widget.request['requester_id'], // ✅ Only valid columns
});
```

## Files Modified
- `lib/screens/time_request_details_screen.dart` - Removed `related_user_name` from transaction creation

## Testing
After applying this fix:
1. Navigate to a time request with status 'accepted' as the requester
2. Click "Grant Acceptance" button
3. Verify that:
   - Request status changes to 'completed'
   - Time banking transactions are created successfully
   - Chat opens automatically
   - No PostgreSQL errors occur

## Note
The `related_user_id` field is sufficient to identify the other party in the transaction. If user names are needed for display purposes, they can be fetched using the `related_user_id` to query the profiles table.
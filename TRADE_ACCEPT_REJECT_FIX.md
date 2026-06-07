# Trade Accept/Reject Button Fix

## Problem
When users tap the Accept or Reject buttons in the trade details screen, they encounter a PostgreSQL exception:
```
Failed to update trade: PostgrestException(message: new row violates row-level security policy for table 'trade_items', code: 42501, details: Forbidden, hint: null)
```

## Root Cause
The issue occurs because:
1. When a trade status is updated, a trigger (`populate_trade_items_trigger`) automatically runs to populate the `trade_items` table
2. The existing RLS policy for `trade_items` only allows users to manage items where `auth.uid() = owner_id`
3. However, in a trade, both the proposer and receiver should be able to manage trade items for their trade
4. The trigger fails when trying to insert/update trade_items because the current user might not be the owner of all items in the trade

## Solution
Update the Row Level Security (RLS) policies for the `trade_items` table to allow both trade participants (proposer and receiver) to manage trade items for their trades.

## Fix Implementation

### Step 1: Apply the Database Fix
Run the following SQL script to fix the RLS policies:

```sql
-- Drop the existing restrictive policy
DROP POLICY IF EXISTS "Users can manage trade items" ON trade_items;

-- Create a new policy that allows trade participants to manage trade items
CREATE POLICY "Trade participants can manage trade items" ON trade_items FOR ALL USING (
    EXISTS (
        SELECT 1 FROM trades 
        WHERE trades.id = trade_items.trade_id 
        AND (auth.uid() = trades.proposer_id OR auth.uid() = trades.receiver_id)
    )
);

-- Also ensure the SELECT policy is consistent
DROP POLICY IF EXISTS "Users can view trade items for their trades" ON trade_items;
CREATE POLICY "Users can view trade items for their trades" ON trade_items FOR SELECT USING (
    EXISTS (
        SELECT 1 FROM trades 
        WHERE trades.id = trade_items.trade_id 
        AND (auth.uid() = trades.proposer_id OR auth.uid() = trades.receiver_id)
    )
);
```

### Step 2: Test the Fix
1. Navigate to a trade details screen where you can accept/reject a trade
2. Tap the Accept or Reject button
3. Confirm the action in the dialog
4. Verify that the trade status updates successfully without errors

## Files Modified
- `fix_trade_items_rls_policy.sql` - Contains the database fix

## Technical Details

### What the Fix Does
- **Before**: Only the owner of a trade item could manage it (`auth.uid() = owner_id`)
- **After**: Any participant in the trade (proposer or receiver) can manage trade items for that trade

### Why This Works
- The trigger `populate_trade_items_trigger` runs when trades are updated
- It needs to insert/update records in `trade_items` table
- With the new policy, both trade participants have the necessary permissions
- The trigger can successfully complete its operations

### Security Considerations
- The fix maintains security by only allowing trade participants to manage items
- Users cannot access or modify trade items for trades they're not involved in
- The policy uses the existing relationship between `trades` and `trade_items` tables

## Verification
After applying the fix, you can verify the policies are correctly applied by running:

```sql
SELECT 
    schemaname,
    tablename,
    policyname,
    permissive,
    roles,
    cmd,
    qual
FROM pg_policies 
WHERE tablename = 'trade_items'
ORDER BY policyname;
```

You should see the new policies:
- "Trade participants can manage trade items"
- "Users can view trade items for their trades"
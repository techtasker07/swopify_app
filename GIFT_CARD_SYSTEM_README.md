# Gift Card System - Implementation Guide

## Overview
The Gift Card system is the in-app currency system for Swopify. Users can earn, send, and receive gift cards through various activities like completing trades, receiving ratings, and referrals.

## Components

### 1. Database Schema
**File**: `gift_card_complete_migration.sql`

The database includes:
- **Table**: `gift_card_transactions` - Stores all gift card transactions
- **Indexes**: Optimized for user queries and filtering
- **RLS Policies**: Row-level security to protect user data
- **Functions**: Helper functions for balance calculation and transfers
- **Views**: Pre-aggregated balance views for performance
- **Triggers**: Auto-update timestamps

### 2. Flutter Screen
**File**: `lib/screens/gift_card_screen.dart`

Features:
- Real-time balance display
- Transaction history with proper formatting
- Statistics (total earned, sent, received)
- Exchange rate information
- Ways to earn gift cards

### 3. Database Service
**File**: `lib/services/database_service.dart`

Already includes methods:
- `getGiftCardTransactions(userId)` - Fetch user transactions
- `sendGiftCard(fromUserId, toUserId, amount, note)` - Transfer gift cards

## Database Setup

### Step 1: Run the SQL Migration

Connect to your Supabase project and run the SQL migration:

```sql
-- Run this in your Supabase SQL Editor
-- File: gift_card_complete_migration.sql
```

Or use Supabase CLI:
```bash
supabase db push
```

### Step 2: Verify the Setup

Check that the table was created:
```sql
SELECT * FROM gift_card_transactions LIMIT 1;
```

Check the helper functions:
```sql
-- Test balance function (replace with actual user UUID)
SELECT get_gift_card_balance('your-user-uuid-here');
```

### Step 3: Create Test Data (Optional)

For testing, you can create some sample transactions:

```sql
-- Award some gift cards to a user
SELECT award_gift_cards(
    'your-user-uuid'::UUID,
    100,
    'Welcome bonus'
);

-- Transfer between users
SELECT transfer_gift_cards(
    'sender-uuid'::UUID,
    'receiver-uuid'::UUID,
    50,
    'Thanks for the help!'
);
```

## Transaction Types

### 1. **Earned** (`transaction_type = 'earned'`)
Gift cards awarded by the system for activities like:
- Completing trades
- Getting 5-star ratings
- Referral bonuses
- Welcome bonuses

**Example**:
```sql
SELECT award_gift_cards(
    user_id,
    50,
    'Completed first trade',
    '{"trade_id": "123", "reason": "trade_completion"}'::jsonb
);
```

### 2. **Sent** (`transaction_type = 'sent'`)
When a user sends gift cards to another user. Creates a debit transaction.

### 3. **Received** (`transaction_type = 'received'`)
When a user receives gift cards from another user. Creates a credit transaction.

**Example Transfer**:
```sql
-- This creates both 'sent' and 'received' transactions automatically
SELECT transfer_gift_cards(
    from_user_id,
    to_user_id,
    amount,
    'Optional note'
);
```

## Flutter Integration

### Display Balance
The screen automatically calculates balance from transactions:

```dart
// Balance is calculated in _loadTransactions()
int balance = 0;
for (var transaction in transactions) {
  if (transactionType == 'earned' || transactionType == 'received') {
    balance += amount;
  } else if (transactionType == 'sent') {
    balance -= amount;
  }
}
```

### Send Gift Cards
Use the existing `DatabaseService` method:

```dart
await databaseService.sendGiftCard(
  fromUserId: currentUser.id,
  toUserId: recipientUser.id,
  amount: 50,
  note: 'Thanks for the trade!',
);
```

## Database Functions

### `get_gift_card_balance(user_id)`
Returns the current balance for a user.

```sql
SELECT get_gift_card_balance('user-uuid'::UUID);
```

### `award_gift_cards(user_id, amount, note, metadata)`
Awards gift cards to a user (for system rewards).

```sql
SELECT award_gift_cards(
    'user-uuid'::UUID,
    100,
    'Trade completion bonus',
    '{"trade_id": "123"}'::jsonb
);
```

### `transfer_gift_cards(from_user_id, to_user_id, amount, note)`
Transfers gift cards between users. Automatically:
- Validates sender has sufficient balance
- Creates both 'sent' and 'received' transactions
- Returns both transaction IDs

```sql
SELECT * FROM transfer_gift_cards(
    'sender-uuid'::UUID,
    'receiver-uuid'::UUID,
    50,
    'Payment for service'
);
```

### `create_gift_card_transaction(...)`
Low-level function to create any transaction with validation.

## Security Features

### Row Level Security (RLS)
Users can only:
- **View**: Their own transactions (as sender or receiver)
- **Create**: Transactions when authenticated
- **Update/Delete**: No one can modify/delete transactions (immutability)

### Validation
- Amount must be positive
- Transaction type must be valid
- Sender must have sufficient balance for transfers
- Users cannot transfer to themselves

## Best Practices

### 1. Award Gift Cards for User Actions
When users complete significant actions:

```dart
// After trade completion
await databaseService.createNotification(
  userId: traderId,
  title: 'Gift Cards Earned!',
  message: 'You earned 50 gift cards for completing a trade',
  type: 'gift_card_earned',
);

// Then award the gift cards via database function
await supabase.rpc('award_gift_cards', params: {
  'p_user_id': traderId,
  'p_amount': 50,
  'p_note': 'Trade completion bonus',
  'p_metadata': {'trade_id': tradeId},
});
```

### 2. Use Transfer Function for P2P Transfers
Always use `transfer_gift_cards()` function instead of creating transactions manually:

```dart
await supabase.rpc('transfer_gift_cards', params: {
  'p_from_user_id': senderId,
  'p_to_user_id': receiverId,
  'p_amount': amount,
  'p_note': note,
});
```

### 3. Store Context in Metadata
Use the `metadata` JSONB field to store additional context:

```dart
{
  "trade_id": "123",
  "reason": "trade_completion",
  "rating": 5,
  "timestamp": "2024-01-15T10:30:00Z"
}
```

## Monitoring & Analytics

### Check User Balances
```sql
SELECT * FROM user_gift_card_balances
ORDER BY balance DESC
LIMIT 10;
```

### Transaction Volume
```sql
SELECT 
    DATE(created_at) as date,
    transaction_type,
    COUNT(*) as count,
    SUM(amount) as total_amount
FROM gift_card_transactions
WHERE created_at > NOW() - INTERVAL '30 days'
GROUP BY DATE(created_at), transaction_type
ORDER BY date DESC;
```

### Top Earners
```sql
SELECT 
    user_id,
    SUM(amount) as total_earned
FROM gift_card_transactions
WHERE transaction_type = 'earned'
GROUP BY user_id
ORDER BY total_earned DESC
LIMIT 10;
```

## Troubleshooting

### Issue: Balance shows 0 but user has transactions
**Solution**: Check if transactions have correct `transaction_type`:
```sql
SELECT user_id, transaction_type, COUNT(*)
FROM gift_card_transactions
WHERE user_id = 'problem-user-uuid'
GROUP BY user_id, transaction_type;
```

### Issue: Cannot transfer gift cards
**Solution**: Verify sender has sufficient balance:
```sql
SELECT get_gift_card_balance('sender-uuid'::UUID);
```

### Issue: Transactions not showing in UI
**Solution**: Check RLS policies are correctly set and user is authenticated.

## Migration from Old System

If you have an existing trade coins or points system:

1. **Backup existing data**
```sql
CREATE TABLE old_trade_coins_backup AS 
SELECT * FROM trade_coin_transactions;
```

2. **Migrate data**
```sql
INSERT INTO gift_card_transactions 
(user_id, from_user_id, to_user_id, amount, transaction_type, note, created_at)
SELECT 
    user_id, 
    from_user_id, 
    to_user_id, 
    amount,
    CASE 
        WHEN from_user_id = user_id THEN 'sent'
        WHEN to_user_id = user_id THEN 'received'
        ELSE 'earned'
    END,
    note,
    created_at
FROM old_trade_coins_backup;
```

3. **Verify migration**
```sql
-- Check counts match
SELECT COUNT(*) FROM old_trade_coins_backup;
SELECT COUNT(*) FROM gift_card_transactions;

-- Verify balances
SELECT user_id, get_gift_card_balance(user_id) as new_balance
FROM (SELECT DISTINCT user_id FROM gift_card_transactions) t;
```

## Support

For issues or questions:
1. Check the SQL migration file for detailed comments
2. Review the Dart implementation in `gift_card_screen.dart`
3. Check Supabase logs for database errors
4. Verify RLS policies are correctly configured

## Future Enhancements

Potential improvements:
- [ ] Gift card purchase system
- [ ] Gift card redemption for real value
- [ ] Leaderboards for top earners
- [ ] Gift card expiration policies
- [ ] Bonus multipliers for special events
- [ ] Gift card packages/bundles


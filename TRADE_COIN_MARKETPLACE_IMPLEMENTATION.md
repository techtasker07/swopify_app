# Trade Coin Marketplace Implementation

## Overview
This document describes the complete implementation of the Trade Coin Marketplace feature for Swopify. The marketplace allows users to buy and sell Trade Coins using a three-tier system with dynamic pricing.

## Features Implemented

### 1. Three-Tier Trade Coin System
- **Silver Trade Coin (STC)**: Entry-level coin at ₦1,450 per hour
- **Diamond Trade Coin (DTC)**: Premium coin at ₦3,450 per hour  
- **Gold Trade Coin (GTC)**: Elite coin at ₦5,450 per hour

### 2. Dynamic Pricing System
- All prices are stored in the database and can be updated dynamically
- Trade fee of ₦50 applies to all transactions
- Pricing formula: `Total = (Hours × Price per Hour) + Trade Fee` for buying
- Pricing formula: `Total = (Hours × Price per Hour) - Trade Fee` for selling

### 3. Hour-Based Purchase System
- Users select the number of hours they want to purchase (1-10 hours)
- 1 hour = 100 Trade Coins
- Example: 2 hours of STC = 200 Trade Coins = ₦2,900 + ₦50 fee = ₦2,950

### 4. User Wallet System
- Total balance tracking across all coin types
- Separate balance tracking for STC, DTC, and GTC
- Real-time balance updates after transactions

### 5. Buy & Sell Functionality
- **Buy Tab**: Purchase Trade Coins with cash
- **Sell Tab**: Convert Trade Coins back to cash
- Order processing with status tracking
- Transaction history

## Database Schema

### Tables Created

#### 1. `trade_coin_pricing`
Stores dynamic pricing for the three coin types:
```sql
- id: Serial primary key
- coin_type: VARCHAR(20) - 'STC', 'DTC', 'GTC'
- coin_name: VARCHAR(100) - Full name
- base_price_per_hour: DECIMAL(10,2) - Price in Naira
- trade_fee: DECIMAL(10,2) - Transaction fee
- is_active: BOOLEAN - Enable/disable pricing
- description: TEXT - Coin description
- sort_order: INTEGER - Display order
```

#### 2. `trade_coin_orders`
Tracks all buy and sell orders:
```sql
- id: UUID primary key
- user_id: UUID - References profiles
- order_type: VARCHAR(20) - 'buy' or 'sell'
- coin_type: VARCHAR(20) - 'STC', 'DTC', 'GTC'
- hours: DECIMAL(6,2) - Number of hours
- price_per_hour: DECIMAL(10,2) - Price at time of order
- trade_fee: DECIMAL(10,2) - Fee at time of order
- total_amount: DECIMAL(10,2) - Total in Naira
- trade_coins: INTEGER - Number of trade coins
- status: VARCHAR(50) - Order status
- payment_method: VARCHAR(50) - Payment method
- payment_reference: TEXT - Payment reference
```

#### 3. `trade_coin_transactions`
Records all trade coin transactions:
```sql
- id: Serial primary key
- user_id: UUID - References profiles
- transaction_type: VARCHAR(50) - Transaction type
- coin_type: VARCHAR(20) - 'STC', 'DTC', 'GTC'
- amount: INTEGER - Number of trade coins
- naira_value: DECIMAL(10,2) - Value in Naira
- order_id: UUID - References trade_coin_orders
- description: TEXT - Transaction description
```

#### 4. Profile Enhancements
Added columns to `profiles` table:
```sql
- trade_coin_balance: INTEGER - Total balance
- trade_coin_stc: INTEGER - STC balance
- trade_coin_dtc: INTEGER - DTC balance
- trade_coin_gtc: INTEGER - GTC balance
```

### Database Functions

#### 1. `get_trade_coin_pricing()`
Returns active pricing for all coin types.

#### 2. `calculate_trade_coin_order_total(coin_type, hours)`
Calculates order totals including fees.

#### 3. `create_trade_coin_buy_order(user_id, coin_type, hours, payment_method)`
Creates a new buy order and returns order ID.

#### 4. `complete_trade_coin_buy_order(order_id, payment_reference)`
Completes a buy order and updates user balance.

#### 5. `create_trade_coin_sell_order(user_id, coin_type, hours)`
Creates a new sell order (validates balance).

#### 6. `complete_trade_coin_sell_order(order_id, payment_reference)`
Completes a sell order and deducts from user balance.

#### 7. `get_user_trade_coin_balance(user_id)`
Returns user's complete trade coin balance breakdown.

## Flutter Implementation

### New Files Created

#### 1. `lib/screens/trade_coin_marketplace_screen.dart`
Main marketplace screen with:
- Header showing user's total balance and breakdown by coin type
- Tab-based interface (Buy/Sell)
- Coin cards for each type (STC, DTC, GTC)
- Order dialog with hour selection slider
- Real-time calculation of totals
- Order processing and confirmation

### Updated Files

#### 1. `lib/screens/gift_card_screen.dart`
- Added navigation button to marketplace
- Removed "Coming Soon" badge
- Button now active and functional

#### 2. `lib/services/database_service.dart`
Added methods:
- `getTradeCoinPricing()`
- `getUserTradeCoinBalance(userId)`
- `calculateTradeCoinOrderTotal(coinType, hours)`
- `createTradeCoinBuyOrder(userId, coinType, hours, paymentMethod)`
- `completeTradeCoinBuyOrder(orderId, paymentReference)`
- `createTradeCoinSellOrder(userId, coinType, hours)`
- `completeTradeCoinSellOrder(orderId, paymentReference)`
- `getUserTradeCoinOrders(userId)`
- `getUserTradeCoinTransactions(userId)`
- `getGiftCardTransactions(userId)` - Legacy support

#### 3. `lib/main.dart`
- Imported `TradeCoinMarketplaceScreen`
- Added route: `/trade-coin-marketplace`

## Usage Flow

### Buying Trade Coins

1. User navigates to Trade Coin screen (`/giftcards`)
2. Clicks "Browse Trade Coin Marketplace" button
3. Selects "Buy Trade Coin" tab
4. Chooses coin type (STC, DTC, or GTC)
5. Clicks "Buy Now" on desired coin card
6. Adjusts hours using slider (1-10 hours)
7. Reviews order summary with calculated totals
8. Confirms purchase
9. Order is processed and balance is updated
10. Success message is displayed

### Selling Trade Coins

1. User navigates to marketplace
2. Selects "Sell Trade Coin" tab
3. Chooses coin type to sell
4. Clicks "Sell Now"
5. Selects hours to sell (validates sufficient balance)
6. Reviews order summary (fee is deducted)
7. Confirms sale
8. Balance is deducted and order is processed
9. Success message is displayed

## Pricing Examples

### Silver Trade Coin (STC)
- 1 hour = ₦1,450 + ₦50 fee = ₦1,500 → 100 TC
- 2 hours = ₦2,900 + ₦50 fee = ₦2,950 → 200 TC
- 5 hours = ₦7,250 + ₦50 fee = ₦7,300 → 500 TC

### Diamond Trade Coin (DTC)
- 1 hour = ₦3,450 + ₦50 fee = ₦3,500 → 100 TC
- 2 hours = ₦6,900 + ₦50 fee = ₦6,950 → 200 TC
- 5 hours = ₦17,250 + ₦50 fee = ₦17,300 → 500 TC

### Gold Trade Coin (GTC)
- 1 hour = ₦5,450 + ₦50 fee = ₦5,500 → 100 TC
- 2 hours = ₦10,900 + ₦50 fee = ₦10,950 → 200 TC
- 5 hours = ₦27,250 + ₦50 fee = ₦27,300 → 500 TC

## Admin Features

### Updating Pricing
Admins can update pricing directly in the database:

```sql
UPDATE trade_coin_pricing
SET base_price_per_hour = 1500.00,
    trade_fee = 60.00,
    updated_at = NOW()
WHERE coin_type = 'STC';
```

### Viewing Orders
```sql
SELECT * FROM trade_coin_orders
WHERE status = 'pending'
ORDER BY created_at DESC;
```

### Viewing Transactions
```sql
SELECT * FROM trade_coin_transactions
WHERE user_id = 'user-uuid'
ORDER BY created_at DESC;
```

## Migration Instructions

### Step 1: Apply Database Migration
Run the SQL migration file:
```bash
psql -h your-supabase-host -U postgres -d postgres -f trade_coin_marketplace_migration.sql
```

Or apply via Supabase Dashboard:
1. Go to SQL Editor
2. Copy contents of `trade_coin_marketplace_migration.sql`
3. Execute the query

### Step 2: Verify Tables Created
```sql
SELECT table_name FROM information_schema.tables 
WHERE table_schema = 'public' 
AND table_name LIKE 'trade_coin%';
```

### Step 3: Verify Functions Created
```sql
SELECT routine_name FROM information_schema.routines 
WHERE routine_schema = 'public' 
AND routine_name LIKE '%trade_coin%';
```

### Step 4: Test the Application
1. Run the Flutter app
2. Navigate to Trade Coin screen
3. Click "Browse Trade Coin Marketplace"
4. Test buying and selling functionality

## Security Considerations

### Row Level Security (RLS)
- All tables have RLS enabled
- Users can only view their own orders and transactions
- Pricing table is publicly readable
- Orders and transactions are user-specific

### Validation
- Hours must be between 1-10
- Sell orders validate sufficient balance
- All monetary calculations use DECIMAL for precision
- Transaction types are constrained by CHECK constraints

## Future Enhancements

### Potential Features
1. **Payment Gateway Integration**: Integrate with Paystack, Flutterwave, or Stripe
2. **Transfer Between Users**: Allow users to send Trade Coins to each other
3. **Bulk Purchase Discounts**: Offer discounts for large purchases
4. **Promotional Pricing**: Time-limited special offers
5. **Trade Coin Packages**: Pre-defined packages (e.g., Starter Pack, Pro Pack)
6. **Withdrawal Requests**: Manual approval process for selling
7. **Transaction Limits**: Daily/monthly limits for security
8. **KYC Requirements**: Require verification for large transactions
9. **Exchange Rate History**: Track pricing changes over time
10. **Analytics Dashboard**: Admin dashboard for monitoring marketplace activity

## Testing Checklist

- [ ] Database migration applied successfully
- [ ] All tables created with correct schema
- [ ] All functions created and working
- [ ] RLS policies applied correctly
- [ ] Buy order flow works end-to-end
- [ ] Sell order flow works end-to-end
- [ ] Balance updates correctly after transactions
- [ ] Transaction history displays correctly
- [ ] Pricing displays correctly for all coin types
- [ ] Hour slider works smoothly
- [ ] Order calculations are accurate
- [ ] Error handling works for insufficient balance
- [ ] Navigation between screens works
- [ ] UI is responsive on different screen sizes

## Support

For issues or questions:
1. Check database logs for errors
2. Verify migration was applied correctly
3. Check Flutter console for error messages
4. Verify Supabase connection is working
5. Test database functions directly in SQL Editor

## Conclusion

The Trade Coin Marketplace is now fully functional with a three-tier system, dynamic pricing, and complete buy/sell functionality. Users can purchase and sell Trade Coins seamlessly, with all transactions tracked in the database.

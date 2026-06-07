# Trade Coin Marketplace Testing Guide

## Quick Start Testing

### 1. Apply Database Migration

**Option A: Via Supabase Dashboard**
1. Open your Supabase project dashboard
2. Go to SQL Editor
3. Create a new query
4. Copy the entire contents of `trade_coin_marketplace_migration.sql`
5. Click "Run" to execute
6. Verify success message

**Option B: Via Command Line**
```bash
# If you have psql installed
psql -h your-supabase-host -U postgres -d postgres -f trade_coin_marketplace_migration.sql
```

### 2. Verify Database Setup

Run these queries in Supabase SQL Editor:

```sql
-- Check if tables were created
SELECT table_name FROM information_schema.tables 
WHERE table_schema = 'public' 
AND table_name IN ('trade_coin_pricing', 'trade_coin_orders', 'trade_coin_transactions');

-- Check if pricing data was inserted
SELECT * FROM trade_coin_pricing ORDER BY sort_order;

-- Check if profile columns were added
SELECT column_name FROM information_schema.columns 
WHERE table_name = 'profiles' 
AND column_name LIKE 'trade_coin%';

-- Check if functions were created
SELECT routine_name FROM information_schema.routines 
WHERE routine_schema = 'public' 
AND routine_name LIKE '%trade_coin%';
```

Expected results:
- 3 tables should exist
- 3 pricing records (STC, DTC, GTC)
- 4 profile columns (trade_coin_balance, trade_coin_stc, trade_coin_dtc, trade_coin_gtc)
- 7 functions created

### 3. Test the Flutter App

#### Step 1: Run the App
```bash
cd swop2
flutter pub get
flutter run
```

#### Step 2: Navigate to Trade Coin
1. Login to the app
2. Open the sidebar/drawer
3. Click on "Trade Coin" under "Trading Tools"
4. You should see the Trade Coin screen with your balance

#### Step 3: Access Marketplace
1. Click the "Browse Trade Coin Marketplace" button
2. You should see the marketplace screen with:
   - Header showing your balance (0 initially)
   - Two tabs: "Buy Trade Coin" and "Sell Trade Coin"
   - Three coin cards: Silver, Diamond, Gold

#### Step 4: Test Buying Trade Coins

**Test Case 1: Buy 1 Hour of Silver Trade Coin**
1. Click "Buy Now" on Silver Trade Coin card
2. Dialog should open with hour slider
3. Keep slider at 1 hour
4. Verify calculations:
   - Price per Hour: ₦1,450.00
   - Hours: 1
   - Subtotal: ₦1,450.00
   - Trade Fee: +₦50.00
   - Total: ₦1,500.00
   - Trade Coins: 100 TC
5. Click "Confirm Purchase"
6. Wait for processing (2 seconds simulation)
7. Success message should appear
8. Balance should update to 100 TC

**Test Case 2: Buy 5 Hours of Diamond Trade Coin**
1. Click "Buy Now" on Diamond Trade Coin card
2. Move slider to 5 hours
3. Verify calculations:
   - Price per Hour: ₦3,450.00
   - Hours: 5
   - Subtotal: ₦17,250.00
   - Trade Fee: +₦50.00
   - Total: ₦17,300.00
   - Trade Coins: 500 TC
4. Click "Confirm Purchase"
5. Balance should update to 600 TC total (100 STC + 500 DTC)

**Test Case 3: Buy 3 Hours of Gold Trade Coin**
1. Click "Buy Now" on Gold Trade Coin card
2. Move slider to 3 hours
3. Verify calculations:
   - Price per Hour: ₦5,450.00
   - Hours: 3
   - Subtotal: ₦16,350.00
   - Trade Fee: +₦50.00
   - Total: ₦16,400.00
   - Trade Coins: 300 TC
4. Click "Confirm Purchase"
5. Balance should update to 900 TC total

#### Step 5: Test Selling Trade Coins

**Test Case 4: Sell 1 Hour of Silver Trade Coin**
1. Switch to "Sell Trade Coin" tab
2. Click "Sell Now" on Silver Trade Coin card
3. Keep slider at 1 hour
4. Verify calculations:
   - Price per Hour: ₦1,450.00
   - Hours: 1
   - Subtotal: ₦1,450.00
   - Trade Fee: -₦50.00
   - Total: ₦1,400.00 (what you receive)
   - Trade Coins: 100 TC
5. Click "Confirm Sale"
6. Balance should update (100 TC deducted from STC)

**Test Case 5: Try to Sell More Than Balance**
1. Try to sell 10 hours of Gold Trade Coin
2. If you don't have 1000 GTC, you should get an error
3. Error message: "Insufficient trade coin balance"

### 4. Verify Database Records

After testing, check the database:

```sql
-- Check your user's balance
SELECT 
    display_name,
    trade_coin_balance,
    trade_coin_stc,
    trade_coin_dtc,
    trade_coin_gtc
FROM profiles
WHERE id = 'your-user-id';

-- Check orders created
SELECT 
    order_type,
    coin_type,
    hours,
    total_amount,
    trade_coins,
    status,
    created_at
FROM trade_coin_orders
WHERE user_id = 'your-user-id'
ORDER BY created_at DESC;

-- Check transactions
SELECT 
    transaction_type,
    coin_type,
    amount,
    naira_value,
    description,
    created_at
FROM trade_coin_transactions
WHERE user_id = 'your-user-id'
ORDER BY created_at DESC;
```

### 5. Test Edge Cases

#### Test Case 6: Minimum Purchase (1 Hour)
- Try to buy 1 hour of each coin type
- Should work without issues

#### Test Case 7: Maximum Purchase (10 Hours)
- Try to buy 10 hours of Gold Trade Coin
- Should work: 10 × ₦5,450 + ₦50 = ₦54,550 → 1000 TC

#### Test Case 8: Slider Functionality
- Move slider back and forth
- Verify calculations update in real-time
- Verify you can't go below 1 or above 10

#### Test Case 9: Cancel Order
- Open buy dialog
- Click "Cancel"
- No order should be created

#### Test Case 10: Multiple Transactions
- Buy multiple times
- Sell multiple times
- Verify balance is always correct

### 6. Test UI/UX

#### Visual Checks
- [ ] Coin cards display correctly with proper colors
- [ ] STC card is grey/silver themed
- [ ] DTC card is blue/diamond themed
- [ ] GTC card is gold/amber themed
- [ ] Balance chips show correct values
- [ ] Icons display properly
- [ ] Buttons are responsive

#### Responsive Design
- [ ] Test on mobile screen size
- [ ] Test on tablet screen size
- [ ] Test on desktop screen size
- [ ] All elements should be readable and accessible

#### Navigation
- [ ] Can navigate from Trade Coin screen to Marketplace
- [ ] Can navigate back using back button
- [ ] Tabs switch smoothly
- [ ] No navigation errors

### 7. Test Error Handling

#### Test Case 11: Network Error Simulation
1. Turn off internet
2. Try to buy Trade Coins
3. Should show error message
4. Turn internet back on
5. Try again - should work

#### Test Case 12: Invalid Data
- Try to manipulate the order (if possible)
- Database constraints should prevent invalid data

### 8. Performance Testing

#### Test Case 13: Load Time
- Measure time to load marketplace screen
- Should be under 2 seconds

#### Test Case 14: Transaction Speed
- Measure time to complete a purchase
- Should be under 3 seconds (including 2s simulation)

### 9. Admin Testing

#### Update Pricing
```sql
-- Increase Silver Trade Coin price
UPDATE trade_coin_pricing
SET base_price_per_hour = 1600.00,
    updated_at = NOW()
WHERE coin_type = 'STC';
```

Then:
1. Refresh the marketplace screen
2. Verify new price is displayed
3. Make a purchase
4. Verify new price is used in calculations

#### Disable a Coin Type
```sql
-- Disable Gold Trade Coin
UPDATE trade_coin_pricing
SET is_active = FALSE
WHERE coin_type = 'GTC';
```

Then:
1. Refresh marketplace
2. Gold Trade Coin should not appear

#### Re-enable
```sql
UPDATE trade_coin_pricing
SET is_active = TRUE
WHERE coin_type = 'GTC';
```

### 10. Integration Testing

#### Test with Other Features
1. Buy Trade Coins
2. Navigate to Profile
3. Check if balance is reflected
4. Navigate to Trade Coin screen
5. Check if balance matches
6. Navigate back to Marketplace
7. Balance should still be correct

## Common Issues and Solutions

### Issue 1: Migration Fails
**Solution**: Check if tables already exist. Drop them first:
```sql
DROP TABLE IF EXISTS trade_coin_transactions CASCADE;
DROP TABLE IF EXISTS trade_coin_orders CASCADE;
DROP TABLE IF EXISTS trade_coin_pricing CASCADE;
```
Then run migration again.

### Issue 2: Functions Not Found
**Solution**: Verify functions were created:
```sql
SELECT routine_name FROM information_schema.routines 
WHERE routine_schema = 'public' 
AND routine_name LIKE '%trade_coin%';
```

### Issue 3: Balance Not Updating
**Solution**: Check if profile columns exist:
```sql
SELECT trade_coin_balance, trade_coin_stc, trade_coin_dtc, trade_coin_gtc
FROM profiles
WHERE id = 'your-user-id';
```

### Issue 4: RLS Policy Errors
**Solution**: Verify RLS policies:
```sql
SELECT tablename, policyname FROM pg_policies 
WHERE tablename LIKE 'trade_coin%';
```

### Issue 5: Flutter Build Errors
**Solution**: 
```bash
flutter clean
flutter pub get
flutter run
```

## Success Criteria

✅ All database tables created
✅ All functions working
✅ Can buy Trade Coins successfully
✅ Can sell Trade Coins successfully
✅ Balance updates correctly
✅ Transactions are recorded
✅ UI displays correctly
✅ Navigation works smoothly
✅ Error handling works
✅ Pricing is dynamic and updatable

## Reporting Issues

If you encounter issues:
1. Check Flutter console for errors
2. Check Supabase logs
3. Verify database migration was applied
4. Test database functions directly
5. Check RLS policies

## Next Steps After Testing

Once testing is complete:
1. Document any bugs found
2. Test on different devices
3. Perform load testing with multiple users
4. Set up monitoring and analytics
5. Plan for payment gateway integration
6. Consider adding more features (see TRADE_COIN_MARKETPLACE_IMPLEMENTATION.md)

## Conclusion

This testing guide covers all major functionality of the Trade Coin Marketplace. Follow each test case systematically to ensure the feature works correctly before deploying to production.

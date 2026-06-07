# Trade Coin Integration - Quick Start Guide

## 🚀 Get Started in 3 Steps

### Step 1: Apply Database Migration (2 minutes)

1. Open Supabase Dashboard → SQL Editor
2. Copy and paste the entire contents of `trade_coin_integration_migration.sql`
3. Click "Run"
4. Wait for success message

### Step 2: Run the App (1 minute)

```bash
cd swop2
flutter pub get
flutter run
```

### Step 3: Test It Out! (5 minutes)

1. **Buy Trade Coins**:
   - Go to sidebar → "Trade Coin"
   - Click "Browse Trade Coin Marketplace"
   - Buy some Silver Trade Coins (STC)

2. **Propose a Trade with Trade Coins**:
   - Browse listings
   - Click on any listing
   - Click "Propose Trade"
   - Select "Trade Coins" option ⭐ **NEW!**
   - Choose coin type (STC/DTC/GTC)
   - Enter amount
   - Submit proposal

3. **Complete the Trade**:
   - Accept the trade (as receiver)
   - Set completion code (as proposer)
   - Enter completion code (as receiver)
   - Trade Coins automatically transferred! ✅

## What's New?

### Trade Proposal Screen

**Before**:
- Your Listed Items
- Gift Card Credit
- Time Banking Hours

**After**:
- Your Listed Items
- **Trade Coins** ⭐ **NEW!**
- Gift Card Credit
- Time Banking Hours

### Trade Coin Option Features

- 💰 See your balance (STC, DTC, GTC)
- 🎯 Select coin type
- ✅ Real-time balance validation
- 🔒 Escrow protection
- 🔄 Automatic refunds on cancellation

## How It Works

```
┌─────────────────────────────────────────────────────────┐
│  1. User proposes trade with 100 STC                    │
│     ↓                                                    │
│  2. System validates balance (✓ User has 150 STC)       │
│     ↓                                                    │
│  3. 100 STC held in escrow (User now has 50 STC)        │
│     ↓                                                    │
│  4. Receiver accepts trade                              │
│     ↓                                                    │
│  5. Both parties meet and exchange                      │
│     ↓                                                    │
│  6. Completion code verified                            │
│     ↓                                                    │
│  7. 100 STC released to receiver ✅                      │
│     ↓                                                    │
│  8. Transaction records created                         │
└─────────────────────────────────────────────────────────┘
```

## Files Changed

### New Files
- `trade_coin_integration_migration.sql` - Database migration
- `TRADE_COIN_INTEGRATION_COMPLETE.md` - Full documentation
- `TRADE_COIN_INTEGRATION_QUICK_START.md` - This file

### Modified Files
- `lib/services/database_service.dart` - Added Trade Coin methods
- `lib/screens/listing_details_screen.dart` - Added Trade Coin UI

## Verification

### Check Migration Applied

```sql
-- Should return rows
SELECT * FROM trade_coin_escrow LIMIT 1;

-- Should show new columns
SELECT involves_trade_coins FROM trades LIMIT 1;
```

### Check Functions Exist

```sql
SELECT routine_name 
FROM information_schema.routines 
WHERE routine_name LIKE '%trade_coin%';
```

Should show:
- validate_trade_coin_balance
- hold_trade_coins_in_escrow
- release_trade_coins_from_escrow
- refund_trade_coins_from_escrow
- complete_trade_with_coins
- cancel_trade_with_coins

## Common Issues

### "Insufficient balance" error
✅ **Solution**: Buy more Trade Coins in the marketplace

### Trade Coin option not showing
✅ **Solution**: Restart the app after migration

### Balance not updating
✅ **Solution**: Check database migration was applied correctly

## What This Enables

### ✅ Two-Party Trades
- User A offers Trade Coins for User B's item
- Direct payment with escrow protection

### ✅ Foundation for Three-Party Trades (Future)
- User A wants Item Y (has Item X)
- User B wants Item Z (has Item Y)
- User C wants Item X (has Item Z)
- Trade Coins facilitate the circular trade

## Next Steps

1. ✅ Apply migration
2. ✅ Test Trade Coin proposals
3. ✅ Test trade completion
4. ✅ Test trade cancellation
5. 📱 Deploy to production

## Support

Need help? Check:
- `TRADE_COIN_INTEGRATION_COMPLETE.md` - Full documentation
- `TRADE_SYSTEM_ANALYSIS.md` - Original analysis
- Database logs in Supabase
- Flutter console for errors

---

**Status**: ✅ Ready to Use
**Time to Implement**: ~3 minutes
**Impact**: 🚀 Major - Enables Trade Coins as currency

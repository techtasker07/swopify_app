# Trade System Analysis & Recommendations

## Current Implementation Status

### ✅ What's Currently Implemented

#### 1. **Trade Coin System** (Fully Implemented)
- **Purpose**: Virtual currency for buying/selling
- **Location**: Trade Coin Marketplace (`/trade-coin-marketplace`)
- **Features**:
  - Three-tier system: Silver (STC), Diamond (DTC), Gold (GTC)
  - Buy Trade Coins with cash (₦1,450 - ₦5,450 per hour)
  - Sell Trade Coins back to cash
  - Wallet tracking (separate balances for each coin type)
  - Transaction history
  - Dynamic pricing from database

#### 2. **Time Banking System** (Fully Implemented)
- **Purpose**: Community help exchange using time credits
- **Location**: Time Banking Screen (`/time-banking`)
- **Features**:
  - Request help from community (measured in hours)
  - Offer help to others
  - Earn time credits by helping
  - Spend time credits to get help
  - 1 hour = 1 hour of community service
  - NOT for trading items/services

#### 3. **Trade/Swap System** (Partially Implemented)
- **Purpose**: P2P and B2B item/service swapping
- **Location**: Listing Details → Propose Trade
- **Current Trade Options**:
  - ✅ Swap with your listed items
  - ✅ Swap with Gift Card credit
  - ✅ Swap with Time Banking hours
  - ❌ **MISSING: Swap with Trade Coins** ⚠️

### ❌ Critical Gap Identified

**Trade Coins are NOT integrated into the trading/swapping system!**

Currently, users can:
1. Buy Trade Coins with cash ✅
2. Sell Trade Coins for cash ✅
3. **BUT CANNOT use Trade Coins to trade for items/services** ❌

## Your Design Vision

Based on your description, the app should support:

### 1. **Two-Party Swaps (P2P or B2B)**
- User A has Item X, wants Item Y
- User B has Item Y, wants Item X
- **Direct swap** or **Trade Coin payment**

### 2. **Three-Party Swaps**
- User A has Item X, wants Item Y
- User B has Item Y, wants Item Z
- User C has Item Z, wants Item X
- **Circular trade** facilitated by Trade Coins

### 3. **Trade Coin as Currency**
Trade Coins should be the **primary currency** for:
- Facilitating trades when direct swaps aren't possible
- Enabling multi-party trades
- Providing liquidity in the marketplace
- Allowing users to "buy" items without direct swaps

## Recommended Implementation

### Phase 1: Add Trade Coin to Trade Proposals ⭐ **PRIORITY**

#### Changes Needed:

**1. Update `listing_details_screen.dart` - TradeProposalSheet**

Add Trade Coin as a trade option:

```dart
// In _TradeProposalSheetState
String _tradeType = 'listing'; // Add 'trade_coin' option
int? _tradeCoinAmount;
String? _tradeCoinType; // 'STC', 'DTC', 'GTC'
final _tradeCoinController = TextEditingController();

// Add Trade Coin option tile
_TradeOptionTile(
  title: 'Trade Coins',
  subtitle: 'Offer Trade Coin payment',
  icon: HeroIcons.currencyDollar,
  isSelected: _tradeType == 'trade_coin',
  onTap: () => setState(() => _tradeType = 'trade_coin'),
),

// In _prepareProposerItems()
else if (_tradeType == 'trade_coin') {
  items.add({
    'type': 'trade_coin',
    'coin_type': _tradeCoinType,
    'amount': _tradeCoinAmount,
    'title': '$_tradeCoinType Trade Coins ($_tradeCoinAmount TC)',
    'description': 'Trade coin payment',
  });
}
```

**2. Update `database_service.dart`**

Add Trade Coin balance validation and deduction:

```dart
Future<Map<String, dynamic>> createTrade(Map<String, dynamic> tradeData) async {
  // Validate Trade Coin balance if offering Trade Coins
  final proposerItems = tradeData['proposer_items'] as List;
  for (var item in proposerItems) {
    if (item['type'] == 'trade_coin') {
      final coinType = item['coin_type'];
      final amount = item['amount'];
      
      // Check user balance
      final balance = await getUserTradeCoinBalance(tradeData['proposer_id']);
      final userBalance = balance['${coinType.toLowerCase()}_balance'] ?? 0;
      
      if (userBalance < amount) {
        throw Exception('Insufficient $coinType balance');
      }
    }
  }
  
  // Create trade...
}

Future<void> completeTradeWithCoins(String tradeId) async {
  // When trade is completed, transfer Trade Coins
  final trade = await getTradeDetails(tradeId);
  
  for (var item in trade['proposer_items']) {
    if (item['type'] == 'trade_coin') {
      // Deduct from proposer
      await _updateTradeCoinBalance(
        trade['proposer_id'],
        item['coin_type'],
        -item['amount'],
      );
      
      // Add to receiver
      await _updateTradeCoinBalance(
        trade['receiver_id'],
        item['coin_type'],
        item['amount'],
      );
      
      // Create transaction records
      await _createTradeCoinTransaction(
        trade['proposer_id'],
        'spent',
        item['coin_type'],
        item['amount'],
        'Trade payment for ${trade['id']}',
      );
      
      await _createTradeCoinTransaction(
        trade['receiver_id'],
        'earned',
        item['coin_type'],
        item['amount'],
        'Trade received from ${trade['proposer_id']}',
      );
    }
  }
}
```

**3. Update `trade_details_screen.dart`**

Show Trade Coin offers properly and handle completion:

```dart
// Display Trade Coin offers
if (item['type'] == 'trade_coin') {
  return ListTile(
    leading: Icon(Icons.monetization_on, color: _getCoinColor(item['coin_type'])),
    title: Text('${item['coin_type']} Trade Coins'),
    subtitle: Text('${item['amount']} TC'),
  );
}

// On trade completion
if (hasTradeCoins) {
  await databaseService.completeTradeWithCoins(tradeId);
}
```

**4. Update Database Schema**

Add Trade Coin transaction types:

```sql
-- Already exists in trade_coin_transactions table
-- Just ensure these transaction types are supported:
-- 'earned' - Received from trade
-- 'spent' - Paid in trade
-- 'transfer_in' - Received from user
-- 'transfer_out' - Sent to user
```

### Phase 2: Three-Party Trade Support (Future Enhancement)

**1. Trade Matching Algorithm**
- Find circular trade opportunities
- Suggest third parties to complete trades
- Notify users of multi-party trade possibilities

**2. Escrow System**
- Hold Trade Coins in escrow during multi-party trades
- Release when all parties confirm
- Refund if trade fails

**3. Trade Chain Visualization**
- Show trade flow: A → B → C → A
- Display what each party gives/receives
- Confirm all parties before execution

## Database Schema Updates Needed

### 1. Add Trade Coin Support to Trades

```sql
-- Add column to track if trade involves Trade Coins
ALTER TABLE trades 
ADD COLUMN IF NOT EXISTS involves_trade_coins BOOLEAN DEFAULT FALSE,
ADD COLUMN IF NOT EXISTS trade_coin_amount INTEGER,
ADD COLUMN IF NOT EXISTS trade_coin_type VARCHAR(20);

-- Add index
CREATE INDEX IF NOT EXISTS idx_trades_trade_coins 
ON trades(involves_trade_coins) 
WHERE involves_trade_coins = TRUE;
```

### 2. Trade Coin Transfer Function

```sql
CREATE OR REPLACE FUNCTION transfer_trade_coins_for_trade(
    from_user_id UUID,
    to_user_id UUID,
    coin_type VARCHAR,
    amount INTEGER,
    trade_id UUID
)
RETURNS BOOLEAN AS $$
BEGIN
    -- Deduct from sender
    UPDATE profiles
    SET trade_coin_balance = trade_coin_balance - amount,
        trade_coin_stc = CASE WHEN coin_type = 'STC' THEN trade_coin_stc - amount ELSE trade_coin_stc END,
        trade_coin_dtc = CASE WHEN coin_type = 'DTC' THEN trade_coin_dtc - amount ELSE trade_coin_dtc END,
        trade_coin_gtc = CASE WHEN coin_type = 'GTC' THEN trade_coin_gtc - amount ELSE trade_coin_gtc END
    WHERE id = from_user_id;
    
    -- Add to receiver
    UPDATE profiles
    SET trade_coin_balance = trade_coin_balance + amount,
        trade_coin_stc = CASE WHEN coin_type = 'STC' THEN trade_coin_stc + amount ELSE trade_coin_stc END,
        trade_coin_dtc = CASE WHEN coin_type = 'DTC' THEN trade_coin_dtc + amount ELSE trade_coin_dtc END,
        trade_coin_gtc = CASE WHEN coin_type = 'GTC' THEN trade_coin_gtc + amount ELSE trade_coin_gtc END
    WHERE id = to_user_id;
    
    -- Create transaction records
    INSERT INTO trade_coin_transactions (user_id, transaction_type, coin_type, amount, description, metadata)
    VALUES 
        (from_user_id, 'spent', coin_type, amount, 'Trade payment', jsonb_build_object('trade_id', trade_id)),
        (to_user_id, 'earned', coin_type, amount, 'Trade received', jsonb_build_object('trade_id', trade_id));
    
    RETURN TRUE;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
```

## Summary

### Current State:
- ✅ Trade Coins can be bought/sold for cash
- ✅ Time Banking is separate (community help)
- ✅ Trades support items, gift cards, time banking
- ❌ **Trade Coins NOT usable in trades**

### Required Changes:
1. **Add Trade Coin option to trade proposals** (High Priority)
2. **Validate Trade Coin balance before trade**
3. **Transfer Trade Coins on trade completion**
4. **Display Trade Coin offers in trade details**
5. **Create transaction records for Trade Coin trades**

### Benefits After Implementation:
- Users can buy items with Trade Coins
- Sellers can accept Trade Coins as payment
- Facilitates trades when direct swaps aren't possible
- Enables multi-party trades (future)
- Trade Coins become actual currency, not just stored value

## Next Steps

1. **Immediate**: Implement Trade Coin option in trade proposals
2. **Short-term**: Add Trade Coin transfer logic on trade completion
3. **Medium-term**: Add Trade Coin balance checks and validation
4. **Long-term**: Implement three-party trade matching algorithm

Would you like me to implement Phase 1 (Add Trade Coin to Trade Proposals) now?

# Trade Items Table Population Fix

## Problem Description

The `trade_items` table is not being populated when trades are created. Currently, when a trade is created:

1. Trade data is stored in the `trades` table with `proposer_items` as JSONB
2. The separate `trade_items` table (designed for proper relational queries) remains empty
3. This causes issues with trade item queries and relationships

## Root Cause

The `createTrade` function in `DatabaseService` only inserts into the `trades` table but doesn't populate the corresponding `trade_items` records.

## Solution Implemented

### 1. Updated DatabaseService

Modified the `createTrade` function in `lib/services/database_service.dart` to:
- Create the trade record as before
- Automatically populate `trade_items` table with individual item records
- Handle both proposer and receiver items
- Support different item types (listings, gift cards, time banking)

### 2. Database Migration Options

Created two migration approaches:

#### Option A: Automatic Trigger (Recommended)
File: `populate_trade_items_migration.sql`
- Creates a database function `populate_trade_items_from_trade()`
- Sets up a trigger to automatically populate `trade_items` on trade insert/update
- Includes a backfill function for existing trades
- Provides ongoing automatic synchronization

#### Option B: Simple One-time Fix
File: `fix_trade_items_simple.sql`
- Direct SQL to populate `trade_items` for existing trades
- No triggers, just a one-time data migration
- Simpler approach if you prefer manual control

## Implementation Steps

### Step 1: Apply the Database Service Changes
The `DatabaseService` has been updated to automatically populate `trade_items` when new trades are created.

### Step 2: Choose and Run a Migration
Choose one of the migration approaches:

**For automatic ongoing sync (recommended):**
```sql
-- Run populate_trade_items_migration.sql in your database
-- This will create triggers and backfill existing data
```

**For simple one-time fix:**
```sql
-- Run fix_trade_items_simple.sql in your database
-- This will populate existing trades without triggers
```

### Step 3: Verify the Fix
After running the migration, verify that:
1. Existing trades now have corresponding `trade_items` records
2. New trades automatically create `trade_items` records
3. Trade queries work correctly with the populated data

## Database Schema Relationships

The `trade_items` table provides proper relational structure:
- `trade_id` → Links to `trades.id`
- `listing_id` → Links to `listings.id` (nullable for gift cards/time banking)
- `owner_id` → Links to `profiles.id`
- `is_proposer_item` → Distinguishes proposer vs receiver items

## Benefits of This Fix

1. **Proper Relational Queries**: Can now join trade items with listings and profiles
2. **Better Performance**: Indexed queries on trade items
3. **Data Consistency**: Normalized data structure
4. **Future Flexibility**: Easier to extend trade item functionality

## Testing

To test the fix:

1. Create a new trade through the UI
2. Check that `trade_items` records are created
3. Verify that existing trades have been backfilled
4. Test trade queries that depend on `trade_items`

## Query Examples

After the fix, you can now run queries like:

```sql
-- Get all trade items for a specific trade
SELECT ti.*, l.title as listing_title, p.display_name as owner_name
FROM trade_items ti
LEFT JOIN listings l ON ti.listing_id = l.id
LEFT JOIN profiles p ON ti.owner_id = p.id
WHERE ti.trade_id = 'your-trade-id';

-- Get all trades involving a specific listing
SELECT DISTINCT t.*
FROM trades t
JOIN trade_items ti ON t.id = ti.trade_id
WHERE ti.listing_id = 123;
```

## Notes

- The JSONB `proposer_items` and `receiver_items` columns in the `trades` table are preserved for backward compatibility
- The `trade_items` table serves as the normalized, queryable version of the same data
- Both approaches maintain data consistency between the JSONB and relational representations
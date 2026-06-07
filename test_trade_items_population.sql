-- =============================================
-- TEST SCRIPT FOR TRADE ITEMS POPULATION
-- Run this after applying the fix to verify it works
-- =============================================

-- 1. Check current state of trades and trade_items
SELECT 
    'BEFORE FIX' as status,
    COUNT(DISTINCT t.id) as total_trades,
    COUNT(DISTINCT ti.trade_id) as trades_with_items,
    COUNT(*) as total_trade_items
FROM trades t
LEFT JOIN trade_items ti ON t.id = ti.trade_id;

-- 2. Show sample of trades with their JSONB data
SELECT 
    id,
    status,
    proposer_items,
    receiver_items,
    created_at
FROM trades 
ORDER BY created_at DESC 
LIMIT 3;

-- 3. After running the migration, check the results
-- (Run this after applying populate_trade_items_migration.sql or fix_trade_items_simple.sql)

-- SELECT 
--     'AFTER FIX' as status,
--     COUNT(DISTINCT t.id) as total_trades,
--     COUNT(DISTINCT ti.trade_id) as trades_with_items,
--     COUNT(*) as total_trade_items,
--     COUNT(CASE WHEN ti.is_proposer_item THEN 1 END) as proposer_items,
--     COUNT(CASE WHEN NOT ti.is_proposer_item THEN 1 END) as receiver_items
-- FROM trades t
-- LEFT JOIN trade_items ti ON t.id = ti.trade_id;

-- 4. Show detailed breakdown of trade items
-- SELECT 
--     ti.trade_id,
--     ti.title,
--     ti.is_proposer_item,
--     ti.listing_id,
--     ti.estimated_value,
--     ti.condition,
--     t.status as trade_status,
--     p.display_name as owner_name
-- FROM trade_items ti
-- JOIN trades t ON t.id = ti.trade_id
-- JOIN profiles p ON p.id = ti.owner_id
-- ORDER BY t.created_at DESC, ti.is_proposer_item DESC
-- LIMIT 10;

-- 5. Verify data consistency between JSONB and trade_items
-- SELECT 
--     t.id as trade_id,
--     jsonb_array_length(t.proposer_items) as jsonb_proposer_count,
--     COUNT(CASE WHEN ti.is_proposer_item THEN 1 END) as table_proposer_count,
--     CASE 
--         WHEN t.receiver_items IS NOT NULL 
--         THEN jsonb_array_length(t.receiver_items) 
--         ELSE 0 
--     END as jsonb_receiver_count,
--     COUNT(CASE WHEN NOT ti.is_proposer_item THEN 1 END) as table_receiver_count
-- FROM trades t
-- LEFT JOIN trade_items ti ON t.id = ti.trade_id
-- WHERE t.proposer_items IS NOT NULL
-- GROUP BY t.id, t.proposer_items, t.receiver_items
-- HAVING 
--     jsonb_array_length(t.proposer_items) != COUNT(CASE WHEN ti.is_proposer_item THEN 1 END)
--     OR (
--         CASE 
--             WHEN t.receiver_items IS NOT NULL 
--             THEN jsonb_array_length(t.receiver_items) 
--             ELSE 0 
--         END != COUNT(CASE WHEN NOT ti.is_proposer_item THEN 1 END)
--     );

-- If the last query returns no rows, the data is consistent!
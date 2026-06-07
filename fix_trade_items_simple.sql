-- =============================================
-- SIMPLE TRADE ITEMS FIX
-- This script populates the trade_items table for existing trades
-- Run this if you want a simple one-time fix without triggers
-- =============================================

-- First, let's see how many trades are missing trade_items
SELECT 
    COUNT(DISTINCT t.id) as total_trades,
    COUNT(DISTINCT ti.trade_id) as trades_with_items,
    COUNT(DISTINCT t.id) - COUNT(DISTINCT ti.trade_id) as trades_missing_items
FROM trades t
LEFT JOIN trade_items ti ON t.id = ti.trade_id;

-- Insert trade_items for proposer items from existing trades
INSERT INTO trade_items (
    trade_id,
    listing_id,
    owner_id,
    title,
    description,
    estimated_value,
    condition,
    images,
    is_proposer_item,
    created_at
)
SELECT 
    t.id as trade_id,
    CASE 
        WHEN item->>'listing_id' IS NOT NULL AND item->>'listing_id' != '' 
        THEN (item->>'listing_id')::integer 
        ELSE NULL 
    END as listing_id,
    t.proposer_id as owner_id,
    COALESCE(item->>'title', 'Unknown Item') as title,
    item->>'description' as description,
    CASE 
        WHEN item->>'estimated_value' IS NOT NULL 
        THEN (item->>'estimated_value')::numeric 
        WHEN item->>'amount' IS NOT NULL 
        THEN (item->>'amount')::numeric 
        ELSE NULL 
    END as estimated_value,
    item->>'condition' as condition,
    CASE 
        WHEN item->'images' IS NOT NULL 
        THEN ARRAY(SELECT jsonb_array_elements_text(item->'images'))
        ELSE '{}'::text[]
    END as images,
    true as is_proposer_item,
    COALESCE(t.created_at, NOW()) as created_at
FROM trades t
CROSS JOIN jsonb_array_elements(t.proposer_items) as item
WHERE t.proposer_items IS NOT NULL 
  AND jsonb_array_length(t.proposer_items) > 0
  AND NOT EXISTS (
    SELECT 1 FROM trade_items ti 
    WHERE ti.trade_id = t.id AND ti.is_proposer_item = true
  );

-- Insert trade_items for receiver items from existing trades
INSERT INTO trade_items (
    trade_id,
    listing_id,
    owner_id,
    title,
    description,
    estimated_value,
    condition,
    images,
    is_proposer_item,
    created_at
)
SELECT 
    t.id as trade_id,
    CASE 
        WHEN item->>'listing_id' IS NOT NULL AND item->>'listing_id' != '' 
        THEN (item->>'listing_id')::integer 
        ELSE NULL 
    END as listing_id,
    t.receiver_id as owner_id,
    COALESCE(item->>'title', 'Unknown Item') as title,
    item->>'description' as description,
    CASE 
        WHEN item->>'estimated_value' IS NOT NULL 
        THEN (item->>'estimated_value')::numeric 
        WHEN item->>'amount' IS NOT NULL 
        THEN (item->>'amount')::numeric 
        ELSE NULL 
    END as estimated_value,
    item->>'condition' as condition,
    CASE 
        WHEN item->'images' IS NOT NULL 
        THEN ARRAY(SELECT jsonb_array_elements_text(item->'images'))
        ELSE '{}'::text[]
    END as images,
    false as is_proposer_item,
    COALESCE(t.created_at, NOW()) as created_at
FROM trades t
CROSS JOIN jsonb_array_elements(t.receiver_items) as item
WHERE t.receiver_items IS NOT NULL 
  AND jsonb_array_length(t.receiver_items) > 0
  AND NOT EXISTS (
    SELECT 1 FROM trade_items ti 
    WHERE ti.trade_id = t.id AND ti.is_proposer_item = false
  );

-- Verify the results
SELECT 
    COUNT(DISTINCT t.id) as total_trades,
    COUNT(DISTINCT ti.trade_id) as trades_with_items,
    COUNT(*) as total_trade_items,
    COUNT(CASE WHEN ti.is_proposer_item THEN 1 END) as proposer_items,
    COUNT(CASE WHEN NOT ti.is_proposer_item THEN 1 END) as receiver_items
FROM trades t
LEFT JOIN trade_items ti ON t.id = ti.trade_id;

-- Show sample of populated trade_items
SELECT 
    ti.trade_id,
    ti.title,
    ti.is_proposer_item,
    ti.listing_id,
    ti.estimated_value,
    t.status,
    t.created_at as trade_created
FROM trade_items ti
JOIN trades t ON t.id = ti.trade_id
ORDER BY t.created_at DESC
LIMIT 10;
-- =============================================
-- TRADE ITEMS POPULATION MIGRATION
-- This migration creates functions and triggers to automatically
-- populate the trade_items table when trades are created/updated
-- =============================================

-- Function to populate trade_items from trades JSONB data
CREATE OR REPLACE FUNCTION populate_trade_items_from_trade()
RETURNS TRIGGER AS $$
DECLARE
    item JSONB;
BEGIN
    -- Clear existing trade items for this trade (in case of updates)
    DELETE FROM trade_items WHERE trade_id = NEW.id;
    
    -- Process proposer items
    IF NEW.proposer_items IS NOT NULL THEN
        FOR item IN SELECT * FROM jsonb_array_elements(NEW.proposer_items)
        LOOP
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
            ) VALUES (
                NEW.id,
                CASE 
                    WHEN item->>'listing_id' IS NOT NULL AND item->>'listing_id' != '' 
                    THEN (item->>'listing_id')::integer 
                    ELSE NULL 
                END,
                NEW.proposer_id,
                COALESCE(item->>'title', 'Unknown Item'),
                item->>'description',
                CASE 
                    WHEN item->>'estimated_value' IS NOT NULL 
                    THEN (item->>'estimated_value')::numeric 
                    WHEN item->>'amount' IS NOT NULL 
                    THEN (item->>'amount')::numeric 
                    ELSE NULL 
                END,
                item->>'condition',
                CASE 
                    WHEN item->'images' IS NOT NULL 
                    THEN ARRAY(SELECT jsonb_array_elements_text(item->'images'))
                    ELSE '{}'::text[]
                END,
                true,
                COALESCE(NEW.created_at, NOW())
            );
        END LOOP;
    END IF;
    
    -- Process receiver items
    IF NEW.receiver_items IS NOT NULL THEN
        FOR item IN SELECT * FROM jsonb_array_elements(NEW.receiver_items)
        LOOP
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
            ) VALUES (
                NEW.id,
                CASE 
                    WHEN item->>'listing_id' IS NOT NULL AND item->>'listing_id' != '' 
                    THEN (item->>'listing_id')::integer 
                    ELSE NULL 
                END,
                NEW.receiver_id,
                COALESCE(item->>'title', 'Unknown Item'),
                item->>'description',
                CASE 
                    WHEN item->>'estimated_value' IS NOT NULL 
                    THEN (item->>'estimated_value')::numeric 
                    WHEN item->>'amount' IS NOT NULL 
                    THEN (item->>'amount')::numeric 
                    ELSE NULL 
                END,
                item->>'condition',
                CASE 
                    WHEN item->'images' IS NOT NULL 
                    THEN ARRAY(SELECT jsonb_array_elements_text(item->'images'))
                    ELSE '{}'::text[]
                END,
                false,
                COALESCE(NEW.created_at, NOW())
            );
        END LOOP;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE 'plpgsql';

-- Create trigger to automatically populate trade_items on trade insert/update
DROP TRIGGER IF EXISTS populate_trade_items_trigger ON trades;
CREATE TRIGGER populate_trade_items_trigger
    AFTER INSERT OR UPDATE ON trades
    FOR EACH ROW
    EXECUTE FUNCTION populate_trade_items_from_trade();

-- Function to manually populate trade_items for existing trades
CREATE OR REPLACE FUNCTION backfill_trade_items()
RETURNS INTEGER AS $$
DECLARE
    trade_record RECORD;
    items_created INTEGER := 0;
    item JSONB;
BEGIN
    -- Process all existing trades that don't have trade_items
    FOR trade_record IN 
        SELECT t.* FROM trades t 
        LEFT JOIN trade_items ti ON t.id = ti.trade_id 
        WHERE ti.trade_id IS NULL
    LOOP
        -- Process proposer items for this trade
        IF trade_record.proposer_items IS NOT NULL THEN
            FOR item IN SELECT * FROM jsonb_array_elements(trade_record.proposer_items)
            LOOP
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
                ) VALUES (
                    trade_record.id,
                    CASE 
                        WHEN item->>'listing_id' IS NOT NULL AND item->>'listing_id' != '' 
                        THEN (item->>'listing_id')::integer 
                        ELSE NULL 
                    END,
                    trade_record.proposer_id,
                    COALESCE(item->>'title', 'Unknown Item'),
                    item->>'description',
                    CASE 
                        WHEN item->>'estimated_value' IS NOT NULL 
                        THEN (item->>'estimated_value')::numeric 
                        WHEN item->>'amount' IS NOT NULL 
                        THEN (item->>'amount')::numeric 
                        ELSE NULL 
                    END,
                    item->>'condition',
                    CASE 
                        WHEN item->'images' IS NOT NULL 
                        THEN ARRAY(SELECT jsonb_array_elements_text(item->'images'))
                        ELSE '{}'::text[]
                    END,
                    true,
                    COALESCE(trade_record.created_at, NOW())
                );
            END LOOP;
        END IF;
        
        -- Process receiver items for this trade
        IF trade_record.receiver_items IS NOT NULL THEN
            FOR item IN SELECT * FROM jsonb_array_elements(trade_record.receiver_items)
            LOOP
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
                ) VALUES (
                    trade_record.id,
                    CASE 
                        WHEN item->>'listing_id' IS NOT NULL AND item->>'listing_id' != '' 
                        THEN (item->>'listing_id')::integer 
                        ELSE NULL 
                    END,
                    trade_record.receiver_id,
                    COALESCE(item->>'title', 'Unknown Item'),
                    item->>'description',
                    CASE 
                        WHEN item->>'estimated_value' IS NOT NULL 
                        THEN (item->>'estimated_value')::numeric 
                        WHEN item->>'amount' IS NOT NULL 
                        THEN (item->>'amount')::numeric 
                        ELSE NULL 
                    END,
                    item->>'condition',
                    CASE 
                        WHEN item->'images' IS NOT NULL 
                        THEN ARRAY(SELECT jsonb_array_elements_text(item->'images'))
                        ELSE '{}'::text[]
                    END,
                    false,
                    COALESCE(trade_record.created_at, NOW())
                );
            END LOOP;
        END IF;
        
        items_created := items_created + 1;
    END LOOP;
    
    RETURN items_created;
END;
$$ LANGUAGE 'plpgsql';

-- Execute the backfill function to populate existing trades
SELECT backfill_trade_items() as trades_backfilled;

-- Add helpful comments
COMMENT ON FUNCTION populate_trade_items_from_trade() IS 'Automatically populates trade_items table from trades JSONB data';
COMMENT ON FUNCTION backfill_trade_items() IS 'Backfills trade_items for existing trades that are missing them';

-- Create index for better performance on trade_items queries
CREATE INDEX IF NOT EXISTS idx_trade_items_trade_id_proposer ON trade_items(trade_id, is_proposer_item);

COMMENT ON SCHEMA public IS 'Trade items population migration completed - trade_items table will now be automatically populated';
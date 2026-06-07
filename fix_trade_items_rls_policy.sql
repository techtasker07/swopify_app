-- =============================================
-- FIX TRADE ITEMS RLS POLICY
-- This fixes the PostgreSQL exception when accepting/rejecting trades
-- The issue is that the trigger populating trade_items fails due to restrictive RLS policy
-- =============================================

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

-- Test the fix by checking if policies are correctly applied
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
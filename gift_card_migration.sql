-- =============================================
-- Gift Card System Migration
-- Replace Trade Coins with Gift Cards
-- =============================================

-- Create gift_card_transactions table
CREATE TABLE IF NOT EXISTS gift_card_transactions (
    id SERIAL PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    from_user_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
    to_user_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
    amount INTEGER NOT NULL,
    transaction_type VARCHAR(20) NOT NULL, -- 'earned', 'sent', 'received'
    note TEXT,
    metadata JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    CONSTRAINT valid_amount CHECK (amount > 0),
    CONSTRAINT valid_transaction_type CHECK (transaction_type IN ('earned', 'sent', 'received'))
);

-- Create indexes for gift_card_transactions
CREATE INDEX idx_gift_card_transactions_user ON gift_card_transactions(user_id);
CREATE INDEX idx_gift_card_transactions_from_user ON gift_card_transactions(from_user_id);
CREATE INDEX idx_gift_card_transactions_to_user ON gift_card_transactions(to_user_id);
CREATE INDEX idx_gift_card_transactions_created ON gift_card_transactions(created_at DESC);

-- Enable RLS on gift_card_transactions
ALTER TABLE gift_card_transactions ENABLE ROW LEVEL SECURITY;

-- Gift card transactions policies
CREATE POLICY "Users can view own gift card transactions" ON gift_card_transactions FOR SELECT USING (
    auth.uid() = user_id OR auth.uid() = from_user_id OR auth.uid() = to_user_id
);

CREATE POLICY "System can create gift card transactions" ON gift_card_transactions FOR INSERT WITH CHECK (true);

-- Comment for documentation
COMMENT ON TABLE gift_card_transactions IS 'Gift card transactions for the in-app currency system';

-- If migrating from existing trade_coin_transactions, uncomment the following:
-- INSERT INTO gift_card_transactions (user_id, from_user_id, to_user_id, amount, transaction_type, note, created_at)
-- SELECT user_id, from_user_id, to_user_id, amount, 
--        CASE 
--            WHEN from_user_id = user_id THEN 'sent'
--            WHEN to_user_id = user_id THEN 'received'
--            ELSE 'earned'
--        END as transaction_type,
--        note, created_at
-- FROM trade_coin_transactions;

-- Drop old trade_coin_transactions table if it exists (optional - be careful!)
-- DROP TABLE IF EXISTS trade_coin_transactions;


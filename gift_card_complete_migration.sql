-- =============================================
-- Gift Card System - Complete Database Schema
-- =============================================
-- This migration creates all necessary tables, indexes, policies,
-- and functions for the gift card system

-- =============================================
-- TABLE: gift_card_transactions
-- =============================================
-- Stores all gift card transactions (earned, sent, received)

CREATE TABLE IF NOT EXISTS gift_card_transactions (
    id SERIAL PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    from_user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    to_user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    amount INTEGER NOT NULL,
    transaction_type VARCHAR(20) NOT NULL, -- 'earned', 'sent', 'received'
    note TEXT,
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    CONSTRAINT valid_amount CHECK (amount > 0),
    CONSTRAINT valid_transaction_type CHECK (transaction_type IN ('earned', 'sent', 'received'))
);

-- =============================================
-- INDEXES
-- =============================================
-- Optimize queries for user lookups and transaction filtering

CREATE INDEX IF NOT EXISTS idx_gift_card_transactions_user 
    ON gift_card_transactions(user_id);

CREATE INDEX IF NOT EXISTS idx_gift_card_transactions_from_user 
    ON gift_card_transactions(from_user_id);

CREATE INDEX IF NOT EXISTS idx_gift_card_transactions_to_user 
    ON gift_card_transactions(to_user_id);

CREATE INDEX IF NOT EXISTS idx_gift_card_transactions_created 
    ON gift_card_transactions(created_at DESC);

CREATE INDEX IF NOT EXISTS idx_gift_card_transactions_type 
    ON gift_card_transactions(transaction_type);

CREATE INDEX IF NOT EXISTS idx_gift_card_transactions_user_type 
    ON gift_card_transactions(user_id, transaction_type);

-- =============================================
-- ROW LEVEL SECURITY (RLS)
-- =============================================
-- Enable RLS to secure gift card transactions

ALTER TABLE gift_card_transactions ENABLE ROW LEVEL SECURITY;

-- Policy: Users can view their own transactions
CREATE POLICY "Users can view own gift card transactions" 
    ON gift_card_transactions 
    FOR SELECT 
    USING (
        auth.uid() = user_id OR 
        auth.uid() = from_user_id OR 
        auth.uid() = to_user_id
    );

-- Policy: System can create gift card transactions
-- Note: In production, you may want to restrict this to authenticated users
-- or service role only
CREATE POLICY "Authenticated users can create gift card transactions" 
    ON gift_card_transactions 
    FOR INSERT 
    WITH CHECK (auth.uid() IS NOT NULL);

-- Policy: Users cannot update transactions (immutability)
-- Transactions should be immutable for audit trail
CREATE POLICY "Transactions are immutable" 
    ON gift_card_transactions 
    FOR UPDATE 
    USING (false);

-- Policy: Users cannot delete transactions
CREATE POLICY "Transactions cannot be deleted" 
    ON gift_card_transactions 
    FOR DELETE 
    USING (false);

-- =============================================
-- FUNCTIONS
-- =============================================

-- Function: Get user's gift card balance
CREATE OR REPLACE FUNCTION get_gift_card_balance(p_user_id UUID)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    balance INTEGER;
BEGIN
    SELECT 
        COALESCE(SUM(
            CASE 
                WHEN transaction_type = 'earned' THEN amount
                WHEN transaction_type = 'received' THEN amount
                WHEN transaction_type = 'sent' THEN -amount
                ELSE 0
            END
        ), 0)
    INTO balance
    FROM gift_card_transactions
    WHERE user_id = p_user_id;
    
    RETURN balance;
END;
$$;

-- Function: Create a gift card transaction with validation
CREATE OR REPLACE FUNCTION create_gift_card_transaction(
    p_user_id UUID,
    p_from_user_id UUID,
    p_to_user_id UUID,
    p_amount INTEGER,
    p_transaction_type VARCHAR,
    p_note TEXT,
    p_metadata JSONB DEFAULT '{}'
)
RETURNS gift_card_transactions
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    sender_balance INTEGER;
    new_transaction gift_card_transactions;
BEGIN
    -- Validate transaction type
    IF p_transaction_type NOT IN ('earned', 'sent', 'received') THEN
        RAISE EXCEPTION 'Invalid transaction type: %', p_transaction_type;
    END IF;
    
    -- Validate amount
    IF p_amount <= 0 THEN
        RAISE EXCEPTION 'Amount must be positive';
    END IF;
    
    -- For 'sent' transactions, verify sender has sufficient balance
    IF p_transaction_type = 'sent' AND p_from_user_id IS NOT NULL THEN
        sender_balance := get_gift_card_balance(p_from_user_id);
        IF sender_balance < p_amount THEN
            RAISE EXCEPTION 'Insufficient gift card balance. Available: %, Required: %', 
                sender_balance, p_amount;
        END IF;
    END IF;
    
    -- Create the transaction
    INSERT INTO gift_card_transactions (
        user_id,
        from_user_id,
        to_user_id,
        amount,
        transaction_type,
        note,
        metadata
    ) VALUES (
        p_user_id,
        p_from_user_id,
        p_to_user_id,
        p_amount,
        p_transaction_type,
        p_note,
        p_metadata
    )
    RETURNING * INTO new_transaction;
    
    RETURN new_transaction;
END;
$$;

-- Function: Transfer gift cards between users
CREATE OR REPLACE FUNCTION transfer_gift_cards(
    p_from_user_id UUID,
    p_to_user_id UUID,
    p_amount INTEGER,
    p_note TEXT DEFAULT NULL
)
RETURNS TABLE(sent_transaction_id INTEGER, received_transaction_id INTEGER)
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    sender_balance INTEGER;
    sent_txn_id INTEGER;
    received_txn_id INTEGER;
BEGIN
    -- Validate users are different
    IF p_from_user_id = p_to_user_id THEN
        RAISE EXCEPTION 'Cannot transfer to yourself';
    END IF;
    
    -- Check sender balance
    sender_balance := get_gift_card_balance(p_from_user_id);
    IF sender_balance < p_amount THEN
        RAISE EXCEPTION 'Insufficient balance. Available: %, Required: %', 
            sender_balance, p_amount;
    END IF;
    
    -- Create sent transaction for sender
    INSERT INTO gift_card_transactions (
        user_id,
        from_user_id,
        to_user_id,
        amount,
        transaction_type,
        note
    ) VALUES (
        p_from_user_id,
        p_from_user_id,
        p_to_user_id,
        p_amount,
        'sent',
        p_note
    )
    RETURNING id INTO sent_txn_id;
    
    -- Create received transaction for receiver
    INSERT INTO gift_card_transactions (
        user_id,
        from_user_id,
        to_user_id,
        amount,
        transaction_type,
        note
    ) VALUES (
        p_to_user_id,
        p_from_user_id,
        p_to_user_id,
        p_amount,
        'received',
        p_note
    )
    RETURNING id INTO received_txn_id;
    
    RETURN QUERY SELECT sent_txn_id, received_txn_id;
END;
$$;

-- Function: Award gift cards to user (for trades, referrals, etc.)
CREATE OR REPLACE FUNCTION award_gift_cards(
    p_user_id UUID,
    p_amount INTEGER,
    p_note TEXT,
    p_metadata JSONB DEFAULT '{}'
)
RETURNS gift_card_transactions
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    new_transaction gift_card_transactions;
BEGIN
    INSERT INTO gift_card_transactions (
        user_id,
        amount,
        transaction_type,
        note,
        metadata
    ) VALUES (
        p_user_id,
        p_amount,
        'earned',
        p_note,
        p_metadata
    )
    RETURNING * INTO new_transaction;
    
    RETURN new_transaction;
END;
$$;

-- =============================================
-- TRIGGERS
-- =============================================

-- Trigger: Update updated_at timestamp
CREATE OR REPLACE FUNCTION update_gift_card_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$;

CREATE TRIGGER trigger_update_gift_card_transactions_updated_at
    BEFORE UPDATE ON gift_card_transactions
    FOR EACH ROW
    EXECUTE FUNCTION update_gift_card_updated_at();

-- =============================================
-- VIEWS
-- =============================================

-- View: User gift card balances
CREATE OR REPLACE VIEW user_gift_card_balances AS
SELECT 
    user_id,
    SUM(CASE 
        WHEN transaction_type = 'earned' THEN amount
        WHEN transaction_type = 'received' THEN amount
        WHEN transaction_type = 'sent' THEN -amount
        ELSE 0
    END) as balance,
    SUM(CASE WHEN transaction_type = 'earned' THEN amount ELSE 0 END) as total_earned,
    SUM(CASE WHEN transaction_type = 'received' THEN amount ELSE 0 END) as total_received,
    SUM(CASE WHEN transaction_type = 'sent' THEN amount ELSE 0 END) as total_sent,
    COUNT(*) as transaction_count,
    MAX(created_at) as last_transaction_at
FROM gift_card_transactions
GROUP BY user_id;

-- =============================================
-- COMMENTS
-- =============================================

COMMENT ON TABLE gift_card_transactions IS 
    'Gift card transactions for the in-app currency system. Each transaction records movements of gift cards.';

COMMENT ON COLUMN gift_card_transactions.user_id IS 
    'The primary user this transaction belongs to (owner of the balance affected)';

COMMENT ON COLUMN gift_card_transactions.from_user_id IS 
    'For transfers: the user sending gift cards. NULL for earned transactions.';

COMMENT ON COLUMN gift_card_transactions.to_user_id IS 
    'For transfers: the user receiving gift cards. NULL for earned/sent transactions.';

COMMENT ON COLUMN gift_card_transactions.transaction_type IS 
    'Type of transaction: earned (system award), sent (user sends), received (user receives)';

COMMENT ON COLUMN gift_card_transactions.metadata IS 
    'Additional data: trade_id, referral_id, reason, etc.';

-- =============================================
-- SAMPLE DATA (for testing only)
-- =============================================
-- Uncomment to insert sample data

-- INSERT INTO gift_card_transactions (user_id, amount, transaction_type, note, metadata)
-- VALUES 
--     ('user-uuid-here', 50, 'earned', 'Welcome bonus', '{"reason": "signup"}'),
--     ('user-uuid-here', 25, 'earned', 'Completed first trade', '{"trade_id": "123", "reason": "trade_completion"}');

-- =============================================
-- MIGRATION NOTES
-- =============================================
-- If you're migrating from an existing system:
-- 1. Back up your existing data
-- 2. Create this table structure
-- 3. Migrate old data using appropriate INSERT statements
-- 4. Verify balances match expected values
-- 5. Drop old tables only after verification

-- Example migration from old trade_coin_transactions:
-- INSERT INTO gift_card_transactions (user_id, from_user_id, to_user_id, amount, transaction_type, note, created_at)
-- SELECT 
--     user_id, 
--     from_user_id, 
--     to_user_id, 
--     amount,
--     CASE 
--         WHEN from_user_id = user_id THEN 'sent'
--         WHEN to_user_id = user_id THEN 'received'
--         ELSE 'earned'
--     END as transaction_type,
--     note, 
--     created_at
-- FROM trade_coin_transactions;


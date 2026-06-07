-- =============================================
-- TRADE COIN INTEGRATION MIGRATION
-- Integrates Trade Coins into the trading/swapping system
-- =============================================

-- =============================================
-- 1. ADD TRADE COIN COLUMNS TO TRADES TABLE
-- =============================================

-- Add columns to track Trade Coin involvement in trades
ALTER TABLE trades 
ADD COLUMN IF NOT EXISTS involves_trade_coins BOOLEAN DEFAULT FALSE,
ADD COLUMN IF NOT EXISTS trade_coin_escrow_id UUID;

-- Add index for Trade Coin trades
CREATE INDEX IF NOT EXISTS idx_trades_trade_coins 
ON trades(involves_trade_coins) 
WHERE involves_trade_coins = TRUE;

-- Add comment
COMMENT ON COLUMN trades.involves_trade_coins IS 'Indicates if this trade involves Trade Coin payment';
COMMENT ON COLUMN trades.trade_coin_escrow_id IS 'Reference to escrow record if Trade Coins are held';

-- =============================================
-- 2. CREATE TRADE COIN ESCROW TABLE
-- =============================================

-- Table to hold Trade Coins during pending trades
CREATE TABLE IF NOT EXISTS trade_coin_escrow (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    trade_id UUID NOT NULL REFERENCES trades(id) ON DELETE CASCADE,
    from_user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    to_user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    coin_type VARCHAR(20) NOT NULL,
    amount INTEGER NOT NULL,
    status VARCHAR(50) DEFAULT 'held', -- 'held', 'released', 'refunded'
    held_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    released_at TIMESTAMP WITH TIME ZONE,
    refunded_at TIMESTAMP WITH TIME ZONE,
    metadata JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    CONSTRAINT valid_coin_type CHECK (coin_type IN ('STC', 'DTC', 'GTC')),
    CONSTRAINT valid_amount CHECK (amount > 0),
    CONSTRAINT valid_status CHECK (status IN ('held', 'released', 'refunded')),
    CONSTRAINT different_users CHECK (from_user_id != to_user_id)
);

-- Indexes for escrow table
CREATE INDEX IF NOT EXISTS idx_trade_coin_escrow_trade ON trade_coin_escrow(trade_id);
CREATE INDEX IF NOT EXISTS idx_trade_coin_escrow_from_user ON trade_coin_escrow(from_user_id);
CREATE INDEX IF NOT EXISTS idx_trade_coin_escrow_to_user ON trade_coin_escrow(to_user_id);
CREATE INDEX IF NOT EXISTS idx_trade_coin_escrow_status ON trade_coin_escrow(status);

-- Enable RLS
ALTER TABLE trade_coin_escrow ENABLE ROW LEVEL SECURITY;

-- RLS Policies
CREATE POLICY "Users can view their own escrow records" 
ON trade_coin_escrow FOR SELECT 
USING (auth.uid() = from_user_id OR auth.uid() = to_user_id);

-- =============================================
-- 3. FUNCTION: VALIDATE TRADE COIN BALANCE
-- =============================================

CREATE OR REPLACE FUNCTION validate_trade_coin_balance(
    user_id_param UUID,
    coin_type_param VARCHAR,
    amount_param INTEGER
)
RETURNS BOOLEAN AS $$
DECLARE
    user_balance INTEGER;
BEGIN
    -- Get user's balance for the specific coin type
    SELECT 
        CASE 
            WHEN coin_type_param = 'STC' THEN COALESCE(trade_coin_stc, 0)
            WHEN coin_type_param = 'DTC' THEN COALESCE(trade_coin_dtc, 0)
            WHEN coin_type_param = 'GTC' THEN COALESCE(trade_coin_gtc, 0)
            ELSE 0
        END INTO user_balance
    FROM profiles
    WHERE id = user_id_param;
    
    -- Check if user has sufficient balance
    IF user_balance >= amount_param THEN
        RETURN TRUE;
    ELSE
        RETURN FALSE;
    END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =============================================
-- 4. FUNCTION: HOLD TRADE COINS IN ESCROW
-- =============================================

CREATE OR REPLACE FUNCTION hold_trade_coins_in_escrow(
    trade_id_param UUID,
    from_user_id_param UUID,
    to_user_id_param UUID,
    coin_type_param VARCHAR,
    amount_param INTEGER
)
RETURNS UUID AS $$
DECLARE
    escrow_id UUID;
    user_balance INTEGER;
BEGIN
    -- Validate balance first
    IF NOT validate_trade_coin_balance(from_user_id_param, coin_type_param, amount_param) THEN
        RAISE EXCEPTION 'Insufficient % balance. Required: %, Available: %', 
            coin_type_param, 
            amount_param,
            (SELECT CASE 
                WHEN coin_type_param = 'STC' THEN COALESCE(trade_coin_stc, 0)
                WHEN coin_type_param = 'DTC' THEN COALESCE(trade_coin_dtc, 0)
                WHEN coin_type_param = 'GTC' THEN COALESCE(trade_coin_gtc, 0)
            END FROM profiles WHERE id = from_user_id_param);
    END IF;
    
    -- Deduct from user's balance (hold in escrow)
    UPDATE profiles
    SET 
        trade_coin_balance = trade_coin_balance - amount_param,
        trade_coin_stc = CASE WHEN coin_type_param = 'STC' THEN trade_coin_stc - amount_param ELSE trade_coin_stc END,
        trade_coin_dtc = CASE WHEN coin_type_param = 'DTC' THEN trade_coin_dtc - amount_param ELSE trade_coin_dtc END,
        trade_coin_gtc = CASE WHEN coin_type_param = 'GTC' THEN trade_coin_gtc - amount_param ELSE trade_coin_gtc END,
        updated_at = NOW()
    WHERE id = from_user_id_param;
    
    -- Create escrow record
    INSERT INTO trade_coin_escrow (
        trade_id,
        from_user_id,
        to_user_id,
        coin_type,
        amount,
        status
    ) VALUES (
        trade_id_param,
        from_user_id_param,
        to_user_id_param,
        coin_type_param,
        amount_param,
        'held'
    )
    RETURNING id INTO escrow_id;
    
    -- Update trade to mark it involves Trade Coins
    UPDATE trades
    SET involves_trade_coins = TRUE,
        trade_coin_escrow_id = escrow_id,
        updated_at = NOW()
    WHERE id = trade_id_param;
    
    RETURN escrow_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =============================================
-- 5. FUNCTION: RELEASE TRADE COINS FROM ESCROW
-- =============================================

CREATE OR REPLACE FUNCTION release_trade_coins_from_escrow(
    escrow_id_param UUID
)
RETURNS BOOLEAN AS $$
DECLARE
    escrow_record RECORD;
BEGIN
    -- Get escrow details
    SELECT * INTO escrow_record
    FROM trade_coin_escrow
    WHERE id = escrow_id_param AND status = 'held';
    
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Escrow record not found or already processed';
    END IF;
    
    -- Add to receiver's balance
    UPDATE profiles
    SET 
        trade_coin_balance = trade_coin_balance + escrow_record.amount,
        trade_coin_stc = CASE WHEN escrow_record.coin_type = 'STC' THEN trade_coin_stc + escrow_record.amount ELSE trade_coin_stc END,
        trade_coin_dtc = CASE WHEN escrow_record.coin_type = 'DTC' THEN trade_coin_dtc + escrow_record.amount ELSE trade_coin_dtc END,
        trade_coin_gtc = CASE WHEN escrow_record.coin_type = 'GTC' THEN trade_coin_gtc + escrow_record.amount ELSE trade_coin_gtc END,
        updated_at = NOW()
    WHERE id = escrow_record.to_user_id;
    
    -- Update escrow status
    UPDATE trade_coin_escrow
    SET status = 'released',
        released_at = NOW(),
        updated_at = NOW()
    WHERE id = escrow_id_param;
    
    -- Create transaction records
    INSERT INTO trade_coin_transactions (
        user_id,
        transaction_type,
        coin_type,
        amount,
        description,
        metadata
    ) VALUES 
        (
            escrow_record.from_user_id,
            'spent',
            escrow_record.coin_type,
            escrow_record.amount,
            'Trade payment',
            jsonb_build_object('trade_id', escrow_record.trade_id, 'escrow_id', escrow_id_param)
        ),
        (
            escrow_record.to_user_id,
            'earned',
            escrow_record.coin_type,
            escrow_record.amount,
            'Trade received',
            jsonb_build_object('trade_id', escrow_record.trade_id, 'escrow_id', escrow_id_param)
        );
    
    RETURN TRUE;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =============================================
-- 6. FUNCTION: REFUND TRADE COINS FROM ESCROW
-- =============================================

CREATE OR REPLACE FUNCTION refund_trade_coins_from_escrow(
    escrow_id_param UUID
)
RETURNS BOOLEAN AS $$
DECLARE
    escrow_record RECORD;
BEGIN
    -- Get escrow details
    SELECT * INTO escrow_record
    FROM trade_coin_escrow
    WHERE id = escrow_id_param AND status = 'held';
    
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Escrow record not found or already processed';
    END IF;
    
    -- Refund to original user
    UPDATE profiles
    SET 
        trade_coin_balance = trade_coin_balance + escrow_record.amount,
        trade_coin_stc = CASE WHEN escrow_record.coin_type = 'STC' THEN trade_coin_stc + escrow_record.amount ELSE trade_coin_stc END,
        trade_coin_dtc = CASE WHEN escrow_record.coin_type = 'DTC' THEN trade_coin_dtc + escrow_record.amount ELSE trade_coin_dtc END,
        trade_coin_gtc = CASE WHEN escrow_record.coin_type = 'GTC' THEN trade_coin_gtc + escrow_record.amount ELSE trade_coin_gtc END,
        updated_at = NOW()
    WHERE id = escrow_record.from_user_id;
    
    -- Update escrow status
    UPDATE trade_coin_escrow
    SET status = 'refunded',
        refunded_at = NOW(),
        updated_at = NOW()
    WHERE id = escrow_id_param;
    
    RETURN TRUE;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =============================================
-- 7. FUNCTION: COMPLETE TRADE WITH COINS
-- =============================================

CREATE OR REPLACE FUNCTION complete_trade_with_coins(
    trade_id_param UUID
)
RETURNS BOOLEAN AS $$
DECLARE
    trade_record RECORD;
    escrow_record RECORD;
BEGIN
    -- Get trade details
    SELECT * INTO trade_record
    FROM trades
    WHERE id = trade_id_param;
    
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Trade not found';
    END IF;
    
    -- If trade involves Trade Coins, release from escrow
    IF trade_record.involves_trade_coins AND trade_record.trade_coin_escrow_id IS NOT NULL THEN
        PERFORM release_trade_coins_from_escrow(trade_record.trade_coin_escrow_id);
    END IF;
    
    RETURN TRUE;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =============================================
-- 8. FUNCTION: CANCEL TRADE WITH COINS
-- =============================================

CREATE OR REPLACE FUNCTION cancel_trade_with_coins(
    trade_id_param UUID
)
RETURNS BOOLEAN AS $$
DECLARE
    trade_record RECORD;
BEGIN
    -- Get trade details
    SELECT * INTO trade_record
    FROM trades
    WHERE id = trade_id_param;
    
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Trade not found';
    END IF;
    
    -- If trade involves Trade Coins, refund from escrow
    IF trade_record.involves_trade_coins AND trade_record.trade_coin_escrow_id IS NOT NULL THEN
        PERFORM refund_trade_coins_from_escrow(trade_record.trade_coin_escrow_id);
    END IF;
    
    RETURN TRUE;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =============================================
-- 9. TRIGGERS
-- =============================================

-- Updated_at trigger for escrow table
CREATE TRIGGER update_trade_coin_escrow_updated_at 
BEFORE UPDATE ON trade_coin_escrow 
FOR EACH ROW 
EXECUTE FUNCTION update_updated_at_column();

-- =============================================
-- 10. COMMENTS
-- =============================================

COMMENT ON TABLE trade_coin_escrow IS 'Holds Trade Coins in escrow during pending trades';
COMMENT ON FUNCTION validate_trade_coin_balance IS 'Validates if user has sufficient Trade Coin balance';
COMMENT ON FUNCTION hold_trade_coins_in_escrow IS 'Holds Trade Coins in escrow when trade is proposed';
COMMENT ON FUNCTION release_trade_coins_from_escrow IS 'Releases Trade Coins to receiver when trade completes';
COMMENT ON FUNCTION refund_trade_coins_from_escrow IS 'Refunds Trade Coins to proposer when trade is cancelled/rejected';
COMMENT ON FUNCTION complete_trade_with_coins IS 'Completes a trade involving Trade Coins';
COMMENT ON FUNCTION cancel_trade_with_coins IS 'Cancels a trade and refunds Trade Coins if applicable';

-- =============================================
-- MIGRATION COMPLETE
-- =============================================

-- Verify migration
DO $$
BEGIN
    RAISE NOTICE 'Trade Coin Integration Migration completed successfully!';
    RAISE NOTICE 'New tables: trade_coin_escrow';
    RAISE NOTICE 'New columns: trades.involves_trade_coins, trades.trade_coin_escrow_id';
    RAISE NOTICE 'New functions: validate_trade_coin_balance, hold_trade_coins_in_escrow, release_trade_coins_from_escrow, refund_trade_coins_from_escrow, complete_trade_with_coins, cancel_trade_with_coins';
END $$;

-- Service Coin tables and functions
-- Mirrors the Trade Coin implementation

-- Balances table
CREATE TABLE IF NOT EXISTS public.service_coin_balances (
  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  bsc_balance integer NOT NULL DEFAULT 0,
  ssc_balance integer NOT NULL DEFAULT 0,
  gsc_balance integer NOT NULL DEFAULT 0,
  updated_at timestamptz DEFAULT now(),
  UNIQUE(user_id)
);

-- Orders table
CREATE TABLE IF NOT EXISTS public.service_coin_orders (
  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  coin_type varchar(10) NOT NULL,
  order_type varchar(10) NOT NULL CHECK (order_type IN ('buy', 'sell')),
  hours numeric(6,2) NOT NULL,
  amount_naira numeric(12,2) NOT NULL,
  status varchar(20) NOT NULL DEFAULT 'pending',
  payment_reference text,
  created_at timestamptz DEFAULT now(),
  updated_at timestamptz DEFAULT now()
);

-- Escrow table
CREATE TABLE IF NOT EXISTS public.service_coin_escrow (
  id uuid DEFAULT gen_random_uuid() PRIMARY KEY,
  trade_id uuid NOT NULL,
  from_user_id uuid NOT NULL REFERENCES profiles(id),
  to_user_id uuid NOT NULL REFERENCES profiles(id),
  coin_type varchar(10) NOT NULL,
  amount integer NOT NULL,
  status varchar(20) NOT NULL DEFAULT 'held',
  created_at timestamptz DEFAULT now()
);

-- Pricing function (returns static pricing; replace with table-driven if needed)
CREATE OR REPLACE FUNCTION get_service_coin_pricing()
RETURNS TABLE(coin_type text, coin_name text, base_price_per_hour numeric, trade_fee numeric, description text)
LANGUAGE sql STABLE AS $$
  SELECT 'BSC'::text, 'Bronze Service Coin'::text, 1500::numeric, 150::numeric, 'Entry-level service coin'::text
  UNION ALL
  SELECT 'SSC', 'Silver Service Coin', 3000, 300, 'Mid-tier service coin'
  UNION ALL
  SELECT 'GSC', 'Gold Service Coin', 6000, 600, 'Premium service coin';
$$;

-- Get user balance
CREATE OR REPLACE FUNCTION get_user_service_coin_balance(user_id_param uuid)
RETURNS TABLE(bsc_balance int, ssc_balance int, gsc_balance int)
LANGUAGE sql STABLE AS $$
  SELECT
    COALESCE(bsc_balance, 0),
    COALESCE(ssc_balance, 0),
    COALESCE(gsc_balance, 0)
  FROM service_coin_balances
  WHERE user_id = user_id_param;
$$;

-- Validate balance
CREATE OR REPLACE FUNCTION validate_service_coin_balance(
  user_id_param uuid,
  coin_type_param text,
  amount_param int
) RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE
  bal int;
BEGIN
  SELECT CASE coin_type_param
    WHEN 'BSC' THEN bsc_balance
    WHEN 'SSC' THEN ssc_balance
    WHEN 'GSC' THEN gsc_balance
    ELSE 0
  END INTO bal
  FROM service_coin_balances WHERE user_id = user_id_param;
  RETURN COALESCE(bal, 0) >= amount_param;
END;
$$;

-- Create buy order
CREATE OR REPLACE FUNCTION create_service_coin_buy_order(
  user_id_param uuid,
  coin_type_param text,
  hours_param numeric,
  payment_method_param text DEFAULT NULL
) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE
  price_per_hour numeric;
  fee numeric;
  total numeric;
  order_id uuid;
BEGIN
  SELECT base_price_per_hour, trade_fee INTO price_per_hour, fee
  FROM get_service_coin_pricing() WHERE coin_type = coin_type_param;
  total := (price_per_hour * hours_param) + fee;
  INSERT INTO service_coin_orders(user_id, coin_type, order_type, hours, amount_naira)
  VALUES (user_id_param, coin_type_param, 'buy', hours_param, total)
  RETURNING id INTO order_id;
  RETURN order_id;
END;
$$;

-- Complete buy order (credit coins)
CREATE OR REPLACE FUNCTION complete_service_coin_buy_order(
  order_id_param uuid,
  payment_reference_param text DEFAULT NULL
) RETURNS void LANGUAGE plpgsql AS $$
DECLARE
  rec service_coin_orders%ROWTYPE;
  coins int;
BEGIN
  SELECT * INTO rec FROM service_coin_orders WHERE id = order_id_param;
  coins := (rec.hours * 100)::int;
  UPDATE service_coin_orders SET status = 'completed', payment_reference = payment_reference_param WHERE id = order_id_param;
  INSERT INTO service_coin_balances(user_id, bsc_balance, ssc_balance, gsc_balance)
  VALUES (rec.user_id, 0, 0, 0)
  ON CONFLICT (user_id) DO NOTHING;
  UPDATE service_coin_balances SET
    bsc_balance = bsc_balance + CASE WHEN rec.coin_type = 'BSC' THEN coins ELSE 0 END,
    ssc_balance = ssc_balance + CASE WHEN rec.coin_type = 'SSC' THEN coins ELSE 0 END,
    gsc_balance = gsc_balance + CASE WHEN rec.coin_type = 'GSC' THEN coins ELSE 0 END,
    updated_at = now()
  WHERE user_id = rec.user_id;
END;
$$;

-- Create sell order
CREATE OR REPLACE FUNCTION create_service_coin_sell_order(
  user_id_param uuid,
  coin_type_param text,
  hours_param numeric
) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE
  price_per_hour numeric;
  fee numeric;
  payout numeric;
  order_id uuid;
  coins int;
BEGIN
  SELECT base_price_per_hour, trade_fee INTO price_per_hour, fee
  FROM get_service_coin_pricing() WHERE coin_type = coin_type_param;
  payout := (price_per_hour * hours_param) - fee;
  coins := (hours_param * 100)::int;
  -- Deduct coins
  UPDATE service_coin_balances SET
    bsc_balance = bsc_balance - CASE WHEN coin_type_param = 'BSC' THEN coins ELSE 0 END,
    ssc_balance = ssc_balance - CASE WHEN coin_type_param = 'SSC' THEN coins ELSE 0 END,
    gsc_balance = gsc_balance - CASE WHEN coin_type_param = 'GSC' THEN coins ELSE 0 END,
    updated_at = now()
  WHERE user_id = user_id_param;
  INSERT INTO service_coin_orders(user_id, coin_type, order_type, hours, amount_naira)
  VALUES (user_id_param, coin_type_param, 'sell', hours_param, payout)
  RETURNING id INTO order_id;
  RETURN order_id;
END;
$$;

-- Complete sell order
CREATE OR REPLACE FUNCTION complete_service_coin_sell_order(
  order_id_param uuid,
  payment_reference_param text DEFAULT NULL
) RETURNS void LANGUAGE sql AS $$
  UPDATE service_coin_orders SET status = 'completed', payment_reference = payment_reference_param WHERE id = order_id_param;
$$;

-- Hold in escrow
CREATE OR REPLACE FUNCTION hold_service_coins_in_escrow(
  trade_id_param uuid,
  from_user_id_param uuid,
  to_user_id_param uuid,
  coin_type_param text,
  amount_param int
) RETURNS uuid LANGUAGE plpgsql AS $$
DECLARE
  escrow_id uuid;
BEGIN
  UPDATE service_coin_balances SET
    bsc_balance = bsc_balance - CASE WHEN coin_type_param = 'BSC' THEN amount_param ELSE 0 END,
    ssc_balance = ssc_balance - CASE WHEN coin_type_param = 'SSC' THEN amount_param ELSE 0 END,
    gsc_balance = gsc_balance - CASE WHEN coin_type_param = 'GSC' THEN amount_param ELSE 0 END
  WHERE user_id = from_user_id_param;
  INSERT INTO service_coin_escrow(trade_id, from_user_id, to_user_id, coin_type, amount)
  VALUES (trade_id_param, from_user_id_param, to_user_id_param, coin_type_param, amount_param)
  RETURNING id INTO escrow_id;
  RETURN escrow_id;
END;
$$;

-- Complete trade (release escrow to receiver)
CREATE OR REPLACE FUNCTION complete_trade_with_service_coins(trade_id_param uuid)
RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE
  rec service_coin_escrow%ROWTYPE;
BEGIN
  SELECT * INTO rec FROM service_coin_escrow WHERE trade_id = trade_id_param AND status = 'held';
  IF NOT FOUND THEN RETURN false; END IF;
  UPDATE service_coin_balances SET
    bsc_balance = bsc_balance + CASE WHEN rec.coin_type = 'BSC' THEN rec.amount ELSE 0 END,
    ssc_balance = ssc_balance + CASE WHEN rec.coin_type = 'SSC' THEN rec.amount ELSE 0 END,
    gsc_balance = gsc_balance + CASE WHEN rec.coin_type = 'GSC' THEN rec.amount ELSE 0 END
  WHERE user_id = rec.to_user_id;
  UPDATE service_coin_escrow SET status = 'released' WHERE id = rec.id;
  RETURN true;
END;
$$;

-- Cancel trade (refund escrow to sender)
CREATE OR REPLACE FUNCTION cancel_trade_with_service_coins(trade_id_param uuid)
RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE
  rec service_coin_escrow%ROWTYPE;
BEGIN
  SELECT * INTO rec FROM service_coin_escrow WHERE trade_id = trade_id_param AND status = 'held';
  IF NOT FOUND THEN RETURN false; END IF;
  UPDATE service_coin_balances SET
    bsc_balance = bsc_balance + CASE WHEN rec.coin_type = 'BSC' THEN rec.amount ELSE 0 END,
    ssc_balance = ssc_balance + CASE WHEN rec.coin_type = 'SSC' THEN rec.amount ELSE 0 END,
    gsc_balance = gsc_balance + CASE WHEN rec.coin_type = 'GSC' THEN rec.amount ELSE 0 END
  WHERE user_id = rec.from_user_id;
  UPDATE service_coin_escrow SET status = 'refunded' WHERE id = rec.id;
  RETURN true;
END;
$$;

-- Enable RLS
ALTER TABLE service_coin_balances ENABLE ROW LEVEL SECURITY;
ALTER TABLE service_coin_orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE service_coin_escrow ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view own balance" ON service_coin_balances FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Users can view own orders" ON service_coin_orders FOR SELECT USING (auth.uid() = user_id);

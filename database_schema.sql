-- =============================================
-- Swopify Database Schema for Supabase
-- Complete SQL schema for barter trading application
-- =============================================

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Enable PostGIS extension for location features (optional)
CREATE EXTENSION IF NOT EXISTS "postgis";

-- =============================================
-- USER PROFILES TABLE
-- =============================================
CREATE TABLE profiles (
    id UUID REFERENCES auth.users ON DELETE CASCADE,
    email VARCHAR(255) NOT NULL,
    display_name VARCHAR(100) NOT NULL,
    name VARCHAR(100), -- Alternative name field for compatibility
    username VARCHAR(50) UNIQUE,
    bio TEXT DEFAULT '',
    profile_image_url TEXT,
    avatar_url TEXT, -- Alternative field name for compatibility
    phone_number VARCHAR(20),
    phone VARCHAR(20), -- Alternative field name for compatibility
    location JSONB, -- Store as JSON for flexibility
    interests TEXT[] DEFAULT '{}',
    trade_preferences TEXT[] DEFAULT '{}',
    kyc_verified BOOLEAN DEFAULT FALSE,
    barter_score INTEGER DEFAULT 0,
    badges TEXT[] DEFAULT '{}',
    is_active BOOLEAN DEFAULT TRUE,
    last_seen TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    gift_cards INTEGER DEFAULT 0, -- Virtual currency for premium features
    time_credits DECIMAL(8,2) DEFAULT 0, -- Time banking credits (hours)
    is_premium BOOLEAN DEFAULT FALSE, -- Premium membership status
    premium_expires_at TIMESTAMP WITH TIME ZONE, -- Premium membership expiration
    monthly_time_banking_requests INTEGER DEFAULT 0, -- Monthly time banking requests/offers count
    monthly_trades INTEGER DEFAULT 0, -- Monthly trades count
    monthly_smart_matches INTEGER DEFAULT 0, -- Monthly smart matching count
    usage_reset_date DATE DEFAULT CURRENT_DATE, -- Date when monthly usage was last reset
    average_rating NUMERIC(3,2) DEFAULT 0.0, -- Cached average rating for performance
    total_ratings INTEGER DEFAULT 0, -- Cached total ratings count for performance
    successful_trades INTEGER DEFAULT 0, -- Count of completed successful trades
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    PRIMARY KEY (id),
    CONSTRAINT valid_email CHECK (email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'),
    CONSTRAINT valid_barter_score CHECK (barter_score >= 0),
    CONSTRAINT valid_gift_cards CHECK (gift_cards >= 0),
    CONSTRAINT valid_average_rating CHECK (average_rating >= 0 AND average_rating <= 5),
    CONSTRAINT valid_total_ratings CHECK (total_ratings >= 0),
    CONSTRAINT valid_successful_trades CHECK (successful_trades >= 0)
);

-- =============================================
-- CATEGORIES TABLE
-- =============================================
CREATE TABLE categories (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    description TEXT,
    icon_url TEXT,
    is_active BOOLEAN DEFAULT TRUE,
    sort_order INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Insert default categories
INSERT INTO categories (name, description, sort_order) VALUES
('Electronics', 'Phones, laptops, gadgets, and electronic devices', 1),
('Clothing', 'Fashion, accessories, shoes, and apparel', 2),
('Books', 'Textbooks, novels, magazines, and educational materials', 3),
('Sports', 'Sports equipment, fitness gear, and outdoor activities', 4),
('Home & Garden', 'Furniture, home decor, gardening tools, and appliances', 5),
('Vehicles', 'Cars, motorcycles, bicycles, and automotive parts', 6),
('Tools', 'Hand tools, power tools, and workshop equipment', 7),
('Music', 'Instruments, audio equipment, and music accessories', 8),
('Toys & Games', 'Toys, board games, video games, and collectibles', 9),
('Art & Crafts', 'Art supplies, handmade items, and craft materials', 10),
('Services', 'Skills, tutoring, and service exchanges', 11),
('Other', 'Miscellaneous items not fitting other categories', 12);

-- =============================================
-- LISTINGS TABLE
-- =============================================
CREATE TABLE listings (
    id SERIAL PRIMARY KEY,
    seller_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    title VARCHAR(255) NOT NULL,
    description TEXT NOT NULL,
    category VARCHAR(100) NOT NULL,
    type VARCHAR(20) NOT NULL DEFAULT 'item', -- 'item' or 'service'
    condition VARCHAR(50), -- Nullable for services
    price DECIMAL(10,2) NOT NULL DEFAULT 0, -- Estimated value for reference
    location VARCHAR(255) NOT NULL,
    images TEXT[] DEFAULT '{}', -- Array of image URLs
    tags TEXT[] DEFAULT '{}',
    preferred_items TEXT[] DEFAULT '{}', -- What the user wants in exchange
    interest TEXT[] DEFAULT '{}', -- User's interests for matching
    preferred_swap_district VARCHAR(255), -- Specific district/area for swapping
    is_available BOOLEAN DEFAULT TRUE,
    is_featured BOOLEAN DEFAULT FALSE,
    view_count INTEGER DEFAULT 0,
    favorite_count INTEGER DEFAULT 0,
    trade_count INTEGER DEFAULT 0,
    coordinates POINT, -- Geographic coordinates (lat, lng)
    -- Time banking fields for services
    time_period VARCHAR(20), -- 'hourly', 'daily', 'weekly', 'monthly', 'project', 'custom'
    duration_hours DECIMAL(6,2), -- For hourly services
    availability_schedule JSONB, -- Complex schedule data
    metadata JSONB, -- Additional flexible data
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    CONSTRAINT valid_price CHECK (price >= 0),
    CONSTRAINT valid_type CHECK (type IN ('item', 'service')),
    CONSTRAINT valid_condition CHECK (condition IS NULL OR condition IN ('New', 'Like New', 'Good', 'Fair', 'Poor')),
    CONSTRAINT valid_time_period CHECK (time_period IS NULL OR time_period IN ('hourly', 'daily', 'weekly', 'monthly', 'project', 'custom')),
    CONSTRAINT valid_duration_hours CHECK (duration_hours IS NULL OR duration_hours > 0),
    CONSTRAINT valid_view_count CHECK (view_count >= 0)
);

-- =============================================
-- LISTING IMAGES TABLE (Alternative approach for multiple images)
-- =============================================
CREATE TABLE listing_images (
    id SERIAL PRIMARY KEY,
    listing_id INTEGER NOT NULL REFERENCES listings(id) ON DELETE CASCADE,
    url TEXT NOT NULL,
    alt_text TEXT,
    is_primary BOOLEAN DEFAULT FALSE,
    sort_order INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- =============================================
-- FAVORITES TABLE
-- =============================================
CREATE TABLE favorites (
    id SERIAL PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    listing_id INTEGER NOT NULL REFERENCES listings(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    UNIQUE(user_id, listing_id)
);

-- =============================================
-- CONVERSATIONS TABLE
-- =============================================
CREATE TABLE conversations (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    participants UUID[] NOT NULL, -- Array of user IDs
    listing_id INTEGER REFERENCES listings(id) ON DELETE SET NULL,
    trade_id UUID REFERENCES trades(id) ON DELETE SET NULL, -- Forward reference
    last_message_id UUID,
    last_message_time TIMESTAMP WITH TIME ZONE,
    is_active BOOLEAN DEFAULT TRUE,
    metadata JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    CONSTRAINT valid_participants CHECK (array_length(participants, 1) >= 2)
);

-- =============================================
-- MESSAGES TABLE
-- =============================================
CREATE TABLE messages (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    conversation_id UUID NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
    sender_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    content TEXT NOT NULL,
    message_type VARCHAR(50) DEFAULT 'text',
    media_url TEXT,
    attachments TEXT[],
    is_read BOOLEAN DEFAULT FALSE,
    is_system_message BOOLEAN DEFAULT FALSE,
    reply_to UUID REFERENCES messages(id) ON DELETE SET NULL,
    metadata JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    CONSTRAINT valid_message_type CHECK (message_type IN ('text', 'image', 'file', 'trade_offer', 'system'))
);

-- =============================================
-- TRADES TABLE
-- =============================================
CREATE TABLE trades (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    proposer_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    receiver_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    status VARCHAR(50) DEFAULT 'pending',
    message TEXT,
    proposer_items JSONB NOT NULL, -- Array of item details
    receiver_items JSONB, -- Items requested in return
    meeting_location VARCHAR(255),
    meeting_time TIMESTAMP WITH TIME ZONE,
    completion_code VARCHAR(10),
    rejection_reason TEXT,
    metadata JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    completed_at TIMESTAMP WITH TIME ZONE,
    
    CONSTRAINT valid_status CHECK (status IN ('pending', 'accepted', 'rejected', 'completed', 'cancelled', 'expired')),
    CONSTRAINT different_users CHECK (proposer_id != receiver_id)
);

-- =============================================
-- TRADE ITEMS TABLE
-- =============================================
CREATE TABLE trade_items (
    id SERIAL PRIMARY KEY,
    trade_id UUID NOT NULL REFERENCES trades(id) ON DELETE CASCADE,
    listing_id INTEGER REFERENCES listings(id) ON DELETE SET NULL,
    owner_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    estimated_value DECIMAL(10,2),
    condition VARCHAR(50),
    images TEXT[],
    is_proposer_item BOOLEAN NOT NULL, -- TRUE if from proposer, FALSE if from receiver
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- =============================================
-- RATINGS TABLE
-- =============================================
CREATE TABLE ratings (
    id SERIAL PRIMARY KEY,
    rater_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    rated_user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    trade_id UUID NOT NULL REFERENCES trades(id) ON DELETE CASCADE,
    score INTEGER NOT NULL,
    comment TEXT,
    is_anonymous BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    CONSTRAINT valid_score CHECK (score >= 1 AND score <= 5),
    CONSTRAINT different_users CHECK (rater_id != rated_user_id),
    UNIQUE(rater_id, trade_id) -- Each user can rate once per trade
);

-- =============================================
-- NOTIFICATIONS TABLE
-- =============================================
CREATE TABLE notifications (
    id SERIAL PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    title VARCHAR(255) NOT NULL,
    message TEXT NOT NULL,
    type VARCHAR(50) NOT NULL,
    reference_id TEXT, -- ID of related object (trade, message, etc.)
    is_read BOOLEAN DEFAULT FALSE,
    action_url TEXT,
    metadata JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    CONSTRAINT valid_type CHECK (type IN ('trade_request', 'trade_accepted', 'trade_completed', 'new_message', 'rating_received', 'system'))
);

-- =============================================
-- TIME BANKING TRANSACTIONS TABLE
-- =============================================
CREATE TABLE time_banking_transactions (
    id SERIAL PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    transaction_type VARCHAR(20) NOT NULL, -- 'earned', 'spent'
    hours DECIMAL(6,2) NOT NULL,
    description TEXT NOT NULL,
    related_request_id INTEGER REFERENCES time_banking_requests(id) ON DELETE SET NULL,
    related_user_id UUID REFERENCES profiles(id) ON DELETE SET NULL, -- The other party in the transaction
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    CONSTRAINT valid_transaction_type CHECK (transaction_type IN ('earned', 'spent')),
    CONSTRAINT valid_hours CHECK (hours > 0)
);

-- =============================================
-- TIME BANKING REQUESTS TABLE
-- =============================================
CREATE TABLE time_banking_requests (
    id SERIAL PRIMARY KEY,
    requester_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    provider_id UUID REFERENCES profiles(id) ON DELETE SET NULL, -- Null until accepted
    title VARCHAR(255) NOT NULL,
    description TEXT NOT NULL,
    category VARCHAR(100) NOT NULL,
    hours_requested DECIMAL(6,2) NOT NULL,
    status VARCHAR(50) DEFAULT 'open', -- 'open', 'accepted', 'completed', 'cancelled'
    location VARCHAR(255),
    meeting_time TIMESTAMP WITH TIME ZONE,
    completion_code VARCHAR(10),
    rejection_reason TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    completed_at TIMESTAMP WITH TIME ZONE,

    CONSTRAINT valid_status CHECK (status IN ('open', 'accepted', 'completed', 'cancelled')),
    CONSTRAINT valid_hours_requested CHECK (hours_requested > 0),
    CONSTRAINT different_users CHECK (requester_id != provider_id)
);

-- =============================================
-- REPORTS TABLE
-- =============================================
CREATE TABLE reports (
    id SERIAL PRIMARY KEY,
    reporter_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    reported_user_id UUID REFERENCES profiles(id) ON DELETE CASCADE,
    reported_listing_id INTEGER REFERENCES listings(id) ON DELETE CASCADE,
    reported_trade_id UUID REFERENCES trades(id) ON DELETE CASCADE,
    reason VARCHAR(100) NOT NULL,
    description TEXT,
    status VARCHAR(50) DEFAULT 'pending',
    admin_notes TEXT,
    resolved_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
    resolved_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    
    CONSTRAINT valid_reason CHECK (reason IN ('spam', 'inappropriate_content', 'fake_listing', 'harassment', 'fraud', 'other')),
    CONSTRAINT valid_status CHECK (status IN ('pending', 'reviewing', 'resolved', 'dismissed')),
    CONSTRAINT has_reported_item CHECK (
        (reported_user_id IS NOT NULL AND reported_listing_id IS NULL AND reported_trade_id IS NULL) OR
        (reported_user_id IS NULL AND reported_listing_id IS NOT NULL AND reported_trade_id IS NULL) OR
        (reported_user_id IS NULL AND reported_listing_id IS NULL AND reported_trade_id IS NOT NULL)
    )
);

-- =============================================
-- INDEXES
-- =============================================

-- Profiles indexes
CREATE INDEX idx_profiles_email ON profiles(email);
CREATE INDEX idx_profiles_username ON profiles(username);
CREATE INDEX idx_profiles_active ON profiles(is_active);
CREATE INDEX idx_profiles_premium ON profiles(is_premium);
CREATE INDEX idx_profiles_barter_score ON profiles(barter_score DESC);
CREATE INDEX idx_profiles_gift_cards ON profiles(gift_cards DESC);
CREATE INDEX idx_profiles_successful_trades ON profiles(successful_trades DESC);

-- Listings indexes
CREATE INDEX idx_listings_seller ON listings(seller_id);
CREATE INDEX idx_listings_category ON listings(category);
CREATE INDEX idx_listings_type ON listings(type);
CREATE INDEX idx_listings_available ON listings(is_available);
CREATE INDEX idx_listings_location ON listings(location);
CREATE INDEX idx_listings_created ON listings(created_at DESC);
CREATE INDEX idx_listings_price ON listings(price);
CREATE INDEX idx_listings_featured ON listings(is_featured);
CREATE INDEX idx_listings_full_text ON listings USING gin(to_tsvector('english', title || ' ' || description));

-- Conversations indexes
CREATE INDEX idx_conversations_participants ON conversations USING gin(participants);
CREATE INDEX idx_conversations_listing ON conversations(listing_id);
CREATE INDEX idx_conversations_active ON conversations(is_active);

-- Messages indexes
CREATE INDEX idx_messages_conversation ON messages(conversation_id);
CREATE INDEX idx_messages_sender ON messages(sender_id);
CREATE INDEX idx_messages_created ON messages(created_at DESC);
CREATE INDEX idx_messages_unread ON messages(is_read) WHERE is_read = FALSE;

-- Trades indexes
CREATE INDEX idx_trades_proposer ON trades(proposer_id);
CREATE INDEX idx_trades_receiver ON trades(receiver_id);
CREATE INDEX idx_trades_status ON trades(status);
CREATE INDEX idx_trades_created ON trades(created_at DESC);

-- Favorites indexes
CREATE INDEX idx_favorites_user ON favorites(user_id);
CREATE INDEX idx_favorites_listing ON favorites(listing_id);

-- Ratings indexes
CREATE INDEX idx_ratings_rated_user ON ratings(rated_user_id);
CREATE INDEX idx_ratings_trade ON ratings(trade_id);

-- Time banking indexes
CREATE INDEX idx_time_banking_transactions_user ON time_banking_transactions(user_id);
CREATE INDEX idx_time_banking_transactions_type ON time_banking_transactions(transaction_type);
CREATE INDEX idx_time_banking_transactions_created ON time_banking_transactions(created_at DESC);
CREATE INDEX idx_time_banking_requests_requester ON time_banking_requests(requester_id);
CREATE INDEX idx_time_banking_requests_provider ON time_banking_requests(provider_id);
CREATE INDEX idx_time_banking_requests_status ON time_banking_requests(status);
CREATE INDEX idx_time_banking_requests_created ON time_banking_requests(created_at DESC);

-- Notifications indexes
CREATE INDEX idx_notifications_user ON notifications(user_id);
CREATE INDEX idx_notifications_unread ON notifications(is_read) WHERE is_read = FALSE;
CREATE INDEX idx_notifications_created ON notifications(created_at DESC);

-- =============================================
-- FUNCTIONS
-- =============================================

-- Function to update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Function to increment view count
CREATE OR REPLACE FUNCTION increment_view_count(listing_id INTEGER)
RETURNS VOID AS $$
BEGIN
    UPDATE listings 
    SET view_count = view_count + 1,
        updated_at = NOW()
    WHERE id = listing_id;
END;
$$ LANGUAGE 'plpgsql' SECURITY DEFINER;

-- Function to get user rating stats
CREATE OR REPLACE FUNCTION get_user_rating_stats(uid UUID)
RETURNS TABLE(
    average_rating NUMERIC,
    total_ratings INTEGER,
    rating_distribution JSONB
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        COALESCE(AVG(score), 0)::NUMERIC(3,2) as average_rating,
        COUNT(*)::INTEGER as total_ratings,
        jsonb_build_object(
            '5_star', COUNT(CASE WHEN score = 5 THEN 1 END),
            '4_star', COUNT(CASE WHEN score = 4 THEN 1 END),
            '3_star', COUNT(CASE WHEN score = 3 THEN 1 END),
            '2_star', COUNT(CASE WHEN score = 2 THEN 1 END),
            '1_star', COUNT(CASE WHEN score = 1 THEN 1 END)
        ) as rating_distribution
    FROM ratings
    WHERE rated_user_id = uid;
END;
$$ LANGUAGE 'plpgsql' SECURITY DEFINER;

-- Function to create conversation
CREATE OR REPLACE FUNCTION create_conversation(
    participant_ids UUID[],
    listing_id INTEGER DEFAULT NULL,
    initial_message TEXT DEFAULT NULL
)
RETURNS UUID AS $$
DECLARE
    conversation_id UUID;
    message_id UUID;
BEGIN
    -- Insert conversation
    INSERT INTO conversations (participants, listing_id)
    VALUES (participant_ids, listing_id)
    RETURNING id INTO conversation_id;

    -- Insert initial message if provided
    IF initial_message IS NOT NULL THEN
        INSERT INTO messages (conversation_id, sender_id, content)
        VALUES (conversation_id, participant_ids[1], initial_message)
        RETURNING id INTO message_id;

        -- Update conversation with last message
        UPDATE conversations
        SET last_message_id = message_id,
            last_message_time = NOW()
        WHERE id = conversation_id;
    END IF;

    RETURN conversation_id;
END;
$$ LANGUAGE 'plpgsql' SECURITY DEFINER;

-- Function to increment time credits
CREATE OR REPLACE FUNCTION increment_time_credits(
    user_id UUID,
    hours_delta DECIMAL
)
RETURNS VOID AS $$
BEGIN
    UPDATE profiles
    SET time_credits = GREATEST(time_credits + hours_delta, 0),
        updated_at = NOW()
    WHERE id = user_id;
END;
$$ LANGUAGE 'plpgsql' SECURITY DEFINER;

-- Function to increment monthly time banking requests
CREATE OR REPLACE FUNCTION increment_monthly_time_banking_requests(user_id UUID)
RETURNS VOID AS $$
BEGIN
    UPDATE profiles
    SET monthly_time_banking_requests = monthly_time_banking_requests + 1,
        updated_at = NOW()
    WHERE id = user_id;
END;
$$ LANGUAGE 'plpgsql' SECURITY DEFINER;

-- Function to increment monthly trades
CREATE OR REPLACE FUNCTION increment_monthly_trades(user_id UUID)
RETURNS VOID AS $$
BEGIN
    UPDATE profiles
    SET monthly_trades = monthly_trades + 1,
        updated_at = NOW()
    WHERE id = user_id;
END;
$$ LANGUAGE 'plpgsql' SECURITY DEFINER;

-- Function to increment monthly smart matches
CREATE OR REPLACE FUNCTION increment_monthly_smart_matches(user_id UUID)
RETURNS VOID AS $$
BEGIN
    UPDATE profiles
    SET monthly_smart_matches = monthly_smart_matches + 1,
        updated_at = NOW()
    WHERE id = user_id;
END;
$$ LANGUAGE 'plpgsql' SECURITY DEFINER;

-- Function to reset monthly usage
CREATE OR REPLACE FUNCTION reset_monthly_usage(user_id UUID)
RETURNS JSONB AS $$
DECLARE
    result JSONB;
BEGIN
    UPDATE profiles
    SET monthly_time_banking_requests = 0,
        monthly_trades = 0,
        monthly_smart_matches = 0,
        usage_reset_date = CURRENT_DATE,
        updated_at = NOW()
    WHERE id = user_id;

    -- Return updated user data
    SELECT row_to_json(p)::JSONB INTO result
    FROM profiles p
    WHERE id = user_id;

    RETURN result;
END;
$$ LANGUAGE 'plpgsql' SECURITY DEFINER;

-- =============================================
-- TRIGGERS
-- =============================================

-- Updated_at triggers
CREATE TRIGGER update_profiles_updated_at BEFORE UPDATE ON profiles FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_listings_updated_at BEFORE UPDATE ON listings FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_conversations_updated_at BEFORE UPDATE ON conversations FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_messages_updated_at BEFORE UPDATE ON messages FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_trades_updated_at BEFORE UPDATE ON trades FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_time_banking_requests_updated_at BEFORE UPDATE ON time_banking_requests FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_categories_updated_at BEFORE UPDATE ON categories FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Trigger to update conversation last message
CREATE OR REPLACE FUNCTION update_conversation_last_message()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE conversations 
    SET last_message_id = NEW.id,
        last_message_time = NEW.created_at,
        updated_at = NOW()
    WHERE id = NEW.conversation_id;
    
    RETURN NEW;
END;
$$ LANGUAGE 'plpgsql';

CREATE TRIGGER update_conversation_on_new_message 
AFTER INSERT ON messages 
FOR EACH ROW 
EXECUTE FUNCTION update_conversation_last_message();

-- Trigger to update barter score and cached rating stats on rating
CREATE OR REPLACE FUNCTION update_barter_score()
RETURNS TRIGGER AS $$
DECLARE
    avg_rating NUMERIC(3,2);
    total_ratings_count INTEGER;
BEGIN
    -- Calculate new average rating and total count
    SELECT
        COALESCE(AVG(score), 0)::NUMERIC(3,2),
        COUNT(*)::INTEGER
    INTO avg_rating, total_ratings_count
    FROM ratings
    WHERE rated_user_id = NEW.rated_user_id;

    -- Update profiles with new stats
    UPDATE profiles
    SET barter_score = avg_rating * 20,
        average_rating = avg_rating,
        total_ratings = total_ratings_count,
        updated_at = NOW()
    WHERE id = NEW.rated_user_id;

    RETURN NEW;
END;
$$ LANGUAGE 'plpgsql';

CREATE TRIGGER update_user_barter_score
AFTER INSERT OR UPDATE ON ratings
FOR EACH ROW
EXECUTE FUNCTION update_barter_score();

-- Trigger to update successful trades count
CREATE OR REPLACE FUNCTION update_successful_trades_count()
RETURNS TRIGGER AS $$
BEGIN
    -- Update successful trades count for both proposer and receiver when trade is completed
    IF NEW.status = 'completed' AND (OLD.status IS NULL OR OLD.status != 'completed') THEN
        -- Increment for proposer
        UPDATE profiles
        SET successful_trades = successful_trades + 1,
            updated_at = NOW()
        WHERE id = NEW.proposer_id;

        -- Increment for receiver
        UPDATE profiles
        SET successful_trades = successful_trades + 1,
            updated_at = NOW()
        WHERE id = NEW.receiver_id;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE 'plpgsql';

CREATE TRIGGER update_successful_trades_on_completion
AFTER UPDATE ON trades
FOR EACH ROW
EXECUTE FUNCTION update_successful_trades_count();

-- =============================================
-- ROW LEVEL SECURITY (RLS) POLICIES
-- =============================================

-- Enable RLS on all tables
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE listings ENABLE ROW LEVEL SECURITY;
ALTER TABLE listing_images ENABLE ROW LEVEL SECURITY;
ALTER TABLE favorites ENABLE ROW LEVEL SECURITY;
ALTER TABLE conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE trades ENABLE ROW LEVEL SECURITY;
ALTER TABLE trade_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE ratings ENABLE ROW LEVEL SECURITY;
ALTER TABLE notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE time_banking_transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE time_banking_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE reports ENABLE ROW LEVEL SECURITY;

-- Profiles policies
CREATE POLICY "Users can view all profiles" ON profiles FOR SELECT USING (true);
CREATE POLICY "Users can update own profile" ON profiles FOR UPDATE USING (auth.uid() = id);
CREATE POLICY "Users can insert own profile" ON profiles FOR INSERT WITH CHECK (auth.uid() = id);

-- Listings policies
CREATE POLICY "Anyone can view available listings" ON listings FOR SELECT USING (is_available = true OR seller_id = auth.uid());
CREATE POLICY "Users can create listings" ON listings FOR INSERT WITH CHECK (auth.uid() = seller_id);
CREATE POLICY "Users can update own listings" ON listings FOR UPDATE USING (auth.uid() = seller_id);
CREATE POLICY "Users can delete own listings" ON listings FOR DELETE USING (auth.uid() = seller_id);

-- Listing images policies
CREATE POLICY "Anyone can view listing images" ON listing_images FOR SELECT USING (true);
CREATE POLICY "Users can manage own listing images" ON listing_images FOR ALL USING (
    EXISTS (SELECT 1 FROM listings WHERE listings.id = listing_images.listing_id AND listings.seller_id = auth.uid())
);

-- Favorites policies
CREATE POLICY "Users can manage own favorites" ON favorites FOR ALL USING (auth.uid() = user_id);

-- Conversations policies
CREATE POLICY "Users can view own conversations" ON conversations FOR SELECT USING (auth.uid() = ANY(participants));
CREATE POLICY "Users can create conversations" ON conversations FOR INSERT WITH CHECK (auth.uid() = ANY(participants));
CREATE POLICY "Users can update own conversations" ON conversations FOR UPDATE USING (auth.uid() = ANY(participants));

-- Messages policies
CREATE POLICY "Users can view messages in own conversations" ON messages FOR SELECT USING (
    EXISTS (SELECT 1 FROM conversations WHERE conversations.id = messages.conversation_id AND auth.uid() = ANY(conversations.participants))
);
CREATE POLICY "Users can send messages to own conversations" ON messages FOR INSERT WITH CHECK (
    auth.uid() = sender_id AND 
    EXISTS (SELECT 1 FROM conversations WHERE conversations.id = messages.conversation_id AND auth.uid() = ANY(conversations.participants))
);
CREATE POLICY "Users can update own messages" ON messages FOR UPDATE USING (auth.uid() = sender_id);

-- Trades policies
CREATE POLICY "Users can view own trades" ON trades FOR SELECT USING (auth.uid() = proposer_id OR auth.uid() = receiver_id);
CREATE POLICY "Users can create trade proposals" ON trades FOR INSERT WITH CHECK (auth.uid() = proposer_id);
CREATE POLICY "Users can update trades they're involved in" ON trades FOR UPDATE USING (auth.uid() = proposer_id OR auth.uid() = receiver_id);

-- Trade items policies
CREATE POLICY "Users can view trade items for their trades" ON trade_items FOR SELECT USING (
    EXISTS (SELECT 1 FROM trades WHERE trades.id = trade_items.trade_id AND (auth.uid() = trades.proposer_id OR auth.uid() = trades.receiver_id))
);
CREATE POLICY "Users can manage trade items" ON trade_items FOR ALL USING (auth.uid() = owner_id);

-- Ratings policies
CREATE POLICY "Anyone can view ratings" ON ratings FOR SELECT USING (true);
CREATE POLICY "Users can create ratings for completed trades" ON ratings FOR INSERT WITH CHECK (
    auth.uid() = rater_id AND 
    EXISTS (SELECT 1 FROM trades WHERE trades.id = ratings.trade_id AND trades.status = 'completed' AND (auth.uid() = trades.proposer_id OR auth.uid() = trades.receiver_id))
);

-- Notifications policies
CREATE POLICY "Users can view own notifications" ON notifications FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Users can update own notifications" ON notifications FOR UPDATE USING (auth.uid() = user_id);

-- Time banking transactions policies
CREATE POLICY "Users can view own time banking transactions" ON time_banking_transactions FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "System can create time banking transactions" ON time_banking_transactions FOR INSERT WITH CHECK (true); -- Allow system to create transactions

-- Time banking requests policies
CREATE POLICY "Users can view time banking requests they're involved in" ON time_banking_requests FOR SELECT USING (
    auth.uid() = requester_id OR auth.uid() = provider_id
);
CREATE POLICY "Users can create time banking requests" ON time_banking_requests FOR INSERT WITH CHECK (auth.uid() = requester_id);
CREATE POLICY "Users can update time banking requests they're involved in" ON time_banking_requests FOR UPDATE USING (
    auth.uid() = requester_id OR auth.uid() = provider_id
);

-- Reports policies
CREATE POLICY "Users can create reports" ON reports FOR INSERT WITH CHECK (auth.uid() = reporter_id);
CREATE POLICY "Users can view own reports" ON reports FOR SELECT USING (auth.uid() = reporter_id);

-- Categories are public read-only
CREATE POLICY "Anyone can view categories" ON categories FOR SELECT USING (true);

-- =============================================
-- STORAGE POLICIES (for Supabase Storage)
-- =============================================

-- Create storage buckets
INSERT INTO storage.buckets (id, name, public) VALUES ('listing-images', 'listing-images', true);
INSERT INTO storage.buckets (id, name, public) VALUES ('profile-images', 'profile-images', true);
INSERT INTO storage.buckets (id, name, public) VALUES ('message-media', 'message-media', false);

-- Storage policies for listing images
CREATE POLICY "Anyone can view listing images" ON storage.objects FOR SELECT USING (bucket_id = 'listing-images');
CREATE POLICY "Authenticated users can upload listing images" ON storage.objects FOR INSERT WITH CHECK (
    bucket_id = 'listing-images' AND auth.role() = 'authenticated'
);
CREATE POLICY "Users can update own listing images" ON storage.objects FOR UPDATE USING (
    bucket_id = 'listing-images' AND auth.uid()::text = (storage.foldername(name))[1]
);
CREATE POLICY "Users can delete own listing images" ON storage.objects FOR DELETE USING (
    bucket_id = 'listing-images' AND auth.uid()::text = (storage.foldername(name))[1]
);

-- Storage policies for profile images
CREATE POLICY "Anyone can view profile images" ON storage.objects FOR SELECT USING (bucket_id = 'profile-images');
CREATE POLICY "Users can upload own profile images" ON storage.objects FOR INSERT WITH CHECK (
    bucket_id = 'profile-images' AND auth.uid()::text = (storage.foldername(name))[1]
);
CREATE POLICY "Users can update own profile images" ON storage.objects FOR UPDATE USING (
    bucket_id = 'profile-images' AND auth.uid()::text = (storage.foldername(name))[1]
);
CREATE POLICY "Users can delete own profile images" ON storage.objects FOR DELETE USING (
    bucket_id = 'profile-images' AND auth.uid()::text = (storage.foldername(name))[1]
);

-- Storage policies for message media
CREATE POLICY "Users can view message media in their conversations" ON storage.objects FOR SELECT USING (
    bucket_id = 'message-media' AND 
    EXISTS (
        SELECT 1 FROM messages m
        JOIN conversations c ON c.id = m.conversation_id
        WHERE m.media_url LIKE '%' || name || '%' AND auth.uid() = ANY(c.participants)
    )
);
CREATE POLICY "Authenticated users can upload message media" ON storage.objects FOR INSERT WITH CHECK (
    bucket_id = 'message-media' AND auth.role() = 'authenticated'
);

-- =============================================
-- INITIAL DATA AND CLEANUP
-- =============================================

-- Create a trigger to automatically create user profile on signup
CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO public.profiles (id, email, display_name, gift_cards, time_credits, created_at)
    VALUES (
        NEW.id,
        NEW.email,
        COALESCE(NEW.raw_user_meta_data->>'display_name', NEW.email),
        0, -- Start with 0 gift cards
        0.0, -- Start with 0 time credits
        NOW()
    );
    RETURN NEW;
END;
$$ LANGUAGE 'plpgsql' SECURITY DEFINER;

CREATE TRIGGER on_auth_user_created
AFTER INSERT ON auth.users
FOR EACH ROW EXECUTE FUNCTION handle_new_user();

-- =============================================
-- COMMENTS FOR DOCUMENTATION
-- =============================================

COMMENT ON TABLE profiles IS 'User profiles with additional metadata beyond auth.users';
COMMENT ON TABLE categories IS 'Predefined categories for listings';
COMMENT ON TABLE listings IS 'Items and services available for bartering/trading';
COMMENT ON TABLE listing_images IS 'Images associated with listings';
COMMENT ON TABLE favorites IS 'User favorite listings';
COMMENT ON TABLE conversations IS 'Chat conversations between users';
COMMENT ON TABLE messages IS 'Messages within conversations';
COMMENT ON TABLE trades IS 'Trade proposals and their status';
COMMENT ON TABLE trade_items IS 'Items involved in trades';
COMMENT ON TABLE ratings IS 'User ratings and reviews';
COMMENT ON TABLE notifications IS 'System notifications for users';
COMMENT ON TABLE time_banking_transactions IS 'Time banking credit transactions (earned/spent)';
COMMENT ON TABLE time_banking_requests IS 'Time banking service requests and offers';
COMMENT ON TABLE reports IS 'User reports for inappropriate content';

-- =============================================
-- PERFORMANCE OPTIMIZATION
-- =============================================

-- Vacuum and analyze tables for optimal performance
VACUUM ANALYZE;

-- Set up automatic vacuum and analyze
ALTER TABLE listings SET (autovacuum_vacuum_scale_factor = 0.1);
ALTER TABLE messages SET (autovacuum_vacuum_scale_factor = 0.1);
ALTER TABLE notifications SET (autovacuum_vacuum_scale_factor = 0.1);

COMMENT ON SCHEMA public IS 'Swopify barter application database schema - optimized for Supabase';

-- =============================================
-- CELEBRITY HUB CONTENT TABLES
-- =============================================

-- FORUM TOPICS TABLE
CREATE TABLE celebrity_forum_topics (
    id SERIAL PRIMARY KEY,
    celebrity_id INTEGER NOT NULL REFERENCES celebrities(id) ON DELETE CASCADE,
    author_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    title VARCHAR(255) NOT NULL,
    content TEXT NOT NULL,
    is_pinned BOOLEAN DEFAULT FALSE,
    is_locked BOOLEAN DEFAULT FALSE,
    view_count INTEGER DEFAULT 0,
    reply_count INTEGER DEFAULT 0,
    last_reply_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    CONSTRAINT valid_view_count CHECK (view_count >= 0),
    CONSTRAINT valid_reply_count CHECK (reply_count >= 0)
);

-- FORUM REPLIES TABLE
CREATE TABLE celebrity_forum_replies (
    id SERIAL PRIMARY KEY,
    topic_id INTEGER NOT NULL REFERENCES celebrity_forum_topics(id) ON DELETE CASCADE,
    author_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    content TEXT NOT NULL,
    parent_reply_id INTEGER REFERENCES celebrity_forum_replies(id) ON DELETE CASCADE,
    is_edited BOOLEAN DEFAULT FALSE,
    edited_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- LIVE VIDEOS TABLE
CREATE TABLE celebrity_live_videos (
    id SERIAL PRIMARY KEY,
    celebrity_id INTEGER NOT NULL REFERENCES celebrities(id) ON DELETE CASCADE,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    video_url TEXT,
    thumbnail_url TEXT,
    duration INTERVAL,
    view_count INTEGER DEFAULT 0,
    like_count INTEGER DEFAULT 0,
    is_live BOOLEAN DEFAULT FALSE,
    scheduled_time TIMESTAMP WITH TIME ZONE,
    start_time TIMESTAMP WITH TIME ZONE,
    end_time TIMESTAMP WITH TIME ZONE,
    stream_key TEXT,
    recording_url TEXT,
    tags TEXT[] DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    CONSTRAINT valid_view_count CHECK (view_count >= 0),
    CONSTRAINT valid_like_count CHECK (like_count >= 0)
);

-- PODCASTS TABLE
CREATE TABLE celebrity_podcasts (
    id SERIAL PRIMARY KEY,
    celebrity_id INTEGER NOT NULL REFERENCES celebrities(id) ON DELETE CASCADE,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    audio_url TEXT NOT NULL,
    thumbnail_url TEXT,
    duration INTERVAL,
    episode_number INTEGER,
    season_number INTEGER DEFAULT 1,
    view_count INTEGER DEFAULT 0,
    like_count INTEGER DEFAULT 0,
    published_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    tags TEXT[] DEFAULT '{}',
    transcript TEXT,
    show_notes TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    CONSTRAINT valid_view_count CHECK (view_count >= 0),
    CONSTRAINT valid_like_count CHECK (like_count >= 0),
    CONSTRAINT valid_episode_number CHECK (episode_number > 0),
    CONSTRAINT valid_season_number CHECK (season_number > 0)
);

-- VIDEO LIKES TABLE
CREATE TABLE celebrity_video_likes (
    id SERIAL PRIMARY KEY,
    video_id INTEGER NOT NULL REFERENCES celebrity_live_videos(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    UNIQUE(video_id, user_id)
);

-- PODCAST LIKES TABLE
CREATE TABLE celebrity_podcast_likes (
    id SERIAL PRIMARY KEY,
    podcast_id INTEGER NOT NULL REFERENCES celebrity_podcasts(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    UNIQUE(podcast_id, user_id)
);

-- =============================================
-- CELEBRITY HUB CONTENT INDEXES
-- =============================================

-- Forum topics indexes
CREATE INDEX idx_forum_topics_celebrity ON celebrity_forum_topics(celebrity_id);
CREATE INDEX idx_forum_topics_author ON celebrity_forum_topics(author_id);
CREATE INDEX idx_forum_topics_pinned ON celebrity_forum_topics(is_pinned) WHERE is_pinned = TRUE;
CREATE INDEX idx_forum_topics_created ON celebrity_forum_topics(created_at DESC);
CREATE INDEX idx_forum_topics_last_reply ON celebrity_forum_topics(last_reply_at DESC);

-- Forum replies indexes
CREATE INDEX idx_forum_replies_topic ON celebrity_forum_replies(topic_id);
CREATE INDEX idx_forum_replies_author ON celebrity_forum_replies(author_id);
CREATE INDEX idx_forum_replies_parent ON celebrity_forum_replies(parent_reply_id);
CREATE INDEX idx_forum_replies_created ON celebrity_forum_replies(created_at DESC);

-- Live videos indexes
CREATE INDEX idx_live_videos_celebrity ON celebrity_live_videos(celebrity_id);
CREATE INDEX idx_live_videos_live ON celebrity_live_videos(is_live) WHERE is_live = TRUE;
CREATE INDEX idx_live_videos_scheduled ON celebrity_live_videos(scheduled_time);
CREATE INDEX idx_live_videos_created ON celebrity_live_videos(created_at DESC);
CREATE INDEX idx_live_videos_view_count ON celebrity_live_videos(view_count DESC);

-- Podcasts indexes
CREATE INDEX idx_podcasts_celebrity ON celebrity_podcasts(celebrity_id);
CREATE INDEX idx_podcasts_published ON celebrity_podcasts(published_at DESC);
CREATE INDEX idx_podcasts_episode ON celebrity_podcasts(celebrity_id, season_number, episode_number);
CREATE INDEX idx_podcasts_view_count ON celebrity_podcasts(view_count DESC);

-- Likes indexes
CREATE INDEX idx_video_likes_video ON celebrity_video_likes(video_id);
CREATE INDEX idx_video_likes_user ON celebrity_video_likes(user_id);
CREATE INDEX idx_podcast_likes_podcast ON celebrity_podcast_likes(podcast_id);
CREATE INDEX idx_podcast_likes_user ON celebrity_podcast_likes(user_id);

-- =============================================
-- CELEBRITY HUB CONTENT TRIGGERS
-- =============================================

-- Updated_at triggers for content tables
CREATE TRIGGER update_forum_topics_updated_at BEFORE UPDATE ON celebrity_forum_topics FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_forum_replies_updated_at BEFORE UPDATE ON celebrity_forum_replies FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_live_videos_updated_at BEFORE UPDATE ON celebrity_live_videos FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_podcasts_updated_at BEFORE UPDATE ON celebrity_podcasts FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Trigger to update reply count and last reply time
CREATE OR REPLACE FUNCTION update_forum_topic_stats()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        UPDATE celebrity_forum_topics
        SET reply_count = reply_count + 1,
            last_reply_at = NEW.created_at,
            updated_at = NOW()
        WHERE id = NEW.topic_id;
        RETURN NEW;
    ELSIF TG_OP = 'DELETE' THEN
        UPDATE celebrity_forum_topics
        SET reply_count = reply_count - 1,
            last_reply_at = (
                SELECT MAX(created_at)
                FROM celebrity_forum_replies
                WHERE topic_id = OLD.topic_id AND id != OLD.id
            ),
            updated_at = NOW()
        WHERE id = OLD.topic_id;
        RETURN OLD;
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE 'plpgsql';

CREATE TRIGGER update_topic_reply_count_on_insert
AFTER INSERT ON celebrity_forum_replies
FOR EACH ROW
EXECUTE FUNCTION update_forum_topic_stats();

CREATE TRIGGER update_topic_reply_count_on_delete
AFTER DELETE ON celebrity_forum_replies
FOR EACH ROW
EXECUTE FUNCTION update_forum_topic_stats();

-- =============================================
-- CELEBRITY HUB CONTENT RLS POLICIES
-- =============================================

-- Enable RLS on content tables
ALTER TABLE celebrity_forum_topics ENABLE ROW LEVEL SECURITY;
ALTER TABLE celebrity_forum_replies ENABLE ROW LEVEL SECURITY;
ALTER TABLE celebrity_live_videos ENABLE ROW LEVEL SECURITY;
ALTER TABLE celebrity_podcasts ENABLE ROW LEVEL SECURITY;
ALTER TABLE celebrity_video_likes ENABLE ROW LEVEL SECURITY;
ALTER TABLE celebrity_podcast_likes ENABLE ROW LEVEL SECURITY;

-- Forum topics policies
CREATE POLICY "Users with hub access can view forum topics" ON celebrity_forum_topics FOR SELECT USING (
    EXISTS (
        SELECT 1 FROM celebrity_followers cf
        WHERE cf.celebrity_id = celebrity_forum_topics.celebrity_id
        AND cf.user_id = auth.uid()
        AND cf.access_granted = true
        AND cf.request_status = 'approved'
        AND NOT cf.is_blocked
    )
);
CREATE POLICY "Users with hub access can create forum topics" ON celebrity_forum_topics FOR INSERT WITH CHECK (
    auth.uid() = author_id AND
    EXISTS (
        SELECT 1 FROM celebrity_followers cf
        WHERE cf.celebrity_id = celebrity_forum_topics.celebrity_id
        AND cf.user_id = auth.uid()
        AND cf.access_granted = true
        AND cf.request_status = 'approved'
        AND NOT cf.is_blocked
    )
);
CREATE POLICY "Authors can update own topics" ON celebrity_forum_topics FOR UPDATE USING (auth.uid() = author_id);
CREATE POLICY "Celebrities can manage topics in their hub" ON celebrity_forum_topics FOR ALL USING (
    EXISTS (
        SELECT 1 FROM celebrities c
        WHERE c.id = celebrity_forum_topics.celebrity_id
        AND c.user_id = auth.uid()
    )
);

-- Forum replies policies
CREATE POLICY "Users with hub access can view forum replies" ON celebrity_forum_replies FOR SELECT USING (
    EXISTS (
        SELECT 1 FROM celebrity_forum_topics cft
        JOIN celebrity_followers cf ON cf.celebrity_id = cft.celebrity_id
        WHERE cft.id = celebrity_forum_replies.topic_id
        AND cf.user_id = auth.uid()
        AND cf.access_granted = true
        AND cf.request_status = 'approved'
        AND NOT cf.is_blocked
    )
);
CREATE POLICY "Users with hub access can create forum replies" ON celebrity_forum_replies FOR INSERT WITH CHECK (
    auth.uid() = author_id AND
    EXISTS (
        SELECT 1 FROM celebrity_forum_topics cft
        JOIN celebrity_followers cf ON cf.celebrity_id = cft.celebrity_id
        WHERE cft.id = celebrity_forum_replies.topic_id
        AND cf.user_id = auth.uid()
        AND cf.access_granted = true
        AND cf.request_status = 'approved'
        AND NOT cf.is_blocked
    )
);
CREATE POLICY "Authors can update own replies" ON celebrity_forum_replies FOR UPDATE USING (auth.uid() = author_id);

-- Live videos policies
CREATE POLICY "Users with hub access can view live videos" ON celebrity_live_videos FOR SELECT USING (
    EXISTS (
        SELECT 1 FROM celebrity_followers cf
        WHERE cf.celebrity_id = celebrity_live_videos.celebrity_id
        AND cf.user_id = auth.uid()
        AND cf.access_granted = true
        AND cf.request_status = 'approved'
        AND NOT cf.is_blocked
    )
);
CREATE POLICY "Celebrities can manage their live videos" ON celebrity_live_videos FOR ALL USING (
    EXISTS (
        SELECT 1 FROM celebrities c
        WHERE c.id = celebrity_live_videos.celebrity_id
        AND c.user_id = auth.uid()
    )
);

-- Podcasts policies
CREATE POLICY "Users with hub access can view podcasts" ON celebrity_podcasts FOR SELECT USING (
    EXISTS (
        SELECT 1 FROM celebrity_followers cf
        WHERE cf.celebrity_id = celebrity_podcasts.celebrity_id
        AND cf.user_id = auth.uid()
        AND cf.access_granted = true
        AND cf.request_status = 'approved'
        AND NOT cf.is_blocked
    )
);
CREATE POLICY "Celebrities can manage their podcasts" ON celebrity_podcasts FOR ALL USING (
    EXISTS (
        SELECT 1 FROM celebrities c
        WHERE c.id = celebrity_podcasts.celebrity_id
        AND c.user_id = auth.uid()
    )
);

-- Likes policies
CREATE POLICY "Users with hub access can view video likes" ON celebrity_video_likes FOR SELECT USING (
    EXISTS (
        SELECT 1 FROM celebrity_live_videos clv
        JOIN celebrity_followers cf ON cf.celebrity_id = clv.celebrity_id
        WHERE clv.id = celebrity_video_likes.video_id
        AND cf.user_id = auth.uid()
        AND cf.access_granted = true
        AND cf.request_status = 'approved'
        AND NOT cf.is_blocked
    )
);
CREATE POLICY "Users with hub access can manage own video likes" ON celebrity_video_likes FOR ALL USING (
    auth.uid() = user_id AND
    EXISTS (
        SELECT 1 FROM celebrity_live_videos clv
        JOIN celebrity_followers cf ON cf.celebrity_id = clv.celebrity_id
        WHERE clv.id = celebrity_video_likes.video_id
        AND cf.user_id = auth.uid()
        AND cf.access_granted = true
        AND cf.request_status = 'approved'
        AND NOT cf.is_blocked
    )
);

CREATE POLICY "Users with hub access can view podcast likes" ON celebrity_podcast_likes FOR SELECT USING (
    EXISTS (
        SELECT 1 FROM celebrity_podcasts cp
        JOIN celebrity_followers cf ON cf.celebrity_id = cp.celebrity_id
        WHERE cp.id = celebrity_podcast_likes.podcast_id
        AND cf.user_id = auth.uid()
        AND cf.access_granted = true
        AND cf.request_status = 'approved'
        AND NOT cf.is_blocked
    )
);
CREATE POLICY "Users with hub access can manage own podcast likes" ON celebrity_podcast_likes FOR ALL USING (
    auth.uid() = user_id AND
    EXISTS (
        SELECT 1 FROM celebrity_podcasts cp
        JOIN celebrity_followers cf ON cf.celebrity_id = cp.celebrity_id
        WHERE cp.id = celebrity_podcast_likes.podcast_id
        AND cf.user_id = auth.uid()
        AND cf.access_granted = true
        AND cf.request_status = 'approved'
        AND NOT cf.is_blocked
    )
);

-- =============================================
-- CELEBRITY HUB COMMENTS SYSTEM
-- =============================================

-- COMMENTS TABLE (for videos and podcasts)
CREATE TABLE celebrity_content_comments (
    id SERIAL PRIMARY KEY,
    content_type VARCHAR(50) NOT NULL, -- 'video', 'podcast'
    content_id INTEGER NOT NULL, -- video_id or podcast_id
    celebrity_id INTEGER NOT NULL REFERENCES celebrities(id) ON DELETE CASCADE,
    author_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    content TEXT NOT NULL,
    parent_comment_id INTEGER REFERENCES celebrity_content_comments(id) ON DELETE CASCADE,
    is_edited BOOLEAN DEFAULT FALSE,
    edited_at TIMESTAMP WITH TIME ZONE,
    likes_count INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    CONSTRAINT valid_content_type CHECK (content_type IN ('video', 'podcast')),
    CONSTRAINT valid_likes_count CHECK (likes_count >= 0)
);

-- COMMENT LIKES TABLE
CREATE TABLE celebrity_comment_likes (
    id SERIAL PRIMARY KEY,
    comment_id INTEGER NOT NULL REFERENCES celebrity_content_comments(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    UNIQUE(comment_id, user_id)
);

-- =============================================
-- CELEBRITY HUB COMMENTS INDEXES
-- =============================================

-- Comments indexes
CREATE INDEX idx_content_comments_content_type ON celebrity_content_comments(content_type);
CREATE INDEX idx_content_comments_content_id ON celebrity_content_comments(content_id);
CREATE INDEX idx_content_comments_celebrity ON celebrity_content_comments(celebrity_id);
CREATE INDEX idx_content_comments_author ON celebrity_content_comments(author_id);
CREATE INDEX idx_content_comments_parent ON celebrity_content_comments(parent_comment_id);
CREATE INDEX idx_content_comments_created ON celebrity_content_comments(created_at DESC);

-- Comment likes indexes
CREATE INDEX idx_comment_likes_comment ON celebrity_comment_likes(comment_id);
CREATE INDEX idx_comment_likes_user ON celebrity_comment_likes(user_id);

-- =============================================
-- CELEBRITY HUB COMMENTS TRIGGERS
-- =============================================

-- Updated_at triggers for comments
CREATE TRIGGER update_content_comments_updated_at BEFORE UPDATE ON celebrity_content_comments FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- =============================================
-- CELEBRITY HUB COMMENTS RLS POLICIES
-- =============================================

-- Enable RLS on comment tables
ALTER TABLE celebrity_content_comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE celebrity_comment_likes ENABLE ROW LEVEL SECURITY;

-- Comments policies
CREATE POLICY "Users with hub access can view comments" ON celebrity_content_comments FOR SELECT USING (
    EXISTS (
        SELECT 1 FROM celebrity_followers cf
        WHERE cf.celebrity_id = celebrity_content_comments.celebrity_id
        AND cf.user_id = auth.uid()
        AND cf.access_granted = true
        AND cf.request_status = 'approved'
        AND NOT cf.is_blocked
    )
);
CREATE POLICY "Users with hub access can create comments" ON celebrity_content_comments FOR INSERT WITH CHECK (
    auth.uid() = author_id AND
    EXISTS (
        SELECT 1 FROM celebrity_followers cf
        WHERE cf.celebrity_id = celebrity_content_comments.celebrity_id
        AND cf.user_id = auth.uid()
        AND cf.access_granted = true
        AND cf.request_status = 'approved'
        AND NOT cf.is_blocked
    )
);
CREATE POLICY "Authors can update own comments" ON celebrity_content_comments FOR UPDATE USING (auth.uid() = author_id);

-- Comment likes policies
CREATE POLICY "Users with hub access can view comment likes" ON celebrity_comment_likes FOR SELECT USING (
    EXISTS (
        SELECT 1 FROM celebrity_content_comments ccc
        JOIN celebrity_followers cf ON cf.celebrity_id = ccc.celebrity_id
        WHERE ccc.id = celebrity_comment_likes.comment_id
        AND cf.user_id = auth.uid()
        AND cf.access_granted = true
        AND cf.request_status = 'approved'
        AND NOT cf.is_blocked
    )
);
CREATE POLICY "Users with hub access can manage own comment likes" ON celebrity_comment_likes FOR ALL USING (
    auth.uid() = user_id AND
    EXISTS (
        SELECT 1 FROM celebrity_content_comments ccc
        JOIN celebrity_followers cf ON cf.celebrity_id = ccc.celebrity_id
        WHERE ccc.id = celebrity_comment_likes.comment_id
        AND cf.user_id = auth.uid()
        AND cf.access_granted = true
        AND cf.request_status = 'approved'
        AND NOT cf.is_blocked
    )
);

-- =============================================
-- CELEBRITY HUB COMMENTS FUNCTIONS
-- =============================================

-- Function to toggle comment like
CREATE OR REPLACE FUNCTION toggle_comment_like(comment_id_param INTEGER, user_id_param UUID)
RETURNS BOOLEAN AS $$
DECLARE
    liked BOOLEAN := FALSE;
BEGIN
    -- Check if like exists
    SELECT EXISTS(
        SELECT 1 FROM celebrity_comment_likes
        WHERE comment_id = comment_id_param AND user_id = user_id_param
    ) INTO liked;

    IF liked THEN
        -- Remove like
        DELETE FROM celebrity_comment_likes
        WHERE comment_id = comment_id_param AND user_id = user_id_param;

        UPDATE celebrity_content_comments
        SET likes_count = likes_count - 1,
            updated_at = NOW()
        WHERE id = comment_id_param;

        RETURN FALSE;
    ELSE
        -- Add like
        INSERT INTO celebrity_comment_likes (comment_id, user_id)
        VALUES (comment_id_param, user_id_param);

        UPDATE celebrity_content_comments
        SET likes_count = likes_count + 1,
            updated_at = NOW()
        WHERE id = comment_id_param;

        RETURN TRUE;
    END IF;
END;
$$ LANGUAGE 'plpgsql' SECURITY DEFINER;

-- =============================================
-- CELEBRITY HUB CONTENT FUNCTIONS
-- =============================================

-- Function to increment video view count
CREATE OR REPLACE FUNCTION increment_video_view_count(video_id_param INTEGER)
RETURNS VOID AS $$
BEGIN
    UPDATE celebrity_live_videos
    SET view_count = view_count + 1,
        updated_at = NOW()
    WHERE id = video_id_param;
END;
$$ LANGUAGE 'plpgsql' SECURITY DEFINER;

-- Function to increment podcast view count
CREATE OR REPLACE FUNCTION increment_podcast_view_count(podcast_id_param INTEGER)
RETURNS VOID AS $$
BEGIN
    UPDATE celebrity_podcasts
    SET view_count = view_count + 1,
        updated_at = NOW()
    WHERE id = podcast_id_param;
END;
$$ LANGUAGE 'plpgsql' SECURITY DEFINER;

-- Function to increment forum topic view count
CREATE OR REPLACE FUNCTION increment_forum_topic_view_count(topic_id_param INTEGER)
RETURNS VOID AS $$
BEGIN
    UPDATE celebrity_forum_topics
    SET view_count = view_count + 1,
        updated_at = NOW()
    WHERE id = topic_id_param;
END;
$$ LANGUAGE 'plpgsql' SECURITY DEFINER;

-- Function to toggle video like
CREATE OR REPLACE FUNCTION toggle_video_like(video_id_param INTEGER, user_id_param UUID)
RETURNS BOOLEAN AS $$
DECLARE
    liked BOOLEAN := FALSE;
BEGIN
    -- Check if like exists
    SELECT EXISTS(
        SELECT 1 FROM celebrity_video_likes
        WHERE video_id = video_id_param AND user_id = user_id_param
    ) INTO liked;

    IF liked THEN
        -- Remove like
        DELETE FROM celebrity_video_likes
        WHERE video_id = video_id_param AND user_id = user_id_param;

        UPDATE celebrity_live_videos
        SET like_count = like_count - 1,
            updated_at = NOW()
        WHERE id = video_id_param;

        RETURN FALSE;
    ELSE
        -- Add like
        INSERT INTO celebrity_video_likes (video_id, user_id)
        VALUES (video_id_param, user_id_param);

        UPDATE celebrity_live_videos
        SET like_count = like_count + 1,
            updated_at = NOW()
        WHERE id = video_id_param;

        RETURN TRUE;
    END IF;
END;
$$ LANGUAGE 'plpgsql' SECURITY DEFINER;

-- Function to toggle podcast like
CREATE OR REPLACE FUNCTION toggle_podcast_like(podcast_id_param INTEGER, user_id_param UUID)
RETURNS BOOLEAN AS $$
DECLARE
    liked BOOLEAN := FALSE;
BEGIN
    -- Check if like exists
    SELECT EXISTS(
        SELECT 1 FROM celebrity_podcast_likes
        WHERE podcast_id = podcast_id_param AND user_id = user_id_param
    ) INTO liked;

    IF liked THEN
        -- Remove like
        DELETE FROM celebrity_podcast_likes
        WHERE podcast_id = podcast_id_param AND user_id = user_id_param;

        UPDATE celebrity_podcasts
        SET like_count = like_count - 1,
            updated_at = NOW()
        WHERE id = podcast_id_param;

        RETURN FALSE;
    ELSE
        -- Add like
        INSERT INTO celebrity_podcast_likes (podcast_id, user_id)
        VALUES (podcast_id_param, user_id_param);

        UPDATE celebrity_podcasts
        SET like_count = like_count + 1,
            updated_at = NOW()
        WHERE id = podcast_id_param;

        RETURN TRUE;
    END IF;
END;
$$ LANGUAGE 'plpgsql' SECURITY DEFINER;

-- =============================================
-- CELEBRITY HUB CONTENT INITIAL DATA
-- =============================================

-- Sample forum topics (will be populated by celebrities)
-- INSERT INTO celebrity_forum_topics (celebrity_id, author_id, title, content) VALUES
-- (1, 'sample-user-uuid', 'Welcome to my hub!', 'Thanks for following! Let''s connect and share ideas.');

-- Sample live videos (will be populated by celebrities)
-- INSERT INTO celebrity_live_videos (celebrity_id, title, description, video_url, thumbnail_url, duration) VALUES
-- (1, 'Behind the Scenes', 'Exclusive behind the scenes content', 'https://example.com/video1.mp4', 'https://example.com/thumb1.jpg', '00:15:30');

-- Sample podcasts (will be populated by celebrities)
-- INSERT INTO celebrity_podcasts (celebrity_id, title, description, audio_url, duration, episode_number) VALUES
-- (1, 'Episode 1: My Journey', 'Sharing my personal story', 'https://example.com/podcast1.mp3', '00:45:00', 1);

-- =============================================
-- CELEBRITY HUB TABLES
-- =============================================

-- CELEBRITIES TABLE
CREATE TABLE celebrities (
    id SERIAL PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    stage_name VARCHAR(100) NOT NULL,
    bio TEXT,
    profile_image_url TEXT,
    verified BOOLEAN DEFAULT FALSE,
    follower_count INTEGER DEFAULT 0,
    total_giveaways INTEGER DEFAULT 0,
    social_links JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    UNIQUE(user_id),
    CONSTRAINT valid_follower_count CHECK (follower_count >= 0),
    CONSTRAINT valid_total_giveaways CHECK (total_giveaways >= 0)
);

-- CELEBRITY GIVEAWAYS TABLE
CREATE TABLE celebrity_giveaways (
    id SERIAL PRIMARY KEY,
    celebrity_id INTEGER NOT NULL REFERENCES celebrities(id) ON DELETE CASCADE,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    prize_description TEXT NOT NULL,
    prize_value DECIMAL(10,2),
    currency VARCHAR(3) DEFAULT 'NGN',
    max_participants INTEGER,
    current_participants INTEGER DEFAULT 0,
    start_time TIMESTAMP WITH TIME ZONE NOT NULL,
    end_time TIMESTAMP WITH TIME ZONE NOT NULL,
    status VARCHAR(50) DEFAULT 'upcoming', -- 'upcoming', 'live', 'ended', 'cancelled'
    rules TEXT,
    eligibility_criteria JSONB,
    winner_selection_method VARCHAR(50) DEFAULT 'random', -- 'random', 'engagement', 'manual'
    live_session_id INTEGER REFERENCES live_sessions(id),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    CONSTRAINT valid_status CHECK (status IN ('upcoming', 'live', 'ended', 'cancelled')),
    CONSTRAINT valid_winner_selection CHECK (winner_selection_method IN ('random', 'engagement', 'manual')),
    CONSTRAINT valid_times CHECK (end_time > start_time),
    CONSTRAINT valid_participants CHECK (current_participants >= 0 AND (max_participants IS NULL OR current_participants <= max_participants))
);

-- GIVEAWAY PARTICIPANTS TABLE
CREATE TABLE giveaway_participants (
    id SERIAL PRIMARY KEY,
    giveaway_id INTEGER NOT NULL REFERENCES celebrity_giveaways(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    joined_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    engagement_score INTEGER DEFAULT 0,
    is_winner BOOLEAN DEFAULT FALSE,

    UNIQUE(giveaway_id, user_id),
    CONSTRAINT valid_engagement_score CHECK (engagement_score >= 0)
);

-- LIVE SESSIONS TABLE
CREATE TABLE live_sessions (
    id SERIAL PRIMARY KEY,
    celebrity_id INTEGER NOT NULL REFERENCES celebrities(id) ON DELETE CASCADE,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    stream_url TEXT,
    stream_key TEXT,
    status VARCHAR(50) DEFAULT 'scheduled', -- 'scheduled', 'live', 'ended'
    viewer_count INTEGER DEFAULT 0,
    start_time TIMESTAMP WITH TIME ZONE,
    end_time TIMESTAMP WITH TIME ZONE,
    chat_enabled BOOLEAN DEFAULT TRUE,
    recording_url TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    CONSTRAINT valid_session_status CHECK (status IN ('scheduled', 'live', 'ended')),
    CONSTRAINT valid_viewer_count CHECK (viewer_count >= 0)
);

-- GIVEAWAY WINNERS TABLE
CREATE TABLE giveaway_winners (
    id SERIAL PRIMARY KEY,
    giveaway_id INTEGER NOT NULL REFERENCES celebrity_giveaways(id) ON DELETE CASCADE,
    winner_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    prize_claimed BOOLEAN DEFAULT FALSE,
    claimed_at TIMESTAMP WITH TIME ZONE,
    delivery_address JSONB,
    contact_info JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    UNIQUE(giveaway_id)
);

-- =============================================
-- CELEBRITY HUB INDEXES
-- =============================================

-- Celebrities indexes
CREATE INDEX idx_celebrities_user ON celebrities(user_id);
CREATE INDEX idx_celebrities_verified ON celebrities(verified);
CREATE INDEX idx_celebrities_follower_count ON celebrities(follower_count DESC);
CREATE INDEX idx_celebrities_created ON celebrities(created_at DESC);

-- Celebrity giveaways indexes
CREATE INDEX idx_celebrity_giveaways_celebrity ON celebrity_giveaways(celebrity_id);
CREATE INDEX idx_celebrity_giveaways_status ON celebrity_giveaways(status);
CREATE INDEX idx_celebrity_giveaways_start_time ON celebrity_giveaways(start_time);
CREATE INDEX idx_celebrity_giveaways_end_time ON celebrity_giveaways(end_time);
CREATE INDEX idx_celebrity_giveaways_live_session ON celebrity_giveaways(live_session_id);

-- Giveaway participants indexes
CREATE INDEX idx_giveaway_participants_giveaway ON giveaway_participants(giveaway_id);
CREATE INDEX idx_giveaway_participants_user ON giveaway_participants(user_id);
CREATE INDEX idx_giveaway_participants_winner ON giveaway_participants(is_winner);

-- Live sessions indexes
CREATE INDEX idx_live_sessions_giveaway ON live_sessions(giveaway_id);
CREATE INDEX idx_live_sessions_celebrity ON live_sessions(celebrity_id);
CREATE INDEX idx_live_sessions_status ON live_sessions(status);
CREATE INDEX idx_live_sessions_start_time ON live_sessions(start_time);

-- Giveaway winners indexes
CREATE INDEX idx_giveaway_winners_giveaway ON giveaway_winners(giveaway_id);
CREATE INDEX idx_giveaway_winners_winner ON giveaway_winners(winner_id);
CREATE INDEX idx_giveaway_winners_claimed ON giveaway_winners(prize_claimed);

-- =============================================
-- CELEBRITY HUB TRIGGERS
-- =============================================

-- Updated_at triggers for celebrity tables
CREATE TRIGGER update_celebrities_updated_at BEFORE UPDATE ON celebrities FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_celebrity_giveaways_updated_at BEFORE UPDATE ON celebrity_giveaways FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_live_sessions_updated_at BEFORE UPDATE ON live_sessions FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Trigger to update participant count
CREATE OR REPLACE FUNCTION update_giveaway_participant_count()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        UPDATE celebrity_giveaways
        SET current_participants = current_participants + 1,
            updated_at = NOW()
        WHERE id = NEW.giveaway_id;
        RETURN NEW;
    ELSIF TG_OP = 'DELETE' THEN
        UPDATE celebrity_giveaways
        SET current_participants = current_participants - 1,
            updated_at = NOW()
        WHERE id = OLD.giveaway_id;
        RETURN OLD;
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE 'plpgsql';

CREATE TRIGGER update_participant_count_on_insert
AFTER INSERT ON giveaway_participants
FOR EACH ROW
EXECUTE FUNCTION update_giveaway_participant_count();

CREATE TRIGGER update_participant_count_on_delete
AFTER DELETE ON giveaway_participants
FOR EACH ROW
EXECUTE FUNCTION update_giveaway_participant_count();

-- =============================================
-- CELEBRITY HUB RLS POLICIES
-- =============================================

-- Enable RLS on celebrity tables
ALTER TABLE celebrities ENABLE ROW LEVEL SECURITY;
ALTER TABLE celebrity_giveaways ENABLE ROW LEVEL SECURITY;
ALTER TABLE giveaway_participants ENABLE ROW LEVEL SECURITY;
ALTER TABLE live_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE giveaway_winners ENABLE ROW LEVEL SECURITY;

-- Celebrities policies
CREATE POLICY "Anyone can view celebrities" ON celebrities FOR SELECT USING (true);
CREATE POLICY "Users can update own celebrity profile" ON celebrities FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "Users can create celebrity profile" ON celebrities FOR INSERT WITH CHECK (auth.uid() = user_id);

-- Celebrity giveaways policies
CREATE POLICY "Anyone can view giveaways" ON celebrity_giveaways FOR SELECT USING (true);
CREATE POLICY "Celebrities can manage own giveaways" ON celebrity_giveaways FOR ALL USING (
    EXISTS (SELECT 1 FROM celebrities WHERE celebrities.id = celebrity_giveaways.celebrity_id AND celebrities.user_id = auth.uid())
);

-- Giveaway participants policies
CREATE POLICY "Users can view participants in their giveaways" ON giveaway_participants FOR SELECT USING (
    EXISTS (SELECT 1 FROM celebrity_giveaways cg JOIN celebrities c ON c.id = cg.celebrity_id WHERE cg.id = giveaway_participants.giveaway_id AND c.user_id = auth.uid())
);
CREATE POLICY "Users can manage own participation" ON giveaway_participants FOR ALL USING (auth.uid() = user_id);

-- Live sessions policies
CREATE POLICY "Anyone can view live sessions" ON live_sessions FOR SELECT USING (true);
CREATE POLICY "Celebrities can manage own live sessions" ON live_sessions FOR ALL USING (
    EXISTS (SELECT 1 FROM celebrities WHERE celebrities.id = live_sessions.celebrity_id AND celebrities.user_id = auth.uid())
);

-- Giveaway winners policies
CREATE POLICY "Winners and celebrities can view winner info" ON giveaway_winners FOR SELECT USING (
    auth.uid() = winner_id OR
    EXISTS (SELECT 1 FROM celebrity_giveaways cg JOIN celebrities c ON c.id = cg.celebrity_id WHERE cg.id = giveaway_winners.giveaway_id AND c.user_id = auth.uid())
);
CREATE POLICY "System can create winners" ON giveaway_winners FOR INSERT WITH CHECK (true);
CREATE POLICY "Winners can update claim status" ON giveaway_winners FOR UPDATE USING (auth.uid() = winner_id);

-- =============================================
-- CELEBRITY HUB FUNCTIONS
-- =============================================

-- Function to select giveaway winner randomly
CREATE OR REPLACE FUNCTION select_giveaway_winner(giveaway_id_param INTEGER)
RETURNS UUID AS $$
DECLARE
    winner_user_id UUID;
BEGIN
    -- Select random participant
    SELECT user_id INTO winner_user_id
    FROM giveaway_participants
    WHERE giveaway_id = giveaway_id_param
    ORDER BY RANDOM()
    LIMIT 1;

    IF winner_user_id IS NOT NULL THEN
        -- Mark as winner
        UPDATE giveaway_participants
        SET is_winner = TRUE
        WHERE giveaway_id = giveaway_id_param AND user_id = winner_user_id;

        -- Insert into winners table
        INSERT INTO giveaway_winners (giveaway_id, winner_id)
        VALUES (giveaway_id_param, winner_user_id);

        -- Update giveaway status
        UPDATE celebrity_giveaways
        SET status = 'ended',
            updated_at = NOW()
        WHERE id = giveaway_id_param;
    END IF;

    RETURN winner_user_id;
END;
$$ LANGUAGE 'plpgsql' SECURITY DEFINER;

-- Function to check if user can participate in giveaway
CREATE OR REPLACE FUNCTION can_participate_in_giveaway(user_id_param UUID, giveaway_id_param INTEGER)
RETURNS BOOLEAN AS $$
DECLARE
    giveaway_record RECORD;
    participant_count INTEGER;
BEGIN
    -- Get giveaway details
    SELECT * INTO giveaway_record
    FROM celebrity_giveaways
    WHERE id = giveaway_id_param;

    IF NOT FOUND THEN
        RETURN FALSE;
    END IF;

    -- Check if giveaway is active
    IF giveaway_record.status NOT IN ('upcoming', 'live') THEN
        RETURN FALSE;
    END IF;

    -- Check participant limit
    IF giveaway_record.max_participants IS NOT NULL THEN
        SELECT COUNT(*) INTO participant_count
        FROM giveaway_participants
        WHERE giveaway_id = giveaway_id_param;

        IF participant_count >= giveaway_record.max_participants THEN
            RETURN FALSE;
        END IF;
    END IF;

    -- Check if user already participates
    IF EXISTS (SELECT 1 FROM giveaway_participants WHERE giveaway_id = giveaway_id_param AND user_id = user_id_param) THEN
        RETURN FALSE;
    END IF;

    RETURN TRUE;
END;
$$ LANGUAGE 'plpgsql' SECURITY DEFINER;

-- =============================================
-- CELEBRITY HUB INITIAL DATA
-- =============================================

-- Insert sample celebrity (this would be done through the app)
-- INSERT INTO celebrities (user_id, stage_name, bio, verified) VALUES
-- ('sample-uuid', 'Sample Celebrity', 'Exciting celebrity bio', TRUE);

-- CELEBRITY FOLLOWERS TABLE (for premium hub access)
CREATE TABLE celebrity_followers (
    id SERIAL PRIMARY KEY,
    celebrity_id INTEGER NOT NULL REFERENCES celebrities(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    access_granted BOOLEAN DEFAULT FALSE,
    request_status VARCHAR(50) DEFAULT 'pending', -- 'pending', 'approved', 'rejected', 'blocked'
    requested_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    approved_at TIMESTAMP WITH TIME ZONE,
    last_accessed TIMESTAMP WITH TIME ZONE,
    access_count INTEGER DEFAULT 0,
    engagement_score INTEGER DEFAULT 0,
    is_blocked BOOLEAN DEFAULT FALSE,
    block_reason TEXT,
    blocked_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),

    UNIQUE(celebrity_id, user_id),
    CONSTRAINT valid_request_status CHECK (request_status IN ('pending', 'approved', 'rejected', 'blocked')),
    CONSTRAINT valid_access_count CHECK (access_count >= 0),
    CONSTRAINT valid_engagement_score CHECK (engagement_score >= 0)
);

-- CELEBRITY HUB ACCESS LOGS TABLE (for security monitoring)
CREATE TABLE celebrity_hub_access_logs (
    id SERIAL PRIMARY KEY,
    celebrity_id INTEGER REFERENCES celebrities(id) ON DELETE SET NULL,
    user_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
    action VARCHAR(100) NOT NULL, -- 'view', 'join_request', 'access_granted', 'access_denied', 'blocked'
    ip_address INET,
    user_agent TEXT,
    metadata JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Indexes for celebrity followers
CREATE INDEX idx_celebrity_followers_celebrity ON celebrity_followers(celebrity_id);
CREATE INDEX idx_celebrity_followers_user ON celebrity_followers(user_id);
CREATE INDEX idx_celebrity_followers_status ON celebrity_followers(request_status);
CREATE INDEX idx_celebrity_followers_access_granted ON celebrity_followers(access_granted);

-- Indexes for access logs
CREATE INDEX idx_access_logs_celebrity ON celebrity_hub_access_logs(celebrity_id);
CREATE INDEX idx_access_logs_user ON celebrity_hub_access_logs(user_id);
CREATE INDEX idx_access_logs_action ON celebrity_hub_access_logs(action);
CREATE INDEX idx_access_logs_created ON celebrity_hub_access_logs(created_at DESC);

-- Triggers for celebrity followers
CREATE TRIGGER update_celebrity_followers_updated_at BEFORE UPDATE ON celebrity_followers FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- RLS policies for celebrity followers
ALTER TABLE celebrity_followers ENABLE ROW LEVEL SECURITY;
ALTER TABLE celebrity_hub_access_logs ENABLE ROW LEVEL SECURITY;

-- Celebrity followers policies
CREATE POLICY "Users can view their own follower relationships" ON celebrity_followers FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Celebrities can view their followers" ON celebrity_followers FOR SELECT USING (
    EXISTS (SELECT 1 FROM celebrities WHERE celebrities.id = celebrity_followers.celebrity_id AND celebrities.user_id = auth.uid())
);
CREATE POLICY "Users can create follow requests" ON celebrity_followers FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Users can update their own requests" ON celebrity_followers FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "Celebrities can approve/reject follow requests" ON celebrity_followers FOR UPDATE USING (
    EXISTS (SELECT 1 FROM celebrities WHERE celebrities.id = celebrity_followers.celebrity_id AND celebrities.user_id = auth.uid())
);

-- Access logs policies (system only)
CREATE POLICY "System can create access logs" ON celebrity_hub_access_logs FOR INSERT WITH CHECK (true);
CREATE POLICY "Celebrities can view their access logs" ON celebrity_hub_access_logs FOR SELECT USING (
    EXISTS (SELECT 1 FROM celebrities WHERE celebrities.id = celebrity_hub_access_logs.celebrity_id AND celebrities.user_id = auth.uid())
);

-- Functions for celebrity hub access control
CREATE OR REPLACE FUNCTION request_celebrity_hub_access(celebrity_id_param INTEGER, user_id_param UUID)
RETURNS JSONB AS $$
DECLARE
    user_premium BOOLEAN;
    existing_request RECORD;
    result JSONB;
BEGIN
    -- Check if user is premium
    SELECT is_premium INTO user_premium
    FROM profiles
    WHERE id = user_id_param;

    IF NOT user_premium THEN
        RETURN jsonb_build_object('success', false, 'error', 'Premium membership required');
    END IF;

    -- Check for existing request
    SELECT * INTO existing_request
    FROM celebrity_followers
    WHERE celebrity_id = celebrity_id_param AND user_id = user_id_param;

    IF existing_request.id IS NOT NULL THEN
        IF existing_request.request_status = 'approved' THEN
            RETURN jsonb_build_object('success', true, 'message', 'Already have access');
        ELSIF existing_request.request_status = 'pending' THEN
            RETURN jsonb_build_object('success', false, 'error', 'Request already pending');
        ELSIF existing_request.request_status = 'blocked' THEN
            RETURN jsonb_build_object('success', false, 'error', 'Access blocked');
        END IF;
    END IF;

    -- Create new request
    INSERT INTO celebrity_followers (celebrity_id, user_id, request_status)
    VALUES (celebrity_id_param, user_id_param, 'pending');

    -- Log the request
    INSERT INTO celebrity_hub_access_logs (celebrity_id, user_id, action, metadata)
    VALUES (celebrity_id_param, user_id_param, 'join_request', jsonb_build_object('request_type', 'premium_access'));

    RETURN jsonb_build_object('success', true, 'message', 'Access request submitted');
END;
$$ LANGUAGE 'plpgsql' SECURITY DEFINER;

CREATE OR REPLACE FUNCTION approve_celebrity_hub_access(celebrity_id_param INTEGER, user_id_param UUID, approved BOOLEAN DEFAULT TRUE)
RETURNS JSONB AS $$
DECLARE
    celebrity_user_id UUID;
    result JSONB;
BEGIN
    -- Verify caller owns the celebrity
    SELECT user_id INTO celebrity_user_id
    FROM celebrities
    WHERE id = celebrity_id_param;

    IF celebrity_user_id != auth.uid() THEN
        RETURN jsonb_build_object('success', false, 'error', 'Unauthorized');
    END IF;

    -- Update the request
    UPDATE celebrity_followers
    SET request_status = CASE WHEN approved THEN 'approved' ELSE 'rejected' END,
        access_granted = approved,
        approved_at = CASE WHEN approved THEN NOW() ELSE NULL END,
        updated_at = NOW()
    WHERE celebrity_id = celebrity_id_param AND user_id = user_id_param;

    -- Log the action
    INSERT INTO celebrity_hub_access_logs (celebrity_id, user_id, action, metadata)
    VALUES (celebrity_id_param, user_id_param,
            CASE WHEN approved THEN 'access_granted' ELSE 'access_denied' END,
            jsonb_build_object('approved_by', auth.uid()));

    RETURN jsonb_build_object('success', true, 'action', CASE WHEN approved THEN 'approved' ELSE 'rejected' END);
END;
$$ LANGUAGE 'plpgsql' SECURITY DEFINER;

CREATE OR REPLACE FUNCTION check_celebrity_hub_access(celebrity_id_param INTEGER, user_id_param UUID)
RETURNS BOOLEAN AS $$
DECLARE
    has_access BOOLEAN := FALSE;
    user_premium BOOLEAN;
BEGIN
    -- Check if user is premium
    SELECT is_premium INTO user_premium
    FROM profiles
    WHERE id = user_id_param;

    IF NOT user_premium THEN
        RETURN FALSE;
    END IF;

    -- Check if user has approved access
    SELECT access_granted INTO has_access
    FROM celebrity_followers
    WHERE celebrity_id = celebrity_id_param AND user_id = user_id_param
    AND request_status = 'approved' AND NOT is_blocked;

    RETURN COALESCE(has_access, FALSE);
END;
$$ LANGUAGE 'plpgsql' SECURITY DEFINER;

CREATE OR REPLACE FUNCTION log_celebrity_hub_access(celebrity_id_param INTEGER, user_id_param UUID, action_param VARCHAR)
RETURNS VOID AS $$
BEGIN
    INSERT INTO celebrity_hub_access_logs (celebrity_id, user_id, action)
    VALUES (celebrity_id_param, user_id_param, action_param);

    -- Update access count if viewing
    IF action_param = 'view' THEN
        UPDATE celebrity_followers
        SET access_count = access_count + 1,
            last_accessed = NOW(),
            updated_at = NOW()
        WHERE celebrity_id = celebrity_id_param AND user_id = user_id_param;
    END IF;
END;
$$ LANGUAGE 'plpgsql' SECURITY DEFINER;

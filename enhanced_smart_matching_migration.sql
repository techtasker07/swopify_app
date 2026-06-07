-- =============================================
-- Enhanced Smart Matching Migration
-- Optimizes the preferred_items column and adds indexes for better performance
-- =============================================

-- Ensure preferred_items column exists and has proper default
DO $$ 
BEGIN
    -- Check if preferred_items column exists, if not add it
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'listings' AND column_name = 'preferred_items'
    ) THEN
        ALTER TABLE listings ADD COLUMN preferred_items TEXT[] DEFAULT '{}';
        COMMENT ON COLUMN listings.preferred_items IS 'What the user wants in exchange - used for smart matching';
    END IF;
END $$;

-- Add GIN index for preferred_items array for faster searching
CREATE INDEX IF NOT EXISTS idx_listings_preferred_items_gin 
ON listings USING gin(preferred_items);

-- Add composite index for smart matching queries
CREATE INDEX IF NOT EXISTS idx_listings_smart_matching 
ON listings(is_available, seller_id, category, created_at DESC) 
WHERE is_available = true;

-- Add index for location-based smart matching
CREATE INDEX IF NOT EXISTS idx_listings_location_smart_matching 
ON listings(location, is_available, created_at DESC) 
WHERE is_available = true;

-- Add full-text search index for title and description (used in smart matching)
CREATE INDEX IF NOT EXISTS idx_listings_fulltext_smart_matching 
ON listings USING gin(to_tsvector('english', title || ' ' || description));

-- Add index for tags array
CREATE INDEX IF NOT EXISTS idx_listings_tags_gin 
ON listings USING gin(tags);

-- Function to analyze preferred items for a user (for debugging/analytics)
CREATE OR REPLACE FUNCTION analyze_user_preferences(user_id_param UUID)
RETURNS TABLE(
    total_listings INTEGER,
    listings_with_preferences INTEGER,
    unique_preferences TEXT[],
    preference_frequency JSONB
) AS $$
DECLARE
    all_preferences TEXT[];
    pref_freq JSONB := '{}';
    pref TEXT;
BEGIN
    -- Get all preferred items for the user
    SELECT array_agg(DISTINCT unnest(preferred_items))
    INTO all_preferences
    FROM listings 
    WHERE seller_id = user_id_param 
    AND preferred_items IS NOT NULL 
    AND array_length(preferred_items, 1) > 0;

    -- Count frequency of each preference
    FOR pref IN 
        SELECT unnest(preferred_items) as preference
        FROM listings 
        WHERE seller_id = user_id_param 
        AND preferred_items IS NOT NULL
    LOOP
        pref_freq := jsonb_set(
            pref_freq, 
            ARRAY[pref], 
            to_jsonb(COALESCE((pref_freq->>pref)::INTEGER, 0) + 1)
        );
    END LOOP;

    RETURN QUERY
    SELECT 
        (SELECT COUNT(*)::INTEGER FROM listings WHERE seller_id = user_id_param) as total_listings,
        (SELECT COUNT(*)::INTEGER FROM listings WHERE seller_id = user_id_param AND array_length(preferred_items, 1) > 0) as listings_with_preferences,
        COALESCE(all_preferences, '{}') as unique_preferences,
        pref_freq as preference_frequency;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Function to get smart match candidates for a user
CREATE OR REPLACE FUNCTION get_smart_match_candidates(
    user_id_param UUID,
    user_state_param TEXT DEFAULT NULL,
    limit_param INTEGER DEFAULT 50
)
RETURNS TABLE(
    listing_id INTEGER,
    title TEXT,
    description TEXT,
    category TEXT,
    preferred_items TEXT[],
    tags TEXT[],
    seller_state TEXT,
    created_at TIMESTAMP WITH TIME ZONE,
    has_images BOOLEAN
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        l.id as listing_id,
        l.title,
        l.description,
        l.category,
        l.preferred_items,
        l.tags,
        p.state as seller_state,
        l.created_at,
        (SELECT COUNT(*) > 0 FROM listing_images li WHERE li.listing_id = l.id) as has_images
    FROM listings l
    JOIN profiles p ON l.seller_id = p.id
    WHERE l.is_available = true
    AND l.seller_id != user_id_param
    AND (user_state_param IS NULL OR p.state = user_state_param)
    ORDER BY l.created_at DESC
    LIMIT limit_param;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Function to extract keywords from text (simplified version)
CREATE OR REPLACE FUNCTION extract_keywords(input_text TEXT)
RETURNS TEXT[] AS $$
DECLARE
    stop_words TEXT[] := ARRAY['the', 'a', 'an', 'and', 'or', 'but', 'in', 'on', 'at', 'to', 'for', 'of', 'with', 'by', 'is', 'are', 'was', 'were', 'be', 'been', 'have', 'has', 'had', 'do', 'does', 'did', 'will', 'would', 'could', 'should', 'i', 'you', 'he', 'she', 'it', 'we', 'they'];
    words TEXT[];
    clean_words TEXT[] := '{}';
    word TEXT;
BEGIN
    -- Convert to lowercase and split into words
    words := string_to_array(lower(regexp_replace(input_text, '[^\w\s]', ' ', 'g')), ' ');
    
    -- Filter out stop words and short words
    FOREACH word IN ARRAY words
    LOOP
        IF length(word) > 2 AND NOT (word = ANY(stop_words)) THEN
            clean_words := array_append(clean_words, word);
        END IF;
    END LOOP;
    
    RETURN clean_words;
END;
$$ LANGUAGE plpgsql IMMUTABLE;

-- Function to calculate basic preference match score
CREATE OR REPLACE FUNCTION calculate_preference_match_score(
    listing_title TEXT,
    listing_description TEXT,
    listing_category TEXT,
    user_preferences TEXT[]
)
RETURNS NUMERIC AS $$
DECLARE
    score NUMERIC := 0;
    listing_text TEXT;
    listing_keywords TEXT[];
    preference TEXT;
BEGIN
    -- Combine title and description
    listing_text := lower(listing_title || ' ' || listing_description);
    
    -- Extract keywords from listing
    listing_keywords := extract_keywords(listing_text);
    
    -- Check each user preference
    FOREACH preference IN ARRAY user_preferences
    LOOP
        -- Direct text match (highest score)
        IF position(lower(preference) in listing_text) > 0 THEN
            score := score + 30;
        END IF;
        
        -- Keyword match
        IF lower(preference) = ANY(listing_keywords) THEN
            score := score + 20;
        END IF;
        
        -- Category match
        IF lower(preference) = lower(listing_category) THEN
            score := score + 15;
        END IF;
    END LOOP;
    
    RETURN score;
END;
$$ LANGUAGE plpgsql IMMUTABLE;

-- Update existing listings to ensure they have the preferred_items column
UPDATE listings 
SET preferred_items = COALESCE(preferred_items, '{}') 
WHERE preferred_items IS NULL;

-- Add comments for documentation
COMMENT ON INDEX idx_listings_preferred_items_gin IS 'GIN index for fast array searches on preferred_items';
COMMENT ON INDEX idx_listings_smart_matching IS 'Composite index optimized for smart matching queries';
COMMENT ON INDEX idx_listings_location_smart_matching IS 'Location-based smart matching optimization';
COMMENT ON INDEX idx_listings_fulltext_smart_matching IS 'Full-text search for smart matching algorithm';
COMMENT ON INDEX idx_listings_tags_gin IS 'GIN index for tags array searches';

COMMENT ON FUNCTION analyze_user_preferences(UUID) IS 'Analyzes user preferences from their listings for debugging and analytics';
COMMENT ON FUNCTION get_smart_match_candidates(UUID, TEXT, INTEGER) IS 'Gets candidate listings for smart matching algorithm';
COMMENT ON FUNCTION extract_keywords(TEXT) IS 'Extracts meaningful keywords from text for matching';
COMMENT ON FUNCTION calculate_preference_match_score(TEXT, TEXT, TEXT, TEXT[]) IS 'Calculates basic preference match score for listings';

-- Create a view for smart matching analytics
CREATE OR REPLACE VIEW smart_matching_analytics AS
SELECT 
    l.id,
    l.title,
    l.category,
    l.seller_id,
    p.display_name as seller_name,
    p.state as seller_state,
    array_length(l.preferred_items, 1) as preference_count,
    array_length(l.tags, 1) as tag_count,
    l.created_at,
    (SELECT COUNT(*) FROM listing_images li WHERE li.listing_id = l.id) as image_count,
    length(l.description) as description_length
FROM listings l
JOIN profiles p ON l.seller_id = p.id
WHERE l.is_available = true;

COMMENT ON VIEW smart_matching_analytics IS 'Analytics view for smart matching system performance monitoring';

-- Grant necessary permissions (adjust as needed for your setup)
-- GRANT SELECT ON smart_matching_analytics TO authenticated;
-- GRANT EXECUTE ON FUNCTION analyze_user_preferences(UUID) TO authenticated;
-- GRANT EXECUTE ON FUNCTION get_smart_match_candidates(UUID, TEXT, INTEGER) TO authenticated;

PRINT 'Enhanced Smart Matching Migration completed successfully!';
PRINT 'Added indexes and functions to optimize smart matching performance.';
PRINT 'Use analyze_user_preferences(user_id) to debug user preferences.';
PRINT 'Use get_smart_match_candidates(user_id, state, limit) to get match candidates.';
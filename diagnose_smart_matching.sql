-- =============================================
-- Smart Matching Diagnostic Script
-- Run this to diagnose why smart matching shows "No matches found"
-- =============================================

-- Replace 'YOUR_USER_ID' with the actual user ID experiencing the issue
\set user_id 'YOUR_USER_ID'

PRINT '=== SMART MATCHING DIAGNOSTICS ===';
PRINT '';

-- 1. Check User Profile
PRINT '1. USER PROFILE CHECK';
PRINT '---------------------';
SELECT 
    id,
    display_name,
    state,
    lga,
    location,
    CASE 
        WHEN state IS NOT NULL THEN '✅ Has state'
        WHEN location IS NOT NULL THEN '⚠️ Has legacy location only'
        ELSE '❌ No location data'
    END as location_status
FROM profiles 
WHERE id = :'user_id';

PRINT '';

-- 2. Check User's Listings
PRINT '2. USER LISTINGS CHECK';
PRINT '----------------------';
SELECT 
    COUNT(*) as total_listings,
    COUNT(CASE WHEN is_available = true THEN 1 END) as available_listings,
    COUNT(CASE WHEN preferred_items IS NOT NULL AND array_length(preferred_items, 1) > 0 THEN 1 END) as listings_with_preferences
FROM listings 
WHERE seller_id = :'user_id';

PRINT '';

-- 3. Check Available Listings in Database
PRINT '3. AVAILABLE LISTINGS IN DATABASE';
PRINT '----------------------------------';
SELECT 
    COUNT(*) as total_available_listings,
    COUNT(DISTINCT seller_id) as unique_sellers,
    COUNT(CASE WHEN seller_id != :'user_id' THEN 1 END) as listings_from_others
FROM listings 
WHERE is_available = true;

PRINT '';

-- 4. Check Listings by State
PRINT '4. LISTINGS BY STATE (Top 10)';
PRINT '------------------------------';
SELECT 
    COALESCE(p.state, 'No State') as state,
    COUNT(*) as listing_count
FROM listings l
LEFT JOIN profiles p ON l.seller_id = p.id
WHERE l.is_available = true
AND l.seller_id != :'user_id'
GROUP BY p.state
ORDER BY listing_count DESC
LIMIT 10;

PRINT '';

-- 5. Check User's State Match
PRINT '5. LISTINGS IN USER STATE';
PRINT '-------------------------';
WITH user_state AS (
    SELECT state FROM profiles WHERE id = :'user_id'
)
SELECT 
    COUNT(*) as listings_in_same_state,
    (SELECT state FROM user_state) as user_state
FROM listings l
JOIN profiles p ON l.seller_id = p.id
WHERE l.is_available = true
AND l.seller_id != :'user_id'
AND p.state = (SELECT state FROM user_state);

PRINT '';

-- 6. Check Listings in Trades
PRINT '6. LISTINGS IN ACTIVE TRADES';
PRINT '-----------------------------';
SELECT 
    COUNT(DISTINCT ti.listing_id) as listings_in_trades,
    COUNT(CASE WHEN t.status = 'accepted' THEN 1 END) as in_accepted_trades,
    COUNT(CASE WHEN t.status = 'completed' THEN 1 END) as in_completed_trades
FROM trade_items ti
JOIN trades t ON ti.trade_id = t.id
WHERE t.status IN ('accepted', 'completed');

PRINT '';

-- 7. Sample Available Listings
PRINT '7. SAMPLE AVAILABLE LISTINGS (First 5)';
PRINT '---------------------------------------';
SELECT 
    l.id,
    l.title,
    l.category,
    COALESCE(p.state, 'No State') as seller_state,
    COALESCE(p.location, 'No Location') as seller_location,
    l.created_at
FROM listings l
LEFT JOIN profiles p ON l.seller_id = p.id
WHERE l.is_available = true
AND l.seller_id != :'user_id'
ORDER BY l.created_at DESC
LIMIT 5;

PRINT '';

-- 8. Check for Location Data Issues
PRINT '8. LOCATION DATA QUALITY';
PRINT '------------------------';
SELECT 
    COUNT(*) as total_profiles,
    COUNT(CASE WHEN state IS NOT NULL THEN 1 END) as profiles_with_state,
    COUNT(CASE WHEN lga IS NOT NULL THEN 1 END) as profiles_with_lga,
    COUNT(CASE WHEN location IS NOT NULL THEN 1 END) as profiles_with_legacy_location,
    ROUND(100.0 * COUNT(CASE WHEN state IS NOT NULL THEN 1 END) / COUNT(*), 2) as state_coverage_percent
FROM profiles
WHERE id IN (SELECT DISTINCT seller_id FROM listings WHERE is_available = true);

PRINT '';

-- 9. Check RLS Policies
PRINT '9. ROW LEVEL SECURITY CHECK';
PRINT '----------------------------';
SELECT 
    schemaname,
    tablename,
    policyname,
    permissive,
    roles,
    cmd,
    qual
FROM pg_policies
WHERE tablename IN ('listings', 'profiles')
ORDER BY tablename, policyname;

PRINT '';

-- 10. Recommended Actions
PRINT '10. RECOMMENDED ACTIONS';
PRINT '-----------------------';

DO $$
DECLARE
    user_has_location BOOLEAN;
    available_count INTEGER;
    same_state_count INTEGER;
BEGIN
    -- Check user location
    SELECT (state IS NOT NULL OR location IS NOT NULL) INTO user_has_location
    FROM profiles WHERE id = :'user_id';
    
    -- Check available listings
    SELECT COUNT(*) INTO available_count
    FROM listings 
    WHERE is_available = true AND seller_id != :'user_id';
    
    -- Check same state listings
    SELECT COUNT(*) INTO same_state_count
    FROM listings l
    JOIN profiles p ON l.seller_id = p.id
    WHERE l.is_available = true 
    AND l.seller_id != :'user_id'
    AND p.state = (SELECT state FROM profiles WHERE id = :'user_id');
    
    -- Provide recommendations
    IF NOT user_has_location THEN
        RAISE NOTICE '❌ ACTION REQUIRED: User has no location data set';
        RAISE NOTICE '   → Update user profile with state/lga or location';
    ELSE
        RAISE NOTICE '✅ User has location data';
    END IF;
    
    IF available_count = 0 THEN
        RAISE NOTICE '❌ ACTION REQUIRED: No available listings in database';
        RAISE NOTICE '   → Create test listings or wait for users to add listings';
    ELSE
        RAISE NOTICE '✅ Found % available listings', available_count;
    END IF;
    
    IF same_state_count = 0 AND user_has_location THEN
        RAISE NOTICE '⚠️  WARNING: No listings in user''s state';
        RAISE NOTICE '   → System will use broader search';
        RAISE NOTICE '   → Consider adding listings in user''s state';
    ELSIF same_state_count > 0 THEN
        RAISE NOTICE '✅ Found % listings in user''s state', same_state_count;
    END IF;
END $$;

PRINT '';
PRINT '=== END OF DIAGNOSTICS ===';
PRINT '';
PRINT 'Next Steps:';
PRINT '1. Review the output above';
PRINT '2. Fix any issues marked with ❌';
PRINT '3. Check warnings marked with ⚠️';
PRINT '4. Run smart matching again';
PRINT '5. Check Flutter console logs for detailed execution trace';
# Smart Matching Debug Guide

## Issue: "No matches found in Lagos yet"

This guide helps you debug and fix the smart matching system when it shows no results even though listings exist.

## Quick Diagnosis Steps

### 1. Check Console Logs

The enhanced smart matching system now includes detailed logging. Check your Flutter console for these messages:

```
🔍 Starting smart matches for user: [user-id]
📍 User location - State: [state], LGA: [lga], Legacy: [location]
📋 User has [X] listings
📊 Initial query returned [X] listings
📍 Found [X] listings in same state ([state])
✅ After filtering trades: [X] available listings
🎯 Found [X] available listings for matching
✅ Returning [X] smart matches
```

### 2. Common Issues and Solutions

#### Issue 1: User Profile Missing Location Data
**Symptoms:**
```
📍 User location - State: null, LGA: null, Legacy: null
```

**Solution:**
```dart
// Ensure user profile has location set
await databaseService.updateProfile(userId, {
  'state': 'Lagos',
  'lga': 'Ikeja',
  'location': 'Lagos, Nigeria', // Fallback for legacy support
});
```

#### Issue 2: No Available Listings in Database
**Symptoms:**
```
📊 Initial query returned 0 listings
🌍 Broader search found 0 listings
```

**Solution:**
- Check if there are any listings in the database
- Verify listings have `is_available = true`
- Ensure listings are not from the same user

**SQL Query to Check:**
```sql
-- Check total available listings
SELECT COUNT(*) FROM listings WHERE is_available = true;

-- Check listings by location
SELECT id, title, location, seller_id 
FROM listings 
WHERE is_available = true 
LIMIT 10;

-- Check user's own listings
SELECT id, title, location 
FROM listings 
WHERE seller_id = 'your-user-id';
```

#### Issue 3: All Listings Filtered Out by Trade Status
**Symptoms:**
```
📊 Initial query returned 10 listings
✅ After filtering trades: 0 available listings
```

**Solution:**
This means all listings are involved in accepted/completed trades. Check:

```sql
-- Check trades table
SELECT status, COUNT(*) 
FROM trades 
GROUP BY status;

-- Check which listings are in trades
SELECT DISTINCT listing_id 
FROM trade_items 
WHERE trade_id IN (
  SELECT id FROM trades 
  WHERE status IN ('accepted', 'completed')
);
```

#### Issue 4: Location Mismatch
**Symptoms:**
```
📍 Found 0 listings in same state (Lagos)
```

**Solution:**
Check if other users have their state/location properly set:

```sql
-- Check profiles with location data
SELECT id, display_name, state, lga, location 
FROM profiles 
WHERE state IS NOT NULL OR location IS NOT NULL
LIMIT 10;

-- Check listings with seller location
SELECT l.id, l.title, p.state, p.location
FROM listings l
JOIN profiles p ON l.seller_id = p.id
WHERE l.is_available = true
LIMIT 10;
```

### 3. Enable Broader Search

The system now automatically falls back to broader search if location-based search fails. You should see:

```
❌ No available listings found - trying broader search
🌍 Broader search found [X] listings
```

If broader search also returns 0, the issue is with the database content, not the matching algorithm.

## Testing Smart Matching

### Test Script

Run this in your Flutter app to test smart matching:

```dart
Future<void> testSmartMatching() async {
  final databaseService = DatabaseService();
  final userId = 'your-user-id';
  
  print('=== SMART MATCHING TEST ===\n');
  
  // 1. Check user profile
  print('1. Checking user profile...');
  final profile = await databaseService.getProfile(userId);
  print('   State: ${profile?['state']}');
  print('   LGA: ${profile?['lga']}');
  print('   Location: ${profile?['location']}\n');
  
  // 2. Check user listings
  print('2. Checking user listings...');
  final userListings = await databaseService.getUserListings(userId);
  print('   User has ${userListings.length} listings\n');
  
  // 3. Check available listings in database
  print('3. Checking available listings...');
  final allListings = await databaseService.getListings(limit: 100);
  print('   Total available listings: ${allListings.length}\n');
  
  // 4. Run smart matching
  print('4. Running smart matching...');
  final matches = await databaseService.getSmartMatches(userId);
  print('   Smart matches found: ${matches.length}\n');
  
  if (matches.isNotEmpty) {
    print('✅ Smart matching is working!');
    print('   Top match: ${matches.first['title']}');
    print('   Match score: ${matches.first['match_score']}');
  } else {
    print('❌ No matches found. Check the logs above for issues.');
  }
}
```

### Manual Database Check

```sql
-- Complete diagnostic query
WITH user_info AS (
  SELECT id, state, lga, location 
  FROM profiles 
  WHERE id = 'your-user-id'
),
available_listings AS (
  SELECT l.*, p.state as seller_state, p.location as seller_location
  FROM listings l
  JOIN profiles p ON l.seller_id = p.id
  WHERE l.is_available = true
  AND l.seller_id != 'your-user-id'
)
SELECT 
  (SELECT COUNT(*) FROM available_listings) as total_available,
  (SELECT COUNT(*) FROM available_listings WHERE seller_state = (SELECT state FROM user_info)) as same_state_count,
  (SELECT state FROM user_info) as user_state,
  (SELECT location FROM user_info) as user_location;
```

## Quick Fixes

### Fix 1: Ensure User Has Location

```dart
// In your profile setup or KYC flow
await databaseService.updateProfile(userId, {
  'state': selectedState,
  'lga': selectedLga,
  'location': '$selectedLga, $selectedState, Nigeria',
});
```

### Fix 2: Create Test Listings

```dart
// Create some test listings for debugging
await databaseService.createListing({
  'seller_id': 'another-user-id',
  'title': 'Test Item for Smart Matching',
  'description': 'This is a test listing to verify smart matching works',
  'category': 'Electronics',
  'condition': 'Good',
  'price': 5000,
  'location': 'Lagos, Nigeria',
  'is_available': true,
  'preferred_items': ['Books', 'Clothing'],
  'tags': ['test', 'electronics'],
});
```

### Fix 3: Reset Trade Filters

If listings are being filtered out due to trades:

```sql
-- Temporarily mark trades as completed to free up listings
UPDATE trades 
SET status = 'completed' 
WHERE status = 'accepted' 
AND created_at < NOW() - INTERVAL '7 days';
```

### Fix 4: Verify Database Schema

Ensure the profiles table has the location columns:

```sql
-- Check if columns exist
SELECT column_name, data_type 
FROM information_schema.columns 
WHERE table_name = 'profiles' 
AND column_name IN ('state', 'lga', 'location');

-- Add missing columns if needed
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS state VARCHAR(100);
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS lga VARCHAR(100);
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS location VARCHAR(255);
```

## Expected Behavior

### Successful Smart Matching Flow

1. **User has location set** → System queries listings in same state
2. **Listings found in state** → Apply preference-based scoring
3. **Return top 15 matches** → Sorted by relevance score

### Fallback Flow

1. **No listings in same state** → Try legacy location matching
2. **Still no matches** → Perform broader search (all available listings)
3. **Apply scoring** → Return top 10 matches

### Minimum Requirements for Smart Matching

- ✅ User must be authenticated
- ✅ At least 1 available listing in database (not from same user)
- ✅ Listings must not be in accepted/completed trades
- ⚠️ User location is optional (system will use broader search if missing)

## Performance Monitoring

### Check Query Performance

```sql
-- Check query execution time
EXPLAIN ANALYZE
SELECT l.*, p.state, p.lga
FROM listings l
JOIN profiles p ON l.seller_id = p.id
WHERE l.is_available = true
AND p.state = 'Lagos'
LIMIT 100;
```

### Verify Indexes

```sql
-- Check if indexes exist
SELECT indexname, indexdef 
FROM pg_indexes 
WHERE tablename IN ('listings', 'profiles')
AND indexname LIKE '%state%' OR indexname LIKE '%location%';
```

## Support Checklist

When reporting smart matching issues, provide:

- [ ] Console logs from smart matching execution
- [ ] User's state/lga/location values
- [ ] Number of available listings in database
- [ ] Number of user's own listings
- [ ] Any error messages
- [ ] Database query results from diagnostic queries above

## Contact

If issues persist after following this guide, check:
1. Supabase connection is working
2. RLS policies allow reading listings and profiles
3. User authentication is valid
4. Database migrations have been applied
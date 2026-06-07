# Service Listing Testing Guide

## Quick Fix Summary

### 🔧 **Immediate Solution**
Run this single command in your Supabase SQL editor:

```sql
ALTER TABLE listings ADD COLUMN IF NOT EXISTS duration_hours DECIMAL(6,2);
```

### 🚀 **Comprehensive Solution** (Recommended)
Run the `comprehensive_service_listing_migration.sql` script for full service listing support.

## Testing Steps

### Step 1: Apply the Migration
Choose one of these options:

**Option A: Quick Fix**
```sql
ALTER TABLE listings ADD COLUMN IF NOT EXISTS duration_hours DECIMAL(6,2);
ALTER TABLE listings ADD CONSTRAINT IF NOT EXISTS valid_duration_hours 
CHECK (duration_hours IS NULL OR duration_hours > 0);
```

**Option B: Comprehensive Fix**
Execute the entire `comprehensive_service_listing_migration.sql` script.

### Step 2: Test Service Listing Creation

#### Test Case 1: Basic Service Listing
Create a service with these details:
- **Title**: "Website Development"
- **Description**: "I will create a professional website for your business"
- **Category**: "Tech Support"
- **Type**: "Service" (not Physical Item)
- **Price**: "50000"
- **Location**: "Lagos"
- **Duration**: "Full Day" (should map to 8.0 hours)

**Expected Result**: ✅ Listing created successfully

#### Test Case 2: Different Duration Options
Test each duration option:

| Duration Selection | Expected Hours | Test Status |
|-------------------|----------------|-------------|
| "30 Minutes"      | 0.5           | [ ]         |
| "1 Hour"          | 1.0           | [ ]         |
| "2 Hours"         | 2.0           | [ ]         |
| "3 Hours"         | 3.0           | [ ]         |
| "4 Hours"         | 4.0           | [ ]         |
| "Half Day"        | 4.0           | [ ]         |
| "Full Day"        | 8.0           | [ ]         |
| "Flexible"        | 1.0           | [ ]         |

#### Test Case 3: Service Categories
Test each service category:

- [ ] Tech Support
- [ ] Home Services  
- [ ] Professional Services
- [ ] Creative Services
- [ ] Tutoring & Education
- [ ] Health & Wellness
- [ ] Transportation
- [ ] Event Services
- [ ] Pet Services
- [ ] Beauty Services
- [ ] Food Services
- [ ] Construction & Trades
- [ ] Marketing & Advertising
- [ ] Writing & Translation
- [ ] Other Services

### Step 3: Verify Database Storage

After creating a service listing, verify the data in your database:

```sql
SELECT 
    id,
    title,
    type,
    duration_hours,
    category,
    price,
    created_at
FROM listings 
WHERE type = 'service' 
ORDER BY created_at DESC 
LIMIT 5;
```

**Expected Output**:
```
id | title           | type    | duration_hours | category     | price  | created_at
---|-----------------|---------|----------------|--------------|--------|------------
1  | Website Development | service | 8.0           | Tech Support | 50000  | 2024-...
```

### Step 4: Test Listing Display

#### Check Listings Screen
1. Navigate to the listings screen
2. Filter by "Services" if available
3. Verify your service listing appears
4. Check that duration is displayed correctly

#### Check Listing Details
1. Tap on your service listing
2. Verify all details are displayed correctly
3. Check that duration shows as "8 hours" or similar
4. Ensure contact/trade options work

## Troubleshooting

### Issue: Still Getting "Column Not Found" Error

**Solution 1**: Clear Supabase Cache
```sql
-- Force schema refresh
SELECT pg_notify('pgrst', 'reload schema');
```

**Solution 2**: Verify Column Exists
```sql
SELECT column_name, data_type 
FROM information_schema.columns 
WHERE table_name = 'listings' 
AND column_name = 'duration_hours';
```

**Solution 3**: Check Constraints
```sql
SELECT constraint_name, constraint_type
FROM information_schema.table_constraints 
WHERE table_name = 'listings' 
AND constraint_name LIKE '%duration%';
```

### Issue: Service Not Appearing in Listings

**Check 1**: Verify Listing Type
```sql
SELECT title, type, is_available 
FROM listings 
WHERE title LIKE '%your-service-title%';
```

**Check 2**: Ensure is_available = true
```sql
UPDATE listings 
SET is_available = true 
WHERE type = 'service' AND is_available = false;
```

### Issue: Duration Not Displaying Correctly

**Check**: Verify duration_hours value
```sql
SELECT title, duration_hours, metadata 
FROM listings 
WHERE type = 'service';
```

## Success Criteria

### ✅ **Database Level**
- [ ] `duration_hours` column exists
- [ ] Service listings insert successfully
- [ ] Duration values stored correctly (0.5, 1.0, 2.0, etc.)
- [ ] Constraints prevent invalid durations

### ✅ **Application Level**
- [ ] Service listing form submits without errors
- [ ] All duration options work correctly
- [ ] Service categories are selectable
- [ ] Images upload successfully for services

### ✅ **User Experience**
- [ ] Services appear in listings screen
- [ ] Duration displays in human-readable format
- [ ] Service details show correctly
- [ ] Contact/trade functionality works

## Performance Verification

After successful testing, verify performance:

```sql
-- Check for proper indexing
EXPLAIN ANALYZE 
SELECT * FROM listings 
WHERE type = 'service' 
AND duration_hours <= 4.0;

-- Verify query performance
SELECT 
    schemaname,
    tablename,
    indexname,
    indexdef
FROM pg_indexes 
WHERE tablename = 'listings' 
AND indexdef LIKE '%duration%';
```

## Next Steps

After successful service listing implementation:

1. **Monitor Usage**: Track service listing creation rates
2. **User Feedback**: Gather feedback on duration options
3. **Analytics**: Monitor which service categories are most popular
4. **Enhancements**: Consider adding:
   - Custom duration input
   - Recurring service options
   - Service availability calendar
   - Service provider ratings

## Support

If you encounter any issues:

1. **Check Migration Status**: Ensure all SQL scripts ran successfully
2. **Verify Schema**: Compare your database schema with the expected structure
3. **Test Incrementally**: Start with simple service listings
4. **Monitor Logs**: Check Supabase logs for detailed error messages

## Migration Rollback (If Needed)

If you need to rollback the changes:

```sql
-- Remove the duration_hours column (CAUTION: This will delete data)
ALTER TABLE listings DROP COLUMN IF EXISTS duration_hours;

-- Remove related constraints
ALTER TABLE listings DROP CONSTRAINT IF EXISTS valid_duration_hours;
```

**Note**: Only rollback if absolutely necessary, as this will delete existing service duration data.
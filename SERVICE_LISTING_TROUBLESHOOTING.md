# Service Listing Troubleshooting Guide

## Issue: "Could not find the 'duration_hours' column"

### Root Cause
The `duration_hours` column exists in your schema definition but hasn't been applied to your actual database.

### Solution Steps

#### Step 1: Apply the Migration
Run the `fix_duration_hours_migration.sql` script in your Supabase SQL editor:

```sql
-- Add duration_hours column if it doesn't exist
ALTER TABLE listings ADD COLUMN IF NOT EXISTS duration_hours DECIMAL(6,2);

-- Add constraint for duration_hours
ALTER TABLE listings ADD CONSTRAINT IF NOT EXISTS valid_duration_hours 
CHECK (duration_hours IS NULL OR duration_hours > 0);

-- Add related service columns
ALTER TABLE listings ADD COLUMN IF NOT EXISTS time_period VARCHAR(20);
ALTER TABLE listings ADD COLUMN IF NOT EXISTS availability_schedule JSONB;

-- Add constraint for time_period
ALTER TABLE listings ADD CONSTRAINT IF NOT EXISTS valid_time_period 
CHECK (time_period IS NULL OR time_period IN ('hourly', 'daily', 'weekly', 'monthly', 'project', 'custom'));
```

#### Step 2: Verify the Migration
After running the migration, verify the columns exist:

```sql
SELECT column_name, data_type, is_nullable 
FROM information_schema.columns 
WHERE table_name = 'listings' 
AND column_name IN ('duration_hours', 'time_period', 'availability_schedule')
ORDER BY column_name;
```

You should see:
- `duration_hours` | `numeric` | `YES`
- `time_period` | `character varying` | `YES`
- `availability_schedule` | `jsonb` | `YES`

#### Step 3: Test Service Listing Creation
Try creating a service listing again with these details:
- **Title**: "WebDev"
- **Description**: "I would develop a website/landing for your business/product"
- **Category**: "Tech Support"
- **Type**: "Service"
- **Price**: "200000"
- **Duration**: "8 Hours" (or any duration)

## Additional Potential Issues

### Issue 2: Category Mismatch
**Problem**: Using categories that don't exist in your database
**Solution**: Ensure service categories are properly defined

### Issue 3: Missing Service-Specific Fields
**Problem**: Service listings might need additional fields
**Solution**: Check if these columns exist and add if needed:

```sql
-- Check for service-specific columns
SELECT column_name FROM information_schema.columns 
WHERE table_name = 'listings' 
AND column_name IN ('service_type', 'min_duration', 'max_duration', 'service_radius');
```

If missing, add them:
```sql
ALTER TABLE listings ADD COLUMN IF NOT EXISTS service_type VARCHAR(50);
ALTER TABLE listings ADD COLUMN IF NOT EXISTS min_duration DECIMAL(6,2);
ALTER TABLE listings ADD COLUMN IF NOT EXISTS max_duration DECIMAL(6,2);
ALTER TABLE listings ADD COLUMN IF NOT EXISTS service_radius INTEGER;
```

## Testing Checklist

### ✅ Pre-Migration Verification
- [ ] Confirm error: "Could not find the 'duration_hours' column"
- [ ] Check current database schema
- [ ] Backup database (recommended)

### ✅ Migration Steps
- [ ] Run `fix_duration_hours_migration.sql`
- [ ] Verify columns were added successfully
- [ ] Check constraints were applied

### ✅ Post-Migration Testing
- [ ] Create a simple service listing
- [ ] Verify duration_hours is stored correctly
- [ ] Test different duration options
- [ ] Confirm listing appears in listings screen

## Service Listing Data Flow

### 1. User Input
```
Duration Selection: "8 Hours"
↓
_getDurationHours("8 Hours") → 8.0
↓
listingData['duration_hours'] = 8.0
```

### 2. Database Insert
```
INSERT INTO listings (
  seller_id, title, description, category, type, 
  price, location, duration_hours, ...
) VALUES (
  '676dedf9-8293-4217-85bd-cb701751c00f',
  'WebDev',
  'I would develop a website/landing for your business/product',
  'Tech Support',
  'service',
  200000,
  'Lagos',
  8.0,
  ...
);
```

### 3. Expected Result
- ✅ Listing created successfully
- ✅ Duration stored as 8.0 hours
- ✅ Service type properly categorized
- ✅ Available for browsing

## Common Duration Mappings

| User Selection | Hours Value |
|---------------|-------------|
| "30 Minutes"  | 0.5         |
| "1 Hour"      | 1.0         |
| "2 Hours"     | 2.0         |
| "4 Hours"     | 4.0         |
| "Half Day"    | 4.0         |
| "Full Day"    | 8.0         |
| "Flexible"    | 1.0         |

## Validation Rules

### Duration Hours
- ✅ Must be greater than 0
- ✅ Can be decimal (0.5 for 30 minutes)
- ✅ Can be NULL for non-service listings

### Service Categories
Ensure these categories exist in your system:
- Tech Support
- Home Services
- Professional Services
- Creative Services
- Tutoring & Education
- Health & Wellness

## Success Indicators

After applying the fix, you should see:
1. ✅ No more "column not found" errors
2. ✅ Service listings create successfully
3. ✅ Duration hours stored correctly in database
4. ✅ Services appear in listings with proper duration display

## If Issues Persist

### Check Database Logs
Look for additional error messages in Supabase logs

### Verify Schema Sync
Ensure your local schema matches your database:
```sql
\d listings
```

### Test with Simple Data
Try creating a minimal service listing:
```json
{
  "title": "Test Service",
  "description": "Test",
  "category": "Tech Support",
  "type": "service",
  "price": 100,
  "duration_hours": 1.0
}
```

### Contact Support
If the issue persists after migration:
1. Share the exact error message
2. Provide database schema output
3. Include migration execution results

## Prevention

To prevent similar issues in the future:
1. Always run migrations in development first
2. Keep schema files synchronized with database
3. Test all listing types after schema changes
4. Use database versioning/migration tools
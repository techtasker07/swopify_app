# KYC Database Fix

## Issue
The KYC (Know Your Customer) flow was failing with a PostgreSQL error: `Could not find the 'date_of_birth' column of 'profiles' in the schema cache`. This happened because the database schema was missing several columns required by the KYC forms.

## Solution
Applied database migration to add missing columns to the `profiles` table.

## Files Changed

### 1. Database Migration
- **File**: `fix_kyc_profile_columns.sql`
- **Purpose**: Adds missing columns to the profiles table for KYC functionality

### 2. KYC Personal Details Screen
- **File**: `lib/screens/kyc_personal_details_screen.dart`
- **Change**: Updated to use `location_text` instead of `location` for compatibility

### 3. KYC Business Details Screen  
- **File**: `lib/screens/kyc_business_details_screen.dart`
- **Changes**: 
  - Updated to use `location_text` instead of storing location as JSONB
  - Removed unused `dart:convert` import

## How to Apply the Fix

### Step 1: Run the Database Migration
Execute the SQL migration file in your Supabase database:

```sql
-- Run the contents of fix_kyc_profile_columns.sql in your Supabase SQL editor
```

### Step 2: Verify the Migration
Check that the new columns were added successfully:

```sql
SELECT column_name, data_type, is_nullable 
FROM information_schema.columns 
WHERE table_name = 'profiles' 
AND column_name IN ('date_of_birth', 'gender', 'user_type', 'kyc_completed', 'kyc_completed_at', 'location_text', 'business_name', 'business_type', 'year_established', 'business_email', 'website', 'business_description', 'verification_status', 'verification_expires_at');
```

### Step 3: Test the KYC Flow
1. Create a new user account
2. Go through the registration process
3. Select either Personal or Business account type
4. Fill out the KYC form completely
5. Click "Complete Setup" - should now work without errors

## New Columns Added

### Personal Account Fields
- `date_of_birth` (DATE) - User's date of birth
- `gender` (VARCHAR) - User's gender selection
- `location_text` (VARCHAR) - Simple text location

### Common Fields
- `user_type` (VARCHAR) - 'personal' or 'business'
- `kyc_completed` (BOOLEAN) - Whether KYC is completed
- `kyc_completed_at` (TIMESTAMP) - When KYC was completed

### Business Account Fields
- `business_name` (VARCHAR) - Business name
- `business_type` (VARCHAR) - Type: individual, small_business, enterprise
- `year_established` (INTEGER) - Year business was established
- `business_email` (VARCHAR) - Business contact email
- `website` (VARCHAR) - Business website URL
- `business_description` (TEXT) - Business description
- `verification_status` (VARCHAR) - Verification status
- `verification_expires_at` (TIMESTAMP) - Verification expiration

## Notes
- The existing `location` JSONB column is preserved for advanced location features
- All new columns have appropriate constraints and indexes
- The migration is safe to run multiple times (uses `IF NOT EXISTS`)
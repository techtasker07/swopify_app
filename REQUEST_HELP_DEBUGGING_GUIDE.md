# Request Help Flow - Debugging Guide

## Issue Description
When users tap the "Request Help" button from the dashboard and fill out the "Request Time Credit Help" sheet, the app crashes and goes blank after clicking "Post Request". The request is never stored or posted.

## Root Causes Identified

### 1. Navigator Context Issue (CRITICAL)
- **Problem**: Navigator assertion failure due to accessing context after widget disposal
- **Cause**: Trying to show SnackBar after calling Navigator.pop() invalidates the context
- **Solution**: Use result-based callback pattern with proper context management

### 2. Database Schema Mismatch
- **Problem**: The code tries to insert `requester_name` field, but this column was added in a migration that may not have been applied
- **Solution**: Added fallback logic to handle missing columns gracefully

### 3. Data Type Mismatch  
- **Problem**: `hours_requested` field expects `DECIMAL(6,2)` but code was parsing as `int`
- **Solution**: Changed to `double.parse()` with proper validation

### 4. Service Instance Issue
- **Problem**: Creating new `DatabaseService()` instance instead of using the provider
- **Solution**: Use `Provider.of<DatabaseService>(context, listen: false)`

### 5. Input Validation Issues
- **Problem**: No validation for decimal hours or negative values
- **Solution**: Added comprehensive validation for hours input

## Files Modified

### 1. `lib/screens/time_banking_screen.dart`
- **CRITICAL FIX**: Fixed Navigator context issue by returning success result instead of showing SnackBar in modal
- Fixed `_createRequest()` method with better error handling
- Added proper data type parsing for hours
- Added fallback for missing database columns
- Improved form validation for hours input
- Updated `_showCreateRequestDialog()` to handle success result

### 2. `lib/screens/dashboard_screen.dart`
- **CRITICAL FIX**: Updated `_showRequestTimeCreditBottomSheet()` to handle success result and show SnackBar in parent context
- Added proper result handling for modal bottom sheet

### 3. `lib/services/database_service.dart`
- Added error handling in `createTimeBankingRequest()` method
- Added fallback for missing `requester_name` column

### 4. Database Migration Files Created
- `fix_time_banking_requests.sql` - Ensures all required columns exist
- `check_time_banking_schema.sql` - Verifies database structure

## Key Fix: Navigator Context Management

The critical issue was a Flutter Navigator assertion failure:
```
Assertion failed: !_debugLocked is not true
```

**Problem**: After calling `Navigator.of(context).pop()`, the context becomes invalid, but the code was trying to show a SnackBar using the same context.

**Solution**: 
1. Return a success result (`true`) from the modal when request is created
2. Handle the result in the parent widget (Dashboard/TimeBanking screen)
3. Show success SnackBar in the parent context, not the modal context

## Testing Steps

### 1. Apply Database Migration
Run the `fix_time_banking_requests.sql` script to ensure all columns exist:
```sql
-- Run this in your Supabase SQL editor
\i fix_time_banking_requests.sql
```

### 2. Test the Request Help Flow
1. Open the app and navigate to Dashboard
2. Tap "Request Help" button
3. Fill out the form with:
   - Task Description: "Test request"
   - Detailed Description: "This is a test request"
   - Estimated Hours: "2.5" (test decimal values)
   - Category: Select any category
   - Location: "Test location"
4. Tap "Post Request"
5. Verify:
   - **NO Navigator assertion error**
   - Modal closes smoothly
   - Success message appears in parent screen
   - No app crash or blank screen

### 3. Test Edge Cases
- Empty fields (should show validation errors)
- Invalid hours (negative, zero, non-numeric)
- Very large hour values (>999)
- Special characters in text fields

### 4. Verify Database Storage
Check that requests are properly stored:
```sql
SELECT * FROM time_banking_requests ORDER BY created_at DESC LIMIT 5;
```

## Debug Logging
Added console logging in the `_createRequest()` method. Check Flutter logs for:
- "Error creating time banking request: [error details]"

## Common Issues & Solutions

### Issue: Navigator assertion failure
**Solution**: ✅ FIXED - Now using result-based callback pattern

### Issue: "Column 'requester_name' doesn't exist"
**Solution**: Run the `fix_time_banking_requests.sql` migration

### Issue: "Invalid input syntax for type numeric"
**Solution**: ✅ FIXED - Hours are now parsed as double, not int

### Issue: App still crashes
**Solution**: 
1. Check Flutter logs for specific error messages
2. Verify Supabase connection and RLS policies
3. Test with minimal data first

### Issue: Request created but not visible
**Solution**: Check RLS policies allow users to view their own requests

## Prevention
- Always use result-based patterns for modal dialogs
- Never access context after Navigator.pop()
- Always use Provider instances for services
- Add comprehensive input validation
- Handle database schema changes gracefully
- Test with various input types (int, decimal, edge cases)
- Add proper error logging for debugging

## Next Steps
1. Apply the database migration
2. Test the fixed implementation (should work without Navigator errors)
3. Monitor for any remaining issues
4. Consider adding unit tests for the form validation logic
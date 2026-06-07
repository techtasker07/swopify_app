# Test Script for Request Help Fix

## Quick Test Checklist

### Before Testing
1. ✅ Apply database migration: `fix_time_banking_requests.sql`
2. ✅ Restart the app to ensure clean state
3. ✅ Ensure user is logged in

### Test Cases

#### Test Case 1: Basic Request Creation
1. Navigate to Dashboard
2. Tap "Request Help" button
3. Fill form:
   - Task Description: "Help with moving furniture"
   - Detailed Description: "Need help moving a couch to second floor"
   - Estimated Hours: "3"
   - Category: "Physical"
   - Location: "123 Main St"
4. Tap "Post Request"
5. **Expected**: Success message, sheet closes, no crash

#### Test Case 2: Decimal Hours
1. Repeat Test Case 1 but use "2.5" for hours
2. **Expected**: Should work without issues

#### Test Case 3: Form Validation
1. Try submitting with empty fields
2. **Expected**: Validation errors shown
3. Try negative hours: "-1"
4. **Expected**: Validation error
5. Try invalid hours: "abc"
6. **Expected**: Validation error

#### Test Case 4: Large Hours
1. Try hours: "999"
2. **Expected**: Should work
3. Try hours: "1000"
4. **Expected**: Validation error

### Verification Steps
1. Check Time Banking screen for new requests
2. Verify request details are correct
3. Check database directly:
   ```sql
   SELECT title, description, hours_requested, category, location, requester_name 
   FROM time_banking_requests 
   ORDER BY created_at DESC 
   LIMIT 3;
   ```

### If Issues Persist
1. Check Flutter console for error messages
2. Verify Supabase connection
3. Check RLS policies with `check_time_banking_schema.sql`
4. Ensure migration was applied successfully

### Success Criteria
- ✅ No app crashes
- ✅ Form validation works
- ✅ Requests are stored in database
- ✅ Success feedback shown to user
- ✅ Sheet closes properly after submission
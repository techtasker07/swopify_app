# Time Banking Update - Deployment Checklist

## Pre-Deployment Steps

### 1. Database Migration (REQUIRED)
⚠️ **Must be completed before deploying the app updates**

Run the SQL migration file on your Supabase database:
```sql
-- File: time_banking_updates_migration.sql
```

**Options to run:**
- **Option A:** Supabase Dashboard SQL Editor
  1. Log into your Supabase project
  2. Go to SQL Editor
  3. Copy contents of `time_banking_updates_migration.sql`
  4. Execute the script

- **Option B:** Command line (if you have direct access)
  ```bash
  psql -h your-db-host -U postgres -d postgres -f time_banking_updates_migration.sql
  ```

### 2. Verify Migration Success
Check that these columns exist in `time_banking_requests` table:
- ✅ `requester_name` (VARCHAR(255))
- ✅ `provider_name` (VARCHAR(255))
- ✅ `provider_message` (TEXT)

### 3. Verify RLS Policies
Ensure the following policies exist:
- ✅ "Users can view time banking requests"
- ✅ "Users can create time banking requests"
- ✅ "Users can update time banking requests"

## Code Changes Summary

### Modified Files:
1. ✅ `lib/screens/time_banking_screen.dart`
2. ✅ `lib/screens/offer_help_screen.dart`
3. ✅ `lib/screens/time_request_details_screen.dart`
4. ✅ `lib/services/database_service.dart`

### Key Changes:
- Status changed from `'pending'` to `'open'`
- Field names changed from `helper_*` to `provider_*`
- Available tab now shows only open requests with no provider
- My Requests tab shows only user's open requests
- Accepted tab shows requests where user is the provider
- History tab shows completed requests

## Testing Checklist

### Test Scenario 1: Create Request
- [ ] User A creates a time credit request
- [ ] Request appears in User A's "My Requests" tab with status "open"
- [ ] Request appears in "Available" tab for User B (not User A)

### Test Scenario 2: Offer Help
- [ ] User B clicks "Offer Help" on User A's request
- [ ] Request immediately changes to status "accepted"
- [ ] Request disappears from "Available" tab
- [ ] Request appears in User B's "Accepted" tab
- [ ] Request disappears from User A's "My Requests" tab

### Test Scenario 3: Complete Request
- [ ] User A marks the request as completed
- [ ] Request appears in User A's "History" tab
- [ ] Time credits are properly transferred
- [ ] Transactions are recorded correctly

### Test Scenario 4: Multiple Users
- [ ] Multiple users can see the same open requests
- [ ] Once one user accepts, others can no longer see it
- [ ] Each user only sees their own requests in "My Requests"

## Rollback Plan

If issues occur, you can rollback the database changes:

```sql
-- Remove new columns
ALTER TABLE time_banking_requests DROP COLUMN IF EXISTS requester_name;
ALTER TABLE time_banking_requests DROP COLUMN IF EXISTS provider_name;
ALTER TABLE time_banking_requests DROP COLUMN IF EXISTS provider_message;

-- Restore old RLS policies (refer to original database_schema.sql)
```

Then revert the code changes using git:
```bash
git checkout HEAD~1 lib/screens/time_banking_screen.dart
git checkout HEAD~1 lib/screens/offer_help_screen.dart
git checkout HEAD~1 lib/screens/time_request_details_screen.dart
git checkout HEAD~1 lib/services/database_service.dart
```

## Post-Deployment Monitoring

Monitor for:
- [ ] Users able to create requests successfully
- [ ] Requests appearing in correct tabs
- [ ] Status transitions working correctly
- [ ] No RLS policy violations in Supabase logs
- [ ] Time credit transactions recording properly

## Support

If you encounter issues:
1. Check Supabase logs for RLS policy errors
2. Verify migration was applied successfully
3. Check Flutter app logs for any API errors
4. Ensure all users have proper authentication

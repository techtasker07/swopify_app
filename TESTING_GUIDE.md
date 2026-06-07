# Time Banking System - Testing Guide

## Prerequisites
✅ Database migration has been applied (`time_banking_updates_migration.sql`)
✅ App has been rebuilt with the updated code
✅ You have at least 2 test user accounts

## Test Scenarios

### Scenario 1: Create a Time Credit Request

**Steps:**
1. Log in as **User A**
2. Navigate to Time Banking screen
3. Click the floating action button (+) to create a request
4. Fill in the form:
   - Title: "Help with grocery shopping"
   - Description: "Need help carrying groceries from store to home"
   - Hours: 2
   - Category: General
   - Location: "Downtown Market"
5. Click "Post Request"

**Expected Results:**
- ✅ Success message appears
- ✅ Request appears in "My Requests" tab with status "open"
- ✅ Request shows 2 hours
- ✅ Request does NOT appear in "Available" tab (it's your own request)
- ✅ Request does NOT appear in "Accepted" or "History" tabs

**Database Check:**
```sql
SELECT id, title, status, requester_id, provider_id, requester_name, provider_name
FROM time_banking_requests
WHERE title = 'Help with grocery shopping';
```
Expected: `status = 'open'`, `provider_id = NULL`, `requester_name` is populated

---

### Scenario 2: View Available Requests

**Steps:**
1. Log in as **User B** (different from User A)
2. Navigate to Time Banking screen
3. Click on "Available" tab

**Expected Results:**
- ✅ User A's request "Help with grocery shopping" appears
- ✅ Shows requester name (User A's display name)
- ✅ Shows location "Downtown Market"
- ✅ Shows "2h" badge
- ✅ "Offer Help" button is visible
- ✅ User B's own requests (if any) do NOT appear here

---

### Scenario 3: Offer Help

**Steps:**
1. Still logged in as **User B**
2. In "Available" tab, click "Offer Help" on User A's request
3. Optionally add a message: "I'm available this afternoon!"
4. Click "Offer Help" button

**Expected Results:**
- ✅ Success message: "Help offered successfully!"
- ✅ Request immediately disappears from "Available" tab
- ✅ Request appears in "Accepted" tab with status "accepted"
- ✅ Shows requester name (User A)
- ✅ Shows "Complete" button

**Database Check:**
```sql
SELECT id, title, status, requester_id, provider_id, provider_name, provider_message
FROM time_banking_requests
WHERE title = 'Help with grocery shopping';
```
Expected: `status = 'accepted'`, `provider_id = User B's ID`, `provider_name` is populated, `provider_message` contains the message

---

### Scenario 4: Verify Requester View After Acceptance

**Steps:**
1. Log in as **User A** (the requester)
2. Navigate to Time Banking screen
3. Check all tabs

**Expected Results:**
- ✅ Request does NOT appear in "My Requests" tab (no longer open)
- ✅ Request does NOT appear in "Available" tab
- ✅ Request does NOT appear in "Accepted" tab (User A is not the provider)
- ✅ Request does NOT appear in "History" tab (not completed yet)

**Note:** The requester can still view the request details if they have a direct link or notification, but it won't appear in their tabs until completed.

---

### Scenario 5: Complete the Request

**Steps:**
1. Still logged in as **User A** (the requester)
2. Navigate to the request details (if you have a way to access it)
   - OR log in as **User B** and go to "Accepted" tab
3. Click "Complete" or "Mark as Completed" button

**Expected Results:**
- ✅ Success message: "Request completed successfully!"
- ✅ Request disappears from User B's "Accepted" tab
- ✅ Request appears in User A's "History" tab
- ✅ Time credits are transferred:
  - User B earns +2 hours
  - User A spends -2 hours
- ✅ Time balance updates on the dashboard

**Database Check:**
```sql
-- Check request status
SELECT id, title, status, completed_at
FROM time_banking_requests
WHERE title = 'Help with grocery shopping';

-- Check transactions
SELECT user_id, transaction_type, hours, description
FROM time_banking_transactions
WHERE description LIKE '%grocery shopping%'
ORDER BY created_at DESC;
```
Expected: 
- Request: `status = 'completed'`, `completed_at` is set
- Transactions: 2 records (one earned for User B, one spent for User A)

---

### Scenario 6: Multiple Users Viewing Same Request

**Steps:**
1. Log in as **User A** and create a new request
2. Log in as **User B** - verify request appears in "Available" tab
3. Log in as **User C** - verify request appears in "Available" tab
4. As **User B**, click "Offer Help" and accept the request
5. As **User C**, refresh or navigate away and back to "Available" tab

**Expected Results:**
- ✅ Both User B and User C initially see the request
- ✅ After User B accepts, request disappears from User C's "Available" tab
- ✅ Only User B sees it in their "Accepted" tab
- ✅ User A's request leaves their "My Requests" tab

---

### Scenario 7: Edge Cases

#### Test 7a: User Cannot Accept Their Own Request
**Steps:**
1. Log in as **User A**
2. Create a request
3. Try to view it in "Available" tab

**Expected:** Request does NOT appear in your own "Available" tab

#### Test 7b: Multiple Open Requests
**Steps:**
1. Create 3 different requests as User A
2. Check "My Requests" tab

**Expected:** All 3 requests appear in "My Requests" tab with status "open"

#### Test 7c: Only Open Requests in My Requests
**Steps:**
1. Create a request as User A
2. Have User B accept it
3. Check User A's "My Requests" tab

**Expected:** Request no longer appears (it's accepted, not open)

---

## Common Issues and Solutions

### Issue: Request not appearing in Available tab
**Check:**
- Is the request status "open"?
- Is provider_id NULL?
- Are you logged in as a different user than the requester?
- Has the RLS policy been updated?

### Issue: Cannot offer help
**Check:**
- Are you logged in?
- Do you have permission to update the request?
- Check Supabase logs for RLS policy errors

### Issue: Time credits not updating
**Check:**
- Were transactions created in `time_banking_transactions` table?
- Is the transaction_type correct ('earned' vs 'spent')?
- Check the `_loadData()` method is calculating balance correctly

### Issue: Request appears in wrong tab
**Check:**
- Verify the status of the request in the database
- Verify the provider_id is set correctly
- Check the filtering logic in `_loadData()` method

---

## Database Queries for Debugging

### View all requests with their status
```sql
SELECT 
    id,
    title,
    status,
    requester_name,
    provider_name,
    hours_requested,
    created_at
FROM time_banking_requests
ORDER BY created_at DESC;
```

### View all transactions
```sql
SELECT 
    user_id,
    transaction_type,
    hours,
    description,
    created_at
FROM time_banking_transactions
ORDER BY created_at DESC;
```

### Check user's time balance
```sql
SELECT 
    user_id,
    SUM(CASE WHEN transaction_type = 'earned' THEN hours ELSE -hours END) as balance
FROM time_banking_transactions
GROUP BY user_id;
```

### View RLS policies
```sql
SELECT schemaname, tablename, policyname, permissive, roles, cmd, qual
FROM pg_policies
WHERE tablename = 'time_banking_requests';
```

---

## Success Criteria

All tests pass when:
- ✅ Requests are created with status "open" and provider_id NULL
- ✅ Available tab shows only open requests from other users
- ✅ My Requests tab shows only user's own open requests
- ✅ Offering help immediately changes status to "accepted"
- ✅ Accepted tab shows requests where user is the provider
- ✅ History tab shows completed requests
- ✅ Time credits transfer correctly on completion
- ✅ No RLS policy violations in Supabase logs

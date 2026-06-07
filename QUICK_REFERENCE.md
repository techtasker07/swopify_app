# Time Banking System - Quick Reference

## 🚀 Quick Start

### 1. Apply Database Migration
```bash
# In Supabase SQL Editor, run:
time_banking_updates_migration.sql
```

### 2. Verify Changes
```sql
-- Check new columns exist
SELECT column_name, data_type 
FROM information_schema.columns 
WHERE table_name = 'time_banking_requests' 
AND column_name IN ('requester_name', 'provider_name', 'provider_message');
```

### 3. Test the Flow
1. Create request → appears in "My Requests" (open)
2. Other user offers help → moves to their "Accepted" tab
3. Complete request → appears in "History" tab

---

## 📊 Status Flow

```
CREATE → open → accepted → completed
         ↓        ↓          ↓
    My Requests  Accepted  History
```

---

## 🗂️ Tab Logic Summary

| Tab | Shows | Filter |
|-----|-------|--------|
| **Available** | Open requests from others | `status='open'` AND `provider_id=NULL` AND `requester_id≠me` |
| **My Requests** | My open requests | `requester_id=me` AND `status='open'` |
| **Accepted** | Requests I'm helping with | `provider_id=me` AND `status='accepted'` |
| **History** | My completed requests | `requester_id=me` AND `status='completed'` |

---

## 🔑 Key Field Changes

| Old Field | New Field | Notes |
|-----------|-----------|-------|
| `helper_id` | `provider_id` | Matches DB schema |
| `helper_name` | `provider_name` | Stored in DB |
| `helper_message` | `provider_message` | Stored in DB |
| Status: `'pending'` | Status: `'open'` | Matches DB schema |

---

## 📝 Database Schema

### New Columns Added
```sql
requester_name VARCHAR(255)  -- Display name of requester
provider_name VARCHAR(255)   -- Display name of provider
provider_message TEXT        -- Message when offering help
```

### Status Values
- `'open'` - Request created, no provider assigned
- `'accepted'` - Provider assigned, work in progress
- `'completed'` - Work finished, credits transferred
- `'cancelled'` - Request cancelled (not implemented in UI)

---

## 🔒 RLS Policies

### View Policy
Users can see:
- ✅ Their own requests (requester or provider)
- ✅ All open requests (no provider)
- ❌ Other users' accepted/completed requests

### Update Policy
Users can update:
- ✅ Their own requests (as requester)
- ✅ Requests they're providing (as provider)
- ✅ Open requests (to accept them)

---

## 🧪 Testing Checklist

- [ ] Create request → status='open', provider_id=NULL
- [ ] Request appears in creator's "My Requests"
- [ ] Request appears in others' "Available"
- [ ] Offer help → status='accepted', provider_id set
- [ ] Request moves to provider's "Accepted"
- [ ] Request leaves "Available" and "My Requests"
- [ ] Complete → status='completed', appears in "History"
- [ ] Time credits transfer correctly

---

## 🐛 Common Issues

### Request not in Available tab
- Check: Is status='open'?
- Check: Is provider_id NULL?
- Check: Are you viewing as different user?

### Cannot offer help
- Check: Are you logged in?
- Check: RLS policies applied?
- Check: Supabase logs for errors

### Credits not updating
- Check: Transactions created?
- Check: Transaction types correct?
- Check: Balance calculation in _loadData()

---

## 📞 Support Queries

### View all requests
```sql
SELECT id, title, status, requester_name, provider_name, hours_requested
FROM time_banking_requests
ORDER BY created_at DESC;
```

### Check user balance
```sql
SELECT 
    user_id,
    SUM(CASE WHEN transaction_type = 'earned' THEN hours ELSE -hours END) as balance
FROM time_banking_transactions
GROUP BY user_id;
```

### View recent transactions
```sql
SELECT user_id, transaction_type, hours, description, created_at
FROM time_banking_transactions
ORDER BY created_at DESC
LIMIT 10;
```

---

## 📚 Documentation Files

- `TIME_BANKING_UPDATE_README.md` - Detailed overview
- `DEPLOYMENT_CHECKLIST.md` - Step-by-step deployment
- `TESTING_GUIDE.md` - Comprehensive test scenarios
- `TIME_BANKING_FLOW.md` - Visual flow diagrams
- `time_banking_updates_migration.sql` - Database migration

---

## ✅ Success Indicators

System is working correctly when:
1. ✅ New requests have status='open' and provider_id=NULL
2. ✅ Tabs show correct requests based on user role
3. ✅ Status transitions happen immediately
4. ✅ Time credits transfer on completion
5. ✅ No RLS policy violations in logs
6. ✅ All users can see available requests
7. ✅ Accepted requests are private to requester/provider

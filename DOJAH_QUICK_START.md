# Dojah Verification - Quick Start Guide

## ✅ What's Done

1. **Edge Function Deployed**: `https://aaoegnyzfrrvkowynuqm.supabase.co/functions/v1/dojah-verify`
2. **Flutter Service Created**: `lib/services/verification_service.dart`
3. **UI Screen Created**: `lib/screens/enhanced_verification_screen.dart`
4. **Dojah Credentials Configured** in Edge Function

## 🚀 Next Steps

### Step 1: Run Database Migration

Go to your Supabase SQL Editor and run:

```sql
-- Run this migration: dojah_verification_migration.sql
```

Or copy-paste the contents of `dojah_verification_migration.sql` into the SQL Editor.

### Step 2: Add Navigation to Settings

Add this to your Settings screen where you want the verification option:

```dart
import 'enhanced_verification_screen.dart'; // Add this import at top

// Then add this ListTile in your settings menu:
ListTile(
  leading: Icon(Icons.verified_user, color: AppColors.primary),
  title: Text('Identity Verification'),
  subtitle: Text('Verify your identity with BVN, NIN, or CAC'),
  trailing: Icon(Icons.arrow_forward_ios, size: 16),
  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EnhancedVerificationScreen(),
      ),
    );
  },
),
```

### Step 3: Test with Sandbox Data

Use these test credentials:

**Test BVN**: `22222222222`
**Test NIN**: `12345678901`
**Test Phone**: `+2348012345678`
**Test CAC**: `RC123456`

### Step 4: Test the Flow

1. Open your app
2. Go to Settings
3. Tap "Identity Verification"
4. Select "BVN" verification type
5. Enter: `22222222222`
6. Tap "Verify Identity"
7. Wait 2-5 seconds
8. You should see success message!

### Step 5: Verify Database Updates

After successful verification, check in Supabase SQL Editor:

```sql
-- Check verification requests
SELECT * FROM verification_requests 
ORDER BY created_at DESC 
LIMIT 5;

-- Check profile updates
SELECT 
  id, 
  full_name,
  bvn_verified, 
  nin_verified, 
  phone_verified,
  business_verified,
  verification_status
FROM profiles 
WHERE bvn_verified = true 
OR nin_verified = true;
```

## 📱 How It Works

1. **User enters verification info** → Flutter app validates format
2. **App calls VerificationService** → Creates pending request in database
3. **Service calls Edge Function** → Sends data to Dojah API
4. **Dojah verifies identity** → Returns verification result
5. **Edge Function updates database** → Marks as verified
6. **User sees success message** → Profile updated with verified status

## 🔧 Troubleshooting

### "User not authenticated"
- Make sure user is logged in
- Check auth token is valid

### "Verification failed"
- Check Edge Function logs in Supabase dashboard
- Verify test data is correct
- Ensure database migration was run

### "Pending request exists"
- User already has a pending verification
- Wait 30 minutes or delete the pending request

### Function not found
- Ensure Edge Function is deployed
- Check function name is exactly `dojah-verify`

## 🎯 Production Checklist

Before going live:

- [ ] Run database migration
- [ ] Test all verification types (BVN, NIN, Phone, CAC)
- [ ] Test error scenarios
- [ ] Add navigation in Settings
- [ ] Test with real user accounts
- [ ] Monitor Edge Function logs
- [ ] Check Dojah API usage/costs
- [ ] Add user notifications for verification status

## 📊 Monitoring

### Check Edge Function Logs
In Supabase Dashboard → Edge Functions → dojah-verify → Logs

### Check Verification Success Rate
```sql
SELECT 
  verification_type,
  status,
  COUNT(*) as count
FROM verification_requests
GROUP BY verification_type, status
ORDER BY verification_type, status;
```

### Check Recent Verifications
```sql
SELECT 
  vr.verification_type,
  vr.status,
  vr.created_at,
  vr.verified_at,
  p.full_name,
  p.email
FROM verification_requests vr
JOIN profiles p ON vr.user_id = p.id
ORDER BY vr.created_at DESC
LIMIT 20;
```

## 🔐 Security Notes

✅ **Good**:
- API credentials stored server-side only
- Never exposed to client
- RLS policies protect user data
- Users can only see their own verifications

## 💰 Dojah Pricing

Check your plan limits:
- **Free**: 100 requests/month
- **Starter**: 1,000 requests/month
- **Professional**: 10,000 requests/month

Monitor usage at: https://dashboard.dojah.io

## 📞 Support

- **Dojah Docs**: https://docs.dojah.io
- **Dojah Support**: support@dojah.io
- **Dashboard**: https://dashboard.dojah.io

## 🎉 You're Ready!

Your Dojah verification system is fully set up and ready to use. Just complete the 5 steps above and you're good to go!

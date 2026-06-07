# Dojah Verification System Setup Guide

## Overview
This guide walks you through setting up the Dojah identity verification system integrated with your Flutter app and Supabase backend.

## Credentials
- **API Token**: `tUjlQBsX3RMiC7va`
- **App ID**: `6a0f196f6e604efdf50b403b`
- **Production Public Key**: `prod_pk_2ilhG00rHz1dYbbHEontaXSMi`

## Step 1: Deploy the Supabase Edge Function

### 1.1 Install Supabase CLI
```bash
npm install -g supabase
```

### 1.2 Login to Supabase
```bash
supabase login
```

### 1.3 Link your project
```bash
supabase link --project-ref YOUR_PROJECT_REF
```

### 1.4 Deploy the Edge Function
```bash
supabase functions deploy dojah-verify
```

### 1.5 Set Environment Variables (Optional - if you want to use env vars instead of hardcoded)
```bash
supabase secrets set DOJAH_API_KEY=tUjlQBsX3RMiC7va
supabase secrets set DOJAH_APP_ID=6a0f196f6e604efdf50b403b
supabase secrets set DOJAH_PUBLIC_KEY=prod_pk_2ilhG00rHz1dYbbHEontaXSMi
```

## Step 2: Database Setup

Run the verification system migration:

```sql
-- Already created in verification_system_migration.sql
-- Run it in your Supabase SQL Editor if not already done
```

## Step 3: Test the Integration

### 3.1 Test BVN Verification
```dart
final result = await VerificationService().verifyBVN('12345678901');
if (result['success']) {
  print('BVN Verified: ${result['data']}');
} else {
  print('Error: ${result['error']}');
}
```

### 3.2 Test NIN Verification
```dart
final result = await VerificationService().verifyNIN('12345678901');
```

### 3.3 Test Phone Verification
```dart
final result = await VerificationService().verifyPhoneNumber('+2348012345678');
```

### 3.4 Test Business (CAC) Verification
```dart
final result = await VerificationService().verifyCAC('RC123456');
```

## Step 4: Verification Flow

### User Journey:
1. User navigates to Settings → Verification
2. User selects verification type (BVN, NIN, Phone, CAC, Driver's License)
3. User enters required information
4. App calls `VerificationService` method
5. Service creates a pending request in database
6. Service calls Supabase Edge Function
7. Edge Function calls Dojah API
8. Dojah returns verification result
9. Edge Function updates database with result
10. User sees success/failure message

## Step 5: Supported Verification Types

### 1. BVN (Bank Verification Number)
- **Format**: 11 digits
- **Endpoint**: `/api/v1/kyc/bvn`
- **Returns**: Name, DOB, Phone, Address

### 2. NIN (National Identity Number)
- **Format**: 11 digits
- **Endpoint**: `/api/v1/kyc/nin`
- **Returns**: Name, DOB, Phone, Address

### 3. Phone Number
- **Format**: +234XXXXXXXXXX
- **Endpoint**: `/api/v1/kyc/phone_number`
- **Returns**: Phone owner details

### 4. Driver's License
- **Format**: License number
- **Endpoint**: `/api/v1/kyc/dl`
- **Returns**: License holder details

### 5. Business Registration (CAC)
- **Format**: RC/BN/IT/LLP + numbers
- **Endpoint**: `/api/v1/kyb/cac`
- **Returns**: Company details

## Step 6: Error Handling

The system handles various error scenarios:

- **Invalid format**: Client-side validation before API call
- **Duplicate requests**: Checks for pending verifications
- **API failures**: Returns error message to user
- **Network issues**: Graceful error handling

## Step 7: Security Considerations

✅ **Implemented**:
- API credentials stored in Edge Function (server-side)
- Never exposed to client
- RLS policies on verification_requests table
- User can only see their own requests

## Step 8: Monitoring

### Check verification status:
```sql
SELECT 
  user_id,
  verification_type,
  status,
  created_at,
  verified_at
FROM verification_requests
WHERE status = 'verified'
ORDER BY verified_at DESC;
```

### Check failed verifications:
```sql
SELECT 
  user_id,
  verification_type,
  status,
  verification_data->>'error' as error_message
FROM verification_requests
WHERE status = 'failed'
ORDER BY created_at DESC;
```

## Step 9: Testing with Dojah Sandbox

For testing, Dojah provides test credentials:

### Test BVN:
- `22222222222` - Valid test BVN

### Test NIN:
- `12345678901` - Valid test NIN

### Test Phone:
- `+2348012345678` - Valid test phone

## Step 10: Production Checklist

- [ ] Edge Function deployed
- [ ] Database migration applied
- [ ] RLS policies enabled
- [ ] API credentials configured
- [ ] Error logging setup
- [ ] User notifications configured
- [ ] Test all verification types
- [ ] Monitor API usage/costs

## API Rate Limits

Dojah API limits (check your plan):
- Free tier: 100 requests/month
- Starter: 1,000 requests/month
- Professional: 10,000 requests/month

## Support

- **Dojah Documentation**: https://docs.dojah.io
- **Dojah Support**: support@dojah.io
- **Dashboard**: https://dashboard.dojah.io

## Next Steps

1. Deploy the Edge Function
2. Test with sandbox credentials
3. Switch to production credentials
4. Monitor verification success rates
5. Add user notifications for verification status changes

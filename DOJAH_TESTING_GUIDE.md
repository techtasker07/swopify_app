# Dojah Verification Testing Guide

## Test Credentials

Dojah provides sandbox test data for development:

### Test BVN
```
22222222222
```

### Test NIN
```
12345678901
```

### Test Phone
```
+2348012345678
```

### Test CAC/RC Number
```
RC123456
```

## Testing Steps

### 1. Test Edge Function Directly

Use curl or Postman to test the Edge Function:

```bash
curl -X POST https://YOUR_PROJECT_REF.supabase.co/functions/v1/dojah-verify \
  -H "Authorization: Bearer YOUR_ANON_KEY" \
  -H "Content-Type: application/json" \
  -d '{
    "type": "bvn",
    "data": {"bvn": "22222222222"},
    "userId": "YOUR_USER_ID"
  }'
```

Expected Response:
```json
{
  "success": true,
  "data": {
    "verified": true,
    "full_name": "John Doe",
    "date_of_birth": "1990-01-01",
    "phone_number": "+2348012345678",
    "address": "123 Test Street, Lagos"
  },
  "message": "Verification successful"
}
```

### 2. Test from Flutter App

#### Test BVN Verification
```dart
void testBVNVerification() async {
  final service = VerificationService();
  
  print('Testing BVN verification...');
  final result = await service.verifyBVN('22222222222');
  
  if (result['success']) {
    print('✅ BVN Verification Success');
    print('Data: ${result['data']}');
  } else {
    print('❌ BVN Verification Failed');
    print('Error: ${result['error']}');
  }
}
```

#### Test NIN Verification
```dart
void testNINVerification() async {
  final service = VerificationService();
  
  print('Testing NIN verification...');
  final result = await service.verifyNIN('12345678901');
  
  if (result['success']) {
    print('✅ NIN Verification Success');
    print('Data: ${result['data']}');
  } else {
    print('❌ NIN Verification Failed');
    print('Error: ${result['error']}');
  }
}
```

#### Test Phone Verification
```dart
void testPhoneVerification() async {
  final service = VerificationService();
  
  print('Testing Phone verification...');
  final result = await service.verifyPhoneNumber('+2348012345678');
  
  if (result['success']) {
    print('✅ Phone Verification Success');
    print('Data: ${result['data']}');
  } else {
    print('❌ Phone Verification Failed');
    print('Error: ${result['error']}');
  }
}
```

#### Test CAC Verification
```dart
void testCACVerification() async {
  final service = VerificationService();
  
  print('Testing CAC verification...');
  final result = await service.verifyCAC('RC123456');
  
  if (result['success']) {
    print('✅ CAC Verification Success');
    print('Data: ${result['data']}');
  } else {
    print('❌ CAC Verification Failed');
    print('Error: ${result['error']}');
  }
}
```

### 3. Test Database Updates

After successful verification, check the database:

```sql
-- Check verification requests
SELECT 
  id,
  user_id,
  verification_type,
  status,
  created_at,
  verified_at,
  verification_data
FROM verification_requests
WHERE user_id = 'YOUR_USER_ID'
ORDER BY created_at DESC;

-- Check profile updates
SELECT 
  id,
  bvn_verified,
  nin_verified,
  phone_verified,
  business_verified,
  verification_status,
  verified_at
FROM profiles
WHERE id = 'YOUR_USER_ID';
```

### 4. Test Error Scenarios

#### Invalid Format
```dart
// Should fail validation
await service.verifyBVN('123'); // Too short
await service.verifyNIN('abc'); // Not numeric
await service.verifyPhoneNumber('08012345678'); // Missing country code
await service.verifyCAC('123456'); // Missing prefix
```

#### Duplicate Request
```dart
// Submit same verification twice
await service.verifyBVN('22222222222');
await service.verifyBVN('22222222222'); // Should fail with "pending request" error
```

#### Network Error
```dart
// Test with airplane mode or no internet
// Should show appropriate error message
```

### 5. Test UI Flow

1. **Navigate to Verification Screen**
   - Open app
   - Go to Settings
   - Tap "Verify Identity"

2. **Select Verification Type**
   - Tap BVN chip
   - Verify form changes to BVN input

3. **Enter Test Data**
   - Enter: `22222222222`
   - Tap "Verify Identity"

4. **Check Loading State**
   - Button should show loading indicator
   - Form should be disabled

5. **Check Success State**
   - Green success message appears
   - Verification status updates
   - Check mark appears on BVN chip

6. **Repeat for Other Types**
   - Test NIN, Phone, CAC, License

### 6. Test Verification Status Display

```dart
void testVerificationStatus() async {
  final service = VerificationService();
  
  final bvnVerified = await service.isBVNVerified();
  final ninVerified = await service.isNINVerified();
  final phoneVerified = await service.isPhoneVerified();
  final cacVerified = await service.isCACVerified();
  
  print('BVN Verified: $bvnVerified');
  print('NIN Verified: $ninVerified');
  print('Phone Verified: $phoneVerified');
  print('CAC Verified: $cacVerified');
}
```

### 7. Test Verification History

```dart
void testVerificationHistory() async {
  final service = VerificationService();
  
  final requests = await service.getVerificationRequests();
  
  print('Total Requests: ${requests.length}');
  for (var request in requests) {
    print('Type: ${request.verificationType}');
    print('Status: ${request.status}');
    print('Created: ${request.createdAt}');
    print('---');
  }
}
```

## Expected Dojah API Responses

### Successful BVN Response
```json
{
  "entity": {
    "firstname": "John",
    "lastname": "Doe",
    "birthdate": "1990-01-01",
    "phone": "+2348012345678",
    "address": "123 Test Street, Lagos"
  }
}
```

### Successful NIN Response
```json
{
  "entity": {
    "firstname": "Jane",
    "lastname": "Smith",
    "birthdate": "1985-05-15",
    "phone": "+2348098765432",
    "address": "456 Sample Road, Abuja"
  }
}
```

### Successful CAC Response
```json
{
  "entity": {
    "name": "Test Company Limited",
    "rc_number": "RC123456",
    "registration_date": "2020-01-01",
    "address": "789 Business Avenue, Lagos"
  }
}
```

### Error Response
```json
{
  "error": true,
  "message": "Invalid BVN provided"
}
```

## Monitoring & Debugging

### Check Edge Function Logs
```bash
supabase functions logs dojah-verify
```

### Check Database Logs
```sql
-- Failed verifications
SELECT * FROM verification_requests 
WHERE status = 'failed' 
ORDER BY created_at DESC 
LIMIT 10;

-- Recent verifications
SELECT * FROM verification_requests 
ORDER BY created_at DESC 
LIMIT 20;
```

### Common Issues

1. **"User not authenticated"**
   - Ensure user is logged in
   - Check auth token is valid

2. **"Verification failed"**
   - Check Dojah API credentials
   - Verify test data is correct
   - Check Edge Function logs

3. **"Pending request exists"**
   - User already has pending verification
   - Wait for current request to complete
   - Or cancel/delete pending request

4. **Network timeout**
   - Dojah API may be slow
   - Increase timeout in Edge Function
   - Add retry logic

## Production Testing Checklist

- [ ] Test all verification types
- [ ] Test with real credentials (not sandbox)
- [ ] Test error handling
- [ ] Test duplicate prevention
- [ ] Test database updates
- [ ] Test UI feedback
- [ ] Test verification status display
- [ ] Test verification history
- [ ] Monitor API usage
- [ ] Check success/failure rates

## Performance Benchmarks

- **BVN Verification**: ~2-5 seconds
- **NIN Verification**: ~2-5 seconds
- **Phone Verification**: ~1-3 seconds
- **CAC Verification**: ~3-7 seconds
- **Driver's License**: ~2-5 seconds

## Support

If tests fail:
1. Check Edge Function logs
2. Verify Dojah credentials
3. Check database schema
4. Review error messages
5. Contact Dojah support if API issues

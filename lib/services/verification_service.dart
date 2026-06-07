import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/verification_request.dart';

class VerificationService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Validate BVN format (11 digits)
  bool validateBVN(String bvn) {
    final bvnRegex = RegExp(r'^\d{11}$');
    return bvnRegex.hasMatch(bvn.trim());
  }

  // Validate NIN format (11 digits)
  bool validateNIN(String nin) {
    final ninRegex = RegExp(r'^\d{11}$');
    return ninRegex.hasMatch(nin.trim());
  }

  // Validate CAC format (RC followed by digits)
  bool validateCAC(String cac) {
    final cacRegex = RegExp(r'^(RC|BN|IT|LLP)\d+$', caseSensitive: false);
    return cacRegex.hasMatch(cac.trim().toUpperCase());
  }

  // Validate phone number format
  bool validatePhoneNumber(String phone) {
    final phoneRegex = RegExp(r'^\+?234\d{10}$');
    return phoneRegex.hasMatch(phone.trim());
  }

  // Verify BVN via Dojah
  Future<Map<String, dynamic>> verifyBVN(
    String bvn, {
    String firstName = '',
    String lastName = '',
    String phoneNumber = '',
  }) async {
    try {
      if (!validateBVN(bvn)) {
        throw Exception('Invalid BVN format. Must be 11 digits.');
      }

      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) throw Exception('User not authenticated');

      // Check for pending verification
      final hasPending = await _hasPendingVerification(userId, 'bvn');
      if (hasPending) {
        throw Exception('You already have a pending BVN verification request');
      }

      // Create verification request
      await _supabase.from('verification_requests').insert({
        'user_id': userId,
        'verification_type': 'bvn',
        'verification_data': {
          'bvn': bvn,
          'expected_first_name': firstName.trim(),
          'expected_last_name': lastName.trim(),
          'expected_phone_number': phoneNumber.trim(),
        },
        'status': 'pending',
      });

      // Call Dojah verification via Edge Function
      final response = await _supabase.functions.invoke(
        'dojah-verify',
        body: {
          'type': 'bvn',
          'data': {
            'bvn': bvn,
            'expected_first_name': firstName.trim(),
            'expected_last_name': lastName.trim(),
            'expected_phone_number': phoneNumber.trim(),
          },
          'userId': userId,
        },
      );

      if (response.data['success'] == true) {
        await _supabase
            .from('profiles')
            .update({
              'bvn_verified': true,
              'nin_verified': true,
              'verification_status': 'verified',
              'verified_at': DateTime.now().toIso8601String(),
            })
            .eq('id', userId);

        return {
          'success': true,
          'message': 'BVN and NIN verified successfully',
          'data': response.data['data'],
        };
      } else {
        throw Exception(response.data['error'] ?? 'Verification failed');
      }
    } catch (e) {
      return {
        'success': false,
        'error': e.toString().replaceAll('Exception: ', ''),
      };
    }
  }

  // Verify NIN via Dojah
  Future<Map<String, dynamic>> verifyNIN(
    String nin, {
    String firstName = '',
    String lastName = '',
    String phoneNumber = '',
  }) async {
    try {
      if (!validateNIN(nin)) {
        throw Exception('Invalid NIN format. Must be 11 digits.');
      }

      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) throw Exception('User not authenticated');

      final hasPending = await _hasPendingVerification(userId, 'nin');
      if (hasPending) {
        throw Exception('You already have a pending NIN verification request');
      }

      await _supabase.from('verification_requests').insert({
        'user_id': userId,
        'verification_type': 'nin',
        'verification_data': {
          'nin': nin,
          'expected_first_name': firstName.trim(),
          'expected_last_name': lastName.trim(),
          'expected_phone_number': phoneNumber.trim(),
        },
        'status': 'pending',
      });

      final response = await _supabase.functions.invoke(
        'dojah-verify',
        body: {
          'type': 'nin',
          'data': {
            'nin': nin,
            'expected_first_name': firstName.trim(),
            'expected_last_name': lastName.trim(),
            'expected_phone_number': phoneNumber.trim(),
          },
          'userId': userId,
        },
      );

      if (response.data['success'] == true) {
        await _supabase
            .from('profiles')
            .update({
              'nin_verified': true,
              'verification_status': 'verified',
              'verified_at': DateTime.now().toIso8601String(),
            })
            .eq('id', userId);

        return {
          'success': true,
          'message': 'NIN verified successfully',
          'data': response.data['data'],
        };
      } else {
        throw Exception(response.data['error'] ?? 'Verification failed');
      }
    } catch (e) {
      return {
        'success': false,
        'error': e.toString().replaceAll('Exception: ', ''),
      };
    }
  }

  // Verify Phone Number via Dojah
  Future<Map<String, dynamic>> verifyPhoneNumber(String phoneNumber) async {
    try {
      if (!validatePhoneNumber(phoneNumber)) {
        throw Exception('Invalid phone number format. Must be +234XXXXXXXXXX');
      }

      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) throw Exception('User not authenticated');

      await _supabase.from('verification_requests').insert({
        'user_id': userId,
        'verification_type': 'phone',
        'verification_data': {'phone_number': phoneNumber},
        'status': 'pending',
      });

      final response = await _supabase.functions.invoke(
        'dojah-verify',
        body: {
          'type': 'phone',
          'data': {'phone_number': phoneNumber},
          'userId': userId,
        },
      );

      if (response.data['success'] == true) {
        return {
          'success': true,
          'message': 'Phone number verified successfully',
          'data': response.data['data'],
        };
      } else {
        throw Exception(response.data['error'] ?? 'Verification failed');
      }
    } catch (e) {
      return {
        'success': false,
        'error': e.toString().replaceAll('Exception: ', ''),
      };
    }
  }

  // Verify Business Registration (CAC) via Dojah
  Future<Map<String, dynamic>> verifyCAC(
    String rcNumber, {
    String businessName = '',
  }) async {
    try {
      if (!validateCAC(rcNumber)) {
        throw Exception(
          'Invalid CAC format. Must start with RC, BN, IT, or LLP followed by numbers.',
        );
      }

      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) throw Exception('User not authenticated');

      final hasPending = await _hasPendingVerification(userId, 'business');
      if (hasPending) {
        throw Exception('You already have a pending CAC verification request');
      }

      await _supabase.from('verification_requests').insert({
        'user_id': userId,
        'verification_type': 'business',
        'verification_data': {
          'rc_number': rcNumber.toUpperCase(),
          'expected_business_name': businessName.trim(),
        },
        'status': 'pending',
      });

      final response = await _supabase.functions.invoke(
        'dojah-verify',
        body: {
          'type': 'business',
          'data': {
            'rc_number': rcNumber.toUpperCase(),
            'expected_business_name': businessName.trim(),
          },
          'userId': userId,
        },
      );

      if (response.data['success'] == true) {
        await _supabase
            .from('profiles')
            .update({
              'business_verified': true,
              'verification_status': 'verified',
              'verified_at': DateTime.now().toIso8601String(),
            })
            .eq('id', userId);

        return {
          'success': true,
          'message': 'Business registration verified successfully',
          'data': response.data['data'],
        };
      } else {
        throw Exception(response.data['error'] ?? 'Verification failed');
      }
    } catch (e) {
      return {
        'success': false,
        'error': e.toString().replaceAll('Exception: ', ''),
      };
    }
  }

  // Verify Driver's License via Dojah
  Future<Map<String, dynamic>> verifyDriversLicense(
    String licenseNumber,
  ) async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) throw Exception('User not authenticated');

      await _supabase.from('verification_requests').insert({
        'user_id': userId,
        'verification_type': 'drivers_license',
        'verification_data': {'license_number': licenseNumber},
        'status': 'pending',
      });

      final response = await _supabase.functions.invoke(
        'dojah-verify',
        body: {
          'type': 'drivers_license',
          'data': {'license_number': licenseNumber},
          'userId': userId,
        },
      );

      if (response.data['success'] == true) {
        return {
          'success': true,
          'message': 'Driver\'s License verified successfully',
          'data': response.data['data'],
        };
      } else {
        throw Exception(response.data['error'] ?? 'Verification failed');
      }
    } catch (e) {
      return {
        'success': false,
        'error': e.toString().replaceAll('Exception: ', ''),
      };
    }
  }

  // Get user's verification requests
  Future<List<VerificationRequest>> getVerificationRequests() async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) throw Exception('User not authenticated');

      final response = await _supabase
          .from('verification_requests')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      return (response as List)
          .map((json) => VerificationRequest.fromJson(json))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch verification requests: ${e.toString()}');
    }
  }

  // Get verification status for a specific type
  Future<VerificationRequest?> getLatestVerification(String type) async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) return null;

      final response =
          await _supabase
              .from('verification_requests')
              .select()
              .eq('user_id', userId)
              .eq('verification_type', type)
              .order('created_at', ascending: false)
              .limit(1)
              .maybeSingle();

      if (response == null) return null;
      return VerificationRequest.fromJson(response);
    } catch (e) {
      return null;
    }
  }

  // Check if user has verified BVN
  Future<bool> isBVNVerified() async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) return false;

      final response =
          await _supabase
              .from('profiles')
              .select('bvn_verified')
              .eq('id', userId)
              .single();

      return response['bvn_verified'] ?? false;
    } catch (e) {
      return false;
    }
  }

  // Check if user has verified NIN
  Future<bool> isNINVerified() async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) return false;

      final response =
          await _supabase
              .from('profiles')
              .select('nin_verified')
              .eq('id', userId)
              .single();

      return response['nin_verified'] ?? false;
    } catch (e) {
      return false;
    }
  }

  // Check if user has verified CAC
  Future<bool> isCACVerified() async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) return false;

      final response =
          await _supabase
              .from('profiles')
              .select('business_verified,verification_status')
              .eq('id', userId)
              .single();

      return response['business_verified'] == true ||
          response['verification_status'] == 'verified';
    } catch (e) {
      return false;
    }
  }

  // Check if user has verified phone
  Future<bool> isPhoneVerified() async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) return false;

      final response =
          await _supabase
              .from('profiles')
              .select('phone_verified')
              .eq('id', userId)
              .single();

      return response['phone_verified'] ?? false;
    } catch (e) {
      return false;
    }
  }

  // Helper: Check for pending verification
  Future<bool> _hasPendingVerification(String userId, String type) async {
    try {
      final response =
          await _supabase
              .from('verification_requests')
              .select('id')
              .eq('user_id', userId)
              .eq('verification_type', type)
              .eq('status', 'pending')
              .maybeSingle();

      return response != null;
    } catch (e) {
      return false;
    }
  }

  // Subscribe to verification status changes
  Stream<VerificationRequest> watchVerificationStatus(String requestId) {
    return _supabase
        .from('verification_requests')
        .stream(primaryKey: ['id'])
        .eq('id', requestId)
        .map((data) => VerificationRequest.fromJson(data.first));
  }
}

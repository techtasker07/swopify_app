import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class VerificationGuard {
  static final SupabaseClient _supabase = Supabase.instance.client;

  static Future<bool> hasPersonalVerification({String? userId}) async {
    final id = userId ?? _supabase.auth.currentUser?.id;
    if (id == null) return false;

    try {
      final profile =
          await _supabase
              .from('profiles')
              .select('bvn_verified,nin_verified')
              .eq('id', id)
              .maybeSingle();

      return profile?['bvn_verified'] == true ||
          profile?['nin_verified'] == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> hasBusinessVerification({String? userId}) async {
    final id = userId ?? _supabase.auth.currentUser?.id;
    if (id == null) return false;

    try {
      final profile =
          await _supabase
              .from('profiles')
              .select('user_type,business_verified,verification_status')
              .eq('id', id)
              .maybeSingle();

      return profile?['user_type'] == 'business' &&
          (profile?['business_verified'] == true ||
              profile?['verification_status'] == 'verified');
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isBusinessAccount({String? userId}) async {
    final id = userId ?? _supabase.auth.currentUser?.id;
    if (id == null) return false;

    try {
      final profile =
          await _supabase
              .from('profiles')
              .select('user_type')
              .eq('id', id)
              .maybeSingle();
      return profile?['user_type'] == 'business';
    } catch (_) {
      return false;
    }
  }

  static Future<void> requirePersonalVerification(String userId) async {
    if (!await hasPersonalVerification(userId: userId)) {
      throw Exception(
        'Please verify your BVN or NIN before adding items or making transactions.',
      );
    }
  }

  static Future<void> requireBusinessVerification(String userId) async {
    if (!await hasBusinessVerification(userId: userId)) {
      throw Exception(
        'Please verify your CAC before using business marketplace features.',
      );
    }
  }

  static Future<void> requireAccountVerification(String userId) async {
    if (await isBusinessAccount(userId: userId)) {
      await requireBusinessVerification(userId);
    } else {
      await requirePersonalVerification(userId);
    }
  }

  static Future<bool> ensurePersonalVerification(
    BuildContext context, {
    String action = 'continue',
  }) async {
    if (await hasPersonalVerification()) return true;
    if (!context.mounted) return false;

    await _showVerificationDialog(
      context,
      title: 'Verification Required',
      message:
          'Please verify your BVN or NIN before you $action. BVN verification also verifies your NIN automatically.',
      buttonText: 'Verify BVN or NIN',
    );
    return false;
  }

  static Future<bool> ensureBusinessVerification(
    BuildContext context, {
    String action = 'continue',
  }) async {
    if (await hasBusinessVerification()) return true;
    if (!context.mounted) return false;

    await _showVerificationDialog(
      context,
      title: 'CAC Verification Required',
      message:
          'Please verify your CAC before you $action in the B2B marketplace.',
      buttonText: 'Verify CAC',
    );
    return false;
  }

  static Future<bool> ensureAccountVerification(
    BuildContext context, {
    String action = 'continue',
  }) async {
    if (await isBusinessAccount()) {
      return ensureBusinessVerification(context, action: action);
    }

    return ensurePersonalVerification(context, action: action);
  }

  static Future<void> _showVerificationDialog(
    BuildContext context, {
    required String title,
    required String message,
    required String buttonText,
  }) {
    return showDialog<void>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  context.push('/verification');
                },
                child: Text(buttonText),
              ),
            ],
          ),
    );
  }
}

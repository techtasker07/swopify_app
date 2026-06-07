import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();
  User? _user;
  bool _isLoading = true;

  User? get user => _user;
  bool get isAuthenticated => _user != null;
  bool get isLoading => _isLoading;

  AuthProvider() {
    // Seed initial auth state from the current user so the app
    // doesn't get stuck showing a loading screen on startup.
    _user = _authService.currentUser;
    _isLoading = false;
    _initializeAuth();
    _checkSessionValidity();
  }

  void _initializeAuth() {
    _authService.authStateChanges.listen((event) {
      _user = event.session?.user;
      notifyListeners();
    });
  }

  Future<void> _checkSessionValidity() async {
    final prefs = await SharedPreferences.getInstance();
    final lastLoginStr = prefs.getString('lastLogin');
    final session = _authService.currentSession;

    // Check custom timeout (e.g., 7 days)
    if (lastLoginStr != null) {
      final lastLogin = DateTime.parse(lastLoginStr);
      final now = DateTime.now();
      final difference = now.difference(lastLogin);
      if (difference > const Duration(days: 7)) {
        await _forceSignOut(prefs);
        return;
      }
    }

    // Check Supabase session expiry
    if (session != null && session.expiresAt != null) {
      final expiresAt = DateTime.fromMillisecondsSinceEpoch(session.expiresAt! * 1000);
      if (DateTime.now().isAfter(expiresAt)) {
        await _forceSignOut(prefs);
      }
    }
  }

  Future<void> _forceSignOut(SharedPreferences prefs) async {
    await prefs.remove('lastLogin');
    await _authService.signOut();
    _user = null;
    notifyListeners();
  }

  Future<void> signIn(String email, String password) async {
    try {
      final response = await _authService.signIn(email, password);
      _user = response.user;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('lastLogin', DateTime.now().toIso8601String());
      notifyListeners();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> signUp(String email, String password, String username) async {
    try {
      final response = await _authService.signUp(email, password, username);
      _user = response.user;
      notifyListeners();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> signOut() async {
    try {
      await _authService.signOut();
      _user = null;
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('lastLogin');
      notifyListeners();
    } catch (e) {
      rethrow;
    }
  }
}
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/location_service.dart';

class LocationProvider extends ChangeNotifier {
  final LocationService _locationService = LocationService();
  static const String _lastFetchKey = 'last_location_fetch_date';
  static const String _cachedLocationKey = 'cached_location';

  String? _currentState;
  bool _isLoading = false;
  String? _error;
  DateTime? _lastFetchDate;

  String? get currentState => _currentState;
  bool get isLoading => _isLoading;
  String? get error => _error;
  DateTime? get lastFetchDate => _lastFetchDate;

  LocationProvider() {
    _loadCachedLocation();
  }

  /// Load cached location and last fetch date from SharedPreferences
  Future<void> _loadCachedLocation() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _currentState = prefs.getString(_cachedLocationKey);
      final lastFetchString = prefs.getString(_lastFetchKey);
      if (lastFetchString != null) {
        _lastFetchDate = DateTime.parse(lastFetchString);
      }
      notifyListeners();
    } catch (e) {
      print('Error loading cached location: $e');
    }
  }

  /// Check if location was fetched today
  bool shouldFetchToday() {
    if (_lastFetchDate == null) return true;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final lastFetch = DateTime(
      _lastFetchDate!.year,
      _lastFetchDate!.month,
      _lastFetchDate!.day,
    );
    return lastFetch.isBefore(today);
  }

  /// Fetch current location from device GPS
  Future<void> fetchCurrentLocation() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final state = await _locationService.getCurrentState();
      _currentState = state;
      await _saveLocationData();
    } catch (e) {
      _error = e.toString();
      print('Error fetching location: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Set location manually (from user input)
  Future<void> setLocation(String location) async {
    _currentState = location;
    await _saveLocationData();
    notifyListeners();
  }

  /// Save location and timestamp to SharedPreferences
  Future<void> _saveLocationData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_currentState != null) {
        await prefs.setString(_cachedLocationKey, _currentState!);
      }
      _lastFetchDate = DateTime.now();
      await prefs.setString(_lastFetchKey, _lastFetchDate!.toIso8601String());
    } catch (e) {
      print('Error saving location data: $e');
    }
  }

  /// Clear location data
  void clearLocation() {
    _currentState = null;
    _error = null;
    notifyListeners();
  }
}

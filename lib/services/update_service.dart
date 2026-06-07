import 'dart:io';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'database_service.dart';
import 'apk_installer_service.dart';

class UpdateInfo {
  final String versionNumber;
  final int versionCode;
  final String downloadUrl;
  final String releaseNotes;
  final bool isCriticalUpdate;

  UpdateInfo({
    required this.versionNumber,
    required this.versionCode,
    required this.downloadUrl,
    required this.releaseNotes,
    required this.isCriticalUpdate,
  });

  factory UpdateInfo.fromMap(Map<String, dynamic> map) {
    return UpdateInfo(
      versionNumber: map['version_number'] ?? '',
      versionCode: map['version_code'] ?? 0,
      downloadUrl: map['download_url'] ?? '',
      releaseNotes: map['release_notes'] ?? '',
      isCriticalUpdate: map['is_critical_update'] ?? false,
    );
  }
}

class UpdateService {
  static const String _lastUpdateCheckKey = 'last_update_check';
  static const String _dismissedVersionsKey = 'dismissed_versions';
  static const String _apiBaseUrl = 'https://swopify.com'; // Update with your actual domain

  final DatabaseService _databaseService;

  UpdateService(this._databaseService);

  /// Check if an update is available by fetching from API
  Future<UpdateInfo?> checkForUpdates() async {
    try {
      // Get current app version
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersionCode = int.tryParse(packageInfo.buildNumber) ?? 0;

      debugPrint('Current app version: ${packageInfo.version} (build $currentVersionCode)');

      // Fetch latest version from API
      final response = await http.get(
        Uri.parse('$_apiBaseUrl/api/app-version'),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) {
        debugPrint('Failed to fetch version info: ${response.statusCode}');
        return null;
      }

      final data = json.decode(response.body) as Map<String, dynamic>;
      
      if (!data.containsKey('available') || data['available'] != true) {
        debugPrint('APK not available');
        return null;
      }

      final updateInfo = UpdateInfo.fromMap(data);
      
      debugPrint('Latest version: ${updateInfo.versionNumber} (build ${updateInfo.versionCode})');

      // Check if update is available (compare build numbers)
      if (updateInfo.versionCode > currentVersionCode) {
        debugPrint('Update available!');
        return updateInfo;
      }

      debugPrint('App is up to date');
      return null;
    } catch (e) {
      debugPrint('Error checking for updates: $e');
      return null;
    }
  }

  /// Check if user has dismissed this version
  Future<bool> hasUserDismissedVersion(String versionNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final dismissedVersions =
          prefs.getStringList(_dismissedVersionsKey) ?? [];
      return dismissedVersions.contains(versionNumber);
    } catch (e) {
      print('Error checking dismissed versions: $e');
      return false;
    }
  }

  /// Mark version as dismissed by user
  Future<void> dismissVersion(String versionNumber, String? userId) async {
    try {
      // Store locally
      final prefs = await SharedPreferences.getInstance();
      final dismissedVersions =
          prefs.getStringList(_dismissedVersionsKey) ?? [];
      if (!dismissedVersions.contains(versionNumber)) {
        dismissedVersions.add(versionNumber);
        await prefs.setStringList(_dismissedVersionsKey, dismissedVersions);
      }

      // Store in database if user is logged in
      if (userId != null) {
        await _databaseService.dismissUpdateVersion(userId, versionNumber);
      }
    } catch (e) {
      print('Error dismissing version: $e');
    }
  }

  /// Check if we should show update prompt
  Future<bool> shouldShowUpdatePrompt(UpdateInfo updateInfo) async {
    // Always show critical updates
    if (updateInfo.isCriticalUpdate) return true;

    // Check if user has dismissed this version
    final isDismissed = await hasUserDismissedVersion(updateInfo.versionNumber);
    if (isDismissed) return false;

    // Check if we've checked recently (avoid spam)
    final prefs = await SharedPreferences.getInstance();
    final lastCheck = prefs.getInt(_lastUpdateCheckKey) ?? 0;
    final now = DateTime.now().millisecondsSinceEpoch;
    const checkInterval = 24 * 60 * 60 * 1000; // 24 hours

    if (now - lastCheck < checkInterval) return false;

    // Update last check time
    await prefs.setInt(_lastUpdateCheckKey, now);

    return true;
  }

  /// Get current app version info
  Future<Map<String, String>> getCurrentVersionInfo() async {
    final packageInfo = await PackageInfo.fromPlatform();
    return {
      'version': packageInfo.version,
      'buildNumber': packageInfo.buildNumber,
      'appName': packageInfo.appName,
    };
  }

  /// Download and install update (Android only)
  Future<bool> downloadAndInstallUpdate(UpdateInfo updateInfo) async {
    if (!Platform.isAndroid) {
      debugPrint('Auto-update is only supported on Android');
      return false;
    }

    try {
      return await ApkInstallerService.instance.downloadAndInstallApk(
        updateInfo.downloadUrl,
        updateInfo.versionNumber,
      );
    } catch (e) {
      debugPrint('Error downloading and installing update: $e');
      return false;
    }
  }

  /// Get download progress (for Android updates)
  ValueNotifier<double> get downloadProgress =>
      ApkInstallerService.instance.downloadProgress;

  /// Get download status (for Android updates)
  ValueNotifier<String> get downloadStatus =>
      ApkInstallerService.instance.downloadStatus;

  /// Check if download is in progress
  ValueNotifier<bool> get isDownloading =>
      ApkInstallerService.instance.isDownloading;

  /// Cancel ongoing download
  void cancelDownload() {
    ApkInstallerService.instance.cancelDownload();
  }
}

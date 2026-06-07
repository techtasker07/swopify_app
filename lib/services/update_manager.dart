import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/update_dialog.dart';
import 'update_service.dart';
import 'database_service.dart';

class UpdateManager {
  static UpdateManager? _instance;
  static UpdateManager get instance => _instance ??= UpdateManager._();

  UpdateManager._();

  UpdateService? _updateService;
  bool _isCheckingForUpdates = false;

  void initialize(DatabaseService databaseService) {
    _updateService = UpdateService(databaseService);
  }

  /// Check for updates and show dialog if needed
  Future<void> checkAndShowUpdateIfAvailable(BuildContext context) async {
    if (_updateService == null || _isCheckingForUpdates) return;

    _isCheckingForUpdates = true;

    try {
      final updateInfo = await _updateService!.checkForUpdates();

      if (updateInfo == null) return;

      final shouldShow = await _updateService!.shouldShowUpdatePrompt(
        updateInfo,
      );

      if (!shouldShow) return;

      if (context.mounted) {
        _showUpdateDialog(context, updateInfo);
      }
    } catch (e) {
      print('Error checking for updates: $e');
    } finally {
      _isCheckingForUpdates = false;
    }
  }

  /// Show update dialog
  void _showUpdateDialog(BuildContext context, UpdateInfo updateInfo) {
    if (_updateService == null) return;

    showDialog(
      context: context,
      barrierDismissible: !updateInfo.isCriticalUpdate,
      builder:
          (context) => UpdateDialog(
            updateInfo: updateInfo,
            updateService: _updateService!,
            onDismiss: () => _dismissUpdate(context, updateInfo),
            onLater: () {
              // Just close dialog, will show again after 24 hours
            },
          ),
    );
  }

  /// Show update banner (less intrusive)
  Widget? buildUpdateBanner(BuildContext context) {
    return FutureBuilder<UpdateInfo?>(
      future: _getUpdateInfoForBanner(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();

        final updateInfo = snapshot.data!;

        return UpdateBanner(
          updateInfo: updateInfo,
          onTap: () => _showUpdateDialog(context, updateInfo),
          onDismiss:
              updateInfo.isCriticalUpdate
                  ? null
                  : () => _dismissUpdate(context, updateInfo),
        );
      },
    );
  }

  /// Get update info for banner display
  Future<UpdateInfo?> _getUpdateInfoForBanner() async {
    if (_updateService == null) return null;

    try {
      final updateInfo = await _updateService!.checkForUpdates();
      if (updateInfo == null) return null;

      // For banner, we're less strict about showing
      final isDismissed = await _updateService!.hasUserDismissedVersion(
        updateInfo.versionNumber,
      );

      return isDismissed && !updateInfo.isCriticalUpdate ? null : updateInfo;
    } catch (e) {
      return null;
    }
  }

  /// Dismiss update for this version
  Future<void> _dismissUpdate(
    BuildContext context,
    UpdateInfo updateInfo,
  ) async {
    if (_updateService == null) return;

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final userId = authProvider.user?.id;

      await _updateService!.dismissVersion(updateInfo.versionNumber, userId);
    } catch (e) {
      print('Error dismissing update: $e');
    }
  }

  /// Force check for updates (for manual refresh)
  Future<UpdateInfo?> forceCheckForUpdates() async {
    if (_updateService == null) return null;
    return await _updateService!.checkForUpdates();
  }

  /// Get current app version info
  Future<Map<String, String>> getCurrentVersionInfo() async {
    if (_updateService == null) return {};
    return await _updateService!.getCurrentVersionInfo();
  }
}

import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

class ApkInstallerService {
  static final ApkInstallerService _instance = ApkInstallerService._();
  static ApkInstallerService get instance => _instance;

  ApkInstallerService._();

  final Dio _dio = Dio();

  // Download progress callback
  ValueNotifier<double> downloadProgress = ValueNotifier<double>(0.0);
  ValueNotifier<String> downloadStatus = ValueNotifier<String>('');
  ValueNotifier<bool> isDownloading = ValueNotifier<bool>(false);

  /// Download and install APK from URL
  Future<bool> downloadAndInstallApk(
    String downloadUrl,
    String versionNumber,
  ) async {
    if (!Platform.isAndroid) {
      debugPrint('APK installation is only supported on Android');
      return false;
    }

    try {
      isDownloading.value = true;
      downloadStatus.value = 'Preparing download...';
      downloadProgress.value = 0.0;

      // Request storage permission
      final hasPermission = await _requestStoragePermission();
      if (!hasPermission) {
        downloadStatus.value = 'Storage permission denied';
        isDownloading.value = false;
        return false;
      }

      // Get download directory
      final directory = await getExternalStorageDirectory();
      if (directory == null) {
        downloadStatus.value = 'Cannot access storage';
        isDownloading.value = false;
        return false;
      }

      // Create downloads folder
      final downloadsPath = '${directory.path}/downloads';
      final downloadsDir = Directory(downloadsPath);
      if (!await downloadsDir.exists()) {
        await downloadsDir.create(recursive: true);
      }

      // Download file
      final fileName = 'swopify_v$versionNumber.apk';
      final filePath = '$downloadsPath/$fileName';

      downloadStatus.value = 'Downloading update...';

      await _dio.download(
        downloadUrl,
        filePath,
        onReceiveProgress: (received, total) {
          if (total != -1) {
            final progress = (received / total);
            downloadProgress.value = progress;
            downloadStatus.value =
                'Downloading: ${(progress * 100).toStringAsFixed(0)}%';
          }
        },
      );

      downloadStatus.value = 'Download complete. Installing...';
      downloadProgress.value = 1.0;

      // Install APK
      final installed = await _installApk(filePath);

      if (installed) {
        downloadStatus.value = 'Installation started';
      } else {
        downloadStatus.value = 'Installation failed';
      }

      isDownloading.value = false;
      return installed;
    } catch (e) {
      debugPrint('Error downloading/installing APK: $e');
      downloadStatus.value = 'Error: ${e.toString()}';
      isDownloading.value = false;
      return false;
    }
  }

  /// Request storage permission
  Future<bool> _requestStoragePermission() async {
    if (Platform.isAndroid) {
      // For Android 13+ (API 33+), we need different permissions
      if (await Permission.storage.isGranted) {
        return true;
      }

      // Try requesting storage permission
      var status = await Permission.storage.request();

      if (status.isDenied || status.isPermanentlyDenied) {
        // For Android 13+, try manageExternalStorage
        status = await Permission.manageExternalStorage.request();
      }

      return status.isGranted;
    }
    return true;
  }

  /// Install APK file
  Future<bool> _installApk(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        debugPrint('APK file not found: $filePath');
        return false;
      }

      // Request install packages permission
      final installPermission =
          await Permission.requestInstallPackages.request();
      if (!installPermission.isGranted) {
        debugPrint('Install packages permission denied');
        return false;
      }

      // Open APK file for installation
      final result = await OpenFilex.open(
        filePath,
        type: 'application/vnd.android.package-archive',
      );

      debugPrint('APK installation result: ${result.message}');
      return result.type == ResultType.done;
    } catch (e) {
      debugPrint('Error installing APK: $e');
      return false;
    }
  }

  /// Cancel ongoing download
  void cancelDownload() {
    _dio.close(force: true);
    isDownloading.value = false;
    downloadStatus.value = 'Download cancelled';
    downloadProgress.value = 0.0;
  }

  /// Clean up old APK files
  Future<void> cleanupOldApks() async {
    try {
      final directory = await getExternalStorageDirectory();
      if (directory == null) return;

      final downloadsPath = '${directory.path}/downloads';
      final downloadsDir = Directory(downloadsPath);

      if (await downloadsDir.exists()) {
        final files = downloadsDir.listSync();
        for (final file in files) {
          if (file is File && file.path.endsWith('.apk')) {
            await file.delete();
          }
        }
      }
    } catch (e) {
      debugPrint('Error cleaning up old APKs: $e');
    }
  }
}

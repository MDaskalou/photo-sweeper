import 'package:photo_manager/photo_manager.dart';
import 'package:flutter/material.dart';

class PermissionService {
  /// Request gallery permission.
  static Future<bool> checkAndRequestGalleryPermission() async {
    try {
      // Vi skickar med requestOption som en namngiven parameter
      final PermissionState ps = await PhotoManager.requestPermissionExtend(
        requestOption: const PermissionRequestOption(),
      );

      debugPrint('📸 Permission state: $ps');

      if (ps == PermissionState.authorized || ps == PermissionState.limited) {
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('❌ PermissionService error: $e');
      return false;
    }
  }

  /// Opens the OS app settings
  static Future<void> openAppSettings() async {
    await PhotoManager.openSetting();
  }

  /// Current state check
  static Future<PermissionState> currentState() async {
    // FIX FÖR RAD 35: Även här krävs requestOption i den senaste versionen
    return await PhotoManager.getPermissionState(
      requestOption: const PermissionRequestOption(),
    );
  }
}
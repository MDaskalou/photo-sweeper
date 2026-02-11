import 'package:photo_manager/photo_manager.dart';
import 'package:flutter/material.dart';

class PermissionService {
  /// Request gallery permission. Returns true when app has access (authorized or limited).
  static Future<bool> checkAndRequestGalleryPermission() async {
    try {
      final PermissionState ps = await PhotoManager.requestPermissionExtend();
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

  /// Open app settings to let user grant permission manually.
  static Future<void> openAppSettings() async {
    await PhotoManager.openSetting();
  }
}
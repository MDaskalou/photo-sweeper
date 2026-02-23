import 'package:shared_preferences/shared_preferences.dart';
import 'package:photo_manager/photo_manager.dart';
import 'notification_service.dart';
import 'media_service.dart';
import 'package:flutter/foundation.dart';

class BackgroundCheckService {
  static Future<void> checkAndNotify() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Check if user has disabled notifications in app settings
      final bool enabled = prefs.getBool('notifications_enabled') ?? true;
      if (!enabled) {
        debugPrint("🔕 Notifications are disabled by user");
        return;
      }

      final int threshold = prefs.getInt('photo_threshold') ?? 10;
      final List<String> trashedIds = prefs.getStringList('trashed_asset_ids') ?? [];

      // Fetch new photos since last scan
      final newAssets = await MediaService.getNewAssetsSinceLastScan(trashedIds);
      debugPrint("🔍 Background Check: ${newAssets.length} new photos found. Threshold: $threshold");

      final int currentScanTs = DateTime.now().millisecondsSinceEpoch;

      if (newAssets.length >= threshold) {
        // Simple logic: Only notify if at least 24 hours passed since last notification
        // OR if this is the first time.
        final lastNotifSent = prefs.getInt('last_notification_sent') ?? 0;
        const oneDayInMs = 24 * 60 * 60 * 1000;

        if (currentScanTs - lastNotifSent > oneDayInMs) {
          final List<String> newIds = newAssets.map((a) => a.id).toList();

          // Store pending state so Dashboard can react when opened
          await prefs.setBool('pending_new_photos', true);
          await prefs.setStringList('pending_new_photo_ids', newIds);
          await prefs.setInt('pending_new_photos_count', newAssets.length);

          await NotificationService.showNotification(
            title: "New photos to review! 📸",
            body: "You have ${newAssets.length} new photos. Want to clear some clutter?",
          );

          await prefs.setInt('last_notification_sent', currentScanTs);
          debugPrint("✅ Notification sent and pending state saved");
        } else {
          debugPrint("⏭️ Notification skipped (anti-spam: sent too recently)");
        }
      } else {
        debugPrint("📊 Not enough new photos yet (${newAssets.length}/$threshold)");
      }
    } catch (e, st) {
      debugPrint("❗️ BackgroundCheckService Error: $e\n$st");
    }
  }
}
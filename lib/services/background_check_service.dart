import 'package:shared_preferences/shared_preferences.dart';
import 'package:photo_manager/photo_manager.dart';
import 'notification_service.dart';
import 'media_service.dart';

class BackgroundCheckService {
  static Future<void> checkAndNotify() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final bool enabled = prefs.getBool('notifications_enabled') ?? true;
      if (!enabled) {
        print("🔕 Notiser avstängda");
        return;
      }

      final int threshold = prefs.getInt('photo_threshold') ?? 10;
      final List<String> trashedIds = prefs.getStringList('trashed_asset_ids') ?? [];

      final newAssets = await MediaService.getNewAssetsSinceLastScan(trashedIds);
      print("🔍 Bakgrundskoll: ${newAssets.length} nya bilder, tröskel: $threshold");

      final int currentScanTs = DateTime.now().millisecondsSinceEpoch;

      if (newAssets.length >= threshold) {
        final lastNotifSent = prefs.getInt('last_notification_sent') ?? 0;

        if (lastNotifSent < currentScanTs || lastNotifSent == 0) {
          final List<String> newIds = newAssets.map((a) => a.id).toList();

          // Spara pending state
          await prefs.setBool('pending_new_photos', true);
          await prefs.setStringList('pending_new_photo_ids', newIds);
          await prefs.setInt('pending_new_photos_count', newAssets.length);

          await NotificationService.showNotification(
            title: "Nya foton att se över! 📸",
            body: "${newAssets.length} nya foton har kommit in, se över dessa?",
          );

          await prefs.setInt('last_notification_sent', currentScanTs);
          print("✅ Notis skickad och pending sparad!");
        } else {
          print("⏭️ Notis redan skickad för dessa bilder");
        }
      } else {
        print("📊 Inte tillräckligt många nya bilder (${newAssets.length}/$threshold)");
      }
    } catch (e, st) {
      print("❗️ BackgroundCheckService error: $e\n$st");
    }
  }
}
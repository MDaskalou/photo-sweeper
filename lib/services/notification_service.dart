import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'dart:io';
import 'dart:async';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notifications =
  FlutterLocalNotificationsPlugin();

  static final StreamController<String> notificationClickStream =
  StreamController<String>.broadcast();

  static Future<void> init() async {
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');

    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    // FIX: Här använder vi det exakta parameternamnet 'settings'
    await _notifications.initialize(
      settings: initSettings, // Ändrat från initSettings till settings: initSettings
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        final String? payload = response.payload;
        if (payload != null) {
          notificationClickStream.add(payload);
        }
      },
    );

    if (Platform.isAndroid) {
      _createNotificationChannel();
    }
  }

  static Future<void> _createNotificationChannel() async {
    const channel = AndroidNotificationChannel(
      'smart_cleanup_channel',
      'Smart Cleanup',
      description: 'Notifications for cleaning up new photos and large files',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
    );

    final androidImpl = _notifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

    if (androidImpl != null) {
      await androidImpl.createNotificationChannel(channel);
    }
  }

  static Future<void> showNotification({
    required String title,
    required String body,
    String payload = 'new_photos',
  }) async {
    try {
      const androidDetails = AndroidNotificationDetails(
        'smart_cleanup_channel',
        'Smart Cleanup',
        channelDescription: 'Notifications for cleaning up new photos and large files',
        importance: Importance.max,
        priority: Priority.high,
      );

      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      // FIX: Använd namngivna parametrar här för att lösa 'Too many positional arguments'
      await _notifications.show(
        id: 0,
        title: title,
        body: body,
        notificationDetails: notificationDetails,
        payload: payload,
      );

      print('✅ Notification sent: $title');
    } catch (e) {
      print('❌ Notification Error: $e');
    }
  }

  static Future<bool> requestPermissions() async {
    if (Platform.isIOS) {
      final iosImpl = _notifications
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      return await iosImpl?.requestPermissions(alert: true, badge: true, sound: true) ?? false;
    }

    if (Platform.isAndroid) {
      final androidImpl = _notifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return await androidImpl?.requestNotificationsPermission() ?? false;
    }

    return false;
  }
}
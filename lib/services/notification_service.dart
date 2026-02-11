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

    await _notifications.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (response) {
        print('✅ Notis klickad: ${response.payload}');
        // Här triggar vi navigering
        if (response.payload == 'new_photos') {
          notificationClickStream.add('new_photos');
        }
      },
    );

    if (Platform.isAndroid) {
      const channel = AndroidNotificationChannel(
        'smart_cleanup_channel',
        'Smart Cleanup',
        description: 'Notiser för att påminna om rensning av nya bilder',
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
  }

  static Future<void> showNotification({
    required String title,
    required String body,
  }) async {
    try {
      const androidDetails = AndroidNotificationDetails(
        'smart_cleanup_channel',
        'Smart Cleanup',
        channelDescription: 'Notiser för att påminna om rensning av nya bilder',
        importance: Importance.max,
        priority: Priority.high,
        ticker: 'ticker',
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

      await _notifications.show(
        id: 0,
        title: title,
        body: body,
        notificationDetails: notificationDetails,
        payload: 'new_photos', // Ändrat från 'cleanup_payload'
      );

      print('✅ Notis skickad: $title - $body');
    } catch (e) {
      print('❌ Notis-fel: $e');
    }
  }

  static Future<bool> requestPermissions() async {
    if (Platform.isIOS) {
      final iosImpl = _notifications
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();

      if (iosImpl != null) {
        final granted = await iosImpl.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }
      return false;
    }

    if (Platform.isAndroid) {
      final androidImpl = _notifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

      if (androidImpl != null) {
        final granted = await androidImpl.requestNotificationsPermission();
        return granted ?? false;
      }
      return false;
    }

    return false;
  }
}
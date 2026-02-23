import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:workmanager/workmanager.dart';
import 'services/background_check_service.dart';
import 'providers/trash_provider.dart';
import 'dashboard_screen.dart';
import 'services/notification_service.dart';
import 'dashboard_with_auto_open.dart';
import 'widgets/gallery_access_gate.dart';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    debugPrint("🔥🔥🔥 WORKMANAGER STARTED: Task: $task");

    try {
      // Initialize services for background execution
      await NotificationService.init();
      await BackgroundCheckService.checkAndNotify();

      debugPrint("✅ Workmanager task completed successfully");
      return Future.value(true);
    } catch (e, st) {
      debugPrint("❌ Workmanager Error: $e\n$st");
      return Future.value(false);
    }
  });
}

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Initialize Notifications
  await NotificationService.init();

  // 2. Listen for Notification clicks (Deep Linking)
  NotificationService.notificationClickStream.stream.listen((payload) {
    if (payload == 'new_photos') {
      debugPrint('🔔 Notification clicked - Navigating to New Photos');
      navigatorKey.currentState?.pushNamedAndRemoveUntil('/new-photos', (route) => false);
    }
  });

  // 3. Initialize Workmanager for Background Tasks
  try {
    await Workmanager().initialize(
      callbackDispatcher,
      isInDebugMode: false, // Set to true only during active development
    );

    await Workmanager().registerPeriodicTask(
      "photo-swiper-check-task",
      "simplePeriodicTask",
      frequency: const Duration(minutes: 15),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      constraints: Constraints(
        networkType: NetworkType.notRequired,
        requiresBatteryNotLow: true,
      ),
    );
  } catch (e) {
    debugPrint("Workmanager initialization error: $e");
  }

  runApp(
    ChangeNotifierProvider(
      create: (context) => TrashProvider(),
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'PhotoSwiper',
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        // Using your custom theme colors consistently
        primaryColor: const Color(0xFF6C5CE7),
        scaffoldBackgroundColor: const Color(0xFF0F0F13), // Deep dark background
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6C5CE7),
          brightness: Brightness.dark,
        ),
      ),
      // Named routes for easier navigation from background tasks
      routes: {
        '/new-photos': (context) => const GalleryAccessGate(
          child: DashboardWithAutoOpen(),
        ),
      },
      home: const GalleryAccessGate(
        child: DashboardScreen(),
      ),
    );
  }
}
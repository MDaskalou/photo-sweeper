
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:workmanager/workmanager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:photo_manager/photo_manager.dart';
import 'services/background_check_service.dart';
import 'providers/trash_provider.dart';
import 'dashboard_screen.dart';
import 'services/notification_service.dart';
import 'services/media_service.dart';
import 'dashboard_with_auto_open.dart';
import 'widgets/gallery_access_gate.dart';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    print("🔥🔥🔥 WORKMANAGER KÖRS! Task: $task");
    print("⏰ Tid: ${DateTime.now()}");

    try {
      await NotificationService.init();
      await BackgroundCheckService.checkAndNotify();
      print("✅ Workmanager task klar!");
      return Future.value(true);
    } catch (e, st) {
      print("❌ Workmanager fel: $e\n$st");
      return Future.value(false);
    }
  });
}

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
WidgetsFlutterBinding.ensureInitialized();

await NotificationService.init();

NotificationService.notificationClickStream.stream.listen((payload) {
if (payload == 'new_photos') {
debugPrint('🔔 Notis klickad - navigerar');
navigatorKey.currentState?.pushNamedAndRemoveUntil('/new-photos', (route) => false);
}
});

try {
await Workmanager().initialize(
callbackDispatcher,
isInDebugMode: false,
);

await Workmanager().registerPeriodicTask(
"photo-swipe-check-unique",
"simplePeriodicTask",
frequency: const Duration(minutes: 15),
existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
constraints: Constraints(
networkType: NetworkType.notRequired,
requiresBatteryNotLow: true,
),
);
} catch (e) {
debugPrint("Workmanager init error: $e");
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
primaryColor: const Color(0xFF6C5CE7),
),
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

import 'package:flutter/material.dart';
import 'package:provider/provider.dart'; // NY: Behövs för att nå TrashProvider
import 'dashboard_screen.dart';
import 'gallery/gallery_screen.dart';
import 'services/media_service.dart';
import 'providers/trash_provider.dart'; // NY: Behövs för att nå trashedAssets
import 'package:photo_manager/photo_manager.dart';

class DashboardWithAutoOpen extends StatefulWidget {
  const DashboardWithAutoOpen({super.key});

  @override
  State<DashboardWithAutoOpen> createState() => _DashboardWithAutoOpenState();
}

class _DashboardWithAutoOpenState extends State<DashboardWithAutoOpen> {
  @override
  void initState() {
    super.initState();

    // Öppna nya foton automatiskt efter att widgeten har byggts
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      // 1. Hämta IDs för bilder som redan ligger i papperskorgen
      // Vi använder context.read eftersom vi bara behöver värdet en gång här
      final trashProvider = context.read<TrashProvider>();
      final trashedIds = trashProvider.trashedAssets.map((a) => a.id).toList();

      // 2. Skicka med trashedIds till skannern (Fixar felet!)
      final newAssets = await MediaService.getNewAssetsSinceLastScan(trashedIds);

      if (newAssets.isNotEmpty && mounted) {
        // Om det finns faktiska NYA bilder (som inte är i papperskorgen)
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => GalleryScreen(
              mediaType: 'photo',
              initialAssets: newAssets,
              customTitle: "Nya foton (${newAssets.length})",
            ),
          ),
        );
      } else if (mounted) {
        // Om inga nya foton hittades, gå direkt till dashboarden
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const DashboardScreen()),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: Color(0xFF6C5CE7)),
            SizedBox(height: 20),
            Text("Söker efter nya minnen...",
                style: TextStyle(color: Colors.white70, fontSize: 14)),
          ],
        ),
      ),
    );
  }
}
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dashboard_screen.dart';
import 'gallery/gallery_screen.dart';
import 'services/media_service.dart';
import 'providers/trash_provider.dart';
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

    // Auto-open new photos after the widget has been built
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _initializeAutoOpen();
    });
  }

  Future<void> _initializeAutoOpen() async {
    if (!mounted) return;

    try {
      // 1. Get IDs of assets already in the trash to avoid showing them again
      final trashProvider = context.read<TrashProvider>();
      final trashedIds = trashProvider.trashedAssets.map((a) => a.id).toList();

      // 2. Fetch truly NEW assets (excluding those in trash)
      // Added a timeout to prevent infinite loading
      final newAssets = await MediaService.getNewAssetsSinceLastScan(trashedIds)
          .timeout(const Duration(seconds: 5));

      if (!mounted) return;

      if (newAssets.isNotEmpty) {
        // Navigate to Gallery if new assets exist
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => GalleryScreen(
              mediaType: 'photo',
              initialAssets: newAssets,
              customTitle: "New Photos (${newAssets.length})",
            ),
          ),
        );
      } else {
        // Fallback to Dashboard if no new photos found
        _navigateToDashboard();
      }
    } catch (e) {
      debugPrint("Auto-open error: $e");
      _navigateToDashboard();
    }
  }

  void _navigateToDashboard() {
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const DashboardScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F13), // Match AppTheme background
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Using a sized box to keep the indicator stable
            const SizedBox(
              width: 40,
              height: 40,
              child: CircularProgressIndicator(
                color: Color(0xFF6C5CE7),
                strokeWidth: 3,
              ),
            ),
            const SizedBox(height: 32),
            const Text(
              "Searching for new memories...",
              style: TextStyle(
                  color: Colors.white70,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.5
              ),
            ),
          ],
        ),
      ),
    );
  }
}
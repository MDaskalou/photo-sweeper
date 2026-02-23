import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:photo_manager/photo_manager.dart';
import '../services/media_service.dart';
import '../widgets/cleanup_list_view.dart';
import '../theme.dart';

class ScreenshotListScreen extends StatefulWidget {
  const ScreenshotListScreen({super.key});

  @override
  State<ScreenshotListScreen> createState() => _ScreenshotListScreenState();
}

class _ScreenshotListScreenState extends State<ScreenshotListScreen> {
  bool _isLoading = true;
  List<AssetEntity> _assets = [];

  @override
  void initState() {
    super.initState();
    _loadScreenshots();
  }

  // UPDATED: Centralized loading logic to allow for manual refresh
  Future<void> _loadScreenshots() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final data = await MediaService.getScreenshotAssets();
      if (mounted) {
        setState(() {
          _assets = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error loading screenshots: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // We wrap this in a way that CleanupListView can handle the logic
    // but we add a few extra touches to the presentation.
    return Scaffold(
      backgroundColor: AppTheme.background,
      // If CleanupListView is a full Scaffold, you might want to adjust it.
      // Assuming CleanupListView is a Widget that builds the content:
      body: RefreshIndicator(
        onRefresh: _loadScreenshots,
        color: AppTheme.primary,
        child: CleanupListView(
          title: "Screenshots", // Updated to English
          assets: _assets,
          isLoading: _isLoading,
          headerIcon: Icons.screenshot_monitor_rounded,
          iconColor: Colors.orangeAccent,
          // Adding a custom message for empty state inside CleanupListView if supported
          emptyMessage: "Your gallery is clean! No screenshots found.",
        ),
      ),
    );
  }
}
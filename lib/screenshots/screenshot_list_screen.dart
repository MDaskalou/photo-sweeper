import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import '../services/media_service.dart';
import '../widgets/cleanup_list_view.dart';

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
    MediaService.getScreenshotAssets().then((data) {
      if (mounted) setState(() { _assets = data; _isLoading = false; });
    });
  }

  @override
  Widget build(BuildContext context) {
    return CleanupListView(
      title: "Skärmbilder",
      assets: _assets,
      isLoading: _isLoading,
      headerIcon: Icons.screenshot,
      iconColor: Colors.orangeAccent,
    );
  }
}
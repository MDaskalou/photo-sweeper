import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import '../services/media_service.dart';
import '../widgets/cleanup_list_view.dart'; // Mallen som sköter logiken

class BlurryListScreen extends StatefulWidget {
  const BlurryListScreen({super.key});

  @override
  State<BlurryListScreen> createState() => _BlurryListScreenState();
}

class _BlurryListScreenState extends State<BlurryListScreen> {
  bool _isLoading = true;
  List<AssetEntity> _assets = [];

  @override
  void initState() {
    super.initState();
    _loadBlurryPhotos();
  }

  Future<void> _loadBlurryPhotos() async {
    // Hämtar suddiga bilder via din MediaService
    final data = await MediaService.getBlurryAssets();
    if (mounted) {
      setState(() {
        _assets = data;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Vi använder mallen för att få Multi-select, Radera alla och Swipe på köpet!
    return CleanupListView(
      title: "Suddiga foton",
      assets: _assets,
      isLoading: _isLoading,
      headerIcon: Icons.blur_on,
      iconColor: Colors.purpleAccent,
    );
  }
}
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import '../services/media_service.dart';
import '../widgets/cleanup_list_view.dart';
import '../theme.dart';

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
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final data = await MediaService.getBlurryAssets();
      if (mounted) {
        setState(() {
          _assets = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error loading blurry photos: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: RefreshIndicator(
        onRefresh: _loadBlurryPhotos,
        color: AppTheme.primary,
        child: CleanupListView(
          title: "Blurry Photos",
          assets: _assets,
          isLoading: _isLoading,
          headerIcon: Icons.blur_on_rounded,
          iconColor: Colors.purpleAccent,
          emptyMessage: "Crisp and clear! No blurry photos found. ✨",
        ),
      ),
    );
  }
}
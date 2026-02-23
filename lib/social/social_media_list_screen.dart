import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import '../services/media_service.dart';
import '../widgets/cleanup_list_view.dart';
import '../theme.dart';

class SocialMediaListScreen extends StatefulWidget {
  const SocialMediaListScreen({super.key});

  @override
  State<SocialMediaListScreen> createState() => _SocialMediaListScreenState();
}

class _SocialMediaListScreenState extends State<SocialMediaListScreen> {
  bool _isLoading = true;
  List<AssetEntity> _assets = [];

  @override
  void initState() {
    super.initState();
    _fetchSocialAssets();
  }

  // Centralized fetching to allow UI to refresh
  Future<void> _fetchSocialAssets() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final data = await MediaService.getSocialMediaAssets();
      if (mounted) {
        setState(() {
          _assets = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error fetching social media assets: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: RefreshIndicator(
        onRefresh: _fetchSocialAssets,
        color: AppTheme.primary,
        child: CleanupListView(
          title: "Social Media", // English title
          assets: _assets,
          isLoading: _isLoading,
          headerIcon: Icons.share_rounded,
          iconColor: Colors.blueAccent,
          emptyMessage: "Your social media folders are clean! ✨",
        ),
      ),
    );
  }
}
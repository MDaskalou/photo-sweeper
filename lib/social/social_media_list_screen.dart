import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import '../services/media_service.dart';
import '../widgets/cleanup_list_view.dart';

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
    MediaService.getSocialMediaAssets().then((data) {
      if (mounted) setState(() { _assets = data; _isLoading = false; });
    });
  }

  @override
  Widget build(BuildContext context) {
    return CleanupListView(
      title: "Sociala Medier",
      assets: _assets,
      isLoading: _isLoading,
      headerIcon: Icons.share,
      iconColor: Colors.blueAccent,
    );
  }
}
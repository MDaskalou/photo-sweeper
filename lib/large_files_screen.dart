import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:provider/provider.dart';
import 'theme.dart';
import 'providers/trash_provider.dart';
import 'services/media_service.dart';

class LargeFilesScreen extends StatefulWidget {
  const LargeFilesScreen({super.key});

  @override
  State<LargeFilesScreen> createState() => _LargeFilesScreenState();
}

class _LargeFilesScreenState extends State<LargeFilesScreen> {
  List<AssetEntity> _largeAssets = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    // Fetch files over 30MB
    final data = await MediaService.getLargeAssets(minMb: 30);
    if (mounted) {
      setState(() {
        _largeAssets = data;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final trash = context.watch<TrashProvider>();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text("Heavyweights", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.primary))
          : _largeAssets.isEmpty
          ? _buildEmptyState()
          : _buildFileList(trash),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.high_quality, size: 80, color: Colors.white.withOpacity(0.1)),
          const SizedBox(height: 16),
          const Text(
            "No heavy files found!",
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 16),
          ),
          const Text(
            "Your storage is in great shape.",
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildFileList(TrashProvider trash) {
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: _largeAssets.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final asset = _largeAssets[index];
        return _buildFileTile(asset, trash);
      },
    );
  }

  Widget _buildFileTile(AssetEntity asset, TrashProvider trash) {
    final bool isAdded = trash.trashItems.contains(asset);

    return FutureBuilder<File?>(
      future: asset.file,
      builder: (context, snapshot) {
        final String size = snapshot.hasData
            ? trash.formatBytes(snapshot.data!.lengthSync().toDouble(), 1)
            : "Calculating...";

        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isAdded ? AppTheme.primary.withOpacity(0.5) : Colors.white.withOpacity(0.05),
              width: 2,
            ),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            leading: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: 64,
                    height: 64,
                    child: _Thumbnail(asset: asset),
                  ),
                ),
                if (asset.type == AssetType.video)
                  const Positioned(
                    bottom: 4,
                    right: 4,
                    child: Icon(Icons.play_circle_fill, color: Colors.white70, size: 16),
                  ),
              ],
            ),
            title: Text(
              size,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
            ),
            subtitle: Text(
              asset.type == AssetType.video ? "Video File" : "High Res Photo",
              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
            ),
            trailing: IconButton(
              icon: Icon(
                isAdded ? Icons.check_circle : Icons.add_circle_outline,
                color: isAdded ? AppTheme.primary : Colors.white24,
                size: 32,
              ),
              onPressed: () {
                if (isAdded) {
                  trash.removeFromTrash(asset);
                } else {
                  trash.addToTrash(asset);
                }
              },
            ),
          ),
        );
      },
    );
  }
}

class _Thumbnail extends StatelessWidget {
  final AssetEntity asset;
  const _Thumbnail({required this.asset});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: asset.thumbnailDataWithSize(const ThumbnailSize(200, 200)),
      builder: (context, snapshot) {
        if (snapshot.hasData) return Image.memory(snapshot.data!, fit: BoxFit.cover);
        return Container(color: Colors.white.withOpacity(0.05));
      },
    );
  }
}
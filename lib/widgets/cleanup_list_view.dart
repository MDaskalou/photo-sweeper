import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:provider/provider.dart';
import '../providers/trash_provider.dart';
import '../gallery/gallery_screen.dart';
import '../theme.dart';

class CleanupListView extends StatelessWidget {
  final String title;
  final List<AssetEntity> assets;
  final bool isLoading;
  final IconData headerIcon;
  final Color iconColor;
  final String emptyMessage; // Added to fix the previous error

  const CleanupListView({
    super.key,
    required this.title,
    required this.assets,
    required this.isLoading,
    required this.headerIcon,
    required this.iconColor,
    this.emptyMessage = "All clean! No files found here.", // Default value
  });

  @override
  Widget build(BuildContext context) {
    final trash = context.watch<TrashProvider>();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: Text(title),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          // MULTI-DELETE ALL BUTTON
          if (!isLoading && assets.isNotEmpty)
            TextButton.icon(
              onPressed: () => _showDeleteAllDialog(context, trash),
              icon: const Icon(Icons.delete_sweep, color: Colors.redAccent),
              label: const Text(
                "Trash All",
                style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
              ),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.primary))
          : Column(
        children: [
          _buildHeaderInfo(),
          Expanded(
            child: assets.isEmpty
                ? _buildEmptyState()
                : _buildAssetGrid(trash),
          ),
          // BOTTOM ACTION BAR
          if (assets.isNotEmpty) _buildBottomActions(context),
        ],
      ),
    );
  }

  Widget _buildAssetGrid(TrashProvider trash) {
    return GridView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemCount: assets.length,
      itemBuilder: (context, index) {
        final asset = assets[index];
        final isSelected = trash.trashItems.contains(asset);

        return GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            if (isSelected) {
              trash.removeFromTrash(asset);
            } else {
              trash.addToTrash(asset);
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected ? Colors.redAccent : Colors.transparent,
                width: 3,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AssetThumbnail(asset: asset),
                  if (isSelected)
                    Container(
                      color: Colors.redAccent.withOpacity(0.4),
                      child: const Icon(Icons.check_circle, color: Colors.white, size: 30),
                    ),
                  // Video Indicator
                  if (asset.type == AssetType.video)
                    const Positioned(
                      bottom: 4,
                      left: 4,
                      child: Icon(Icons.play_circle_fill, color: Colors.white70, size: 18),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showDeleteAllDialog(BuildContext context, TrashProvider trash) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text("Trash everything?", style: TextStyle(color: Colors.white)),
        content: Text("Move all ${assets.length} items to the trash bin?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text("CANCEL", style: TextStyle(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              trash.addMultipleToTrash(assets);
              Navigator.pop(dialogContext);
              HapticFeedback.heavyImpact();
            },
            child: const Text("YES, TRASH ALL", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderInfo() {
    return Container(
      padding: const EdgeInsets.all(24),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(headerIcon, color: iconColor, size: 32),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("${assets.length} items found",
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                const Text("Tap to select multiple or use swipe mode",
                    style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomActions(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 10)],
      ),
      child: Row(
        children: [
          Expanded(
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => GalleryScreen(
                      mediaType: 'photo',
                      initialAssets: assets,
                      customTitle: "Clean $title",
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.swipe, color: Colors.white),
              label: const Text("START SWIPE MODE",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(headerIcon, size: 80, color: iconColor.withOpacity(0.05)),
          const SizedBox(height: 16),
          Text(emptyMessage, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 16)),
        ],
      ),
    );
  }
}

class AssetThumbnail extends StatelessWidget {
  final AssetEntity asset;
  const AssetThumbnail({super.key, required this.asset});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: asset.thumbnailDataWithSize(const ThumbnailSize(250, 250)),
      builder: (context, snapshot) {
        if (snapshot.hasData) return Image.memory(snapshot.data!, fit: BoxFit.cover);
        return Container(color: Colors.white.withOpacity(0.05));
      },
    );
  }
}
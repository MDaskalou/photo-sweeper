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

  const CleanupListView({
    super.key,
    required this.title,
    required this.assets,
    required this.isLoading,
    required this.headerIcon,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    // Vi lyssnar på TrashProvider för att se vilka bilder som är markerade
    final trash = context.watch<TrashProvider>();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: Text(title),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          // 2. KNAPP: RADERA ALLA FOTON
          if (!isLoading && assets.isNotEmpty)
            TextButton.icon(
              onPressed: () => _showDeleteAllDialog(context, trash),
              icon: const Icon(Icons.delete_sweep, color: Colors.redAccent),
              label: const Text("Radera alla",
                  style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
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
                : GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: assets.length,
              itemBuilder: (context, index) {
                final asset = assets[index];
                final isSelected = trash.trashItems.contains(asset);

                // 1. KUNNA RADERA FLERA (Multi-select)
                return GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    if (isSelected) {
                      trash.removeFromTrash(asset);
                    } else {
                      trash.addToTrash(asset);
                    }
                  },
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: AssetThumbnail(asset: asset),
                      ),
                      // Visar röd overlay om bilden är vald
                      if (isSelected)
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withOpacity(0.4),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.redAccent, width: 2),
                          ),
                          child: const Icon(Icons.delete, color: Colors.white),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          // 3. SWIPE-FUNKTIONEN (Knapp längst ner)
          _buildSwipeAction(context),
        ],
      ),
    );
  }

  void _showDeleteAllDialog(BuildContext context, TrashProvider trash) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text("Radera alla?", style: TextStyle(color: Colors.white)),
        content: Text("Vill du lägga alla ${assets.length} filer i papperskorgen?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Avbryt")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              trash.addMultipleToTrash(assets);
              Navigator.pop(context);
            },
            child: const Text("Ja, radera alla", style: TextStyle(color: Colors.white)),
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
          Icon(headerIcon, color: iconColor, size: 40),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("${assets.length} objekt hittades",
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              const Text("Tryck på bilderna för att välja flera",
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSwipeAction(BuildContext context) {
    if (assets.isEmpty) return const SizedBox();
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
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
                  customTitle: "Rensa $title",
                ),
              ),
            );
          },
          child: const Text("Börja rensa (Swipe)",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white)),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Center(
      child: Text("Helt rent! Inga filer hittades.", style: TextStyle(color: Colors.white60)),
    );
  }
}

// Miniatyr-hjälpare
class AssetThumbnail extends StatelessWidget {
  final AssetEntity asset;
  const AssetThumbnail({super.key, required this.asset});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: asset.thumbnailDataWithSize(const ThumbnailSize(200, 200)),
      builder: (context, snapshot) {
        if (snapshot.hasData) return Image.memory(snapshot.data!, fit: BoxFit.cover);
        return Container(color: Colors.white10);
      },
    );
  }
}
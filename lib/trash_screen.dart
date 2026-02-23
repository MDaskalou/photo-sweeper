import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'providers/trash_provider.dart';
import 'theme.dart';
import 'dart:typed_data';
import 'package:photo_manager/photo_manager.dart';

class TrashScreen extends StatefulWidget {
  const TrashScreen({super.key});

  @override
  State<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends State<TrashScreen> {
  bool _isDeleting = false; // Tracks the deletion process

  @override
  Widget build(BuildContext context) {
    final trash = context.watch<TrashProvider>();

    return Stack(
      children: [
        Scaffold(
          backgroundColor: AppTheme.background,
          appBar: AppBar(
            title: const Text("Trash Bin"),
            backgroundColor: Colors.transparent,
            elevation: 0,
            actions: [
              if (trash.count > 0 && !_isDeleting)
                TextButton(
                  onPressed: () => _showDeleteConfirm(context, trash),
                  child: const Text(
                    "Empty",
                    style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
                  ),
                )
            ],
          ),
          body: trash.count == 0
              ? _buildEmptyState()
              : Column(
            children: [
              // SAVINGS HERO: Visualizes potential space savings
              _buildSavingsHero(trash),
              Expanded(child: _buildGrid(trash)),
              _buildDeleteButton(context, trash),
            ],
          ),
        ),

        // DELETION OVERLAY: Prevents interaction while OS is processing
        if (_isDeleting)
          Container(
            color: Colors.black87,
            child: const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: Colors.redAccent),
                  SizedBox(height: 20),
                  Text(
                    "Deleting files...",
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSavingsHero(TrashProvider trash) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.redAccent.withOpacity(0.1),
        border: Border(bottom: BorderSide(color: Colors.redAccent.withOpacity(0.2))),
      ),
      child: Column(
        children: [
          const Text(
            "TOTAL SPACE TO FREE UP",
            style: TextStyle(
                color: Colors.redAccent,
                letterSpacing: 1.5,
                fontSize: 11,
                fontWeight: FontWeight.bold
            ),
          ),
          const SizedBox(height: 8),
          Text(
            trash.totalSize,
            style: const TextStyle(color: Colors.white, fontSize: 42, fontWeight: FontWeight.w900),
          ),
          Text(
            "${trash.count} items waiting to be deleted",
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildGrid(TrashProvider trash) {
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: trash.count,
      itemBuilder: (context, index) {
        final asset = trash.trashItems[index];
        return Stack(
          children: [
            Positioned.fill(child: _buildThumbnail(asset)),

            // RESTORE BUTTON
            Positioned(
              right: 6,
              top: 6,
              child: GestureDetector(
                onTap: _isDeleting ? null : () {
                  HapticFeedback.lightImpact();
                  trash.removeFromTrash(asset);
                },
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.blueAccent.withOpacity(0.9),
                    shape: BoxShape.circle,
                    boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
                  ),
                  child: const Icon(Icons.undo, color: Colors.white, size: 18),
                ),
              ),
            ),

            if (asset.type == AssetType.video)
              const Positioned(
                bottom: 6,
                left: 6,
                child: Icon(Icons.play_circle_fill, color: Colors.white70, size: 20),
              ),
          ],
        );
      },
    );
  }

  Widget _buildThumbnail(AssetEntity asset) {
    return FutureBuilder<Uint8List?>(
      // OPTIMIZATION: Reduced size to 200x200 for better memory performance
      future: asset.thumbnailDataWithSize(const ThumbnailSize(200, 200)),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(snapshot.data!, fit: BoxFit.cover),
          );
        }
        return Container(
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Center(child: Icon(Icons.image, color: Colors.white10)),
        );
      },
    );
  }

  Widget _buildDeleteButton(BuildContext context, TrashProvider trash) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 20)],
      ),
      child: SizedBox(
        width: double.infinity,
        height: 65,
        child: ElevatedButton.icon(
          onPressed: _isDeleting ? null : () => _showDeleteConfirm(context, trash),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.redAccent,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          ),
          icon: const Icon(Icons.delete_forever, color: Colors.white, size: 28),
          label: const Text(
            "DELETE PERMANENTLY",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.delete_outline, size: 100, color: Colors.white.withOpacity(0.05)),
          const SizedBox(height: 20),
          const Text(
            "Your trash bin is empty",
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 16),
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirm(BuildContext context, TrashProvider trash) {
    showDialog(
      context: context,
      barrierDismissible: !_isDeleting,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text("Are you sure?", style: TextStyle(color: Colors.white)),
        content: Text("These ${trash.count} files will be permanently deleted from your device. This action cannot be undone."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text("CANCEL", style: TextStyle(color: AppTheme.textSecondary)),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () async {
                Navigator.pop(dialogContext); // Close dialog

                setState(() => _isDeleting = true);
                HapticFeedback.heavyImpact();

                bool success = await trash.emptyTrash();

                if (mounted) {
                  setState(() => _isDeleting = false);

                  if (success) {
                    Navigator.pop(context); // Return to Dashboard
                    ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text("All set! Space recovered ✨"),
                          backgroundColor: Colors.green[700],
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        )
                    );
                  }
                }
              },
              child: const Text("DELETE", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }
}
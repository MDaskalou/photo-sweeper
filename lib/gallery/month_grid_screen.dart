import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:provider/provider.dart';
import '../../theme.dart';
import '../../providers/trash_provider.dart';
import '../../gallery/gallery_screen.dart';
import 'dart:typed_data';
import '../services/media_service.dart';

class MonthGridScreen extends StatefulWidget {
  final MonthGroup month;
  final String mediaType;

  const MonthGridScreen({super.key, required this.month, required this.mediaType});

  @override
  State<MonthGridScreen> createState() => _MonthGridScreenState();
}

class _MonthGridScreenState extends State<MonthGridScreen> {
  List<AssetEntity> _assets = [];
  final Set<AssetEntity> _selected = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAssets();
  }

  Future<void> _loadAssets() async {
    // Increased range slightly for better accuracy in large libraries
    final int totalInPath = await widget.month.path.assetCountAsync;
    final assets = await widget.month.path.getAssetListRange(
      start: 0,
      end: totalInPath > 4000 ? 4000 : totalInPath,
    );

    final filtered = assets.where((a) =>
    a.createDateTime.year == widget.month.date.year &&
        a.createDateTime.month == widget.month.date.month).toList();

    if (mounted) {
      setState(() {
        _assets = filtered;
        _isLoading = false;
      });
    }
  }

  void _bulkTrash() {
    if (_selected.isEmpty) return;

    // Using a dialog for safety as we've done in other screens
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text("Move to Trash?", style: TextStyle(color: Colors.white)),
        content: Text("Move ${_selected.length} items to the trash bin?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("CANCEL", style: TextStyle(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              context.read<TrashProvider>().addMultipleToTrash(_selected.toList());
              setState(() {
                _assets.removeWhere((a) => _selected.contains(a));
                _selected.clear();
              });
              Navigator.pop(context);
            },
            child: const Text("MOVE", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _toggleSelectAll() {
    setState(() {
      if (_selected.length == _assets.length) {
        _selected.clear();
      } else {
        _selected.addAll(_assets);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.month.label, style: const TextStyle(fontSize: 18)),
            Text("${_assets.length} items", style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          ],
        ),
        actions: [
          if (_assets.isNotEmpty)
            IconButton(
              icon: Icon(_selected.length == _assets.length ? Icons.deselect : Icons.select_all),
              onPressed: _toggleSelectAll,
              tooltip: "Select All",
            ),
          if (_selected.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep, color: Colors.redAccent),
              onPressed: _bulkTrash,
              tooltip: "Move selected to trash",
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _assets.isEmpty
          ? _buildEmptyState()
          : _buildGrid(),
      floatingActionButton: _selected.isEmpty ? FloatingActionButton.extended(
        backgroundColor: AppTheme.primary,
        onPressed: () {
          Navigator.push(context, MaterialPageRoute(builder: (context) => GalleryScreen(
            mediaType: widget.mediaType,
            initialAssets: _assets,
            customTitle: "Review ${widget.month.label}",
          )));
        },
        label: const Text("Start Swipe Mode", style: TextStyle(fontWeight: FontWeight.bold)),
        icon: const Icon(Icons.swipe),
      ) : null,
    );
  }

  Widget _buildGrid() {
    return GridView.builder(
      padding: const EdgeInsets.all(4),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
      ),
      itemCount: _assets.length,
      itemBuilder: (context, index) {
        final asset = _assets[index];
        final isSelected = _selected.contains(asset);

        return GestureDetector(
          onTap: () {
            setState(() {
              if (isSelected) _selected.remove(asset);
              else _selected.add(asset);
            });
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              border: isSelected ? Border.all(color: AppTheme.primary, width: 3) : null,
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: FutureBuilder<Uint8List?>(
                    future: asset.thumbnailDataWithSize(const ThumbnailSize(300, 300)),
                    builder: (context, snap) => snap.hasData
                        ? Image.memory(snap.data!, fit: BoxFit.cover)
                        : Container(color: Colors.white10),
                  ),
                ),

                // Dark overlay when selected
                if (isSelected)
                  Container(color: AppTheme.primary.withOpacity(0.3)),

                // Selection Checkmark
                if (isSelected)
                  const Positioned(
                    top: 8, right: 8,
                    child: Icon(Icons.check_circle, color: Colors.white, size: 24),
                  ),

                // Video Indicator
                if (asset.type == AssetType.video)
                  const Positioned(
                    bottom: 8, left: 8,
                    child: Icon(Icons.play_circle_fill, color: Colors.white70, size: 20),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.photo_library_outlined, size: 64, color: Colors.white.withOpacity(0.2)),
          const SizedBox(height: 16),
          const Text("No items found for this month", style: TextStyle(color: AppTheme.textSecondary)),
        ],
      ),
    );
  }
}
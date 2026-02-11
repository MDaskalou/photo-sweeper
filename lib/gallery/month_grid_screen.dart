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
  final Set<AssetEntity> _selected = {}; // Håller koll på markerade bilder
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAssets();
  }

  Future<void> _loadAssets() async {
    // Hämta en betydligt större range (t.ex. 3000 bilder) för att vara säker på
    // att vi hittar bilderna för just denna månad i "Recent"-albumet.
    final int totalInPath = await widget.month.path.assetCountAsync;
    final assets = await widget.month.path.getAssetListRange(
      start: 0,
      end: totalInPath > 3000 ? 3000 : totalInPath,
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

  void _bulkDelete() {
    if (_selected.isEmpty) return;
    context.read<TrashProvider>().addMultipleToTrash(_selected.toList());
    setState(() {
      _assets.removeWhere((a) => _selected.contains(a));
      _selected.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Bilderna flyttade till papperskorgen!"))
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: Text(widget.month.label),
        actions: [
          if (_selected.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.redAccent),
              onPressed: _bulkDelete,
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : GridView.builder(
        padding: const EdgeInsets.all(8),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3, crossAxisSpacing: 4, mainAxisSpacing: 4,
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
            child: Stack(
              children: [
                Positioned.fill(
                  child: FutureBuilder<Uint8List?>(
                    future: asset.thumbnailDataWithSize(const ThumbnailSize(200, 200)),
                    builder: (context, snap) => snap.hasData
                        ? Image.memory(snap.data!, fit: BoxFit.cover)
                        : Container(color: Colors.white10),
                  ),
                ),
                if (isSelected)
                  Container(color: Colors.redAccent.withOpacity(0.4)),
                if (isSelected)
                  const Center(child: Icon(Icons.check_circle, color: Colors.white)),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.primary,
        onPressed: () {
          Navigator.push(context, MaterialPageRoute(builder: (context) => GalleryScreen(
            mediaType: widget.mediaType,
            initialAssets: _assets, // Skicka de kvarvarande bilderna till swipern
            customTitle: "Svep ${widget.month.label}",
          )));
        },
        label: const Text("Starta Swipe Mode"),
        icon: const Icon(Icons.swipe),
      ),
    );
  }
}
import 'dart:io'; // Fixar File-felet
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
    // Hämtar filer över 30MB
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
        title: const Text("Tungviktare"),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.primary))
          : _largeAssets.isEmpty
          ? const Center(child: Text("Inga tunga filer hittades!", style: TextStyle(color: AppTheme.textSecondary)))
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _largeAssets.length,
        itemBuilder: (context, index) {
          final asset = _largeAssets[index];
          return _buildFileTile(asset, trash);
        },
      ),
    );
  }

  Widget _buildFileTile(AssetEntity asset, TrashProvider trash) {
    final bool isAdded = trash.trashItems.contains(asset);

    return FutureBuilder<File?>(
      future: asset.file,
      builder: (context, snapshot) {
        // Formaterar storleken snyggt
        final String size = snapshot.hasData
            ? trash.formatBytes(snapshot.data!.lengthSync().toDouble(), 1)
            : "Laddar...";

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: isAdded ? Border.all(color: Colors.redAccent.withValues(alpha: 0.5)) : null,
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.all(12),
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 60, height: 60,
                child: _Thumbnail(asset: asset),
              ),
            ),
            title: Text(size, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
            subtitle: Text(asset.type == AssetType.video ? "Video" : "Foto", style: const TextStyle(color: AppTheme.textSecondary)),
            trailing: IconButton(
              icon: Icon(
                isAdded ? Icons.remove_circle : Icons.add_circle_outline,
                color: isAdded ? Colors.grey : Colors.redAccent,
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
        return Container(color: Colors.white10);
      },
    );
  }
}
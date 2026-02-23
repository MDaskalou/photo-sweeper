import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'dart:typed_data';
import '../theme.dart';
import '../services/media_service.dart';
import 'duplicate_comparison_screen.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/trash_provider.dart';

class DuplicateListScreen extends StatefulWidget {
  const DuplicateListScreen({super.key});

  @override
  State<DuplicateListScreen> createState() => _DuplicateListScreenState();
}

class _DuplicateListScreenState extends State<DuplicateListScreen> {
  bool _isLoading = true;
  List<List<AssetEntity>> _duplicateGroups = [];
  final Set<String> _skippedGroupIds = {};

  @override
  void initState() {
    super.initState();
    _refreshData();
  }

  Future<void> _refreshData() async {
    setState(() => _isLoading = true);
    final groups = await MediaService.getDuplicateGroups();
    if (mounted) {
      setState(() {
        _duplicateGroups = groups;
        _isLoading = false;
      });
    }
  }

  // UPDATED: Added confirmation dialog for "Delete All"
  void _confirmGroupDelete(BuildContext context, List<AssetEntity> group, TrashProvider trash) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text("Move to Trash?", style: TextStyle(color: Colors.white)),
        content: Text("All ${group.length} photos in this group will be moved to the app's trash bin."),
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
              trash.addMultipleToTrash(group);
              HapticFeedback.mediumImpact();
              Navigator.pop(dialogContext);
            },
            child: const Text("MOVE ALL", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trash = context.watch<TrashProvider>();

    // Filtering groups that aren't skipped or already in trash
    final visibleGroups = _duplicateGroups.where((group) {
      final String groupId = group.first.id;
      if (_skippedGroupIds.contains(groupId)) return false;

      bool alreadyInTrash = group.any((asset) => trash.trashItems.contains(asset));
      return !alreadyInTrash;
    }).toList();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text("Similar Photos"),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.primary))
          : visibleGroups.isEmpty
          ? _buildEmptyState()
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: visibleGroups.length,
        itemBuilder: (context, index) => _buildGroupCard(visibleGroups[index], trash),
      ),
    );
  }

  Widget _buildGroupCard(List<AssetEntity> group, TrashProvider trash) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.copy_all, color: Colors.redAccent, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    "${group.length} similar photos",
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ],
              ),
              TextButton(
                onPressed: () {
                  setState(() => _skippedGroupIds.add(group.first.id));
                },
                child: const Text("Keep All", style: TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 16),

          SizedBox(
            height: 110,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: group.length,
              itemBuilder: (context, i) => _buildThumbnail(group[i]),
            ),
          ),
          const SizedBox(height: 20),

          // UPDATED: Now uses confirmation before trashing
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.redAccent, width: 1),
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: () => _confirmGroupDelete(context, group, trash),
            child: const Text("Delete All", style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
          ),

          const SizedBox(height: 12),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => DuplicateComparisonScreen(assets: group),
                  ),
                );

                if (result == "skipped") {
                  setState(() => _skippedGroupIds.add(group.first.id));
                } else {
                  _refreshData();
                }
              },
              child: const Text("Compare & Pick Best", style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildThumbnail(AssetEntity asset) {
    return FutureBuilder<Uint8List?>(
      // Small thumbnails for memory efficiency
      future: asset.thumbnailDataWithSize(const ThumbnailSize(150, 150)),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox(width: 90);
        return Container(
          margin: const EdgeInsets.only(right: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white10),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: Image.memory(snapshot.data!, width: 90, height: 110, fit: BoxFit.cover),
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
          Icon(Icons.done_all, size: 60, color: Colors.greenAccent.withOpacity(0.3)),
          const SizedBox(height: 16),
          const Text("No duplicates found", style: TextStyle(color: AppTheme.textSecondary, fontSize: 16)),
        ],
      ),
    );
  }
}
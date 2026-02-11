import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:provider/provider.dart';
import '../providers/trash_provider.dart';
import '../theme.dart';

class DuplicateComparisonScreen extends StatefulWidget {
  final List<AssetEntity> assets;

  const DuplicateComparisonScreen({super.key, required this.assets});

  @override
  State<DuplicateComparisonScreen> createState() => _DuplicateComparisonScreenState();
}

class _DuplicateComparisonScreenState extends State<DuplicateComparisonScreen> {
  // Vi använder ett Set för att hålla koll på alla bilder användaren vill BEHÅLLA
  final Set<int> _keepIndices = {0}; // Startar med att första bilden är vald
  final PageController _pageController = PageController(viewportFraction: 0.85);
  int _currentPage = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        // Visar nu vilken bild man är på för bättre navigering
        title: Text("Bild ${_currentPage + 1} av ${widget.assets.length}"),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          // UPPDATERAD: Skickar nu "skipped" tillbaka till listan
          TextButton(
            onPressed: () {
              HapticFeedback.lightImpact();
              Navigator.pop(context, "skipped");
            },
            child: const Text(
                "Spara alla",
                style: TextStyle(
                    color: Colors.blueAccent,
                    fontWeight: FontWeight.bold
                )
            ),
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: Column(
        children: [
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              "Markera de du vill BEHÅLLA (${_keepIndices.length}/${widget.assets.length})",
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ),
          Expanded(
            child: PageView.builder(
              itemCount: widget.assets.length,
              controller: _pageController,
              // Uppdaterar sidnumret i rubriken när man sveeper
              onPageChanged: (v) => setState(() => _currentPage = v),
              itemBuilder: (context, index) => _buildCard(index),
            ),
          ),
          _buildBottomBar(),
        ],
      ),
    );
  }

  Widget _buildCard(int index) {
    final asset = widget.assets[index];
    final bool isKept = _keepIndices.contains(index);

    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        setState(() {
          if (_keepIndices.contains(index)) {
            if (_keepIndices.length > 1) _keepIndices.remove(index);
          } else {
            _keepIndices.add(index);
          }
        });
      },
      child: AnimatedScale(
        scale: isKept ? 1.0 : 0.9,
        duration: const Duration(milliseconds: 200),
        child: Container(
          margin: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isKept ? Colors.greenAccent : Colors.white10,
              width: isKept ? 4 : 1,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              fit: StackFit.expand,
              children: [
                FutureBuilder<Uint8List?>(
                  future: asset.thumbnailDataWithSize(const ThumbnailSize(800, 800)),
                  builder: (context, snap) => snap.hasData
                      ? Image.memory(snap.data!, fit: BoxFit.cover)
                      : const Center(child: CircularProgressIndicator()),
                ),

                // Overlay som visar om bilden ska raderas (inte vald)
                if (!isKept)
                  Container(
                    color: Colors.black54,
                    child: const Center(
                      child: Icon(Icons.delete_outline, color: Colors.redAccent, size: 50),
                    ),
                  ),

                // Checkbox-indikator
                Positioned(
                  top: 15,
                  right: 15,
                  child: CircleAvatar(
                    backgroundColor: isKept ? Colors.greenAccent : Colors.black38,
                    child: Icon(
                      isKept ? Icons.check : Icons.close,
                      color: isKept ? Colors.black : Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    int toTrashCount = widget.assets.length - _keepIndices.length;

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
      color: AppTheme.surface,
      child: Row(
        children: [
          Expanded(
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: toTrashCount > 0 ? Colors.redAccent : Colors.grey,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: toTrashCount > 0 ? _confirmCleanup : () => Navigator.pop(context),
              child: Text(
                toTrashCount > 0 ? "Radera $toTrashCount bilder" : "Behåll alla",
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmCleanup() {
    final trash = context.read<TrashProvider>();
    List<AssetEntity> toTrash = [];

    // Allt som INTE finns i _keepIndices ska till papperskorgen
    for (int i = 0; i < widget.assets.length; i++) {
      if (!_keepIndices.contains(i)) {
        toTrash.add(widget.assets[i]);
      }
    }

    if (toTrash.isNotEmpty) {
      // Vi använder addMultipleToTrash som vi byggde tidigare för bättre prestanda
      trash.addMultipleToTrash(toTrash);
      HapticFeedback.heavyImpact();
    }

    Navigator.pop(context);
  }
}
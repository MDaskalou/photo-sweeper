import 'dart:io';
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:provider/provider.dart';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:confetti/confetti.dart';
import 'package:share_plus/share_plus.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme.dart';
import '../providers/trash_provider.dart';
import '../trash_screen.dart';
import '../services/media_service.dart';

class GalleryScreen extends StatefulWidget {
  final String mediaType;
  final MonthGroup? selectedMonth;
  final List<AssetEntity>? initialAssets;
  final String? customTitle;

  const GalleryScreen({
    super.key,
    required this.mediaType,
    this.selectedMonth,
    this.initialAssets,
    this.customTitle,
  });

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  List<AssetEntity> _assets = [];
  int _currentIndex = 0;
  bool _isLoading = true;
  Offset _dragOffset = Offset.zero;

  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;
  bool _isMuted = true;

  AssetEntity? _lastSwipedAsset;
  bool? _lastActionWasTrash;
  late ConfettiController _confettiController;
  final AudioPlayer _audioPlayer = AudioPlayer();

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(duration: const Duration(seconds: 3));
    _fetchAssets();
  }

  @override
  void dispose() {
    _confettiController.dispose();
    _disposeVideoController();
    _audioPlayer.dispose();
    super.dispose();
  }

  String get _monthKey {
    if (widget.selectedMonth == null) return "smart_cleanup";
    return "${widget.selectedMonth!.date.year}-${widget.selectedMonth!.date.month.toString().padLeft(2, '0')}";
  }

  // --- MEDIA LOGIC ---
  Future<void> _loadCurrentMedia() async {
    await _disposeVideoController();
    if (_currentIndex < _assets.length) {
      final asset = _assets[_currentIndex];
      if (asset.type == AssetType.video) {
        final file = await asset.file;
        if (file != null) {
          _videoController = VideoPlayerController.file(file);
          try {
            await _videoController!.initialize();
            await _videoController!.setLooping(true);
            await _videoController!.setVolume(_isMuted ? 0 : 1);
            await _videoController!.play();
            if (mounted) setState(() => _isVideoInitialized = true);
          } catch (e) {
            debugPrint("Failed to load video: $e");
          }
        }
      }
    }
  }

  Future<void> _disposeVideoController() async {
    if (_videoController != null) {
      await _videoController!.pause();
      await _videoController!.dispose();
      _videoController = null;
    }
    _isVideoInitialized = false;
  }

  // --- ASSET FETCHING ---
  Future<void> _fetchAssets() async {
    if (widget.initialAssets != null && widget.initialAssets!.isNotEmpty) {
      _assets = widget.initialAssets!;
    } else {
      final PermissionState ps = await PhotoManager.requestPermissionExtend();
      if (!ps.isAuth) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      final List<AssetPathEntity> paths = await PhotoManager.getAssetPathList(
        type: widget.mediaType == 'photo' ? RequestType.image : RequestType.video,
      );

      if (paths.isNotEmpty) {
        int totalCount = await paths[0].assetCountAsync;
        final List<AssetEntity> entities = await paths[0].getAssetListRange(
          start: 0,
          end: totalCount > 5000 ? 5000 : totalCount,
        );

        if (widget.selectedMonth != null) {
          _assets = entities.where((asset) {
            return asset.createDateTime.year == widget.selectedMonth!.date.year &&
                asset.createDateTime.month == widget.selectedMonth!.date.month;
          }).toList();
        } else {
          _assets = entities.take(100).toList();
        }
      }
    }

    if (mounted) {
      int savedIndex = context.read<TrashProvider>().getMonthProgress(_monthKey);
      setState(() {
        _currentIndex = (savedIndex < _assets.length) ? savedIndex : 0;
        _isLoading = false;
      });
      _loadCurrentMedia();
    }
  }

  // --- ACTIONS ---
  void _handleSwipe(bool toTrash) async {
    if (_currentIndex < _assets.length) {
      HapticFeedback.mediumImpact();
      final currentAsset = _assets[_currentIndex];
      final trash = context.read<TrashProvider>();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('last_review_time', DateTime.now().millisecondsSinceEpoch);

      _lastSwipedAsset = currentAsset;
      _lastActionWasTrash = toTrash;

      trash.incrementMonthReviewed(_monthKey);
      trash.saveMonthProgress(_monthKey, _currentIndex + 1);

      if (toTrash) trash.addToTrash(currentAsset);

      if (_currentIndex + 1 >= _assets.length) {
        _confettiController.play();
      }

      setState(() {
        _currentIndex++;
        _dragOffset = Offset.zero;
      });
      _loadCurrentMedia();
    }
  }

  void _undoLastAction() {
    if (_currentIndex > 0 && _lastSwipedAsset != null) {
      final trash = context.read<TrashProvider>();
      trash.decrementMonthReviewed(_monthKey);
      trash.saveMonthProgress(_monthKey, _currentIndex - 1);

      if (_lastActionWasTrash == true) {
        trash.removeFromTrash(_lastSwipedAsset!);
      }

      setState(() {
        _currentIndex--;
        _lastSwipedAsset = null;
        _lastActionWasTrash = null;
      });
      _loadCurrentMedia();
    }
  }

  Future<void> _handleShare() async {
    if (_currentIndex < _assets.length) {
      HapticFeedback.heavyImpact();
      try {
        await _audioPlayer.play(AssetSource('sounds/swish.mp3'));
      } catch (_) {}

      final asset = _assets[_currentIndex];
      final file = await asset.file;

      if (file != null) {
        setState(() => _dragOffset = const Offset(0, -1000));

        final XFile xFile = XFile(
          file.path,
          mimeType: asset.type == AssetType.video ? 'video/mp4' : 'image/jpeg',
          name: asset.title ?? 'shared_memory',
        );

        await Share.shareXFiles([xFile], text: "Check out this memory! ✨");

        await Future.delayed(const Duration(milliseconds: 500));
        if (mounted) setState(() => _dragOffset = Offset.zero);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final trash = context.watch<TrashProvider>();
    final String title = widget.customTitle ??
        (widget.selectedMonth != null ? widget.selectedMonth!.label : 'Clean Media');

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [_buildAppBarTrashBtn(context, trash.count)],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _currentIndex >= _assets.length
          ? _buildEmptyState()
          : _buildGalleryContent(),
    );
  }

  Widget _buildGalleryContent() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: _assets.isEmpty ? 0 : (_currentIndex + 1) / _assets.length,
              backgroundColor: Colors.white10,
              color: AppTheme.primary,
              minHeight: 6,
            ),
          ),
        ),
        const SizedBox(height: 16),
        _buildSwipeHint(),
        const SizedBox(height: 12),
        Expanded(
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (_currentIndex + 1 < _assets.length)
                _cardLayout(_assets[_currentIndex + 1], isBackground: true),
              _buildAnimatedCard(_assets[_currentIndex]),
            ],
          ),
        ),
        _buildControls(),
      ],
    );
  }

  Widget _buildSwipeHint() {
    return Opacity(
      opacity: 0.6,
      child: Column(
        children: const [
          Icon(Icons.keyboard_arrow_up, color: Colors.blueAccent, size: 20),
          Text(
            "SWIPE UP TO SHARE",
            style: TextStyle(
              color: Colors.blueAccent,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedCard(AssetEntity asset) {
    return GestureDetector(
      onPanUpdate: (details) {
        setState(() => _dragOffset += details.delta);
        if (details.delta.dx.abs() > 10) HapticFeedback.selectionClick();
      },
      onPanEnd: (details) {
        if (_dragOffset.dy < -150) {
          _handleShare();
        } else if (_dragOffset.dx > 120) {
          _handleSwipe(false); // Keep
        } else if (_dragOffset.dx < -120) {
          _handleSwipe(true); // Trash
        } else {
          setState(() => _dragOffset = Offset.zero);
        }
      },
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.translate(
            offset: _dragOffset,
            child: Transform.rotate(
              angle: _dragOffset.dx / 1000,
              child: _cardLayout(asset),
            ),
          ),
          _buildActionOverlay(),
        ],
      ),
    );
  }

  Widget _buildActionOverlay() {
    if (_dragOffset == Offset.zero) return const SizedBox.shrink();

    // Show icons based on drag direction
    IconData icon;
    Color color;
    double opacity = (_dragOffset.dx.abs() / 150).clamp(0, 1);

    if (_dragOffset.dy < -50 && _dragOffset.dx.abs() < 50) {
      icon = Icons.share;
      color = Colors.blueAccent;
      opacity = (_dragOffset.dy.abs() / 150).clamp(0, 1);
    } else if (_dragOffset.dx > 0) {
      icon = Icons.check_circle;
      color = Colors.greenAccent;
    } else {
      icon = Icons.delete_forever;
      color = Colors.redAccent;
    }

    return Positioned(
      child: Opacity(
        opacity: opacity,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: color.withOpacity(0.8),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: Colors.white, size: 40),
        ),
      ),
    );
  }

  Widget _cardLayout(AssetEntity asset, {bool isBackground = false}) {
    double scale = isBackground ? 0.9 : 1.0;

    return AnimatedScale(
      scale: scale,
      duration: const Duration(milliseconds: 300),
      child: Container(
        width: MediaQuery.of(context).size.width * 0.9,
        height: MediaQuery.of(context).size.height * 0.6,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          color: AppTheme.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isBackground ? 0 : 0.4),
              blurRadius: 20,
              offset: const Offset(0, 10),
            )
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildCardMedia(asset, isBackground),
              if (asset.type == AssetType.video)
                const Positioned(
                  top: 20,
                  left: 20,
                  child: CircleAvatar(
                    backgroundColor: Colors.black45,
                    child: Icon(Icons.videocam, color: Colors.white, size: 20),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardMedia(AssetEntity asset, bool isBackground) {
    if (!isBackground && asset.type == AssetType.video && _isVideoInitialized) {
      return Stack(
        fit: StackFit.expand,
        children: [
          FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: _videoController!.value.size.width,
              height: _videoController!.value.size.height,
              child: VideoPlayer(_videoController!),
            ),
          ),
          Positioned(
            bottom: 20,
            right: 20,
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _isMuted = !_isMuted;
                  _videoController?.setVolume(_isMuted ? 0 : 1);
                });
              },
              child: CircleAvatar(
                backgroundColor: Colors.black54,
                child: Icon(
                  _isMuted ? Icons.volume_off : Icons.volume_up,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
          ),
        ],
      );
    }

    return FutureBuilder<Uint8List?>(
      future: asset.thumbnailDataWithSize(
        isBackground ? const ThumbnailSize(400, 400) : const ThumbnailSize(800, 800),
      ),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return Image.memory(snapshot.data!, fit: BoxFit.cover);
        }
        return const Center(child: CircularProgressIndicator());
      },
    );
  }

  Widget _buildControls() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 40, top: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _controlCircle(Icons.close, Colors.redAccent, () => _handleSwipe(true)),
          _controlCircle(Icons.undo, Colors.orangeAccent, _undoLastAction, isSmall: true),
          _controlCircle(Icons.share, Colors.blueAccent, _handleShare, isSmall: true),
          _controlCircle(Icons.check, Colors.greenAccent, () => _handleSwipe(false)),
        ],
      ),
    );
  }

  Widget _controlCircle(IconData icon, Color color, VoidCallback onTap, {bool isSmall = false}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: isSmall ? 55 : 75,
          height: isSmall ? 55 : 75,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withOpacity(0.15),
            border: Border.all(color: color.withOpacity(0.5), width: 1.5),
          ),
          child: Icon(icon, color: color, size: isSmall ? 26 : 32),
        ),
      ),
    );
  }

  Widget _buildAppBarTrashBtn(BuildContext context, int count) {
    return IconButton(
      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TrashScreen())),
      icon: Stack(
        children: [
          const Icon(Icons.delete_outline, color: Colors.white, size: 28),
          if (count > 0)
            Positioned(
              right: 0,
              top: 0,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                child: Text(
                  '$count',
                  style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Stack(
      children: [
        Align(
          alignment: Alignment.topCenter,
          child: ConfettiWidget(
            confettiController: _confettiController,
            blastDirectionality: BlastDirectionality.explosive,
            colors: const [Colors.green, Colors.blue, Colors.pink, Colors.orange],
          ),
        ),
        Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.celebration, size: 80, color: Colors.greenAccent),
              const SizedBox(height: 24),
              const Text(
                "All Clean!",
                style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                "You've reviewed all ${_assets.length} items.",
                style: const TextStyle(color: AppTheme.textSecondary, fontSize: 16),
              ),
              const SizedBox(height: 40),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text("Go Back", style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
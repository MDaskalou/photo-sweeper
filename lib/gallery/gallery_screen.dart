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

  // Audio player för swish-ljudet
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

  // --- VIDEO LOGIK ---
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
            debugPrint("Kunde inte ladda video: $e");
          }
        }
      } else {
        if (mounted) setState(() => _isVideoInitialized = false);
      }
    }
  }

  void _toggleMute() {
    setState(() {
      _isMuted = !_isMuted;
      _videoController?.setVolume(_isMuted ? 0 : 1);
    });
  }

  Future<void> _disposeVideoController() async {
    if (_videoController != null) {
      await _videoController!.pause();
      await _videoController!.dispose();
      _videoController = null;
    }
    _isVideoInitialized = false;
  }

  // --- DATAHÄMTNING ---
  Future<void> _fetchAssets() async {
    if (widget.initialAssets != null && widget.initialAssets!.isNotEmpty) {
      if (mounted) {
        setState(() {
          _assets = widget.initialAssets!;
          _isLoading = false;
          int savedIndex = context.read<TrashProvider>().getMonthProgress(_monthKey);
          _currentIndex = (savedIndex < _assets.length) ? savedIndex : 0;
        });
        _loadCurrentMedia();
      }
      return;
    }

    final PermissionState ps = await PhotoManager.requestPermissionExtend();
    if (!ps.isAuth) {
      setState(() => _isLoading = false);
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

      List<AssetEntity> filtered;
      if (widget.selectedMonth != null) {
        filtered = entities.where((asset) {
          return asset.createDateTime.year == widget.selectedMonth!.date.year &&
              asset.createDateTime.month == widget.selectedMonth!.date.month;
        }).toList();
      } else {
        filtered = entities.take(100).toList();
      }

      if (mounted) {
        int savedIndex = context.read<TrashProvider>().getMonthProgress(_monthKey);
        setState(() {
          _assets = filtered;
          _currentIndex = (savedIndex < filtered.length) ? savedIndex : 0;
          _isLoading = false;
        });
        _loadCurrentMedia();
      }
    } else {
      setState(() => _isLoading = false);
    }
  }

  // --- INTERAKTION ---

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

  // UPPDATERAD DELNING: Fixat ljud, text-kompatibilitet och flyg-animation
  Future<void> _handleShare() async {
    if (_currentIndex < _assets.length) {
      HapticFeedback.heavyImpact();

      try {
        await _audioPlayer.play(AssetSource('sounds/swish.mp3'));
      } catch (e) {
        debugPrint("Ljudfel: $e");
      }

      final asset = _assets[_currentIndex];
      final file = await asset.file;

      if (file != null) {
        setState(() => _dragOffset = const Offset(0, -1000));

        // TEXTEN VI VILL SKICKA
        const String shareText = "Kolla in det här minnet! Skickat via Photo Sweeper 📸✨";

        // TRICKET: Definiera MIME-typ och namn tydligt för att Messenger ska förstå metadata
        final XFile xFile = XFile(
          file.path,
          mimeType: asset.type == AssetType.video ? 'video/mp4' : 'image/jpeg',
          name: asset.title ?? 'photo_sweeper_memory',
        );

        try {
          // Vi använder ENBART text här. Subject kan ibland få Messenger att ignorera text-fältet.
          await Share.shareXFiles(
            [xFile],
            text: shareText,
          );
        } catch (e) {
          debugPrint("Delningsfel: $e");
        }

        await Future.delayed(const Duration(milliseconds: 500));
        if (mounted) setState(() => _dragOffset = Offset.zero);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final trash = context.watch<TrashProvider>();
    final String title = widget.customTitle ??
        (widget.selectedMonth != null ? widget.selectedMonth!.label : 'Rensa Media');

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: Text(title),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [_buildAppBarTrashBtn(context, trash.count)],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _assets.isEmpty || _currentIndex >= _assets.length
          ? _buildEmptyState()
          : Column(
        children: [
          LinearProgressIndicator(
            value: _assets.isEmpty ? 0 : _currentIndex / _assets.length,
            backgroundColor: Colors.white10,
            color: AppTheme.primary,
          ),
          const SizedBox(height: 12),

          // SYNLIG LEDTRÅD FÖR SWIPE UPP
          GestureDetector(
            onTap: _handleShare, // Gör ledtråden klickbar också
            child: Opacity(
              opacity: 0.7,
              child: Column(
                children: [
                  const Icon(Icons.keyboard_arrow_up, color: Colors.blueAccent, size: 24),
                  const Text(
                    "SWIPE UPP FÖR ATT DELA",
                    style: TextStyle(color: Colors.blueAccent, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.2),
                  ),
                ],
              ),
            ),
          ),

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
      ),
    );
  }

  Widget _buildAnimatedCard(AssetEntity asset) {
    return GestureDetector(
      onPanUpdate: (details) => setState(() => _dragOffset += details.delta),
      onPanEnd: (details) {
        if (_dragOffset.dy < -150) {
          _handleShare();
        } else if (_dragOffset.dx > 100) {
          _handleSwipe(false);
        } else if (_dragOffset.dx < -100) {
          _handleSwipe(true);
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
              angle: _dragOffset.dx / 500,
              child: _cardLayout(asset),
            ),
          ),
          // Visuell feedback mitt på kortet när man drar upp
          if (_dragOffset.dy < -60 && _dragOffset.dx.abs() < 100)
            Positioned(
              top: 150,
              child: Opacity(
                opacity: (_dragOffset.dy.abs() / 250).clamp(0, 1),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.blueAccent,
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 10)],
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.share, color: Colors.white),
                      const SizedBox(width: 8),
                      const Text("DELA MINNE", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _cardLayout(AssetEntity asset, {bool isBackground = false}) {
    bool showVideo = !isBackground &&
        asset.type == AssetType.video &&
        _isVideoInitialized &&
        _videoController != null;

    return Container(
      width: MediaQuery.of(context).size.width * (isBackground ? 0.85 : 0.9),
      height: MediaQuery.of(context).size.height * 0.6,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: AppTheme.surface,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Visa miniatyren om videon inte visas
            if (!showVideo)
              FutureBuilder<Uint8List?>(
                future: asset.thumbnailDataWithSize(const ThumbnailSize(800, 800)),
                builder: (context, snapshot) => snapshot.hasData
                    ? Image.memory(snapshot.data!, fit: BoxFit.cover)
                    : const Center(child: CircularProgressIndicator()),
              ), // Här stängdes FutureBuilder korrekt

            // 2. Videospelaren (Fristående barn i Stacken)
            if (showVideo)
              SizedBox.expand(
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: _videoController!.value.size.width,
                    height: _videoController!.value.size.height,
                    child: VideoPlayer(_videoController!),
                  ),
                ),
              ),

            // 3. Mute-knapp
            if (showVideo)
              Positioned(
                bottom: 20,
                right: 20,
                child: GestureDetector(
                  onTap: _toggleMute,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: const BoxDecoration(
                        color: Colors.black45, shape: BoxShape.circle),
                    child: Icon(
                        _isMuted ? Icons.volume_off : Icons.volume_up,
                        color: Colors.white,
                        size: 24),
                  ),
                ),
              ),

            // 4. Video-ikon
            if (asset.type == AssetType.video)
              const Positioned(
                  top: 20,
                  left: 20,
                  child: Icon(Icons.videocam, color: Colors.white, size: 30)),
          ],
        ),
      ),
    );
  }

  Widget _buildControls() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _controlCircle(Icons.close, Colors.redAccent, () => _handleSwipe(true)),
          _controlCircle(Icons.undo, Colors.orangeAccent, _undoLastAction, small: true),

          // KNAPP FÖR DELNING (BLÅ)
          _controlCircle(Icons.share, Colors.blueAccent, _handleShare, small: true),

          _controlCircle(Icons.check, Colors.greenAccent, () => _handleSwipe(false)),
        ],
      ),
    );
  }

  Widget _controlCircle(IconData icon, Color color, VoidCallback onTap, {bool small = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(small ? 25 : 35),
      child: Container(
        width: small ? 50 : 70,
        height: small ? 50 : 70,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: color.withOpacity(0.5), width: 2),
          color: color.withOpacity(0.1),
        ),
        child: Icon(icon, color: color, size: small ? 24 : 32),
      ),
    );
  }

  Widget _buildAppBarTrashBtn(BuildContext context, int count) {
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TrashScreen())),
      child: Padding(
        padding: const EdgeInsets.only(right: 16),
        child: Center(
          child: Stack(
            alignment: Alignment.topRight,
            children: [
              const Icon(Icons.delete_outline, color: Colors.white, size: 28),
              if (count > 0)
                Positioned(
                  right: 0, top: 0,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                    constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                    child: Text('$count', style: const TextStyle(fontSize: 10, color: Colors.white), textAlign: TextAlign.center),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        ConfettiWidget(
          confettiController: _confettiController,
          blastDirectionality: BlastDirectionality.explosive,
          shouldLoop: false,
          colors: const [Colors.green, Colors.blue, Colors.pink, Colors.orange, Colors.purple],
          gravity: 0.1,
        ),
        Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: Colors.greenAccent.withOpacity(0.1), shape: BoxShape.circle),
                child: const Icon(Icons.celebration, size: 80, color: Colors.greenAccent),
              ),
              const SizedBox(height: 24),
              const Text("Månaden är säkrad!", style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text("Du har precis granskat ${_assets.length} filer.", style: const TextStyle(color: AppTheme.textSecondary, fontSize: 16)),
              const SizedBox(height: 40),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.greenAccent,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text("Grymt! Tillbaka", style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
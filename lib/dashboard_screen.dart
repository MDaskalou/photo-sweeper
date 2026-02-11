import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme.dart';
import 'category_selection_screen.dart';
import 'trash_screen.dart';
import 'providers/trash_provider.dart';
import 'services/media_service.dart';
import 'large_files_screen.dart';
import 'setting_screen.dart';
import 'gallery/gallery_screen.dart';
import 'services/notification_service.dart';
import 'services/background_check_service.dart';

import 'screenshots/screenshot_list_screen.dart';
import 'duplicates/duplicate_list_screen.dart';
import 'social/social_media_list_screen.dart';
import 'blurry/blurry_list_screen.dart';
import 'package:photo_manager/photo_manager.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // --- STATS VARIABLER ---
  int _screenshotCount = 0;
  int _blurryCount = 0;
  int _socialCount = 0;
  int _duplicateCount = 0;
  int _largeFilesCount = 0;
  Map<String, int> _storageBreakdown = {};

  // --- NYA TILLGÅNGAR VARIABLER ---
  int _newAssetsCount = 0;
  List<AssetEntity> _newAssets = [];

  bool _isLoadingCounts = true;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
    _checkPendingPhotos();
  }

  Future<void> _checkPendingPhotos() async {
    final prefs = await SharedPreferences.getInstance();
    final bool hasPending = prefs.getBool('pending_new_photos') ?? false;

    if (hasPending) {
      final int count = prefs.getInt('pending_new_photos_count') ?? 0;
      print("📬 Pending foton hittade: $count st");

      // Ladda om dashboard för att visa nya foton
      _loadDashboardData();
    }
  }

  /// Hämtar all data och filtrerar bort bilder som redan ligger i papperskorgen
  Future<void> _loadDashboardData() async {
    if (!mounted) return;
    setState(() => _isLoadingCounts = true);

    try {
      // 1. Hämta alla IDs som redan ligger i appens papperskorg
      final trashProvider = context.read<TrashProvider>();
      final trashedIds = trashProvider.trashedAssets.map((a) => a.id).toList();

      // 2. Kör alla mätningar parallellt
      final results = await Future.wait([
        MediaService.getScreenshotCount(),
        MediaService.getBlurryCount(),
        MediaService.getSocialMediaCount(),
        MediaService.getDuplicateGroups().then((groups) => groups.length),
        MediaService.getLargeAssets(minMb: 30).then((list) => list.length),
        MediaService.getStorageBreakdown(),
        // Här skickar vi med trashedIds så papperskorgen exkluderas från "Nya bilder"
        MediaService.getNewAssetsSinceLastScan(trashedIds),
      ]);

      if (mounted) {
        setState(() {
          _screenshotCount = results[0] as int;
          _blurryCount = results[1] as int;
          _socialCount = results[2] as int;
          _duplicateCount = results[3] as int;
          _largeFilesCount = results[4] as int;
          _storageBreakdown = results[5] as Map<String, int>;
          _newAssets = results[6] as List<AssetEntity>;
          _newAssetsCount = _newAssets.length;
          _isLoadingCounts = false;
        });

        // Kollar om vi ska skicka en notis via bakgrundstjänsten
        _checkAndShowNotification();
      }
    } catch (e) {
      debugPrint("Error loading dashboard: $e");
      if (mounted) setState(() => _isLoadingCounts = false);
    }
  }

  /// Använder BackgroundCheckService för att hantera notis-logiken
  Future<void> _checkAndShowNotification() async {
    await BackgroundCheckService.checkAndNotify();
  }

  /// Hjälpmetod för att uppdatera UI efter att användaren kommit tillbaka från Galleriet
  Future<void> _checkIfReviewedAndUpdate() async {
    final trashProvider = context.read<TrashProvider>();
    final trashedIds = trashProvider.trashedAssets.map((a) => a.id).toList();

    final newAssetsCheck = await MediaService.getNewAssetsSinceLastScan(trashedIds);

    // Om alla bilder har rensats (antingen raderats eller lagts i papperskorgen)
    if (newAssetsCheck.isEmpty) {
      await MediaService.markAllAsScanned();
      await trashProvider.markPhotosHandled();
      debugPrint("✅ Alla nya bilder hanterade.");
    }

    _loadDashboardData();
  }

  @override
  Widget build(BuildContext context) {
    final trash = context.watch<TrashProvider>();

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadDashboardData,
          color: AppTheme.primary,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(trash),
                const SizedBox(height: 24),

                // NYA BILDER VARNING (Visas endast om det finns nya bilder utanför papperskorgen)
                if (_newAssetsCount > 0 && !_isLoadingCounts) ...[
                  _buildNewAssetsAlert(),
                  const SizedBox(height: 24),
                ],

                _buildHeroStats(trash),
                const SizedBox(height: 20),
                Row(
                  children: [
                    _buildSmallStatCard("Granskade", "${trash.totalReviewed}", Icons.fact_check, Colors.blueAccent),
                    const SizedBox(width: 12),
                    _buildSmallStatCard("Streak", "${trash.currentStreak} dagar", Icons.local_fire_department, Colors.orangeAccent),
                  ],
                ),
                const SizedBox(height: 24),
                _buildTrashActionTile(trash),

                if (!_isLoadingCounts) ...[
                  const SizedBox(height: 32),
                  const Text('Lagringsanalys', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  _buildStorageAnalysis(_storageBreakdown, trash),
                ],

                const SizedBox(height: 32),
                const Text('Smart Cleanup', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                _buildSmartCleanupGrid(context),

                const SizedBox(height: 32),
                _buildTimelineHeader(),
                const SizedBox(height: 16),
                _buildNavigationTiles(),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNewAssetsAlert() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.primary.withOpacity(0.2),
            AppTheme.primary.withOpacity(0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.primary.withOpacity(0.4), width: 2),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.primary.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.auto_awesome, color: AppTheme.primary, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Nya foton upptäckta!",
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "$_newAssetsCount nya foton väntar på genomgång",
                      style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => GalleryScreen(
                          mediaType: 'photo',
                          initialAssets: _newAssets,
                          customTitle: "Nya foton ($_newAssetsCount)",
                        ),
                      ),
                    ).then((_) => _checkIfReviewedAndUpdate());
                  },
                  icon: const Icon(Icons.photo_library, size: 20),
                  label: const Text("Granska nu"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton(
                onPressed: () async {
                  await MediaService.markAllAsScanned();
                  _loadDashboardData();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("✅ Markerade som sedda")),
                    );
                  }
                },
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppTheme.primary),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Icon(Icons.check_circle_outline, color: AppTheme.primary),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- UI KOMPONENTER (Stats, Tiles, etc.) ---

  Widget _buildHeader(TrashProvider trash) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('PHOTOSWIPER', style: TextStyle(color: AppTheme.textSecondary, letterSpacing: 1.2, fontSize: 12)),
            Text('Dashboard', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
          ],
        ),
        Row(
          children: [
            if (trash.currentStreak > 0)
              _buildStreakBadge(trash),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.settings_outlined, color: Colors.white70),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const SettingsScreen())),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHeroStats(TrashProvider trash) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: AppTheme.primaryGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(color: AppTheme.primary.withOpacity(0.3), blurRadius: 20, offset: const Offset(0, 10)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Totalt Rensat', style: TextStyle(color: Colors.white70, fontSize: 14)),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                trash.totalCleanedGB.toStringAsFixed(2),
                style: const TextStyle(color: Colors.white, fontSize: 48, fontWeight: FontWeight.w800),
              ),
              const SizedBox(width: 8),
              const Text('GB', style: TextStyle(color: Colors.white, fontSize: 20)),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                    trash.count > 0 ? Icons.auto_delete : Icons.check_circle,
                    color: trash.count > 0 ? Colors.orangeAccent : Colors.greenAccent,
                    size: 16
                ),
                const SizedBox(width: 8),
                Text(
                  trash.count > 0 ? 'Potential: ${trash.totalSize} i papperskorgen' : 'Allt rent och snyggt!',
                  style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSmallStatCard(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withOpacity(0.05)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 11)),
                Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrashActionTile(TrashProvider trash) {
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const TrashScreen())),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: trash.count > 0 ? Colors.redAccent.withOpacity(0.4) : Colors.white10),
        ),
        child: Row(
          children: [
            Icon(Icons.delete_sweep, color: trash.count > 0 ? Colors.redAccent : Colors.white24),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                trash.count > 0 ? 'Töm papperskorgen (${trash.count})' : 'Papperskorgen är tom',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
            const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
          ],
        ),
      ),
    );
  }

  Widget _buildSmartCleanupGrid(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            _buildSmartTile(Icons.screenshot, 'Screenshots', '$_screenshotCount bilder', Colors.orangeAccent, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const ScreenshotListScreen()))),
            const SizedBox(width: 12),
            _buildSmartTile(Icons.copy_all, 'Duplicates', '$_duplicateCount grupper', Colors.redAccent, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const DuplicateListScreen()))),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _buildSmartTile(Icons.share, 'Social Media', '$_socialCount filer', Colors.blueAccent, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const SocialMediaListScreen()))),
            const SizedBox(width: 12),
            _buildSmartTile(Icons.blur_circular, 'Blurry', '$_blurryCount bilder', Colors.purpleAccent, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const BlurryListScreen()))),
          ],
        ),
        const SizedBox(height: 12),
        _buildSmartTile(Icons.fitness_center, 'Tungviktare', '$_largeFilesCount stora filer (>30MB)', Colors.greenAccent, isFullWidth: true, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const LargeFilesScreen()))),
      ],
    );
  }

  Widget _buildSmartTile(IconData icon, String title, String info, Color color, {bool isFullWidth = false, VoidCallback? onTap}) {
    Widget content = GestureDetector(
      onTap: onTap,
      child: Container(
        width: isFullWidth ? double.infinity : null,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withOpacity(0.05)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            Text(_isLoadingCounts ? "..." : info, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
          ],
        ),
      ),
    );
    return isFullWidth ? content : Expanded(child: content);
  }

  Widget _buildTimelineHeader() {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text('Timeline', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
        Text('Organiserat per månad', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
      ],
    );
  }

  Widget _buildNavigationTiles() {
    return Row(
      children: [
        _tile(Icons.image, 'Photos', 'Clean images', Colors.blueAccent, 'photo'),
        const SizedBox(width: 16),
        _tile(Icons.videocam, 'Videos', 'Clean clips', Colors.redAccent, 'video'),
      ],
    );
  }

  Widget _tile(IconData icon, String title, String sub, Color color, String type) {
    return Expanded(
      child: GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => CategorySelectionScreen(mediaType: type))),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: color.withOpacity(0.1)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 32),
              const SizedBox(height: 20),
              Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
              Text(sub, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
              const SizedBox(height: 12),
              const Icon(Icons.arrow_forward, color: Colors.white24, size: 16),
            ],
          ),
        ),
      ),
    );
  }

  // lib/dashboard_screen.dart

  Widget _buildStreakBadge(TrashProvider trash) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.orange.withOpacity(0.2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.orangeAccent.withOpacity(0.5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.local_fire_department, color: Colors.orangeAccent, size: 18),
          const SizedBox(width: 4),
          Text('${trash.currentStreak}', style: const TextStyle(color: Colors.orangeAccent, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildStorageAnalysis(Map<String, int> breakdown, TrashProvider trash) {
    int totalBytes = breakdown.values.fold(0, (sum, item) => sum + item);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 90, height: 90,
                child: CircularProgressIndicator(
                  value: 1.0,
                  strokeWidth: 8,
                  backgroundColor: Colors.white10,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white.withOpacity(0.05)),
                ),
              ),
              SizedBox(
                width: 90, height: 90,
                child: CircularProgressIndicator(
                  value: totalBytes > 0 ? (breakdown['Large Files'] ?? 0) / totalBytes : 0,
                  strokeWidth: 8,
                  valueColor: const AlwaysStoppedAnimation<Color>(Colors.greenAccent),
                ),
              ),
              const Icon(Icons.pie_chart_outline, color: Colors.white24, size: 28),
            ],
          ),
          const SizedBox(width: 24),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _chartLegend("Screenshots", Colors.orangeAccent, trash.formatBytes((breakdown['Screenshots'] ?? 0).toDouble(), 0)),
                const SizedBox(height: 4),
                _chartLegend("Social Media", Colors.blueAccent, trash.formatBytes((breakdown['Social Media'] ?? 0).toDouble(), 0)),
                const SizedBox(height: 4),
                _chartLegend("Tungviktare", Colors.greenAccent, trash.formatBytes((breakdown['Large Files'] ?? 0).toDouble(), 0)),
                const SizedBox(height: 4),
                _chartLegend("Suddiga", Colors.purpleAccent, trash.formatBytes((breakdown['Blurry'] ?? 0).toDouble(), 0)),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _chartLegend(String label, Color color, String size) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
          ],
        ),
        Text(size, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
      ],
    );
  }
}
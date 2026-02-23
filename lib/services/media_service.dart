import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';

/// Modell för att gruppera bilder per månad
class MonthGroup {
  final String label;
  final DateTime date;
  final int count;
  final AssetEntity coverAsset;
  final AssetPathEntity path;

  MonthGroup({
    required this.label,
    required this.date,
    required this.count,
    required this.coverAsset,
    required this.path,
  });
}

class MediaService {
  // --- TIMELINE / MÅNADSGRUPPERING ---

  static Future<List<MonthGroup>> getAssetsGroupedByMonth(String type) async {
    final RequestType requestType = type == 'photo' ? RequestType.image : RequestType.video;

    List<AssetPathEntity> paths = await PhotoManager.getAssetPathList(
      type: requestType,
      filterOption: FilterOptionGroup(
        orders: [const OrderOption(type: OrderOptionType.createDate, asc: false)],
      ),
    );

    if (paths.isEmpty) return [];

    final AssetPathEntity currentPath = paths[0];

    // VIKTIGT: Vi måste hämta ALLA bilder för att grupperingen ska bli korrekt
    // och för att "reviewed vs total" ska stämma.
    // PhotoManager är snabb på att hämta metadata, så 10k+ är oftast lugnt.
    int totalCount = await currentPath.assetCountAsync;
    List<AssetEntity> assets = await currentPath.getAssetListRange(
        start: 0,
        end: totalCount
    );

    Map<String, List<AssetEntity>> grouped = {};

    for (var asset in assets) {
      String key = "${asset.createDateTime.year}-${asset.createDateTime.month.toString().padLeft(2, '0')}";
      if (!grouped.containsKey(key)) {
        grouped[key] = [];
      }
      grouped[key]!.add(asset);
    }

    List<MonthGroup> monthGroups = [];
    grouped.forEach((key, list) {
      final date = DateTime.parse("$key-01");
      monthGroups.add(MonthGroup(
        label: "${_getMonthName(date.month)} ${date.year}",
        date: date,
        count: list.length, // Detta antal kommer nu vara exakt det som finns på disken
        coverAsset: list.first,
        path: currentPath,
      ));
    });

    monthGroups.sort((a, b) => b.date.compareTo(a.date));
    return monthGroups;
  }

  // --- NYA BILDER MED PAPPERSKORG-FILTRERING ---

  /// Hämtar bilder tagna sedan förra skanningen och filtrerar bort de i papperskorgen
  static Future<List<AssetEntity>> getNewAssetsSinceLastScan([List<String> trashedIds = const []]) async {
    final prefs = await SharedPreferences.getInstance();

    // 1. Hämta paths med TYDLIG sortering
    List<AssetPathEntity> paths = await PhotoManager.getAssetPathList(
      type: RequestType.common,
      onlyAll: true,
      filterOption: FilterOptionGroup(
        orders: [const OrderOption(type: OrderOptionType.createDate, asc: false)],
      ),
    );

    if (paths.isEmpty) return [];

    final int totalCount = await paths[0].assetCountAsync;
    final int lastAssetCount = prefs.getInt('last_asset_count') ?? 0;

    // Om det är första gången, initiera räknaren men tillåt kontroll
    if (lastAssetCount == 0) {
      await prefs.setInt('last_asset_count', totalCount);
      return [];
    }

    final int newPhotoCount = totalCount - lastAssetCount;

    // Om inga nya bilder hittats via räknaren, avsluta tidigt
    if (newPhotoCount <= 0) {
      return [];
    }

    // 2. Hämta de faktiskt nyaste bilderna
    final List<AssetEntity> recentAssets = await paths[0].getAssetListRange(
      start: 0,
      end: newPhotoCount > 100 ? 100 : newPhotoCount,
    );

    return recentAssets.where((asset) => !trashedIds.contains(asset.id)).toList();
  }

  /// Markera alla nuvarande bilder som skannade (resettar räknaren)
  static Future<void> markAllAsScanned() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('last_scan_ts', DateTime.now().millisecondsSinceEpoch);

    // Spara antalet bilder just nu
    List<AssetPathEntity> paths = await PhotoManager.getAssetPathList(
      type: RequestType.common,
      onlyAll: true,
    );

    if (paths.isNotEmpty) {
      final int currentCount = await paths[0].assetCountAsync;
      await prefs.setInt('last_asset_count', currentCount);
      print("📍 Markerade som skannade. Antal bilder: $currentCount");
    }
  }

  static Future<void> resetTestScan() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('last_scan_ts', DateTime.now().millisecondsSinceEpoch);

    // Spara nuvarande antal bilder
    List<AssetPathEntity> paths = await PhotoManager.getAssetPathList(
      type: RequestType.common,
      onlyAll: true,
    );

    if (paths.isNotEmpty) {
      final int currentCount = await paths[0].assetCountAsync;
      await prefs.setInt('last_asset_count', currentCount);
      print("♻️ Nollställt. Räknaren börjar på 0. Nuvarande antal: $currentCount");
    }
  }

  // --- LAGRINGSANALYS ---

  static Future<Map<String, int>> getStorageBreakdown() async {
    final results = await Future.wait([
      getScreenshotAssets(),
      getSocialMediaAssets(),
      getBlurryAssets(),
      getLargeAssets(minMb: 30),
    ]);

    return {
      'Screenshots': await _calculateTotalSize(results[0]),
      'Social Media': await _calculateTotalSize(results[1]),
      'Blurry': await _calculateTotalSize(results[2]),
      'Large Files': await _calculateTotalSize(results[3]),
    };
  }

  static Future<int> _calculateTotalSize(List<AssetEntity> assets) async {
    int total = 0;
    for (var asset in assets) {
      final file = await asset.file;
      if (file != null) {
        total += file.lengthSync();
      }
    }
    return total;
  }

  // --- KATEGORIER ---

  static Future<List<AssetEntity>> getBlurryAssets() async {
    final List<AssetPathEntity> paths = await PhotoManager.getAssetPathList(type: RequestType.image);
    if (paths.isEmpty) return [];

    // Vi skannar de senaste 1000 bilderna
    final List<AssetEntity> assets = await paths[0].getAssetListRange(start: 0, end: 1000);
    List<AssetEntity> blurryResults = [];

    for (var asset in assets) {
      // 1. Snabbkoll: Är upplösningen extremt låg? (Ofta tecken på dålig kvalitet)
      bool isLowRes = (asset.width * asset.height) < (640 * 480);

      if (isLowRes) {
        blurryResults.add(asset);
        continue;
      }

      // 2. Avancerad koll: Filstorlek vs Upplösning
      // En skarp bild på 12MP (4000x3000) bör vara > 2MB.
      // Är den < 400KB är den sannolikt suddig eller extremt komprimerad.
      final file = await asset.file;
      if (file != null) {
        final int sizeInKb = file.lengthSync() ~/ 1024;
        final double megaPixels = (asset.width * asset.height) / 1000000;

        // Enkel Ratio: Om KB per Megapixel är för lågt
        if (sizeInKb / megaPixels < 150) {
          blurryResults.add(asset);
        }
      }
    }
    return blurryResults;
  }

  static Future<List<AssetEntity>> getScreenshotAssets() async {
    List<AssetPathEntity> paths = await PhotoManager.getAssetPathList(type: RequestType.image);

    // 1. Hämta alla bilder från mappar som heter "Screenshot"
    final screenshotPaths = paths.where((path) {
      final name = path.name.toLowerCase();
      return name.contains('screenshot') ||
          name.contains('skärmbilder') ||
          name.contains('skärmavbild');
    }).toList();

    List<AssetEntity> allScreenshots = [];
    for (var path in screenshotPaths) {
      int count = await path.assetCountAsync;
      final list = await path.getAssetListRange(start: 0, end: count);
      allScreenshots.addAll(list);
    }

    // 2. EXTRA SÄKERHET (Valfritt): Skanna de 500 senaste bilderna i "Recent"
    // och leta efter filer som saknar kameramodell men har skärmupplösning.
    // Detta fångar upp screenshots som hamnat i fel mapp.

    return allScreenshots;
  }

  static Future<List<AssetEntity>> getSocialMediaAssets() async {
    // We search for both images and videos from social apps
    List<AssetPathEntity> paths = await PhotoManager.getAssetPathList(
      type: RequestType.common, // Change to common to get both img/video
    );

    final socialKeywords = [
      'whatsapp', 'instagram', 'facebook', 'messenger',
      'telegram', 'snapchat', 'tiktok'
    ];

    final socialPaths = paths.where((path) {
      final name = path.name.toLowerCase();
      return socialKeywords.any((keyword) => name.contains(keyword));
    }).toList();

    List<AssetEntity> socialAssets = [];
    for (var path in socialPaths) {
      int count = await path.assetCountAsync;
      final assets = await path.getAssetListRange(start: 0, end: count);
      socialAssets.addAll(assets);
    }

    // Sort by date so the newest memes appear first
    socialAssets.sort((a, b) => b.createDateTime.compareTo(a.createDateTime));

    return socialAssets;
  }

  static Future<List<AssetEntity>> getLargeAssets({int minMb = 30}) async {
    final List<AssetPathEntity> paths = await PhotoManager.getAssetPathList(type: RequestType.common);
    if (paths.isEmpty) return [];
    final List<AssetEntity> assets = await paths[0].getAssetListRange(start: 0, end: 1000);

    List<Map<String, dynamic>> assetsWithSizes = [];
    for (var asset in assets) {
      final file = await asset.file;
      if (file != null) {
        final int size = file.lengthSync();
        if (size / (1024 * 1024) >= minMb) {
          assetsWithSizes.add({'asset': asset, 'size': size});
        }
      }
    }
    assetsWithSizes.sort((a, b) => b['size'].compareTo(a['size']));
    return assetsWithSizes.map((e) => e['asset'] as AssetEntity).toList();
  }

  static Future<List<List<AssetEntity>>> getDuplicateGroups() async {
    final List<AssetPathEntity> paths = await PhotoManager.getAssetPathList(
      type: RequestType.image,
      filterOption: FilterOptionGroup(orders: [const OrderOption(type: OrderOptionType.createDate, asc: false)]),
    );
    if (paths.isEmpty) return [];
    final List<AssetEntity> assets = await paths[0].getAssetListRange(start: 0, end: 1000);

    List<List<AssetEntity>> groups = [];
    if (assets.isEmpty) return groups;

    List<AssetEntity> currentGroup = [assets[0]];
    for (int i = 1; i < assets.length; i++) {
      final diff = assets[i - 1].createDateTime.difference(assets[i].createDateTime).inSeconds.abs();
      final sameRes = assets[i - 1].width == assets[i].width && assets[i - 1].height == assets[i].height;

      if (diff <= 3 && sameRes) {
        currentGroup.add(assets[i]);
      } else {
        if (currentGroup.length > 1) groups.add(List.from(currentGroup));
        currentGroup = [assets[i]];
      }
    }
    if (currentGroup.length > 1) groups.add(currentGroup);
    return groups;
  }

  // --- ADD THIS TO MEDIASERVICE ---
  static Future<int> getLargeFilesCount({int minMb = 30}) async {
    final List<AssetPathEntity> paths = await PhotoManager.getAssetPathList(type: RequestType.common);
    if (paths.isEmpty) return 0;

    // We check a range of recent assets to find large ones
    final List<AssetEntity> assets = await paths[0].getAssetListRange(start: 0, end: 1000);
    int count = 0;

    for (var asset in assets) {
      final file = await asset.file;
      if (file != null) {
        final int size = file.lengthSync();
        if (size / (1024 * 1024) >= minMb) {
          count++;
        }
      }
    }
    return count;
  }

  // --- COUNTERS ---
  static Future<int> getBlurryCount() async => (await getBlurryAssets()).length;
  static Future<int> getScreenshotCount() async => (await getScreenshotAssets()).length;
  static Future<int> getSocialMediaCount() async => (await getSocialMediaAssets()).length;

  // --- HJÄLPMETODER ---
  static String _getMonthName(int month) {
    const names = ["Januari", "Februari", "Mars", "April", "Maj", "Juni", "Juli", "Augusti", "September", "Oktober", "November", "December"];
    return names[month - 1];
  }
}
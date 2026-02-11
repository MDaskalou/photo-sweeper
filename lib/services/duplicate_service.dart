import 'package:photo_manager/photo_manager.dart';

class DuplicateSet {
  final List<AssetEntity> assets;
  final String dateLabel;

  DuplicateSet({required this.assets, required this.dateLabel});
}

class DuplicateService {
  static Future<List<DuplicateSet>> findDuplicates() async {
    final List<AssetPathEntity> paths = await PhotoManager.getAssetPathList(type: RequestType.image);
    if (paths.isEmpty) return [];

    // Hämta de senaste 2000 bilderna för att leta efter dubletter
    final List<AssetEntity> assets = await paths[0].getAssetListRange(start: 0, end: 2000);

    Map<int, List<AssetEntity>> sizeGroups = {};

    for (var asset in assets) {
      // Vi använder storlek som en "proxy" för dubletter (snabbare än att läsa hela filen)
      // I en riktig app skulle vi även kolla på filnamn eller plats.
      int size = asset.width * asset.height;
      if (!sizeGroups.containsKey(size)) sizeGroups[size] = [];
      sizeGroups[size]!.add(asset);
    }

    // Behåll bara grupper som har mer än en bild
    List<DuplicateSet> duplicateSets = [];
    sizeGroups.forEach((size, list) {
      if (list.length > 1) {
        duplicateSets.add(DuplicateSet(
          assets: list,
          dateLabel: "${list.first.createDateTime.day}/${list.first.createDateTime.month}",
        ));
      }
    });

    return duplicateSets;
  }
}
import 'package:photo_manager/photo_manager.dart';

class DuplicateSet {
  final List<AssetEntity> assets;
  final String dateLabel;

  DuplicateSet({required this.assets, required this.dateLabel});
}

class DuplicateService {
  static Future<List<DuplicateSet>> findDuplicates() async {
    final List<AssetPathEntity> paths = await PhotoManager.getAssetPathList(
      type: RequestType.image,
      filterOption: FilterOptionGroup(
        orders: [const OrderOption(type: OrderOptionType.createDate, asc: false)],
      ),
    );

    if (paths.isEmpty) return [];

    // Increase range to 3000 as metadata check is fast
    final List<AssetEntity> assets = await paths[0].getAssetListRange(start: 0, end: 3000);

    List<DuplicateSet> duplicateSets = [];
    if (assets.isEmpty) return duplicateSets;

    // We use a "greedy" grouping algorithm based on time and resolution
    List<AssetEntity> currentGroup = [assets[0]];

    for (int i = 1; i < assets.length; i++) {
      final prev = assets[i - 1];
      final current = assets[i];

      // Calculate time difference
      final int timeDiff = prev.createDateTime.difference(current.createDateTime).inSeconds.abs();

      // Check if resolution is identical
      final bool sameRes = prev.width == current.width && prev.height == current.height;

      // Logic: If taken within 10s and has same resolution, they are likely duplicates/bursts
      if (timeDiff <= 10 && sameRes) {
        currentGroup.add(current);
      } else {
        // If the previous group had more than 1 item, save it
        if (currentGroup.length > 1) {
          duplicateSets.add(DuplicateSet(
            assets: List.from(currentGroup),
            dateLabel: _formatDate(currentGroup.first.createDateTime),
          ));
        }
        // Start a new group
        currentGroup = [current];
      }
    }

    // Don't forget the last group
    if (currentGroup.length > 1) {
      duplicateSets.add(DuplicateSet(
        assets: currentGroup,
        dateLabel: _formatDate(currentGroup.first.createDateTime),
      ));
    }

    return duplicateSets;
  }

  static String _formatDate(DateTime date) {
    return "${date.day}/${date.month}/${date.year}";
  }
}
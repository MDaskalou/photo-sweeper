import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TrashProvider extends ChangeNotifier {
  // --- STATE ---
  // Vi döper om denna till _trashedAssets för att fixa felet i Dashboarden
  final List<AssetEntity> _trashedAssets = [];

  int _totalReviewed = 0;
  double _totalBytesSaved = 0.0; // Historik över totalt raderad data
  int _currentTrashBytes = 0;    // Bytes som ligger i korgen just nu
  int _currentStreak = 0;
  String _lastCleanDate = "";

  final Map<String, int> _monthProgress = {};
  final Map<String, int> _monthReviewedCount = {};

  TrashProvider() {
    _loadFromPrefs();
  }

  // --- GETTERS ---
  // Dessa gör att Dashboard och andra skärmar kan läsa datan
  List<AssetEntity> get trashedAssets => _trashedAssets;
  List<AssetEntity> get trashItems => _trashedAssets; // Bakåtkompatibilitet
  int get count => _trashedAssets.length;
  int get totalReviewed => _totalReviewed;
  int get currentStreak => _currentStreak;
  double get totalCleanedGB => _totalBytesSaved / (1024 * 1024 * 1024);

  // Returnerar formaterad storlek (t.ex. "1.2 GB" eller "500 MB")
  String get totalSize => formatBytes(_currentTrashBytes.toDouble(), 1);

  // --- STATISTIK & FRAMSTEG ---
  int getMonthReviewed(String monthKey) => _monthReviewedCount[monthKey] ?? 0;
  int getMonthProgress(String monthKey) => _monthProgress[monthKey] ?? 0;

  // --- HJÄLPMETODER ---
  String formatBytes(double bytes, int decimals) {
    if (bytes <= 0) return "0 B";
    const suffixes = ["B", "KB", "MB", "GB", "TB"];
    var i = (math.log(bytes) / math.log(1024)).floor();
    return "${(bytes / math.pow(1024, i)).toStringAsFixed(decimals)} ${suffixes[i]}";
  }

  // --- PERSISTENCE (Spara/Ladda) ---
  Future<void> _loadFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    _totalReviewed = prefs.getInt('trash_totalReviewed') ?? 0;
    _totalBytesSaved = prefs.getDouble('trash_totalBytesSaved') ?? 0.0;
    _currentStreak = prefs.getInt('trash_streak') ?? 0;
    _lastCleanDate = prefs.getString('trash_lastDate') ?? "";

    String? progressJson = prefs.getString('monthProgress');
    if (progressJson != null) {
      _monthProgress.clear();
      _monthProgress.addAll(Map<String, int>.from(json.decode(progressJson)));
    }

    String? reviewedJson = prefs.getString('monthReviewed');
    if (reviewedJson != null) {
      _monthReviewedCount.clear();
      _monthReviewedCount.addAll(Map<String, int>.from(json.decode(reviewedJson)));
    }
    _checkStreak();
    notifyListeners();
  }

  Future<void> _saveToPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('trash_totalReviewed', _totalReviewed);
    await prefs.setDouble('trash_totalBytesSaved', _totalBytesSaved);
    await prefs.setInt('trash_streak', _currentStreak);
    await prefs.setString('trash_lastDate', _lastCleanDate);
    await prefs.setString('monthProgress', json.encode(_monthProgress));
    await prefs.setString('monthReviewed', json.encode(_monthReviewedCount));
  }

  // --- STREAK LOGIK ---
  void _checkStreak() {
    if (_lastCleanDate.isEmpty) return;
    final lastDate = DateTime.parse(_lastCleanDate);
    final now = DateTime.now();
    final difference = DateTime(now.year, now.month, now.day)
        .difference(DateTime(lastDate.year, lastDate.month, lastDate.day))
        .inDays;

    if (difference > 1) _currentStreak = 0;
  }

  void _updateStreak() {
    final today = DateTime.now();
    final todayStr = "${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}";
    if (_lastCleanDate != todayStr) {
      _currentStreak++;
      _lastCleanDate = todayStr;
    }
  }

  // --- INTERAKTIONER (Lägg till / Ta bort) ---

  Future<void> addToTrash(AssetEntity asset) async {
    if (!_trashedAssets.contains(asset)) {
      _trashedAssets.add(asset);
      final file = await asset.file;
      if (file != null) {
        _currentTrashBytes += file.lengthSync();
      }
      await syncTrashedIdsToPrefs();

      notifyListeners();
    }
  }

  Future<void> removeFromTrash(AssetEntity asset) async {
    if (_trashedAssets.contains(asset)) {
      final file = await asset.file;
      if (file != null) {
        _currentTrashBytes -= file.lengthSync();
      }
      _trashedAssets.remove(asset);
      await syncTrashedIdsToPrefs();
      notifyListeners();
    }
  }

  Future<void> markPhotosHandled() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('pending_new_photos');
    await prefs.remove('pending_new_photo_ids');
    await prefs.remove('pending_new_photos_count');
    // Optionally record last seen timestamp
    await prefs.setInt('last_seen_ts', DateTime.now().millisecondsSinceEpoch);
    debugPrint("🧹 Pending photo flags cleared");
  }

  // Tömmer listan internt utan att radera från disken
  void clearTrash() {
    _trashedAssets.clear();
    _currentTrashBytes = 0;
    notifyListeners();
  }

  // --- PERMANENT RADERING ---

  Future<bool> emptyTrash() async {
    if (_trashedAssets.isEmpty) return false;

    // Spara storleken på det vi ska radera för statistiken
    double bytesJustDeleted = _currentTrashBytes.toDouble();
    final List<String> ids = _trashedAssets.map((e) => e.id).toList();

    try {
      // Detta anropar Android/iOS systemdialog för radering
      final List<String> deletedIds = await PhotoManager.editor.deleteWithIds(ids);

      if (deletedIds.isNotEmpty) {
        _totalBytesSaved += bytesJustDeleted;
        _trashedAssets.clear();
        _currentTrashBytes = 0;

        _updateStreak();
        await syncTrashedIdsToPrefs();
        await markPhotosHandled();
        await _saveToPrefs();
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint("Fel vid radering: $e");
      return false;
    }
  }

  // --- MÅNADS-PROGRESS ---

  void saveMonthProgress(String monthKey, int index) {
    _monthProgress[monthKey] = index;
    _saveToPrefs();
    notifyListeners();
  }

  void resetMonthProgress(String monthKey) {
    _monthProgress[monthKey] = 0;
    _monthReviewedCount[monthKey] = 0;
    _saveToPrefs();
    notifyListeners();
  }

  void incrementMonthReviewed(String monthKey) {
    _monthReviewedCount[monthKey] = (_monthReviewedCount[monthKey] ?? 0) + 1;
    _totalReviewed++;
    _saveToPrefs();
    notifyListeners();
  }

  void decrementMonthReviewed(String monthKey) {
    if ((_monthReviewedCount[monthKey] ?? 0) > 0) {
      _monthReviewedCount[monthKey] = _monthReviewedCount[monthKey]! - 1;
      _totalReviewed--;
      _saveToPrefs();
      notifyListeners();
    }
  }

  Future<void> addMultipleToTrash(List<AssetEntity> assets) async {
    for (var asset in assets) {
      // Lägg endast till om bilden inte redan finns där
      if (!_trashedAssets.contains(asset)) {
        _trashedAssets.add(asset);

        // Hämta filstorleken för att uppdatera statistiken
        final file = await asset.file;
        if (file != null) {
          _currentTrashBytes += file.lengthSync();
        }
      }
    }
    // Vi skickar bara en notis när HELA listan är färdigprocessad (bättre prestanda)
    notifyListeners();
  }

  Future<void> syncTrashedIdsToPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final ids = _trashedAssets.map((a) => a.id).toList();
    await prefs.setStringList('trashed_asset_ids', ids);
  }
}
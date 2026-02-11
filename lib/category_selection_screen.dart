import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'services/media_service.dart';
// Ändra importen här så den pekar på din nya Grid-skärm
import 'gallery/month_grid_screen.dart';
import 'providers/trash_provider.dart';
import 'theme.dart';

class CategorySelectionScreen extends StatefulWidget {
  final String mediaType;
  const CategorySelectionScreen({super.key, required this.mediaType});

  @override
  State<CategorySelectionScreen> createState() => _CategorySelectionScreenState();
}

class _CategorySelectionScreenState extends State<CategorySelectionScreen> {
  bool _isLoading = true;
  List<MonthGroup> _months = [];

  final List<Color> _timelineColors = [
    const Color(0xFFFF3B6B),
    const Color(0xFFFF3BCE),
    const Color(0xFF903BFF),
    const Color(0xFF3B50FF),
    const Color(0xFF3BC9FF),
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final data = await MediaService.getAssetsGroupedByMonth(widget.mediaType);
    if (mounted) {
      setState(() {
        _months = data;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: Text(widget.mediaType == 'photo' ? 'Timeline: Foton' : 'Timeline: Videos'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.primary))
          : ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        itemCount: _months.length,
        itemBuilder: (context, index) {
          final month = _months[index];
          final color = _timelineColors[index % _timelineColors.length];
          return _buildMonthRow(month, color);
        },
      ),
    );
  }

  Widget _buildMonthRow(MonthGroup month, Color color) {
    final trash = context.watch<TrashProvider>();
    String monthKey = "${month.date.year}-${month.date.month.toString().padLeft(2, '0')}";

    int reviewed = trash.getMonthReviewed(monthKey);
    int total = month.count;
    bool isCompleted = reviewed >= total && total > 0;

    double estGB = (month.count * (widget.mediaType == 'photo' ? 2.5 : 45)) / 1024;

    return GestureDetector(
      onTap: () {
        if (isCompleted) {
          _showRestartDialog(context, trash, monthKey, month);
        } else {
          // NY NAVIGATION: Gå till Grid-vyn istället för Gallery direkt
          _navigateToGrid(month);
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        height: 100,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isCompleted
                ? [Colors.green.shade700, Colors.green.shade400]
                : [color, color.withValues(alpha: 0.7)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          border: isCompleted
              ? Border.all(color: Colors.greenAccent, width: 2)
              : Border.all(color: Colors.white10),
          boxShadow: [
            BoxShadow(
              color: isCompleted ? Colors.green.withValues(alpha: 0.3) : color.withValues(alpha: 0.3),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          month.label.toLowerCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.8,
                          ),
                        ),
                        if (isCompleted) ...[
                          const SizedBox(width: 8),
                          const Icon(Icons.check_circle, color: Colors.white, size: 20),
                        ]
                      ],
                    ),
                    Text(
                      isCompleted ? "avslutat" : "$reviewed / $total granskade",
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  Text(
                    estGB.toStringAsFixed(1),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Text("GB", style: TextStyle(color: Colors.white70, fontSize: 14)),
                  const SizedBox(width: 12),
                  Icon(
                      isCompleted ? Icons.replay : Icons.grid_view, // Bytte ikon till Grid
                      color: Colors.white,
                      size: 28
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // NY METOD: Navigerar till översikts-grid
  void _navigateToGrid(MonthGroup month) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => MonthGridScreen(
          month: month,
          mediaType: widget.mediaType,
        ),
      ),
    );
  }

  void _showRestartDialog(BuildContext context, TrashProvider trash, String monthKey, MonthGroup month) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Månaden är klar!", style: TextStyle(color: Colors.white)),
        content: const Text(
          "Du har redan granskat alla bilder i denna månad. Vill du nollställa framstegen och se dem i översikten igen?",
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text("Avbryt", style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              trash.resetMonthProgress(monthKey);
              Navigator.pop(dialogContext);
              _navigateToGrid(month); // Går till Grid vid omstart
            },
            child: const Text("Börja om", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
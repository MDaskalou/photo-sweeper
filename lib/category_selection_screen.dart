import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // För HapticFeedback
import 'package:provider/provider.dart';
import 'services/media_service.dart';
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

  // NYTT: Dämpade premium-färger (Blue-Grey/Indigo skala)
  final List<Color> _timelineColors = [
    const Color(0xFF455A64), // Blue Grey
    const Color(0xFF5C6BC0), // Indigo
    const Color(0xFF3949AB), // Royal Blue
    const Color(0xFF26A69A), // Teal
    const Color(0xFF00ACC1), // Cyan
  ];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    // Hämtar data på nytt för att säkerställa att siffrorna är synkade
    final data = await MediaService.getAssetsGroupedByMonth(widget.mediaType);
    if (mounted) {
      setState(() {
        _months = data;
        _isLoading = false;
      });
    }
  }

  // FIX: Navigering som väntar på retur och uppdaterar listan
  void _navigateToGrid(MonthGroup month) async { // Lägg till async
    HapticFeedback.lightImpact();

    // Vänta här tills användaren kommer tillbaka
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => MonthGridScreen(
          month: month,
          mediaType: widget.mediaType,
        ),
      ),
    );

    // NU är vi tillbaka! Tvinga fram en omladdning av siffrorna
    _loadData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: Text(widget.mediaType == 'photo' ? 'Photo Timeline' : 'Video Timeline'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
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

    // Logik för framsteg
    bool isCompleted = reviewed >= total && total > 0;
    double progressPercent = total > 0 ? (reviewed / total) : 0;

    // Estimering av GB
    double estGB = (month.count * (widget.mediaType == 'photo' ? 2.5 : 45)) / 1024;

    return GestureDetector(
      onTap: () {
        if (isCompleted) {
          _showRestartDialog(context, trash, monthKey, month);
        } else {
          _navigateToGrid(month);
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        height: 115, // Något högre för att få plats med progress bar
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isCompleted
                ? [const Color(0xFF1B5E20), const Color(0xFF2E7D32)] // Mörkare grön för "Success"
                : [color, color.withOpacity(0.8)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: (isCompleted ? Colors.black : color).withOpacity(0.2),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            // --- PROGRESS BAR (BOTTEN) ---
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 8,
                decoration: const BoxDecoration(
                  color: Colors.black26, // Bakgrund för baren
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
                ),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: progressPercent.clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isCompleted ? Colors.greenAccent : Colors.white.withOpacity(0.6),
                      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
                    ),
                  ),
                ),
              ),
            ),

            // --- INNEHÅLL ---
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          month.label.toUpperCase(),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isCompleted ? "COMPLETED" : "$reviewed / $total REVIEWED",
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.8),
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        "${estGB.toStringAsFixed(1)} GB",
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Icon(
                        isCompleted ? Icons.check_circle : Icons.arrow_forward_ios,
                        color: Colors.white70,
                        size: 18,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Restart dialog (Engelsk version)
  void _showRestartDialog(BuildContext context, TrashProvider trash, String monthKey, MonthGroup month) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text("Month Completed!", style: TextStyle(color: Colors.white)),
        content: const Text("You have reviewed all items this month. Start over?", style: TextStyle(color: AppTheme.textSecondary)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
            onPressed: () {
              trash.resetMonthProgress(monthKey);
              Navigator.pop(context);
              _navigateToGrid(month);
            },
            child: const Text("Reset", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'theme.dart';

class MenuScreen extends StatelessWidget {
  final Function(String) onSelectOption;
  final VoidCallback onOpenTrash;

  const MenuScreen({
    super.key,
    required this.onSelectOption,
    required this.onOpenTrash
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: AppTheme.darkGradient,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start, // Align text to start
            children: [
              const Text(
                'Ready to\nde-clutter?',
                style: TextStyle(
                  fontSize: 40,
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Choose what you would like to clean up today.',
                style: TextStyle(
                  fontSize: 16,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 48),

              _buildMenuCard(
                label: 'Photos',
                subtitle: 'Find blurry shots and duplicates',
                icon: Icons.photo_library_outlined,
                gradient: AppTheme.primaryGradient,
                onTap: () => _handleSelection('photo'),
              ),
              const SizedBox(height: 20),

              _buildMenuCard(
                label: 'Videos',
                subtitle: 'Remove large and unwanted clips',
                icon: Icons.videocam_outlined,
                gradient: const LinearGradient(
                  colors: [Color(0xFFFF7675), Color(0xFFD63031)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                onTap: () => _handleSelection('video'),
              ),
              const SizedBox(height: 32),

              Center(
                child: TextButton.icon(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    onOpenTrash();
                  },
                  icon: const Icon(Icons.delete_outline, color: AppTheme.textSecondary, size: 20),
                  label: const Text(
                    'View Trash Bin',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleSelection(String type) {
    HapticFeedback.mediumImpact();
    onSelectOption(type);
  }

  Widget _buildMenuCard({
    required String label,
    required String subtitle,
    required IconData icon,
    required LinearGradient gradient,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: gradient.colors.last.withOpacity(0.3),
              blurRadius: 15,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.8),
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            Icon(icon, color: Colors.white, size: 40),
          ],
        ),
      ),
    );
  }
}
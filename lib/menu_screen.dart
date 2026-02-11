import 'package:flutter/material.dart';
import 'theme.dart';

class MenuScreen extends StatelessWidget{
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
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: AppTheme.darkGradient,
        ),

        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'What would you like to erase today?',
                style: TextStyle(
                  fontSize: 32,
                  color:AppTheme.text,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 48),

              _buildMenuButton(
                label: 'Pitchers 📸',
                gradient: AppTheme.primaryGradient,
                onTap: () => onSelectOption('photo'),
              ),
              const SizedBox(height: 20),

              _buildMenuButton(
                label: 'Videos 🎥',
                gradient: const LinearGradient(colors: [Colors.deepOrange, Colors.orange]),
                onTap: () => onSelectOption('video'),
              ),
              const SizedBox(height: 20),

            GestureDetector(
                onTap: onOpenTrash,
                child: const Text(
                  'Trashcan 🗑️',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          )
      )
    ));
  }
}
Widget _buildMenuButton({
  required String label,
  required LinearGradient gradient,
  required VoidCallback onTap
}) {
  return GestureDetector(
    onTap: onTap,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Center(
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ),
  );
}

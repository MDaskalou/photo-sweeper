import 'package:flutter/material.dart';
import '../services/permission_service.dart';
import '../theme.dart';

class GalleryAccessGate extends StatefulWidget {
  final Widget child;
  const GalleryAccessGate({super.key, required this.child});

  @override
  State<GalleryAccessGate> createState() => _GalleryAccessGateState();
}

class _GalleryAccessGateState extends State<GalleryAccessGate> {
  bool? _hasPermission;

  @override
  void initState() {
    super.initState();
    _checkPermission();
  }

  Future<void> _checkPermission() async {
    final ok = await PermissionService.checkAndRequestGalleryPermission();
    if (!mounted) return;
    setState(() => _hasPermission = ok);
    if (!ok) {
      // Vänta lite innan vi visar dialogen
      await Future.delayed(const Duration(milliseconds: 500));
      if (mounted) _showPermissionDialog();
    }
  }

  void _showPermissionDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text(
          'Galleritillgång krävs 📸',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'PhotoSwiper behöver tillgång till dina foton för att fungera.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              final ok = await PermissionService.checkAndRequestGalleryPermission();
              if (ok && mounted) {
                setState(() => _hasPermission = true);
              } else if (mounted) {
                _showPermissionDialog();
              }
            },
            child: const Text('Begär tillgång', style: TextStyle(color: AppTheme.primary)),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              PermissionService.openAppSettings();
            },
            child: const Text('Öppna inställningar', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_hasPermission == null) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        body: const Center(
          child: CircularProgressIndicator(color: AppTheme.primary),
        ),
      );
    }

    if (_hasPermission == false) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.photo_library_outlined, size: 80, color: AppTheme.primary),
              const SizedBox(height: 24),
              const Text(
                'Galleritillgång nekad',
                style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 40),
                child: Text(
                  'PhotoSwiper behöver tillgång till dina foton för att fungera',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textSecondary),
                ),
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                onPressed: _checkPermission,
                icon: const Icon(Icons.photo_library),
                label: const Text('Ge tillgång'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return widget.child;
  }
}
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme.dart';
import '../services/notification_service.dart';
import '../services/media_service.dart';
import '../services/background_check_service.dart';
import 'package:workmanager/workmanager.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notificationsEnabled = true;
  double _photoThreshold = 50;
  bool _isDevMode = false;
  int _versionTapCount = 0;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _notificationsEnabled = prefs.getBool('notifications_enabled') ?? true;
      _photoThreshold = (prefs.getInt('photo_threshold') ?? 50).toDouble();
    });
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notifications_enabled', _notificationsEnabled);
    await prefs.setInt('photo_threshold', _photoThreshold.toInt());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text("Settings", style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _buildSectionTitle("Notifications"),
          _buildSettingCard(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text("Smart Reminders", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  subtitle: const Text("Get notified when it's time to clean up new photos", style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                  value: _notificationsEnabled,
                  activeColor: AppTheme.primary,
                  onChanged: (bool val) async {
                    HapticFeedback.lightImpact();
                    if (val == true) {
                      bool granted = await NotificationService.requestPermissions();
                      if (!granted) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text("Notification permissions were denied.")),
                          );
                        }
                        setState(() => _notificationsEnabled = false);
                        _saveSettings();
                        return;
                      }
                    }
                    setState(() => _notificationsEnabled = val);
                    _saveSettings();
                  },
                ),
                if (_notificationsEnabled) ...[
                  const Divider(color: Colors.white10, indent: 16, endIndent: 16),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Remind me after ${_photoThreshold.toInt()} new photos",
                          style: const TextStyle(color: Colors.white, fontSize: 14),
                        ),
                        const SizedBox(height: 8),
                        Slider(
                          value: _photoThreshold,
                          min: 10,
                          max: 200,
                          divisions: 19,
                          activeColor: AppTheme.primary,
                          inactiveColor: Colors.white10,
                          onChanged: (double val) {
                            setState(() => _photoThreshold = val);
                          },
                          onChangeEnd: (val) {
                            HapticFeedback.mediumImpact();
                            _saveSettings();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 32),

          // DEVELOPER TOOLS (Hidden by default)
          if (_isDevMode) ...[
            _buildSectionTitle("Developer Tools"),
            _buildSettingCard(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildDevButton(
                      label: "Send Test Notification",
                      icon: Icons.notifications_active,
                      color: AppTheme.primary,
                      onTap: () => NotificationService.showNotification(
                        title: "Test Alert! 🔔",
                        body: "If you see this, notifications are working perfectly.",
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildDevButton(
                      label: "Trigger Background Check",
                      icon: Icons.refresh,
                      color: Colors.green,
                      onTap: () => BackgroundCheckService.checkAndNotify(),
                    ),
                    const SizedBox(height: 12),
                    _buildDevButton(
                      label: "Test Workmanager (15s)",
                      icon: Icons.schedule,
                      color: Colors.orange,
                      onTap: () async {
                        await Workmanager().cancelAll();
                        await Workmanager().registerOneOffTask(
                          "test-immediate-task",
                          "simplePeriodicTask",
                          initialDelay: const Duration(seconds: 15),
                        );
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Task registered. Close the app!")));
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () async {
                        await MediaService.resetTestScan();
                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Scan history reset.")));
                      },
                      child: const Text("Reset Scan History", style: TextStyle(color: Colors.redAccent, fontSize: 12)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],

          _buildSectionTitle("About PhotoSwiper"),
          _buildSettingCard(
            child: ListTile(
              onTap: () {
                _versionTapCount++;
                if (_versionTapCount == 7) {
                  setState(() => _isDevMode = true);
                  HapticFeedback.heavyImpact();
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Developer mode enabled! 🛠️")));
                }
              },
              title: const Text("Version", style: TextStyle(color: Colors.white)),
              trailing: const Text("1.0.3", style: TextStyle(color: AppTheme.textSecondary)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, bottom: 8, top: 10),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.bold, letterSpacing: 1.2, fontSize: 11),
      ),
    );
  }

  Widget _buildSettingCard({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: child,
    );
  }

  Widget _buildDevButton({required String label, required IconData icon, required Color color, required VoidCallback onTap}) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, color: color, size: 20),
        label: Text(label, style: const TextStyle(color: Colors.white, fontSize: 13)),
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: color.withOpacity(0.5)),
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }
}
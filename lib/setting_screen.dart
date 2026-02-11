import 'package:flutter/material.dart';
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
        title: const Text("Inställningar"),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _buildSectionTitle("Notiser"),
          SwitchListTile(
            title: const Text("Smarta påminnelser", style: TextStyle(color: Colors.white)),
            subtitle: const Text("Få en notis när det är dags att rensa nya bilder", style: TextStyle(color: AppTheme.textSecondary)),
            value: _notificationsEnabled,
            activeColor: AppTheme.primary,
            onChanged: (bool val) async {
              if (val == true) {
                bool granted = await NotificationService.requestPermissions();
                if (!granted) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Tillstånd för notiser nekades.")),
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
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Påminn mig efter ${_photoThreshold.toInt()} nya bilder",
                  style: const TextStyle(color: Colors.white70),
                ),
                Slider(
                  value: _photoThreshold,
                  min: 10,
                  max: 200,
                  divisions: 19,
                  activeColor: AppTheme.primary,
                  inactiveColor: Colors.white10,
                  onChanged: (double val) {
                    setState(() => _photoThreshold = val);
                    _saveSettings();
                  },
                ),

                const SizedBox(height: 24),
                const Text(
                  "TEST-VERKTYG",
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 12),

                // --- TEST-NOTIS KNAPP ---
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await NotificationService.showNotification(
                        title: "Test-notis! 🔔",
                        body: "Om du ser detta fungerar dina inställningar perfekt.",
                      );
                    },
                    icon: const Icon(Icons.notifications_active, color: AppTheme.primary, size: 20),
                    label: const Text("Skicka test-notis", style: TextStyle(color: Colors.white)),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppTheme.primary),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // --- TESTA BAKGRUNDSNOTIS NU ---
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      await BackgroundCheckService.checkAndNotify();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text("✅ Bakgrundskoll körd! Kolla loggen i terminalen."),
                            backgroundColor: Colors.green,
                            duration: Duration(seconds: 3),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.refresh, size: 20),
                    label: const Text("Testa bakgrundsnotis NU"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),

                // I settings_screen.dart, lägg till efter "Testa bakgrundsnotis NU":

                const SizedBox(height: 12),

// --- TESTA WORKMANAGER ---
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      // Avregistrera gamla tasks först
                      await Workmanager().cancelAll();

                      // Registrera en OneOffTask som körs efter 15 sekunder
                      await Workmanager().registerOneOffTask(
                        "test-immediate-task",
                        "simplePeriodicTask",
                        initialDelay: const Duration(seconds: 15),
                        constraints: Constraints(
                          networkType: NetworkType.notRequired,
                          requiresBatteryNotLow: false,
                          requiresCharging: false,
                        ),
                      );

                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text("⏰ Workmanager testad! Stäng appen. Notis om 15 sek."),
                            backgroundColor: Colors.orange,
                            duration: Duration(seconds: 5),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.schedule, color: Colors.orange, size: 20),
                    label: const Text("Testa Workmanager (15s)", style: TextStyle(color: Colors.white)),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.orange),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // --- NOLLSTÄLL SCAN (FÖR TEST) ---
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () async {
                      await MediaService.resetTestScan();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text("♻️ Skanning nollställd! Räknaren börjar på 0 från och med nu."),
                            backgroundColor: Colors.blueGrey,
                            duration: Duration(seconds: 3),
                          ),
                        );
                      }
                    },
                    child: const Text(
                        "Nollställ skannings-historik",
                        style: TextStyle(color: Colors.redAccent, fontSize: 12)
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white10, height: 40),
          _buildSectionTitle("Om PhotoSwiper"),
          const ListTile(
            title: Text("Version", style: TextStyle(color: Colors.white)),
            trailing: Text("1.0.3", style: TextStyle(color: AppTheme.textSecondary)),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
            color: AppTheme.primary,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
            fontSize: 12),
      ),
    );
  }
}

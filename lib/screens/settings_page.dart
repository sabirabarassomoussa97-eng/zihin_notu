import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:zihin_notu/main.dart';
import 'package:zihin_notu/services/storage_service.dart';
import 'package:zihin_notu/services/note_service.dart';

class SettingsPage extends StatefulWidget {
  final NoteService noteService;

  const SettingsPage({super.key, required this.noteService});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final StorageService _storage = StorageService();
  ThemeMode _currentThemeMode = ThemeMode.system;
  PermissionStatus _notificationStatus = PermissionStatus.denied;
  bool _isNotesDeleted = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _checkNotificationStatus();
  }

  Future<void> _loadSettings() async {
    final savedTheme = await _storage.getThemeMode();
    setState(() {
      if (savedTheme == 'light') {
        _currentThemeMode = ThemeMode.light;
      } else if (savedTheme == 'dark') {
        _currentThemeMode = ThemeMode.dark;
      } else {
        _currentThemeMode = ThemeMode.system;
      }
    });
  }

  Future<void> _checkNotificationStatus() async {
    final status = await Permission.notification.status;
    setState(() {
      _notificationStatus = status;
    });
  }

  Future<void> _requestNotificationPermission() async {
    if (_notificationStatus.isPermanentlyDenied) {
      await openAppSettings();
    } else {
      final status = await Permission.notification.request();
      setState(() {
        _notificationStatus = status;
      });
    }
  }

  Future<void> _changeTheme(ThemeMode mode) async {
    setState(() {
      _currentThemeMode = mode;
    });
    MyApp.themeNotifier.value = mode;
    String modeString = 'system';
    if (mode == ThemeMode.light) {
      modeString = 'light';
    } else if (mode == ThemeMode.dark) {
      modeString = 'dark';
    }
    await _storage.saveThemeMode(modeString);
  }

  Future<void> _handleDeleteAllNotes() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Theme.of(context).colorScheme.error),
            const SizedBox(width: 12),
            const Text('Tüm Notları Sil'),
          ],
        ),
        content: const Text(
          'Tüm notlarınız kalıcı olarak silinecektir. Bu işlem geri alınamaz. Devam etmek istiyor musunuz?',
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Sil',
              style: TextStyle(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      setState(() {
        _isNotesDeleted = true;
      });
      await widget.noteService.deleteAllNotes();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tüm notlar başarıyla silindi.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          // If notes were deleted, return true to let home page reload
          if (_isNotesDeleted) {
            Navigator.of(context).pop(true);
          }
        }
      },
      child: Scaffold(
        backgroundColor: theme.colorScheme.surface,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.pop(context, _isNotesDeleted),
          ),
          title: Text(
            'Ayarlar',
            style: theme.textTheme.titleLarge,
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Theme settings card
              _buildSectionTitle('Görünüm'),
              const SizedBox(height: 12),
              Card(
                elevation: 0,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.04),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    children: [
                      _buildThemeTile(
                        title: 'Açık Tema',
                        icon: Icons.light_mode_rounded,
                        mode: ThemeMode.light,
                      ),
                      _buildDivider(theme),
                      _buildThemeTile(
                        title: 'Koyu Tema',
                        icon: Icons.dark_mode_rounded,
                        mode: ThemeMode.dark,
                      ),
                      _buildDivider(theme),
                      _buildThemeTile(
                        title: 'Sistem Teması',
                        icon: Icons.settings_brightness_rounded,
                        mode: ThemeMode.system,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),

              // Permissions card
              _buildSectionTitle('Bildirimler'),
              const SizedBox(height: 12),
              Card(
                elevation: 0,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.04),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.notifications_active_rounded, color: theme.colorScheme.primary),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hatırlatıcı Bildirimleri',
                              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _getNotificationStatusText(),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: _requestNotificationPermission,
                        child: Text(
                          _notificationStatus.isGranted ? 'Yenile' : 'İzin Ver',
                          style: TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),

              // Danger zone (Delete notes)
              _buildSectionTitle('Veri Yönetimi'),
              const SizedBox(height: 12),
              Card(
                elevation: 0,
                color: theme.colorScheme.errorContainer.withValues(alpha: isDark ? 0.15 : 0.08),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(
                    color: theme.colorScheme.error.withValues(alpha: 0.25),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.error.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.delete_forever_rounded, color: theme.colorScheme.error),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tüm Notları Sil',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: isDark ? theme.colorScheme.onErrorContainer : theme.colorScheme.error,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Tüm notlarınızı kalıcı olarak temizler.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                              ),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        onPressed: _handleDeleteAllNotes,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.colorScheme.error,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('Tümünü Sil'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),

              // About card
              _buildSectionTitle('Uygulama Hakkında'),
              const SizedBox(height: 12),
              Card(
                elevation: 0,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.04),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Icon(Icons.psychology_rounded, size: 48, color: theme.colorScheme.primary),
                      const SizedBox(height: 12),
                      Text(
                        'Zihin Notu',
                        style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Sürüm 1.0.0',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Zihin Notu, sesli komutlarla not almanızı ve bunları hatırlatıcılar ile akıllıca yönetmenizi sağlayan modern bir uygulamadır.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '© 2026 Zihin Notu Inc. Tüm Hakları Saklıdır.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }

  Widget _buildThemeTile({
    required String title,
    required IconData icon,
    required ThemeMode mode,
  }) {
    final isSelected = _currentThemeMode == mode;
    final theme = Theme.of(context);

    return ListTile(
      leading: Icon(icon, color: isSelected ? theme.colorScheme.primary : theme.colorScheme.onSurface.withValues(alpha: 0.6)),
      title: Text(
        title,
        style: theme.textTheme.bodyLarge?.copyWith(
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
          color: isSelected ? theme.colorScheme.primary : theme.colorScheme.onSurface,
        ),
      ),
      trailing: isSelected 
          ? Icon(Icons.check_circle_rounded, color: theme.colorScheme.primary) 
          : Icon(Icons.circle_outlined, color: theme.colorScheme.onSurface.withValues(alpha: 0.2)),
      onTap: () => _changeTheme(mode),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  Widget _buildDivider(ThemeData theme) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 56,
      endIndent: 16,
      color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
    );
  }

  String _getNotificationStatusText() {
    switch (_notificationStatus) {
      case PermissionStatus.granted:
        return 'Bildirim izinleri açık. Hatırlatıcılar gönderilecek.';
      case PermissionStatus.denied:
        return 'Bildirim izinleri kapalı. Hatırlatıcılar gönderilemez.';
      case PermissionStatus.permanentlyDenied:
        return 'Bildirim izinleri kalıcı olarak reddedildi. Ayarlardan açmanız gerekir.';
      case PermissionStatus.restricted:
        return 'Bildirim izinleri kısıtlanmış.';
      case PermissionStatus.limited:
        return 'Bildirim izinleri sınırlı.';
      default:
        return 'Durum bilinmiyor.';
    }
  }
}

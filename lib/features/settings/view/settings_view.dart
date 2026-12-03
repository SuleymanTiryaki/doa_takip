import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/service/availability_tracker.dart';
import '../../../core/service/background_service.dart';
import '../../../core/service/fill_level_tracker.dart';
import '../../../core/service/location_service.dart';
import '../../../core/service/notification_service.dart';
import '../../../core/service/push_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../machines/service/favorites_store.dart';
import '../service/settings_service.dart';

/// Bildirim ve konum tercihlerinin yönetildiği ekran.
class SettingsView extends StatefulWidget {
  const SettingsView({super.key});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  final SettingsService _settings = SettingsService.instance;

  bool _notificationsEnabled = true;
  bool _backgroundEnabled = true;
  bool _fillWarningEnabled = true;
  double _radius = AppConstants.defaultNotifyRadius;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final bool enabled = await _settings.readNotificationsEnabled();
    final bool background = await _settings.readBackgroundCheckEnabled();
    final bool fillWarning = await _settings.readFillWarningEnabled();
    final double radius = await _settings.readNotifyRadius();
    if (!mounted) return;
    setState(() {
      _notificationsEnabled = enabled;
      _backgroundEnabled = background;
      _fillWarningEnabled = fillWarning;
      _radius = radius;
      _loading = false;
    });
  }

  Future<void> _toggleNotifications(bool value) async {
    if (value) {
      final bool granted = await NotificationService.instance
          .requestPermission();
      if (!granted && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bildirim izni verilmedi. Ayarlardan açabilirsin.'),
          ),
        );
      }
      // Kapatılıp açıldığında eski geçmişle yanlış bildirim gitmesin.
      await AvailabilityTracker.instance.reset();
    }

    await _settings.saveNotificationsEnabled(value);
    await PushService.instance.setSubscribed(value);
    await BackgroundService.instance.setEnabled(value && _backgroundEnabled);

    if (!mounted) return;
    setState(() => _notificationsEnabled = value);
  }

  Future<void> _toggleFillWarning(bool value) async {
    await _settings.saveFillWarningEnabled(value);
    // Kapatılıp açıldığında eski doluluk geçmişiyle toplu uyarı çıkmasın.
    if (value) await FillLevelTracker.instance.reset();
    if (!mounted) return;
    setState(() => _fillWarningEnabled = value);
  }

  Future<void> _toggleBackground(bool value) async {
    await _settings.saveBackgroundCheckEnabled(value);
    await BackgroundService.instance.setEnabled(value && _notificationsEnabled);
    if (!mounted) return;
    setState(() => _backgroundEnabled = value);
  }

  /// 1000 → "1 km", 2500 → "2,5 km", 50000 → "50 km".
  String _formatRadius(double meters) {
    final double km = meters / 1000;
    final String text = km == km.roundToDouble()
        ? km.round().toString()
        : km.toStringAsFixed(1).replaceAll('.', ',');
    return '$text km';
  }

  Future<void> _saveRadius(double value) async {
    await _settings.saveNotifyRadius(value);
    await PushService.instance.updatePreferenceTags(
      favoriteCount: (await FavoritesStore.instance.readIds()).length,
      notifyRadiusMeters: value,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Ayarlar')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: <Widget>[
          _Card(
            child: Column(
              children: <Widget>[
                SwitchListTile.adaptive(
                  value: _notificationsEnabled,
                  onChanged: _toggleNotifications,
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: AppColors.primary,
                  title: const Text('Boşluk bildirimleri'),
                  subtitle: const Text(
                    'Yakınındaki bir makine boşaldığında haber ver',
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          const Text('Bildirim yarıçapı'),
                          Text(
                            _formatRadius(_radius),
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(color: AppColors.primary),
                          ),
                        ],
                      ),
                      Slider(
                        value: _radius,
                        // 1 km adımlarla 1–50 km. Üst sınır API'ye gönderilen
                        // arama yarıçapıyla aynı; daha ötesi zaten veri gelmez.
                        min: AppConstants.minNotifyRadius,
                        max: AppConstants.maxNotifyRadius,
                        divisions: 49,
                        label: _formatRadius(_radius),
                        activeColor: AppColors.primary,
                        onChanged: _notificationsEnabled
                            ? (double v) => setState(() => _radius = v)
                            : null,
                        onChangeEnd: _saveRadius,
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile.adaptive(
                  value: _fillWarningEnabled,
                  onChanged: _notificationsEnabled ? _toggleFillWarning : null,
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: AppColors.primary,
                  title: const Text('Dolmak üzere uyarısı'),
                  subtitle: Text(
                    'Bir makinenin doluluğu %${AppConstants.fillWarningThreshold} '
                    'seviyesini aştığında haber ver',
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile.adaptive(
                  value: _backgroundEnabled,
                  onChanged: _notificationsEnabled ? _toggleBackground : null,
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: AppColors.primary,
                  title: const Text('Uygulama kapalıyken de kontrol et'),
                  subtitle: const Text(
                    'Yaklaşık 15 dakikada bir arka planda doluluk kontrolü '
                    'yapılır. Pil tasarrufu bu süreyi uzatabilir.',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _Card(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.my_location, color: AppColors.primary),
              title: const Text('Konum izinleri'),
              subtitle: const Text('Sistem ayarlarını aç'),
              trailing: const Icon(Icons.chevron_right),
              onTap: LocationService.instance.openAppSettings,
            ),
          ),
          // Yalnızca geliştirme derlemelerinde: bildirim boru hattının
          // (kanal, ikon, izin) çalıştığını cihazda hızlıca doğrulamak için.
          // Yayın sürümünde görünmez.
          if (kDebugMode) ...<Widget>[
            const SizedBox(height: 16),
            _Card(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.bug_report_outlined,
                  color: AppColors.primary,
                ),
                title: const Text('Test bildirimi gönder'),
                subtitle: const Text('Yalnızca geliştirme derlemesinde'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => NotificationService.instance.show(
                  title: 'DOA Takip',
                  body: 'Bildirimler çalışıyor 🎉',
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          Center(
            child: Text(
              '${AppConstants.appName} • v1.0.0',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    // Container + BoxDecoration değil Material: içteki ListTile'lar dokunma
    // efektini en yakın Material'a çizer; arka plan rengini bir DecoratedBox
    // verirse efekt onun arkasında kalır ve görünmez.
    return Material(
      color: theme.cardTheme.color,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        side: BorderSide(color: theme.dividerColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: child,
      ),
    );
  }
}

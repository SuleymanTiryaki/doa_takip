import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';

/// Kullanıcı tercihlerini saklayan servis.
class SettingsService {
  SettingsService._();
  static final SettingsService instance = SettingsService._();

  SharedPreferences? _prefs;

  /// Arka plan izolatı kendi örneğini kullandığı için her okumada taze
  /// veriye ihtiyaç duyulabilir; [reload] onu sağlar.
  Future<SharedPreferences> get _p async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<void> reload() async => (await _p).reload();

  Future<bool> readNotificationsEnabled() async =>
      (await _p).getBool(PrefKeys.notificationsEnabled) ?? true;

  Future<void> saveNotificationsEnabled(bool value) async =>
      (await _p).setBool(PrefKeys.notificationsEnabled, value);

  /// Bildirim yarıçapı. Önceki sürümlerden kalan değer güncel aralığın
  /// dışında olabileceği için her zaman kırpılarak döner.
  Future<double> readNotifyRadius() async {
    final double stored =
        (await _p).getDouble(PrefKeys.notifyRadius) ??
        AppConstants.defaultNotifyRadius;
    return stored.clamp(
      AppConstants.minNotifyRadius,
      AppConstants.maxNotifyRadius,
    );
  }

  Future<void> saveNotifyRadius(double value) async =>
      (await _p).setDouble(
        PrefKeys.notifyRadius,
        value.clamp(AppConstants.minNotifyRadius, AppConstants.maxNotifyRadius),
      );

  // Favoriler burada değil, FavoritesStore'da tutulur: kimlik kümesinin yanı
  // sıra makinelerin son bilinen görüntüsünü de saklaması gerekiyor.

  /// "Dolmak üzere" uyarısı gönderilsin mi?
  Future<bool> readFillWarningEnabled() async =>
      (await _p).getBool(PrefKeys.fillWarningEnabled) ?? true;

  Future<void> saveFillWarningEnabled(bool value) async =>
      (await _p).setBool(PrefKeys.fillWarningEnabled, value);

  /// Uygulama kapalıyken de kontrol yapılsın mı?
  Future<bool> readBackgroundCheckEnabled() async =>
      (await _p).getBool(PrefKeys.backgroundCheckEnabled) ?? true;

  Future<void> saveBackgroundCheckEnabled(bool value) async =>
      (await _p).setBool(PrefKeys.backgroundCheckEnabled, value);

  /// Arka plan görevinin arama merkezi olarak kullanacağı son konum.
  Future<void> saveLastPosition(double latitude, double longitude) async {
    final SharedPreferences prefs = await _p;
    await prefs.setDouble(PrefKeys.lastLatitude, latitude);
    await prefs.setDouble(PrefKeys.lastLongitude, longitude);
  }

  Future<(double, double)?> readLastPosition() async {
    final SharedPreferences prefs = await _p;
    final double? lat = prefs.getDouble(PrefKeys.lastLatitude);
    final double? lon = prefs.getDouble(PrefKeys.lastLongitude);
    return (lat == null || lon == null) ? null : (lat, lon);
  }
}

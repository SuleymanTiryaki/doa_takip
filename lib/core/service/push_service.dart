import 'package:flutter/foundation.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';

import '../constants/app_constants.dart';

/// OneSignal push bildirimlerini yöneten servis (Android / Google Play).
///
/// Uygulama makine doluluğunu cihaz üzerinde takip edip yerel bildirim
/// gönderir; OneSignal ise sunucudan / panelden gönderilen push'lar içindir:
/// duyurular, kampanyalar ve ileride bir backend eklendiğinde sunucu tarafında
/// tespit edilen "makine boşaldı" olayları.
///
/// Uygulama kimliği derleme sırasında verilir:
/// `--dart-define=ONESIGNAL_APP_ID=...`. Kimlik boşsa servis sessizce devre
/// dışı kalır; uygulama normal çalışmaya devam eder.
class PushService {
  PushService._();
  static final PushService instance = PushService._();

  bool _initialized = false;

  /// Push bildirimine dokunulduğunda çalışacak geri çağırım.
  /// Payload'daki `machineId` ile ilgili makine ekranına gidilir.
  void Function(String machineId)? onMachineTapped;

  /// OneSignal App ID'leri UUID biçimindedir; kesik/yanlış kopyalanmış bir
  /// değer sessizce çalışmamak yerine burada yakalanır.
  static final RegExp _appIdPattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  bool get isConfigured =>
      _appIdPattern.hasMatch(AppConstants.oneSignalAppId.trim());

  bool get isReady => _initialized;

  /// SDK'yı başlatır. Kimlik verilmemişse hiçbir şey yapmaz.
  Future<void> init() async {
    if (_initialized || !isConfigured) {
      if (!isConfigured) {
        debugPrint(
          'OneSignal App ID geçersiz veya boş; push devre dışı. '
          'UUID biçiminde olmalı (xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx).',
        );
      }
      return;
    }

    try {
      if (kDebugMode) {
        await OneSignal.Debug.setLogLevel(OSLogLevel.warn);
      }
      await OneSignal.initialize(AppConstants.oneSignalAppId.trim());

      OneSignal.Notifications.addClickListener((OSNotificationClickEvent event) {
        final Object? machineId =
            event.notification.additionalData?['machineId'];
        if (machineId != null) onMachineTapped?.call('$machineId');
      });

      _initialized = true;
    } catch (e) {
      debugPrint('OneSignal başlatılamadı: $e');
    }
  }

  /// Android 13+ bildirim iznini OneSignal üzerinden ister.
  ///
  /// `fallbackToSettings: true` — kullanıcı daha önce reddettiyse sistem
  /// ayarlarına yönlendirir.
  Future<bool> requestPermission() async {
    if (!_initialized) return false;
    try {
      return await OneSignal.Notifications.requestPermission(true);
    } catch (e) {
      debugPrint('OneSignal izni alınamadı: $e');
      return false;
    }
  }

  bool get hasPermission {
    if (!_initialized) return false;
    try {
      return OneSignal.Notifications.permission;
    } catch (_) {
      return false;
    }
  }

  /// Push aboneliğini kullanıcı tercihine göre açar/kapatır.
  Future<void> setSubscribed(bool value) async {
    if (!_initialized) return;
    try {
      if (value) {
        await OneSignal.User.pushSubscription.optIn();
      } else {
        await OneSignal.User.pushSubscription.optOut();
      }
    } catch (e) {
      debugPrint('OneSignal abonelik durumu değiştirilemedi: $e');
    }
  }

  /// Panelden ilçe/şehir bazlı segment oluşturulabilmesi için etiketler.
  ///
  /// Kılavuz 10: kullanıcının kesin konumu gönderilmez; koordinatlar ~1 km
  /// hassasiyetine yuvarlanır.
  Future<void> updateLocationTags({
    required double? latitude,
    required double? longitude,
    String? province,
    String? district,
  }) async {
    if (!_initialized) return;

    final Map<String, String> tags = <String, String>{};
    if (latitude != null && longitude != null) {
      tags['lat'] = latitude.toStringAsFixed(2);
      tags['lon'] = longitude.toStringAsFixed(2);
    }
    if (province != null && province.isNotEmpty) tags['province'] = province;
    if (district != null && district.isNotEmpty) tags['district'] = district;
    if (tags.isEmpty) return;

    try {
      await OneSignal.User.addTags(tags);
    } catch (e) {
      debugPrint('OneSignal etiketleri yazılamadı: $e');
    }
  }

  /// Favori makine sayısı ve bildirim yarıçapı — hedefli gönderim için.
  Future<void> updatePreferenceTags({
    required int favoriteCount,
    required double notifyRadiusMeters,
  }) async {
    if (!_initialized) return;
    try {
      await OneSignal.User.addTags(<String, String>{
        'favorite_count': '$favoriteCount',
        'notify_radius_m': '${notifyRadiusMeters.round()}',
      });
    } catch (e) {
      debugPrint('OneSignal tercih etiketleri yazılamadı: $e');
    }
  }

  /// Kullanıcı hesabı eklenirse dış kimlik burada tanımlanır.
  Future<void> login(String externalId) async {
    if (!_initialized || externalId.isEmpty) return;
    try {
      await OneSignal.login(externalId);
    } catch (e) {
      debugPrint('OneSignal login başarısız: $e');
    }
  }

  Future<void> logout() async {
    if (!_initialized) return;
    try {
      await OneSignal.logout();
    } catch (e) {
      debugPrint('OneSignal logout başarısız: $e');
    }
  }
}

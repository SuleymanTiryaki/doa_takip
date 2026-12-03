import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../../features/machines/model/machine_model.dart';
import '../../features/machines/service/favorites_store.dart';
import '../../features/machines/service/i_machine_service.dart';
import '../../features/machines/service/machine_service.dart';
import '../../features/settings/service/settings_service.dart';
import '../constants/app_constants.dart';
import '../network/api_client.dart';
import 'availability_tracker.dart';
import 'fill_level_tracker.dart';
import 'notification_service.dart';

/// Uygulama kapalıyken periyodik doluluk kontrolü yapan arka plan görevi.
///
/// OneSignal push'u yalnızca sunucudan tetiklenebildiği için — ortada bir
/// backend yokken — "dolu makine boşaldı" bildirimini cihaz üretir:
/// WorkManager her [AppConstants.backgroundCheckInterval] periyodunda DOA
/// servisini sorgular, önceki duruma göre yeni açılan makineleri bulur ve
/// yerel bildirim gönderir.
///
/// Android WorkManager en sık 15 dakikada bir çalışır ve tetikleme zamanı
/// sistem tarafından ötelenebilir; kesin zamanlama garanti edilmez.
class BackgroundService {
  BackgroundService._();
  static final BackgroundService instance = BackgroundService._();

  static const String _taskName = 'doa_takip_availability_check';
  static const String _uniqueName = 'doa-takip-availability';

  /// WorkManager'ı hazırlar ve tercihe göre periyodik görevi kurar.
  Future<void> init() async {
    if (!Platform.isAndroid) return;

    try {
      await Workmanager().initialize(backgroundCallbackDispatcher);

      final bool enabled = await SettingsService.instance
          .readBackgroundCheckEnabled();
      await setEnabled(enabled);
    } catch (e) {
      debugPrint('Arka plan görevi başlatılamadı: $e');
    }
  }

  /// Periyodik görevi açar veya iptal eder.
  Future<void> setEnabled(bool enabled) async {
    if (!Platform.isAndroid) return;

    try {
      if (!enabled) {
        await Workmanager().cancelByUniqueName(_uniqueName);
        return;
      }

      await Workmanager().registerPeriodicTask(
        _uniqueName,
        _taskName,
        frequency: AppConstants.backgroundCheckInterval,
        initialDelay: AppConstants.backgroundCheckInterval,
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
        constraints: Constraints(networkType: NetworkType.connected),
        backoffPolicy: BackoffPolicy.exponential,
        backoffPolicyDelay: const Duration(minutes: 5),
      );
    } catch (e) {
      debugPrint('Arka plan görevi güncellenemedi: $e');
    }
  }
}

/// WorkManager'ın ayrı izolatta çağırdığı giriş noktası.
@pragma('vm:entry-point')
void backgroundCallbackDispatcher() {
  Workmanager().executeTask((
    String task,
    Map<String, dynamic>? inputData,
  ) async {
    try {
      await runAvailabilityCheck();
      return true;
    } catch (e) {
      debugPrint('Arka plan kontrolü başarısız: $e');
      // false döndürmek WorkManager'ın backoff ile yeniden denemesini sağlar.
      return false;
    }
  });
}

/// Konumu oku → DOA'yı sorgula → yeni açılan makineleri bildir.
///
/// Ayrı izolatta çalıştığı için tüm bağımlılıklar burada yeniden kurulur.
@visibleForTesting
Future<void> runAvailabilityCheck() async {
  final SettingsService settings = SettingsService.instance;
  // İzolat yeniden kullanılabildiği için tercihleri her seferinde tazele.
  await settings.reload();

  if (!await settings.readNotificationsEnabled()) return;
  if (!await settings.readBackgroundCheckEnabled()) return;

  final SharedPreferences prefs = await SharedPreferences.getInstance();
  // Arka planda konum izni istenemez; uygulamanın kaydettiği son konum kullanılır.
  final double latitude =
      prefs.getDouble(PrefKeys.lastLatitude) ?? AppConstants.fallbackLatitude;
  final double longitude =
      prefs.getDouble(PrefKeys.lastLongitude) ?? AppConstants.fallbackLongitude;

  final IMachineService service = MachineService(client: ApiClient.isolated());
  final MachineSearchResult result = await service.search(
    latitude: latitude,
    longitude: longitude,
    radiusMeters: AppConstants.defaultSearchRadius,
    forceRefresh: true,
  );

  // Bayat veriyle bildirim göndermeyelim; geçiş tespiti yanlış olur.
  if (result.isStale) return;

  final double notifyRadius = await settings.readNotifyRadius();
  final Set<String> favoriteIds = await FavoritesStore.instance.readIds();

  final List<MachineModel> newlyAvailable = await AvailabilityTracker.instance
      .takeNewlyAvailable(
        result.machines,
        notifyRadius: notifyRadius,
        favoriteIds: favoriteIds,
      );

  final List<MachineModel> fillingUp = await settings.readFillWarningEnabled()
      ? await FillLevelTracker.instance.takeCrossedThreshold(
          result.machines,
          threshold: AppConstants.fillWarningThreshold,
          notifyRadius: notifyRadius,
          favoriteIds: favoriteIds,
        )
      : const <MachineModel>[];

  if (newlyAvailable.isEmpty && fillingUp.isEmpty) return;

  await NotificationService.instance.init();
  await NotificationService.instance.notifyManyAvailable(newlyAvailable);
  await NotificationService.instance.notifyManyFillingUp(fillingUp);
}

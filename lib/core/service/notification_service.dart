import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../features/machines/model/machine_model.dart';

/// Yerel bildirimleri yöneten servis.
///
/// Yakındaki bir makinede boşluk oluştuğunda kullanıcıyı uyarır.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const String _channelId = 'doa_takip_availability';
  static const String _channelName = 'Makine Boşluk Bildirimleri';
  static const String _channelDesc =
      'Yakınındaki makinelerde boşluk oluştuğunda bildirim gönderir.';

  /// Doluluk uyarıları ayrı kanalda: kullanıcı sistem ayarlarından yalnızca
  /// bu türü kapatabilsin ve daha az dikkat çekici olsun.
  static const String _fillChannelId = 'doa_takip_filling_up';
  static const String _fillChannelName = 'Doluluk Uyarıları';
  static const String _fillChannelDesc =
      'Takip ettiğin bir makine dolmak üzereyken haber verir.';

  /// Durum çubuğundaki küçük ikon.
  ///
  /// Android 5'ten beri küçük ikon tek renge indirgenir: yalnızca alfa kanalı
  /// kullanılır, renkler yok sayılır. Bu yüzden uygulama ikonunun beyaz
  /// silueti verilir; renkli hâli [_largeIcon] ile gösterilir.
  ///
  /// DİKKAT: Eklenti bu değeri `getIdentifier(name, "drawable", paket)` ile
  /// çözüyor ve `@drawable/` önekini soymuyor. Önek eklenirse kaynak
  /// bulunamıyor ve `init()` PlatformException fırlatıyor. Çıplak ad şart.
  static const String _smallIcon = 'ic_stat_doa';

  /// Bildirimin sağındaki renkli yuvarlak ikon — markanın gerçek görüntüsü.
  static const String _largeIcon = 'ic_notification_large';

  /// Küçük ikonun ve başlığın boyanacağı marka rengi (AppColors.primary).
  static const Color _accentColor = Color(0xFF00A86B);

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  Future<void> init({
    void Function(String? payload)? onTap,
  }) async {
    if (_initialized) return;

    const AndroidInitializationSettings android =
        AndroidInitializationSettings(_smallIcon);
    const DarwinInitializationSettings darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: android,
        iOS: darwin,
        macOS: darwin,
      ),
      onDidReceiveNotificationResponse: (NotificationResponse response) =>
          onTap?.call(response.payload),
    );

    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            _channelId,
            _channelName,
            description: _channelDesc,
            importance: Importance.high,
          ),
        );

    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            _fillChannelId,
            _fillChannelName,
            description: _fillChannelDesc,
            importance: Importance.defaultImportance,
          ),
        );

    _initialized = true;
  }

  /// Platforma göre bildirim iznini ister.
  Future<bool> requestPermission() async {
    await init();
    try {
      if (Platform.isAndroid) {
        final bool? granted = await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission();
        return granted ?? false;
      }
      if (Platform.isIOS || Platform.isMacOS) {
        final bool? granted = await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: true, sound: true);
        return granted ?? false;
      }
    } catch (e) {
      debugPrint('Bildirim izni alınamadı: $e');
    }
    return false;
  }

  NotificationDetails get _details => const NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDesc,
      importance: Importance.high,
      priority: Priority.high,
      icon: _smallIcon,
      largeIcon: DrawableResourceAndroidBitmap(_largeIcon),
      color: _accentColor,
      colorized: false,
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    ),
  );

  Future<void> show({
    required String title,
    required String body,
    String? payload,
    int? id,
    NotificationDetails? details,
  }) async {
    await init();
    await _plugin.show(
      id: id ?? DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title: title,
      body: body,
      notificationDetails: details ?? _details,
      payload: payload,
    );
  }

  /// Yeniden ambalaj kabul etmeye başlayan bir makine için bildirim.
  ///
  /// Tekrarlı bildirim engeli `AvailabilityTracker` tarafından yönetilir.
  Future<void> notifyAvailable(MachineModel machine) async {
    final String slots = machine.totalSlots == 0
        ? 'ambalaj kabul ediyor'
        : '${machine.availableSlots}/${machine.totalSlots} hazne uygun';

    await show(
      title: '${machine.name} yeniden açıldı 🎉',
      body: '${machine.distanceLabel} uzaklıkta • $slots',
      payload: machine.id,
      id: _idFor(machine.id),
    );
  }

  /// Birden fazla makine aynı anda boşaldıysa tek bir özet bildirim gönderir.
  Future<void> notifyManyAvailable(List<MachineModel> machines) async {
    if (machines.isEmpty) return;
    if (machines.length == 1) return notifyAvailable(machines.first);

    final MachineModel nearest = machines.reduce(
      (MachineModel a, MachineModel b) =>
          (a.distanceMeters ?? double.maxFinite) <=
              (b.distanceMeters ?? double.maxFinite)
          ? a
          : b,
    );

    await show(
      title: '${machines.length} makine yeniden açıldı 🎉',
      body: 'En yakını: ${nearest.name} • ${nearest.distanceLabel}',
      payload: nearest.id,
      id: _summaryNotificationId,
    );
  }

  /// Doluluğu eşiği aşan makine için uyarı.
  Future<void> notifyFillingUp(MachineModel machine) async {
    final int? level = machine.fillPercent;
    await show(
      title: '${machine.name} dolmak üzere',
      body: level == null
          ? '${machine.distanceLabel} uzaklıkta'
          : '%$level dolu • ${machine.distanceLabel} uzaklıkta',
      payload: machine.id,
      id: _idFor('fill-${machine.id}'),
      details: _fillDetails,
    );
  }

  /// Birden fazla makine aynı anda eşiği aşarsa tek özet uyarı.
  Future<void> notifyManyFillingUp(List<MachineModel> machines) async {
    if (machines.isEmpty) return;
    if (machines.length == 1) return notifyFillingUp(machines.first);

    final MachineModel nearest = machines.reduce(
      (MachineModel a, MachineModel b) =>
          (a.distanceMeters ?? double.maxFinite) <=
              (b.distanceMeters ?? double.maxFinite)
          ? a
          : b,
    );

    await show(
      title: '${machines.length} makine dolmak üzere',
      body: 'En yakını: ${nearest.name} • ${nearest.distanceLabel}',
      payload: nearest.id,
      id: _fillSummaryNotificationId,
      details: _fillDetails,
    );
  }

  Future<void> cancelAll() => _plugin.cancelAll();

  NotificationDetails get _fillDetails => const NotificationDetails(
    android: AndroidNotificationDetails(
      _fillChannelId,
      _fillChannelName,
      channelDescription: _fillChannelDesc,
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      icon: _smallIcon,
      largeIcon: DrawableResourceAndroidBitmap(_largeIcon),
      color: _accentColor,
    ),
    iOS: DarwinNotificationDetails(presentAlert: true, presentSound: false),
  );

  static const int _summaryNotificationId = 424242;
  static const int _fillSummaryNotificationId = 424243;

  static int _idFor(String machineId) =>
      machineId.hashCode.abs().remainder(100000);
}

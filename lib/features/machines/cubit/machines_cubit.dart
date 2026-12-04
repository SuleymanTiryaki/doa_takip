import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/service/availability_tracker.dart';
import '../../../core/service/fill_level_tracker.dart';
import '../../../core/service/location_service.dart';
import '../../../core/service/notification_service.dart';
import '../../../core/service/push_service.dart';
import '../../settings/service/settings_service.dart';
import '../model/machine_model.dart';
import '../service/favorites_store.dart';
import '../service/i_machine_service.dart';

part 'machines_state.dart';

/// Makine listesini, konumu ve boşluk bildirimlerini yöneten Cubit.
class MachinesCubit extends Cubit<MachinesState> {
  MachinesCubit({
    required IMachineService service,
    LocationService? locationService,
    NotificationService? notificationService,
    SettingsService? settingsService,
    AvailabilityTracker? availabilityTracker,
    PushService? pushService,
    FavoritesStore? favoritesStore,
    FillLevelTracker? fillTracker,
    List<Duration>? initialRetryDelays,
  }) : _service = service,
       _fillTracker = fillTracker ?? FillLevelTracker.instance,
       _initialRetryDelays =
           initialRetryDelays ??
           const <Duration>[Duration(seconds: 2), Duration(seconds: 5)],
       _favorites = favoritesStore ?? FavoritesStore.instance,
       _location = locationService ?? LocationService.instance,
       _notifications = notificationService ?? NotificationService.instance,
       _settings = settingsService ?? SettingsService.instance,
       _tracker = availabilityTracker ?? AvailabilityTracker.instance,
       _push = pushService ?? PushService.instance,
       super(const MachinesState());

  final IMachineService _service;
  final LocationService _location;
  final NotificationService _notifications;
  final SettingsService _settings;
  final AvailabilityTracker _tracker;
  final PushService _push;
  final FavoritesStore _favorites;
  final FillLevelTracker _fillTracker;

  /// İlk yükleme başarısız olursa denenecek bekleme süreleri.
  final List<Duration> _initialRetryDelays;

  Timer? _pollTimer;
  StreamSubscription<Position>? _positionSub;

  /// İlk yükleme: konum al, listeyi çek, otomatik yenilemeyi başlat.
  Future<void> initialize() async {
    emit(state.copyWith(status: MachinesStatus.loading, clearError: true));
    await _resolvePosition();
    await _loadInitial();
    _startPolling();
    _watchPosition();
  }

  /// Kullanıcı tetiklemeli yenileme (pull-to-refresh).
  Future<void> refresh() async {
    if (state.isRefreshing) return;
    emit(
      state.copyWith(
        isRefreshing: true,
        clearError: true,
        // Hata ekranındaki "Tekrar dene" için: ortada liste yokken durum
        // failure kalırsa kullanıcı hiçbir ilerleme göremez.
        status: state.machines.isEmpty ? MachinesStatus.loading : null,
      ),
    );
    await _load(forceRefresh: true);
    emit(state.copyWith(isRefreshing: false));
  }

  void setFilter(MachineFilter filter) => emit(state.copyWith(filter: filter));

  void setCategory(PointCategory category) =>
      emit(state.copyWith(category: category));

  void search(String query) => emit(state.copyWith(query: query));

  /// Favoriyi açar/kapatır.
  ///
  /// Kalıcı kümeye yalnızca bu kimlik eklenir/çıkarılır. Küme ekrandaki
  /// listeden yeniden türetilmez — türetilseydi, o an yüklü olmayan favoriler
  /// (yarıçap dışında kalanlar, çevrimdışıyken görünmeyenler) silinirdi.
  Future<void> toggleFavorite(String id) async {
    final bool willBeFavorite = !state.machines.any(
      (MachineModel m) => m.id == id && m.isFavorite,
    );

    final Set<String> favorites = willBeFavorite
        ? await _favorites.add(id)
        : await _favorites.remove(id);

    List<MachineModel> updated = state.machines
        .map(
          (MachineModel m) =>
              m.id == id ? m.copyWith(isFavorite: willBeFavorite) : m,
        )
        .toList();

    if (willBeFavorite) {
      await _favorites.cacheSnapshots(updated);
    } else {
      // Favorilikten çıkan makine yalnızca önbellekten geliyorsa listede
      // kalmasının anlamı yok.
      updated = updated
          .where((MachineModel m) => !(m.id == id && m.isFromCache))
          .toList();
    }

    emit(state.copyWith(machines: updated));

    await _push.updatePreferenceTags(
      favoriteCount: favorites.length,
      notifyRadiusMeters: await _settings.readNotifyRadius(),
    );
  }

  /// Konum iznini yeniden dener (izin ekranındaki butondan çağrılır).
  Future<void> retryLocation() async {
    await _resolvePosition();
    await _load(forceRefresh: true);
  }

  Future<void> _resolvePosition() async {
    // İzin durumu ayrıca sorgulanıyor: konumun alınamaması her zaman izin
    // reddi demek değil. İlk açılışta kapalı mekânda GPS zaman aşımına
    // uğrayabiliyor ve bu, izin verilmiş olsa bile null döndürüyordu —
    // kullanıcıya gereksiz yere "Konum izni kapalı" uyarısı gösteriliyordu.
    final bool granted = await _location.ensurePermission();
    final Position? position = granted
        ? await _location.getCurrentPosition()
        : null;
    emit(state.copyWith(position: position, locationDenied: !granted));

    if (position != null) {
      // Arka plan görevi konum izni isteyemez; son konumu ona bırak.
      await _settings.saveLastPosition(position.latitude, position.longitude);
    }
  }

  Future<bool> _load({
    bool forceRefresh = false,
    bool reportFailure = true,
  }) async {
    // Konum yoksa kayıtlı son konum, o da yoksa varsayılan merkez kullanılır.
    final Position? position = state.position;
    final (double, double)? saved = position == null
        ? await _settings.readLastPosition()
        : null;

    final double centerLat =
        position?.latitude ?? saved?.$1 ?? AppConstants.fallbackLatitude;
    final double centerLon =
        position?.longitude ?? saved?.$2 ?? AppConstants.fallbackLongitude;

    try {
      final MachineSearchResult result = await _service.search(
        latitude: centerLat,
        longitude: centerLon,
        radiusMeters: AppConstants.defaultSearchRadius,
        userLatitude: position?.latitude,
        userLongitude: position?.longitude,
        forceRefresh: forceRefresh,
      );

      final Set<String> favorites = await _favorites.readIds();
      final List<MachineModel> fresh = result.machines
          .map(
            (MachineModel m) => m.copyWith(
              distanceMeters: _distanceFor(m, position),
              isFavorite: favorites.contains(m.id),
            ),
          )
          .toList();

      // Favorilerin son hâli saklansın; yarıçap dışında kalırlarsa bu
      // görüntüden gösterilecekler.
      await _favorites.cacheSnapshots(fresh);

      // Aramada dönmeyen favoriler önbellekten tamamlanır — böylece Favoriler
      // sekmesi konum değişse veya servis çökse de boşalmaz.
      final List<MachineModel> cachedFavorites = await _favorites.readMissing(
        fresh.map((MachineModel m) => m.id).toSet(),
      );
      final List<MachineModel> machines = <MachineModel>[
        ...fresh,
        ...cachedFavorites.map(
          (MachineModel m) =>
              m.copyWith(distanceMeters: _distanceFor(m, position)),
        ),
      ];

      // Bildirimler yalnızca taze veriden üretilir: önbellekteki kayıt eski
      // olabilir ve gerçekte olmayan bir "yeniden açıldı" bildirimi doğurur.
      await _notifyNewlyAvailable(fresh);
      await _notifyFillingUp(fresh);
      await _syncPushTags(fresh, position);

      emit(
        state.copyWith(
          status: MachinesStatus.success,
          machines: machines,
          lastUpdatedAt: result.fetchedAt,
          isStale: result.isStale,
          clusteredOnly: result.clusteredOnly,
          totalInArea: result.totalInArea,
          clearError: true,
        ),
      );
      return true;
    } on ApiException catch (e) {
      if (reportFailure) _emitFailure(e.message);
      return false;
    } catch (_) {
      if (reportFailure) _emitFailure(ApiErrorType.unknown.message);
      return false;
    }
  }

  /// İlk yükleme — soğuk açılışta ağ yığını henüz hazır olmayabiliyor.
  ///
  /// Bu ilk çağrı başarısız olursa gösterilecek önbellek de yoktur, yani
  /// kullanıcı doğrudan tam ekran "Bağlantı kurulamadı" görür. Bu yüzden
  /// vazgeçmeden önce birkaç kez denenir; denemeler sürerken hata değil
  /// yükleniyor durumu gösterilir.
  Future<void> _loadInitial() async {
    final List<Duration> retryDelays = _initialRetryDelays;

    if (await _load(reportFailure: false)) return;

    for (int i = 0; i < retryDelays.length; i++) {
      await Future<void>.delayed(retryDelays[i]);
      if (isClosed) return;

      final bool isLastAttempt = i == retryDelays.length - 1;
      final bool ok = await _load(
        forceRefresh: true,
        reportFailure: isLastAttempt,
      );
      if (ok) return;
    }
  }

  void _emitFailure(String message) {
    emit(
      state.copyWith(
        status: state.machines.isEmpty
            ? MachinesStatus.failure
            : MachinesStatus.success,
        errorMessage: message,
        isStale: state.machines.isNotEmpty,
      ),
    );
  }

  /// API `userDistanceKm` verdiğinde onu kullan; yoksa istemcide hesapla.
  double? _distanceFor(MachineModel machine, Position? position) {
    if (position == null) return machine.distanceMeters;
    if (!machine.hasCoordinates) return machine.distanceMeters;
    return _location.distanceBetween(
      startLat: position.latitude,
      startLng: position.longitude,
      endLat: machine.latitude!,
      endLng: machine.longitude!,
    );
  }

  /// Dolu iken yeniden kabul etmeye başlayan makineler için bildirim.
  Future<void> _notifyNewlyAvailable(List<MachineModel> machines) async {
    if (!await _settings.readNotificationsEnabled()) return;

    final List<MachineModel> newly = await _tracker.takeNewlyAvailable(
      machines,
      notifyRadius: await _settings.readNotifyRadius(),
      // Listeden değil kalıcı depodan: favori yarıçap dışında kalsa bile
      // mesafeden bağımsız bildirilmeli.
      favoriteIds: await _favorites.readIds(),
    );

    await _notifications.notifyManyAvailable(newly);
  }

  /// Doluluğu eşiği yeni aşan makineler için uyarı.
  Future<void> _notifyFillingUp(List<MachineModel> machines) async {
    if (!await _settings.readNotificationsEnabled()) return;
    if (!await _settings.readFillWarningEnabled()) return;

    final List<MachineModel> crossed = await _fillTracker.takeCrossedThreshold(
      machines,
      threshold: AppConstants.fillWarningThreshold,
      notifyRadius: await _settings.readNotifyRadius(),
      favoriteIds: await _favorites.readIds(),
    );

    await _notifications.notifyManyFillingUp(crossed);
  }

  /// Panelden bölge bazlı push atılabilmesi için OneSignal etiketlerini yaz.
  Future<void> _syncPushTags(
    List<MachineModel> machines,
    Position? position,
  ) async {
    if (!_push.isReady) return;

    final MachineModel? nearest = machines.isEmpty ? null : machines.first;
    await _push.updateLocationTags(
      latitude: position?.latitude,
      longitude: position?.longitude,
      province: nearest?.province,
      district: nearest?.district,
    );
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(
      AppConstants.refreshInterval,
      (_) => _load(forceRefresh: true),
    );
  }

  void _watchPosition() {
    _positionSub?.cancel();
    if (state.locationDenied) return;

    _positionSub = _location.watchPosition().listen((Position position) {
      final List<MachineModel> updated = state.machines
          .map(
            (MachineModel m) =>
                m.copyWith(distanceMeters: _distanceFor(m, position)),
          )
          .toList();
      emit(state.copyWith(position: position, machines: updated));
      _settings.saveLastPosition(position.latitude, position.longitude);
    });
  }

  @override
  Future<void> close() {
    _pollTimer?.cancel();
    _positionSub?.cancel();
    return super.close();
  }
}

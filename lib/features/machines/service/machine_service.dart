import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../model/machine_model.dart';
import 'i_machine_service.dart';

/// DOA RVM arama servisine bağlanan gerçek uygulama.
///
/// `POST /dbys/v3/web/rvm/search?pageNumber=1&pageSize=100`
///
/// Kılavuzdaki şu davranışları uygular:
/// * 2.4 — beş zorunlu konum alanı (`lat`, `lon`, `distance`, `userLat`, `userLon`)
/// * 7   — `rvmList` boş + `clusterDataList` dolu ise yarıçapı daraltıp tekrar dener
/// * 4.2 — kayıtlar `id` ile tekilleştirilir
/// * 8   — son başarılı yanıt saklanır, kesintide eski veri gösterilir
class MachineService implements IMachineService {
  MachineService({ApiClient? client, this.pageSize = 100})
    : _client = client ?? ApiClient.instance;

  final ApiClient _client;
  final int pageSize;

  /// Kısa ömürlü bellek içi önbellek: aynı merkez için tekrar tekrar
  /// istek atılmasını engeller.
  final Map<String, _CacheEntry> _cache = <String, _CacheEntry>{};

  /// Detay ekranının kullandığı son bilinen kayıtlar.
  final Map<String, MachineModel> _byId = <String, MachineModel>{};

  @override
  Future<MachineSearchResult> search({
    required double latitude,
    required double longitude,
    double radiusMeters = AppConstants.defaultSearchRadius,
    double? userLatitude,
    double? userLongitude,
    bool forceRefresh = false,
  }) async {
    final String key = _cacheKey(latitude, longitude, radiusMeters);

    if (!forceRefresh) {
      final _CacheEntry? cached = _cache[key];
      if (cached != null && !cached.isExpired) {
        return MachineSearchResult(
          machines: cached.machines,
          fetchedAt: cached.fetchedAt,
        );
      }
    }

    try {
      final _RawSearch first = await _searchNarrowing(
        latitude: latitude,
        longitude: longitude,
        radiusMeters: radiusMeters,
        userLatitude: userLatitude ?? latitude,
        userLongitude: userLongitude ?? longitude,
      );
      final _RawSearch raw = await _fetchMorePages(
        first,
        latitude: latitude,
        longitude: longitude,
        userLatitude: userLatitude ?? latitude,
        userLongitude: userLongitude ?? longitude,
      );

      final List<MachineModel> machines = _parse(raw.payload);
      final DateTime now = DateTime.now();

      _cache[key] = _CacheEntry(machines, now);
      for (final MachineModel m in machines) {
        _byId[m.id] = m;
      }
      await _saveLastGood(raw.payload);

      return MachineSearchResult(
        machines: machines,
        fetchedAt: now,
        clusteredOnly: machines.isEmpty && raw.clusterCount > 0,
        totalInArea: raw.totalElements,
      );
    } on ApiException catch (e) {
      debugPrint('DOA arama hatası: $e');

      // Kesintide son başarılı veriyi göster; o da yoksa hatayı yukarı ver.
      final _CacheEntry? stale = _cache[key];
      if (stale != null) {
        return MachineSearchResult(
          machines: stale.machines,
          fetchedAt: stale.fetchedAt,
          isStale: true,
        );
      }

      final MachineSearchResult? persisted = await _readLastGood();
      if (persisted != null) return persisted;

      rethrow;
    }
  }

  @override
  Future<MachineModel?> fetchMachine(String id) async => _byId[id];

  /// İlk sayfa doluysa ve bölgede daha fazla nokta varsa, aynı yarıçapla
  /// [AppConstants.maxSearchPages] sayfaya kadar devamını ister.
  ///
  /// Sayfalar mesafeye göre sıralı geliyor; böylece en yakın noktalar alınır.
  /// Ek sayfalardan biri başarısız olursa eldekiler korunur: 100 nokta hiç
  /// nokta göstermemekten iyidir.
  Future<_RawSearch> _fetchMorePages(
    _RawSearch first, {
    required double latitude,
    required double longitude,
    required double userLatitude,
    required double userLongitude,
  }) async {
    final List<Map<String, dynamic>> all = <Map<String, dynamic>>[
      ...first.payload,
    ];
    final int? total = first.totalElements;
    bool lastPageWasFull = first.payload.length >= pageSize;

    for (
      int page = 2;
      page <= AppConstants.maxSearchPages &&
          lastPageWasFull &&
          (total == null || all.length < total);
      page++
    ) {
      try {
        final _RawSearch next = await _searchOnce(
          latitude: latitude,
          longitude: longitude,
          radiusMeters: first.radius,
          userLatitude: userLatitude,
          userLongitude: userLongitude,
          pageNumber: page,
        );
        all.addAll(next.payload);
        lastPageWasFull = next.payload.length >= pageSize;
      } on ApiException catch (e) {
        debugPrint('DOA arama sayfa $page alınamadı: $e');
        break;
      }
    }

    return _RawSearch(
      all,
      first.clusterCount,
      radius: first.radius,
      totalElements: total,
    );
  }

  /// Kılavuz 7: geniş yarıçapta API ayrıntı yerine küme döndürebiliyor.
  /// `rvmList` boş ve küme varsa yarıçap yarıya indirilerek tekrar denenir.
  Future<_RawSearch> _searchNarrowing({
    required double latitude,
    required double longitude,
    required double radiusMeters,
    required double userLatitude,
    required double userLongitude,
  }) async {
    double radius = radiusMeters;
    _RawSearch last = const _RawSearch(<Map<String, dynamic>>[], 0);

    while (true) {
      last = await _searchOnce(
        latitude: latitude,
        longitude: longitude,
        radiusMeters: radius,
        userLatitude: userLatitude,
        userLongitude: userLongitude,
      );

      final bool onlyClusters = last.payload.isEmpty && last.clusterCount > 0;
      if (!onlyClusters || radius <= AppConstants.minSearchRadius) return last;

      radius = (radius / 2).clamp(AppConstants.minSearchRadius, radiusMeters);
    }
  }

  Future<_RawSearch> _searchOnce({
    required double latitude,
    required double longitude,
    required double radiusMeters,
    required double userLatitude,
    required double userLongitude,
    int pageNumber = 1,
  }) async {
    final Map<String, dynamic> data = await _client.postJson(
      ApiPaths.rvmSearch,
      query: <String, dynamic>{'pageNumber': pageNumber, 'pageSize': pageSize},
      body: <String, dynamic>{
        'lat': latitude,
        'lon': longitude,
        'distance': radiusMeters,
        'userLat': userLatitude,
        'userLon': userLongitude,
      },
    );

    final Object? list = data['rvmList'];
    final Object? clusters = data['clusterDataList'];

    if (list != null && list is! List) {
      throw const ApiException(ApiErrorType.schema);
    }

    final Object? total = data['totalElements'];

    return _RawSearch(
      (list as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .toList(growable: false),
      clusters is List ? clusters.length : 0,
      radius: radiusMeters,
      totalElements: total is num ? total.toInt() : null,
    );
  }

  /// Kılavuz 4.2: kayıtlar `id` ile tekilleştirilir, mesafeye göre sıralanır.
  List<MachineModel> _parse(List<Map<String, dynamic>> raw) {
    final Map<String, MachineModel> unique = <String, MachineModel>{};

    for (final Map<String, dynamic> item in raw) {
      final MachineModel machine = MachineModel.fromJson(item);
      if (machine.id.isEmpty) continue;
      unique[machine.id] = machine;
    }

    return unique.values.toList()
      ..sort((MachineModel a, MachineModel b) {
        final double da = a.distanceMeters ?? double.maxFinite;
        final double db = b.distanceMeters ?? double.maxFinite;
        return da.compareTo(db);
      });
  }

  Future<void> _saveLastGood(List<Map<String, dynamic>> payload) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(PrefKeys.lastGoodPayload, jsonEncode(payload));
      await prefs.setString(
        PrefKeys.lastGoodFetchedAt,
        DateTime.now().toIso8601String(),
      );
    } catch (e) {
      debugPrint('Son başarılı veri yazılamadı: $e');
    }
  }

  Future<MachineSearchResult?> _readLastGood() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? encoded = prefs.getString(PrefKeys.lastGoodPayload);
      if (encoded == null) return null;

      final List<Map<String, dynamic>> raw = (jsonDecode(encoded) as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);

      final List<MachineModel> machines = _parse(raw);
      for (final MachineModel m in machines) {
        _byId[m.id] = m;
      }

      return MachineSearchResult(
        machines: machines,
        fetchedAt:
            DateTime.tryParse(prefs.getString(PrefKeys.lastGoodFetchedAt) ?? '') ??
            DateTime.now(),
        isStale: true,
      );
    } catch (e) {
      debugPrint('Son başarılı veri okunamadı: $e');
      return null;
    }
  }

  /// Yakın koordinatların aynı önbellek girdisini kullanması için
  /// merkez ~100 m hassasiyetinde yuvarlanır.
  static String _cacheKey(double lat, double lon, double radius) =>
      '${lat.toStringAsFixed(3)},${lon.toStringAsFixed(3)},${radius.round()}';
}

class _RawSearch {
  const _RawSearch(
    this.payload,
    this.clusterCount, {
    this.radius = 0,
    this.totalElements,
  });

  final List<Map<String, dynamic>> payload;
  final int clusterCount;

  /// Bu sonucun alındığı yarıçap (daraltma sonrası).
  final double radius;
  final int? totalElements;
}

class _CacheEntry {
  _CacheEntry(this.machines, this.fetchedAt);

  final List<MachineModel> machines;
  final DateTime fetchedAt;

  bool get isExpired =>
      DateTime.now().difference(fetchedAt) > AppConstants.cacheTtl;
}

part of 'machines_cubit.dart';

enum MachinesStatus { initial, loading, success, failure }

/// Liste üzerinde uygulanan filtre.
enum MachineFilter {
  all('Tümü'),
  available('Boşta'),
  nearby('Yakınımda'),
  favorites('Favoriler');

  const MachineFilter(this.label);
  final String label;
}

class MachinesState extends Equatable {
  const MachinesState({
    this.status = MachinesStatus.initial,
    this.machines = const <MachineModel>[],
    this.filter = MachineFilter.all,
    this.query = '',
    this.errorMessage,
    this.position,
    this.isRefreshing = false,
    this.locationDenied = false,
    this.lastUpdatedAt,
    this.isStale = false,
    this.clusteredOnly = false,
  });

  final MachinesStatus status;
  final List<MachineModel> machines;
  final MachineFilter filter;
  final String query;
  final String? errorMessage;
  final Position? position;
  final bool isRefreshing;
  final bool locationDenied;
  final DateTime? lastUpdatedAt;

  /// Servise ulaşılamadı; ekrandaki veri son başarılı yanıttan geliyor.
  final bool isStale;

  /// API bu bölge için ayrıntı yerine yalnızca coğrafi küme döndürdü.
  final bool clusteredOnly;

  bool get isLoading => status == MachinesStatus.loading;

  int get availableCount =>
      machines.where((MachineModel m) => m.hasFreeSlot).length;

  /// Şu an ambalaj kabul eden toplam hazne sayısı.
  int get totalFreeSlots => machines.fold<int>(
    0,
    (int sum, MachineModel m) => sum + (m.hasFreeSlot ? m.availableSlots : 0),
  );

  /// En yakın kullanılabilir makine (mesafe bilgisi varsa).
  MachineModel? get nearestAvailable {
    final List<MachineModel> list =
        machines
            .where((MachineModel m) => m.hasFreeSlot && m.distanceMeters != null)
            .toList()
          ..sort(
            (MachineModel a, MachineModel b) =>
                a.distanceMeters!.compareTo(b.distanceMeters!),
          );
    return list.isEmpty ? null : list.first;
  }

  /// Filtre + arama uygulanmış, mesafeye göre sıralı liste.
  List<MachineModel> get visibleMachines {
    Iterable<MachineModel> list = machines;

    switch (filter) {
      case MachineFilter.available:
        list = list.where((MachineModel m) => m.hasFreeSlot);
      case MachineFilter.nearby:
        list = list.where(
          (MachineModel m) =>
              m.distanceMeters != null &&
              m.distanceMeters! <= AppConstants.defaultNearbyRadius,
        );
      case MachineFilter.favorites:
        list = list.where((MachineModel m) => m.isFavorite);
      case MachineFilter.all:
        break;
    }

    if (query.trim().isNotEmpty) {
      final String q = query.toLowerCase().trim();
      list = list.where(
        (MachineModel m) =>
            m.name.toLowerCase().contains(q) ||
            (m.address ?? '').toLowerCase().contains(q) ||
            (m.district ?? '').toLowerCase().contains(q),
      );
    }

    final List<MachineModel> result = list.toList()
      ..sort((MachineModel a, MachineModel b) {
        // Önce kullanılabilir olanlar, sonra mesafeye göre.
        if (a.hasFreeSlot != b.hasFreeSlot) return a.hasFreeSlot ? -1 : 1;
        final double da = a.distanceMeters ?? double.maxFinite;
        final double db = b.distanceMeters ?? double.maxFinite;
        return da.compareTo(db);
      });

    return result;
  }

  MachinesState copyWith({
    MachinesStatus? status,
    List<MachineModel>? machines,
    MachineFilter? filter,
    String? query,
    String? errorMessage,
    Position? position,
    bool? isRefreshing,
    bool? locationDenied,
    DateTime? lastUpdatedAt,
    bool? isStale,
    bool? clusteredOnly,
    bool clearError = false,
  }) {
    return MachinesState(
      status: status ?? this.status,
      machines: machines ?? this.machines,
      filter: filter ?? this.filter,
      query: query ?? this.query,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      position: position ?? this.position,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      locationDenied: locationDenied ?? this.locationDenied,
      lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
      isStale: isStale ?? this.isStale,
      clusteredOnly: clusteredOnly ?? this.clusteredOnly,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    status,
    machines,
    filter,
    query,
    errorMessage,
    position?.latitude,
    position?.longitude,
    isRefreshing,
    locationDenied,
    lastUpdatedAt,
    isStale,
    clusteredOnly,
  ];
}

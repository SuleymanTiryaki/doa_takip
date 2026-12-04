import '../../../core/constants/app_constants.dart';
import '../model/machine_model.dart';

/// Bir arama çağrısının sonucu.
class MachineSearchResult {
  const MachineSearchResult({
    required this.machines,
    required this.fetchedAt,
    this.isStale = false,
    this.clusteredOnly = false,
    this.totalInArea,
  });

  final List<MachineModel> machines;

  /// Verinin gerçekten servisten alındığı an.
  final DateTime fetchedAt;

  /// Servise ulaşılamadı, son başarılı veri gösteriliyor (kılavuz 8).
  final bool isStale;

  /// API ayrıntı yerine yalnızca `clusterDataList` döndürdü (kılavuz 7).
  final bool clusteredOnly;

  /// Sunucunun bu bölge için bildirdiği toplam nokta sayısı
  /// (`totalElements`). [machines]'ten büyükse liste en yakınlarla
  /// sınırlanmıştır.
  final int? totalInArea;
}

/// Makine verisi sağlayan kaynakların ortak arayüzü.
abstract class IMachineService {
  /// [latitude]/[longitude] merkezli [radiusMeters] yarıçapında arama yapar.
  ///
  /// [userLatitude]/[userLongitude] verilirse mesafeler kullanıcı konumuna
  /// göre hesaplanır; verilmezse arama merkezi kullanılır.
  Future<MachineSearchResult> search({
    required double latitude,
    required double longitude,
    double radiusMeters = AppConstants.defaultSearchRadius,
    double? userLatitude,
    double? userLongitude,
    bool forceRefresh = false,
  });

  /// Tek bir makinenin güncel kaydını döner.
  Future<MachineModel?> fetchMachine(String id);
}

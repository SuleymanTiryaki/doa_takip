import 'package:geolocator/geolocator.dart';

/// Konum izni ve konum akışını yöneten servis.
class LocationService {
  /// Uygulama [instance] üzerinden kullanır; yapıcı, testlerin sahte bir
  /// alt sınıf türetebilmesi için açıktır.
  LocationService();
  static final LocationService instance = LocationService();

  Position? _lastPosition;
  Position? get lastPosition => _lastPosition;

  /// İzin durumunu kontrol eder, gerekiyorsa kullanıcıdan ister.
  Future<bool> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    return permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
  }

  /// Güncel konumu döner. İzin yoksa veya hata olursa `null`.
  Future<Position?> getCurrentPosition() async {
    if (!await ensurePermission()) return null;
    try {
      _lastPosition = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } catch (_) {
      _lastPosition ??= await Geolocator.getLastKnownPosition();
    }
    return _lastPosition;
  }

  /// Kullanıcı belirli metre hareket ettikçe tetiklenen konum akışı.
  Stream<Position> watchPosition({int distanceFilter = 50}) {
    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilter,
      ),
    ).map((Position p) {
      _lastPosition = p;
      return p;
    });
  }

  double distanceBetween({
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
  }) => Geolocator.distanceBetween(startLat, startLng, endLat, endLng);

  Future<void> openLocationSettings() => Geolocator.openLocationSettings();
  Future<void> openAppSettings() => Geolocator.openAppSettings();
}

import 'package:doa_takip/core/constants/app_constants.dart';
import 'package:doa_takip/core/network/api_exception.dart';
import 'package:doa_takip/core/service/location_service.dart';
import 'package:doa_takip/features/machines/cubit/machines_cubit.dart';
import 'package:doa_takip/features/machines/model/machine_model.dart';
import 'package:doa_takip/features/machines/service/i_machine_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/rvm_fixture.dart';

/// Konum katmanını devre dışı bırakır: test cihaz servislerine gitmesin.
class _NoLocation extends LocationService {
  @override
  Future<bool> ensurePermission() async => false;

  @override
  Future<Position?> getCurrentPosition() async => null;

  @override
  Stream<Position> watchPosition({int distanceFilter = 50}) =>
      const Stream<Position>.empty();
}

/// İlk [failures] çağrıda ağ hatası verir, sonrasında başarılı olur.
class _FlakyService implements IMachineService {
  _FlakyService(this.failures);

  final int failures;
  int calls = 0;

  @override
  Future<MachineSearchResult> search({
    required double latitude,
    required double longitude,
    double radiusMeters = AppConstants.defaultSearchRadius,
    double? userLatitude,
    double? userLongitude,
    bool forceRefresh = false,
  }) async {
    calls++;
    if (calls <= failures) {
      throw const ApiException(ApiErrorType.network);
    }
    return MachineSearchResult(
      machines: <MachineModel>[MachineModel.fromJson(rvmFixture())],
      fetchedAt: DateTime.now(),
    );
  }

  @override
  Future<MachineModel?> fetchMachine(String id) async => null;
}

MachinesCubit _buildCubit(_FlakyService service) => MachinesCubit(
  service: service,
  locationService: _NoLocation(),
  // Testler beklemesin.
  initialRetryDelays: const <Duration>[Duration.zero, Duration.zero],
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      // Bildirim yolunu kapat: platform kanallarına gitmesin.
      'notifications_enabled': false,
    });
  });

  group('ilk yükleme', () {
    test('geçici ağ hatasından sonra sessizce toparlar', () async {
      final _FlakyService service = _FlakyService(2);
      final MachinesCubit cubit = _buildCubit(service);

      final List<MachinesStatus> seen = <MachinesStatus>[];
      final sub = cubit.stream.listen((MachinesState s) => seen.add(s.status));

      await cubit.initialize();

      expect(service.calls, 3);
      expect(cubit.state.status, MachinesStatus.success);
      expect(cubit.state.machines, isNotEmpty);
      // Asıl mesele: kullanıcı arada "Bağlantı kurulamadı" ekranını görmemeli.
      expect(seen, isNot(contains(MachinesStatus.failure)));
      expect(cubit.state.errorMessage, isNull);

      await sub.cancel();
      await cubit.close();
    });

    test('ilk denemede başarılıysa tekrar denemez', () async {
      final _FlakyService service = _FlakyService(0);
      final MachinesCubit cubit = _buildCubit(service);

      await cubit.initialize();

      expect(service.calls, 1);
      expect(cubit.state.status, MachinesStatus.success);

      await cubit.close();
    });

    test('tüm denemeler başarısızsa hata gösterilir', () async {
      final _FlakyService service = _FlakyService(99);
      final MachinesCubit cubit = _buildCubit(service);

      await cubit.initialize();

      expect(service.calls, 3);
      expect(cubit.state.status, MachinesStatus.failure);
      expect(cubit.state.errorMessage, ApiErrorType.network.message);

      await cubit.close();
    });
  });
}

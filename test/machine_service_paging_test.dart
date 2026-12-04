import 'package:doa_takip/core/network/api_client.dart';
import 'package:doa_takip/core/network/api_exception.dart';
import 'package:doa_takip/features/machines/service/i_machine_service.dart';
import 'package:doa_takip/features/machines/service/machine_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/rvm_fixture.dart';

/// Sayfa numarasına göre yanıt veren sahte istemci.
class _PagedClient implements ApiClient {
  _PagedClient({required this.total, this.failOnPage});

  final int total;
  final int? failOnPage;
  final List<int> requestedPages = <int>[];

  @override
  Future<Map<String, dynamic>> postJson(
    String path, {
    required Map<String, dynamic> body,
    Map<String, dynamic>? query,
  }) async {
    final int page = query!['pageNumber'] as int;
    final int size = query['pageSize'] as int;
    requestedPages.add(page);
    if (page == failOnPage) throw const ApiException(ApiErrorType.server);

    final int start = (page - 1) * size;
    final int count = (total - start).clamp(0, size);
    return <String, dynamic>{
      'rvmList': <Map<String, dynamic>>[
        for (int i = 0; i < count; i++)
          rvmFixture(id: 'p$page-$i', userDistanceKm: (start + i) / 10),
      ],
      'clusterDataList': <dynamic>[],
      'totalElements': total,
      'pageNumber': page,
      'pageSize': size,
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<(MachineSearchResult, _PagedClient)> _search({
  required int total,
  int? failOnPage,
}) async {
  final _PagedClient client = _PagedClient(total: total, failOnPage: failOnPage);
  final MachineSearchResult r = await MachineService(client: client).search(
    latitude: 41,
    longitude: 29,
  );
  return (r, client);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('kalabalık bölgede en fazla 3 sayfa (300 nokta) alınır', () async {
    final (MachineSearchResult r, _PagedClient c) = await _search(total: 1130);

    expect(c.requestedPages, <int>[1, 2, 3]);
    expect(r.machines, hasLength(300));
    expect(r.totalInArea, 1130);
  });

  test('toplam 100\'den azsa tek istek atılır', () async {
    final (MachineSearchResult r, _PagedClient c) = await _search(total: 33);

    expect(c.requestedPages, <int>[1]);
    expect(r.machines, hasLength(33));
  });

  test('toplam 150 ise yalnızca gereken sayfalar istenir', () async {
    final (MachineSearchResult r, _PagedClient c) = await _search(total: 150);

    expect(c.requestedPages, <int>[1, 2]);
    expect(r.machines, hasLength(150));
  });

  test('ek sayfa hata verirse eldeki sayfalar korunur', () async {
    final (MachineSearchResult r, _PagedClient c) = await _search(
      total: 1130,
      failOnPage: 2,
    );

    expect(c.requestedPages, <int>[1, 2]);
    expect(r.machines, hasLength(100));
    expect(r.isStale, isFalse);
  });
}

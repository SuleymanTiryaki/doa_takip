import 'package:doa_takip/core/theme/app_theme.dart';
import 'package:doa_takip/features/machines/model/machine_model.dart';
import 'package:doa_takip/features/machines/view/map_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'fixtures/rvm_fixture.dart';

Future<void> _pump(WidgetTester tester, MachineModel m) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: MachineMapSheet(machine: m)),
  ),
);

void main() {
  testWidgets('makine panelinde her haznenin doluluk yüzdesi görünür', (
    WidgetTester tester,
  ) async {
    final MachineModel m = MachineModel.fromJson(
      rvmFixture(
        bins: <Map<String, dynamic>>[
          <String, dynamic>{'id': 1, 'contentType': 'pet', 'level': 90, 'state': false},
          <String, dynamic>{'id': 2, 'contentType': 'glass', 'level': 40, 'state': true},
        ],
      ),
    );
    await _pump(tester, m);

    expect(find.text('%90'), findsOneWidget);
    expect(find.text('%40'), findsOneWidget);
    expect(find.text('Ortalama doluluk %65'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNWidgets(2));
    expect(find.byKey(const ValueKey<String>('no-fill-info')), findsNothing);
  });

  testWidgets('işletme panelinde doluluk yerine açıklama görünür', (
    WidgetTester tester,
  ) async {
    final MachineModel m = MachineModel.fromJson(
      rvmFixture(name: 'Altı Köşe Büfe', pointType: 'min'),
    );
    await _pump(tester, m);

    expect(find.byKey(const ValueKey<String>('no-fill-info')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('avg-fill')), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  test('işaretçi rengi durumu izler', () {
    expect(markerHue(MachineStatus.available), BitmapDescriptor.hueGreen);
    expect(markerHue(MachineStatus.busy), BitmapDescriptor.hueOrange);
    expect(markerHue(MachineStatus.faulty), BitmapDescriptor.hueRed);
    expect(markerHue(MachineStatus.offline), BitmapDescriptor.hueAzure);
  });
}

import 'package:doa_takip/core/theme/app_theme.dart';
import 'package:doa_takip/features/settings/service/settings_service.dart';
import 'package:doa_takip/features/settings/view/settings_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SettingsService.instance.reload();
  });

  // Kartlar Container + BoxDecoration iken ListTile "ink splashes may be
  // invisible" assert'i atıyordu; kartın kendisi Material olmalı.
  testWidgets('ayarlar kartları ListTile assert\'i atmaz', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const SettingsView()),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(ListTile), findsWidgets);
  });
}

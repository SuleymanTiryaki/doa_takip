import 'package:doa_takip/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppTheme tipografisi', () {
    test('tüm metin stilleri tek yazı tipinden gelir', () {
      for (final ThemeData theme in <ThemeData>[AppTheme.light, AppTheme.dark]) {
        final TextTheme t = theme.textTheme;
        final List<TextStyle?> styles = <TextStyle?>[
          t.displayLarge,
          t.displayMedium,
          t.displaySmall,
          t.headlineLarge,
          t.headlineMedium,
          t.headlineSmall,
          t.titleLarge,
          t.titleMedium,
          t.titleSmall,
          t.bodyLarge,
          t.bodyMedium,
          t.bodySmall,
          t.labelLarge,
          t.labelMedium,
          t.labelSmall,
        ];

        for (final TextStyle? style in styles) {
          expect(style?.fontFamily, AppTheme.fontFamily);
        }
      }
    });

    test('temadan gelen bileşen stilleri de aynı yazı tipini kullanır', () {
      for (final ThemeData theme in <ThemeData>[AppTheme.light, AppTheme.dark]) {
        expect(theme.appBarTheme.titleTextStyle?.fontFamily, AppTheme.fontFamily);
        expect(
          theme.filledButtonTheme.style?.textStyle
              ?.resolve(<WidgetState>{})
              ?.fontFamily,
          AppTheme.fontFamily,
        );
      }

      // Açık temada gezinme çubuğu etiketi özel olarak tanımlanıyor.
      expect(
        AppTheme.light.navigationBarTheme.labelTextStyle
            ?.resolve(<WidgetState>{})
            ?.fontFamily,
        AppTheme.fontFamily,
      );
    });

    testWidgets('kendi stilini veren bir Text de aileyi temadan miras alır', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: Text(
              'Ğ Ş İ ı ç ö ü',
              // Bilinçli olarak aile verilmiyor: temadan inmeli.
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      );

      final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
        find.byType(Text),
      );

      expect(paragraph.text.style?.fontFamily, AppTheme.fontFamily);
      expect(paragraph.text.style?.fontSize, 26);
    });
  });
}

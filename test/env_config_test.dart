import 'dart:io';

import 'package:doa_takip/core/constants/app_constants.dart';
import 'package:doa_takip/core/service/ads_service.dart';
import 'package:doa_takip/core/service/push_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// `.env.example` satırlarını okur (yorumlar ve boş satırlar atlanır).
Map<String, String> readEnvExample() {
  final File file = File('.env.example');
  expect(file.existsSync(), isTrue, reason: '.env.example bulunamadı');

  final Map<String, String> values = <String, String>{};
  for (final String raw in file.readAsLinesSync()) {
    final String line = raw.trim();
    if (line.isEmpty || line.startsWith('#')) continue;
    final int sep = line.indexOf('=');
    if (sep <= 0) continue;
    values[line.substring(0, sep).trim()] = line.substring(sep + 1).trim();
  }
  return values;
}

void main() {
  group('.env yapılandırması', () {
    late Map<String, String> env;

    setUpAll(() => env = readEnvExample());

    test('şablon beklenen anahtarların tamamını içerir', () {
      expect(
        env.keys,
        containsAll(<String>[
          'DOA_BASE_URL',
          'DOA_SEARCH_PATH',
          'DOA_ORIGIN',
          'DOA_REFERER',
          'ONESIGNAL_APP_ID',
          'ADMOB_BANNER_ID',
        ]),
      );
    });

    // Kod varsayılanları .env verilmediğinde devreye girer. Şablondan
    // sapmaları erkenden yakalamak için ikisi karşılaştırılıyor.
    test('kod varsayılanları şablonla aynı', () {
      expect(AppConstants.baseUrl, env['DOA_BASE_URL']);
      expect(ApiPaths.rvmSearch, env['DOA_SEARCH_PATH']);
      expect(AppConstants.originHeader, env['DOA_ORIGIN']);
      expect(AppConstants.refererHeader, env['DOA_REFERER']);
      expect(AppConstants.oneSignalAppId, env['ONESIGNAL_APP_ID']);
      expect(AppConstants.admobBannerId, env['ADMOB_BANNER_ID']);
    });

    // Canlı reklam birimine geliştirme sırasında tıklamak "geçersiz trafik"
    // sayılır ve AdMob hesabının askıya alınmasına yol açabilir.
    test('debug derlemesinde canlı reklam birimi kullanılmaz', () {
      expect(kDebugMode, isTrue, reason: 'testler debug modda çalışır');
      expect(
        AdsService.instance.bannerAdUnitId,
        isNot(AppConstants.admobBannerId),
      );
      expect(
        AdsService.instance.bannerAdUnitId,
        startsWith('ca-app-pub-3940256099942544/'),
        reason: "Google'ın resmî test birimi olmalı",
      );
    });

    test('şablondaki OneSignal kimliği geçerli biçimde', () {
      expect(PushService.instance.isConfigured, isTrue);
    });

    test('şablonda gizli değer taşıyabilecek anahtar yok', () {
      const List<String> forbidden = <String>[
        'REST_API_KEY',
        'ONESIGNAL_REST',
        'API_KEY',
        'SECRET',
        'PASSWORD',
        'TOKEN',
      ];

      for (final String key in env.keys) {
        for (final String bad in forbidden) {
          expect(
            key.toUpperCase().contains(bad),
            isFalse,
            reason:
                '$key gizli bir değer gibi görünüyor. .env derlenen pakete '
                'gömülür; sırlar buraya konmamalı.',
          );
        }
      }
    });
  });
}

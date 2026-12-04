import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../constants/app_constants.dart';

/// Google AdMob kurulumunu yöneten servis.
class AdsService {
  AdsService._();
  static final AdsService instance = AdsService._();

  /// Google'ın resmî test banner birimleri.
  ///
  /// Debug derlemelerinde canlı birim yerine bunlar kullanılır. Kendi canlı
  /// reklamınıza tıklamak veya test sırasında gösterim üretmek "geçersiz
  /// trafik" sayılır ve AdMob hesabının askıya alınmasına yol açabilir.
  static const String _testBannerAndroid =
      'ca-app-pub-3940256099942544/6300978111';
  static const String _testBannerIOS = 'ca-app-pub-3940256099942544/2934735716';

  /// Google'ın resmî test geçiş reklamı birimleri.
  static const String _testInterstitialAndroid =
      'ca-app-pub-3940256099942544/1033173712';
  static const String _testInterstitialIOS =
      'ca-app-pub-3940256099942544/4411468910';

  Future<void>? _initFuture;

  /// Reklamlar yalnızca mobil platformlarda desteklenir.
  bool get isSupported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Gösterilecek banner birimi. Debug'da test, release'de canlı.
  String get bannerAdUnitId {
    if (kDebugMode) {
      return Platform.isIOS ? _testBannerIOS : _testBannerAndroid;
    }
    return AppConstants.admobBannerId;
  }

  /// Gösterilecek geçiş reklamı birimi. Debug'da test, release'de canlı.
  String get interstitialAdUnitId {
    if (kDebugMode) {
      return Platform.isIOS ? _testInterstitialIOS : _testInterstitialAndroid;
    }
    return AppConstants.admobInterstitialId;
  }

  /// SDK'yı bir kez başlatır; tekrar çağrılırsa aynı Future döner.
  ///
  /// Hem uygulama açılışından hem de banner widget'ından çağrılabilir —
  /// widget, SDK hazır olmadan reklam yüklemeye çalışmasın diye bekler.
  Future<void> ensureInitialized() {
    if (!isSupported) return Future<void>.value();
    return _initFuture ??= _initialize();
  }

  Future<void> _initialize() async {
    try {
      await MobileAds.instance.initialize();
    } catch (e) {
      debugPrint('AdMob başlatılamadı: $e');
      // Başarısız denemeyi önbelleğe almayalım; sonraki çağrı tekrar denesin.
      _initFuture = null;
      rethrow;
    }
  }
}

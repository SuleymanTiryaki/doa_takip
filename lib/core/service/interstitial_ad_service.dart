import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../constants/app_constants.dart';
import 'ads_service.dart';

/// "Kaç makine kontrol edildi?" sayacı.
///
/// Reklam SDK'sından bağımsız tutuldu ki kuralı test edilebilsin.
class MachineCheckCounter {
  MachineCheckCounter({this.threshold = AppConstants.machineChecksPerInterstitial});

  final int threshold;
  int _count = 0;
  String? _lastMachineId;

  int get count => _count;

  /// Bir makinenin kontrolü bitti. Reklam zamanı geldiyse `true` döner.
  ///
  /// Aynı makine arka arkaya iki kez sayılmaz: haritadaki panelden
  /// "Detaylar"a geçmek tek bir kontroldür.
  bool register(String machineId) {
    if (machineId == _lastMachineId) return _count >= threshold;
    _lastMachineId = machineId;
    _count++;
    return _count >= threshold;
  }

  /// Reklam gösterildi; yeni tur başlar.
  void reset() {
    _count = 0;
    _lastMachineId = null;
  }
}

/// Makine kontrollerinin arasında geçiş reklamı gösteren servis.
///
/// Reklam, kullanıcı bir makineyi kontrol edip ekranı kapattığında
/// gösterilir; içerik açılırken değil. AdMob politikası, kullanıcı bir şeye
/// ulaşmaya çalışırken araya giren geçiş reklamlarına izin vermiyor.
class InterstitialAdService {
  InterstitialAdService._();
  static final InterstitialAdService instance = InterstitialAdService._();

  final MachineCheckCounter _counter = MachineCheckCounter();

  InterstitialAd? _ad;
  bool _loading = false;
  bool _showing = false;

  /// Bir sonraki gösterim için reklamı önceden yükler.
  Future<void> preload() async {
    final AdsService ads = AdsService.instance;
    if (!ads.isSupported || _ad != null || _loading) return;
    _loading = true;

    try {
      await ads.ensureInitialized();
      await InterstitialAd.load(
        adUnitId: ads.interstitialAdUnitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (InterstitialAd ad) {
            _ad = ad;
            _loading = false;
          },
          onAdFailedToLoad: (LoadAdError error) {
            debugPrint('Geçiş reklamı yüklenemedi: $error');
            _loading = false;
          },
        ),
      );
    } catch (e) {
      debugPrint('Geçiş reklamı yüklenemedi: $e');
      _loading = false;
    }
  }

  /// Bir makinenin kontrolü bitti (detay veya harita paneli kapandı).
  ///
  /// Eşik dolduysa ve reklam hazırsa gösterir. Reklam henüz yüklenmediyse
  /// sayaç sıfırlanmaz; reklam bir sonraki kontrolde gösterilir.
  Future<void> onMachineChecked(String machineId) async {
    if (!AdsService.instance.isSupported) return;
    if (!_counter.register(machineId)) {
      unawaited(preload());
      return;
    }

    final InterstitialAd? ad = _ad;
    if (ad == null || _showing) {
      unawaited(preload());
      return;
    }

    _ad = null;
    _showing = true;
    _counter.reset();
    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdDismissedFullScreenContent: (InterstitialAd ad) {
        ad.dispose();
        _showing = false;
        unawaited(preload());
      },
      onAdFailedToShowFullScreenContent: (InterstitialAd ad, AdError error) {
        debugPrint('Geçiş reklamı gösterilemedi: $error');
        ad.dispose();
        _showing = false;
        unawaited(preload());
      },
    );
    await ad.show();
  }
}

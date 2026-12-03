import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../service/ads_service.dart';

/// Sayfaların en altında duran uyarlanabilir (anchored adaptive) banner.
///
/// Reklam yüklenene kadar hiç yer kaplamaz; yüklenemezse de kalıcı boşluk
/// bırakmaz. Böylece reklam gelmediğinde arayüzde boş bir şerit oluşmaz.
class BannerAdSlot extends StatefulWidget {
  const BannerAdSlot({super.key});

  @override
  State<BannerAdSlot> createState() => _BannerAdSlotState();
}

class _BannerAdSlotState extends State<BannerAdSlot> {
  BannerAd? _ad;
  bool _loaded = false;

  /// Reklamın yüklendiği genişlik; ekran döndüğünde yeniden yüklemek için.
  int? _loadedWidth;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final int width = MediaQuery.sizeOf(context).width.truncate();
    if (width != _loadedWidth) _load(width);
  }

  Future<void> _load(int width) async {
    final AdsService ads = AdsService.instance;
    if (!ads.isSupported) return;

    _loadedWidth = width;

    // Eskisini bırak: döndürmede iki reklam birden tutulmasın.
    _ad?.dispose();
    _ad = null;
    if (mounted) setState(() => _loaded = false);

    try {
      await ads.ensureInitialized();
    } catch (_) {
      return; // Servis kendi içinde logluyor.
    }
    if (!mounted) return;

    final AnchoredAdaptiveBannerAdSize? size =
        await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
    if (size == null || !mounted) return;

    final BannerAd ad = BannerAd(
      adUnitId: ads.bannerAdUnitId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (Ad ad) {
          if (!mounted) {
            ad.dispose();
            return;
          }
          setState(() => _loaded = true);
        },
        onAdFailedToLoad: (Ad ad, LoadAdError error) {
          debugPrint('Banner yüklenemedi: ${error.code} ${error.message}');
          ad.dispose();
          if (mounted && identical(ad, _ad)) {
            setState(() {
              _ad = null;
              _loaded = false;
            });
          }
        },
      ),
    );

    _ad = ad;
    await ad.load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final BannerAd? ad = _ad;
    if (!_loaded || ad == null) return const SizedBox.shrink();

    return Container(
      alignment: Alignment.center,
      width: ad.size.width.toDouble(),
      height: ad.size.height.toDouble(),
      color: Theme.of(context).scaffoldBackgroundColor,
      child: AdWidget(ad: ad),
    );
  }
}

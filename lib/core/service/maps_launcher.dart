import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Bir makinenin konumunu harita uygulamasında açar.
///
/// Uygulama içinde harita gösterilmiyor; kullanıcı "Yol tarifi" dediğinde
/// cihazdaki Google Maps'e devredilir. Sırayla denenir, ilk açılan kazanır:
///
/// 1. Android'de `google.navigation:` — Google Maps'te navigasyonu doğrudan
///    başlatır.
/// 2. iOS'ta `comgooglemaps://` — Google Maps kuruluysa onu açar.
/// 3. Her platformda `https://www.google.com/maps/dir/…` — uygulama yoksa
///    tarayıcıda açılır, yani her koşulda bir sonuç verir.
class MapsLauncher {
  const MapsLauncher._();

  /// Kullanıcının bulunduğu yerden [latitude]/[longitude] noktasına yol tarifi.
  ///
  /// Hiçbir uygulama açılamazsa `false` döner; çağıran taraf kullanıcıya
  /// bilgi verir.
  static Future<bool> openDirections({
    required double latitude,
    required double longitude,
  }) {
    return _launchFirst(
      buildDirectionsUris(
        latitude: latitude,
        longitude: longitude,
        isAndroid: _isAndroid,
        isIOS: _isIOS,
      ),
    );
  }

  /// Noktayı yol tarifi olmadan haritada gösterir.
  static Future<bool> showOnMap({
    required double latitude,
    required double longitude,
    String? label,
  }) {
    return _launchFirst(
      buildMapUris(
        latitude: latitude,
        longitude: longitude,
        label: label,
        isMobile: _isAndroid || _isIOS,
      ),
    );
  }

  /// Yol tarifi için denenecek adresler, öncelik sırasına göre.
  @visibleForTesting
  static List<Uri> buildDirectionsUris({
    required double latitude,
    required double longitude,
    required bool isAndroid,
    required bool isIOS,
  }) {
    final String destination = '$latitude,$longitude';

    return <Uri>[
      if (isAndroid) Uri.parse('google.navigation:q=$destination&mode=d'),
      if (isIOS)
        Uri.parse('comgooglemaps://?daddr=$destination&directionsmode=driving'),
      Uri.parse(
        'https://www.google.com/maps/dir/?api=1'
        '&destination=$destination&travelmode=driving',
      ),
    ];
  }

  /// Noktayı haritada göstermek için denenecek adresler.
  @visibleForTesting
  static List<Uri> buildMapUris({
    required double latitude,
    required double longitude,
    required bool isMobile,
    String? label,
  }) {
    final String point = '$latitude,$longitude';
    final String? name = (label == null || label.trim().isEmpty)
        ? null
        : label.trim();

    // geo: şemasında etiket parantez içinde verilir ve kaçışlanmalıdır.
    // Etiket yoksa parantez hiç eklenmez; aksi hâlde haritada koordinat
    // metni isim gibi görünür.
    final String query = name == null
        ? point
        : '$point(${Uri.encodeComponent(name)})';

    return <Uri>[
      if (isMobile) Uri.parse('geo:$point?q=$query'),
      Uri.parse('https://www.google.com/maps/search/?api=1&query=$point'),
    ];
  }

  static bool get _isAndroid => !kIsWeb && Platform.isAndroid;
  static bool get _isIOS => !kIsWeb && Platform.isIOS;

  static Future<bool> _launchFirst(List<Uri> candidates) async {
    for (final Uri uri in candidates) {
      try {
        // canLaunchUrl, Android 11+ paket görünürlüğü nedeniyle özel
        // şemalarda yanıltıcı olabiliyor; doğrudan denenip hata yakalanıyor.
        if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          return true;
        }
      } catch (e) {
        debugPrint('Harita açılamadı ($uri): $e');
      }
    }
    return false;
  }
}

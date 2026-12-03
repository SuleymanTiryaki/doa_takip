import 'package:doa_takip/core/service/maps_launcher.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Erzurum, Palandöken Belediyesi noktası.
  const double lat = 39.89381408691406;
  const double lng = 41.26797103881836;

  group('MapsLauncher.buildDirectionsUris', () {
    test("Android'de önce Google Maps navigasyonu denenir", () {
      final List<Uri> uris = MapsLauncher.buildDirectionsUris(
        latitude: lat,
        longitude: lng,
        isAndroid: true,
        isIOS: false,
      );

      expect(uris.first.scheme, 'google.navigation');
      expect(uris.first.toString(), contains('q=$lat,$lng'));
    });

    test("iOS'ta Google Maps uygulaması denenir", () {
      final List<Uri> uris = MapsLauncher.buildDirectionsUris(
        latitude: lat,
        longitude: lng,
        isAndroid: false,
        isIOS: true,
      );

      expect(uris.first.scheme, 'comgooglemaps');
      expect(uris.first.toString(), contains('daddr=$lat,$lng'));
    });

    test('her platformda https yedeği en sonda bulunur', () {
      for (final (bool, bool) platform in <(bool, bool)>[
        (true, false),
        (false, true),
        (false, false),
      ]) {
        final List<Uri> uris = MapsLauncher.buildDirectionsUris(
          latitude: lat,
          longitude: lng,
          isAndroid: platform.$1,
          isIOS: platform.$2,
        );

        final Uri fallback = uris.last;
        expect(fallback.scheme, 'https');
        expect(fallback.host, 'www.google.com');
        expect(fallback.path, '/maps/dir/');
        expect(fallback.queryParameters['destination'], '$lat,$lng');
        expect(fallback.queryParameters['travelmode'], 'driving');
      }
    });

    test('masaüstünde yalnızca https adresi denenir', () {
      final List<Uri> uris = MapsLauncher.buildDirectionsUris(
        latitude: lat,
        longitude: lng,
        isAndroid: false,
        isIOS: false,
      );

      expect(uris, hasLength(1));
    });
  });

  group('MapsLauncher.buildMapUris', () {
    test('mobilde geo şeması etiketle birlikte üretilir', () {
      final List<Uri> uris = MapsLauncher.buildMapUris(
        latitude: lat,
        longitude: lng,
        isMobile: true,
        label: 'Palandöken Belediyesi',
      );

      expect(uris.first.scheme, 'geo');
      // Türkçe karakterler kaçışlanmalı, ham hâlde kalmamalı.
      expect(uris.first.toString(), contains('Paland%C3%B6ken'));
      expect(uris.first.toString(), isNot(contains('ö')));
    });

    test('etiket boşsa parantezli isim eklenmez', () {
      final List<Uri> uris = MapsLauncher.buildMapUris(
        latitude: lat,
        longitude: lng,
        isMobile: true,
        label: '   ',
      );

      expect(uris.first.toString(), 'geo:$lat,$lng?q=$lat,$lng');
      expect(uris.first.toString(), isNot(contains('(')));
    });

    test('https yedeği arama adresine düşer', () {
      final List<Uri> uris = MapsLauncher.buildMapUris(
        latitude: lat,
        longitude: lng,
        isMobile: false,
      );

      expect(uris, hasLength(1));
      expect(uris.single.path, '/maps/search/');
      expect(uris.single.queryParameters['query'], '$lat,$lng');
    });
  });
}

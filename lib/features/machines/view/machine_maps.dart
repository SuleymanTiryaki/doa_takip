import 'package:flutter/material.dart';

import '../../../core/service/maps_launcher.dart';
import '../model/machine_model.dart';

/// Makine ekranlarının harita eylemleri.
///
/// Liste kartı, "Yakınımda" satırı ve detay ekranı aynı davranışı paylaşsın
/// diye tek yerde toplanmıştır.

/// Google Maps'te navigasyonu başlatır.
Future<void> openMachineDirections(
  BuildContext context,
  MachineModel machine,
) async {
  if (!machine.hasCoordinates) return;

  // Kullanıcı beklerken ekran değişebilir; messenger önceden alınıyor.
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  final bool opened = await MapsLauncher.openDirections(
    latitude: machine.latitude!,
    longitude: machine.longitude!,
  );

  if (!opened) _showLaunchError(messenger);
}

/// Noktayı yol tarifi olmadan haritada gösterir.
Future<void> showMachineOnMap(
  BuildContext context,
  MachineModel machine,
) async {
  if (!machine.hasCoordinates) return;

  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  final bool opened = await MapsLauncher.showOnMap(
    latitude: machine.latitude!,
    longitude: machine.longitude!,
    label: machine.name,
  );

  if (!opened) _showLaunchError(messenger);
}

void _showLaunchError(ScaffoldMessengerState messenger) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      const SnackBar(
        content: Text('Harita uygulaması açılamadı. Google Maps kurulu mu?'),
      ),
    );
}

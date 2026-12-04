import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/constants/app_constants.dart';
import 'core/service/ads_service.dart';
import 'core/service/background_service.dart';
import 'core/service/interstitial_ad_service.dart';
import 'core/service/notification_service.dart';
import 'core/service/push_service.dart';
import 'core/theme/app_theme.dart';
import 'features/home/view/home_view.dart';
import 'features/machines/cubit/machines_cubit.dart';
import 'features/machines/service/i_machine_service.dart';
import 'features/machines/service/machine_service.dart';

/// Veri kaynağı fabrikası.
///
/// Ağ olmadan denemek için `MockMachineService()` döndürmek yeterli
/// (`features/machines/service/mock_machine_service.dart`).
IMachineService buildMachineService() => MachineService();

/// Manrope'un SIL Open Font License metnini Flutter'ın lisans kaydına ekler.
/// `showLicensePage` çağrıldığında kullanıcıya görünür.
void _registerFontLicense() {
  LicenseRegistry.addLicense(() async* {
    final String license = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(<String>['Manrope'], license);
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _registerFontLicense();

  // Yakalanmayan asenkron hatalar sessizce kaybolmasın.
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    debugPrint('Yakalanmayan hata: $error\n$stack');
    return true;
  };

  // Arayüz ÖNCE açılır. Servis kurulumları arkada yürür; biri patlasa bile
  // uygulama çalışmaya devam eder.
  //
  // Bu sıralama bilinçli: kurulumlar runApp'ten önce await edilirse tek bir
  // PlatformException (ör. bulunamayan bir bildirim ikonu) ilk kareyi hiç
  // çizdirmez ve kullanıcı kalıcı siyah ekran görür.
  runApp(const DoaTakipApp());

  unawaited(_initServices());
}

/// Platform servislerini sırayla, birbirinden yalıtılmış biçimde kurar.
Future<void> _initServices() async {
  // Bildirim izni yalnızca burada isteniyor. POST_NOTIFICATIONS tek bir
  // Android izni; OneSignal'den ayrıca istemek ikinci bir diyalog açar.
  await _guard('bildirimler', () async {
    await NotificationService.instance.init();
    await NotificationService.instance.requestPermission();
  });

  // OneSignal: kimlik geçersizse servis kendi içinde sessizce atlar.
  await _guard('push', PushService.instance.init);

  // Uygulama kapalıyken de "makine boşaldı" kontrolü yapılsın.
  await _guard('arka plan görevi', BackgroundService.instance.init);

  // Banner widget'ı da gerektiğinde başlatır; burada erkenden hazırlanıyor.
  await _guard('reklamlar', AdsService.instance.ensureInitialized);
  // İlk geçiş reklamı ihtiyaç anında hazır olsun.
  await _guard('geçiş reklamı', InterstitialAdService.instance.preload);
}

/// Tek bir servisin hatası diğerlerini ve arayüzü etkilemesin.
Future<void> _guard(String label, Future<void> Function() action) async {
  try {
    await action();
  } catch (e, stack) {
    debugPrint('$label kurulamadı: $e\n$stack');
  }
}

class DoaTakipApp extends StatelessWidget {
  const DoaTakipApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<MachinesCubit>(
      create: (_) => MachinesCubit(service: buildMachineService())..initialize(),
      child: MaterialApp(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.system,
        home: const HomeView(),
      ),
    );
  }
}

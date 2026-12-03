import 'package:doa_takip/core/constants/app_constants.dart';
import 'package:doa_takip/features/settings/service/settings_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final SettingsService settings = SettingsService.instance;

  group('bildirim yarıçapı', () {
    test('kayıt yoksa varsayılan döner', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await settings.reload();

      expect(await settings.readNotifyRadius(), AppConstants.defaultNotifyRadius);
    });

    // Önceki sürümlerde kaydırıcı 200 m'ye kadar iniyordu. O değer yeni
    // aralığın altında kalıyor ve kırpılmazsa Slider assertion hatası veriyor.
    test('eski sürümden kalan küçük değer alt sınıra kırpılır', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        PrefKeys.notifyRadius: 200.0,
      });
      await settings.reload();

      expect(await settings.readNotifyRadius(), AppConstants.minNotifyRadius);
    });

    test('üst sınırın üstündeki değer kırpılır', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        PrefKeys.notifyRadius: 999999.0,
      });
      await settings.reload();

      expect(await settings.readNotifyRadius(), AppConstants.maxNotifyRadius);
    });

    test('yazarken de aralığa sığdırılır', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await settings.reload();

      await settings.saveNotifyRadius(50);
      expect(await settings.readNotifyRadius(), AppConstants.minNotifyRadius);

      await settings.saveNotifyRadius(12000);
      expect(await settings.readNotifyRadius(), 12000);
    });

    test('varsayılanlar kaydırıcı aralığının içinde', () {
      expect(
        AppConstants.defaultNotifyRadius,
        inInclusiveRange(
          AppConstants.minNotifyRadius,
          AppConstants.maxNotifyRadius,
        ),
      );
      // Arama yarıçapının ötesine bildirim kurulamamalı: o mesafedeki
      // makineler zaten listeye hiç gelmiyor.
      expect(
        AppConstants.maxNotifyRadius,
        lessThanOrEqualTo(AppConstants.defaultSearchRadius),
      );
    });
  });
}

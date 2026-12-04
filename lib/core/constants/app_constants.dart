/// Uygulama genelinde kullanılan sabitler.
///
/// Ortama göre değişen değerler `.env` dosyasından **derleme zamanında** okunur:
/// `flutter run --dart-define-from-file=.env` (şablon: `.env.example`).
///
/// Çalışma zamanı yerine derleme zamanı tercih edildi; böylece değerler `const`
/// kalıyor ve WorkManager'ın ayrı izolatında da dosya okumadan erişilebiliyor.
/// `.env` verilmezse aşağıdaki varsayılanlar kullanılır, uygulama yine çalışır.
class AppConstants {
  const AppConstants._();

  static const String appName = 'DOA Takip';
  static const String appSlogan = 'Yakınındaki boş makineyi anında gör';

  /// DOA depozito iade noktası servisi.
  ///
  /// Kaynak: DOA_RVM_API_Entegrasyon_Kilavuzu (05.08.2026 doğrulaması).
  /// Kendi backend'iniz devreye girdiğinde `.env` içinde `DOA_BASE_URL`
  /// değiştirmek yeterli.
  static const String baseUrl = String.fromEnvironment(
    'DOA_BASE_URL',
    defaultValue: 'https://dbysmgw.doa.gov.tr',
  );

  /// Kılavuzda önerilen header'lar. Sunucu tarafında zorunlu olup olmadıkları
  /// belgelenmemiş; test edilen çağrıda gönderiliyorlar.
  static const String originHeader = String.fromEnvironment(
    'DOA_ORIGIN',
    defaultValue: 'https://doa.gov.tr',
  );
  static const String refererHeader = String.fromEnvironment(
    'DOA_REFERER',
    defaultValue: 'https://doa.gov.tr/ambalaj-iadesi-nereye-yapilir',
  );
  static const String userAgent = 'DOATakip/1.0 (Android)';

  static const Duration connectTimeout = Duration(seconds: 25);
  static const Duration receiveTimeout = Duration(seconds: 30);

  /// İki istek arasında beklenecek en kısa süre (kılavuz: en az 500 ms).
  static const Duration minRequestGap = Duration(milliseconds: 600);

  /// Ağ hatası / 429 / 5xx için yeniden deneme ayarları.
  static const int maxRetries = 3;
  static const Duration retryBaseDelay = Duration(seconds: 1);

  /// Aynı yanıtın üst üste istenmemesi için kısa ömürlü önbellek.
  static const Duration cacheTtl = Duration(seconds: 90);

  /// Ön planda otomatik yenileme aralığı.
  ///
  /// Kılavuzda oran limiti bilinmediği için 30 sn yerine daha ölçülü bir değer
  /// kullanılıyor; hazne doluluk oranları bu hızda zaten değişmiyor.
  static const Duration refreshInterval = Duration(minutes: 2);

  /// Uygulama kapalıyken çalışan arka plan kontrolünün aralığı.
  /// Android WorkManager 15 dakikanın altına inmez.
  static const Duration backgroundCheckInterval = Duration(minutes: 15);

  /// API'ye gönderilen arama yarıçapı (metre) — `distance` alanı.
  ///
  /// 07.08.2026 ölçümü (Erzurum merkez): 8 km → 14 kayıt (en uzak 6,9 km),
  /// 50 km → 16 kayıt (en uzak 35,7 km), 250 km → ayrıntı yerine 98 küme.
  /// 50 km hem daha geniş kapsıyor hem de küme davranışına düşmüyor.
  static const double defaultSearchRadius = 50000;

  /// Geniş yarıçapta API `rvmList` yerine `clusterDataList` döndürebiliyor;
  /// bu durumda yarıçap bu değere kadar kademeli olarak daraltılır.
  static const double minSearchRadius = 1000;

  /// Sunucu sayfa başına en fazla 100 kayıt veriyor (daha büyük pageSize
  /// yok sayılıyor). Kalabalık şehirlerde en yakın 300 noktayı almak için en
  /// fazla bu kadar sayfa istenir; fazlası gösterilmez.
  static const int maxSearchPages = 3;

  /// "Yakınımda" filtresi için yarıçap (metre).
  static const double defaultNearbyRadius = 10000;

  /// Bildirim gönderilecek varsayılan maksimum mesafe (metre).
  ///
  /// Arama yarıçapıyla aynı: kullanıcı isterse Ayarlar'dan daraltır.
  static const double defaultNotifyRadius = 50000;

  /// "Dolmak üzere" uyarısının tetiklendiği doluluk yüzdesi.
  ///
  /// Hazneler ~%90'da kabulü kesiyor (bkz. [BinModel.fullLevel]); %80 eşiği
  /// kullanıcıya makine tamamen dolmadan önce gitme fırsatı bırakıyor.
  static const int fillWarningThreshold = 80;

  /// Ayarlardaki bildirim yarıçapı kaydırıcısının sınırları (metre).
  ///
  /// Kayıtlı tercih bu aralığın dışında kalırsa kırpılır — aksi hâlde
  /// [Slider] `value < min` durumunda assertion hatası verir.
  static const double minNotifyRadius = 1000;
  static const double maxNotifyRadius = 50000;

  /// Konum alınamazsa arama merkezi olarak kullanılan nokta (Erzurum merkez).
  static const double fallbackLatitude = 39.896425426862244;
  static const double fallbackLongitude = 41.27294976330175;

  /// OneSignal uygulama kimliği (`.env` → `ONESIGNAL_APP_ID`).
  ///
  /// App ID gizli bir değer değildir; istemciye gömülür ve paketten okunabilir.
  /// Gizli olan REST API Key'dir ve o yalnızca sunucu tarafında kullanılır —
  /// ne burada ne `.env` içinde bulunmalıdır.
  ///
  /// Geçersiz veya boş verilirse push servisi sessizce devre dışı kalır.
  static const String oneSignalAppId = String.fromEnvironment(
    'ONESIGNAL_APP_ID',
    defaultValue: '8f4fcc92-5cbc-427e-96e9-2a660ced38d4',
  );

  /// AdMob banner reklam birimi (`.env` → `ADMOB_BANNER_ID`).
  ///
  /// AdMob "App ID"si burada değil, platform dosyalarında durur; SDK onu
  /// AndroidManifest / Info.plist üzerinden okur.
  static const String admobBannerId = String.fromEnvironment(
    'ADMOB_BANNER_ID',
    defaultValue: 'ca-app-pub-5740824314344050/7887844827',
  );

  /// AdMob geçiş (interstitial) reklam birimi (`.env` → `ADMOB_INTERSTITIAL_ID`).
  static const String admobInterstitialId = String.fromEnvironment(
    'ADMOB_INTERSTITIAL_ID',
    defaultValue: 'ca-app-pub-5740824314344050/9984939179',
  );

  /// Kaç farklı makine kontrol edildikten sonra geçiş reklamı gösterilir.
  static const int machineChecksPerInterstitial = 2;
}

/// API uç noktaları.
class ApiPaths {
  const ApiPaths._();

  /// Konuma göre iade noktası araması (POST). `.env` → `DOA_SEARCH_PATH`.
  static const String rvmSearch = String.fromEnvironment(
    'DOA_SEARCH_PATH',
    defaultValue: '/dbys/v3/web/rvm/search',
  );
}

/// SharedPreferences anahtarları.
class PrefKeys {
  const PrefKeys._();

  static const String notificationsEnabled = 'notifications_enabled';
  static const String notifyRadius = 'notify_radius';
  static const String backgroundCheckEnabled = 'background_check_enabled';

  /// Bir önceki kontrolde "kabul ediyor" durumunda olan makine kimlikleri.
  static const String previouslyAvailableIds = 'previously_available_ids';

  /// Makine başına son bildirim zamanı (cooldown için).
  static const String lastNotifiedAt = 'last_notified_at';

  /// Makine başına son görülen doluluk yüzdesi (eşik geçişi tespiti için).
  static const String lastFillLevels = 'last_fill_levels';
  static const String lastFillNotifiedAt = 'last_fill_notified_at';

  /// "Dolmak üzere" uyarısı açık mı?
  static const String fillWarningEnabled = 'fill_warning_enabled';

  /// Arka plan kontrolünün kullanacağı son bilinen konum.
  static const String lastLatitude = 'last_latitude';
  static const String lastLongitude = 'last_longitude';

  /// Servis kesintisinde gösterilecek son başarılı yanıt.
  static const String lastGoodPayload = 'last_good_payload';
  static const String lastGoodFetchedAt = 'last_good_fetched_at';
}

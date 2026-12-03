# DOA Takip

Yakınındaki DOA depozito iade makinelerinin doluluk durumunu gösteren ve dolu
bir makine yeniden ambalaj kabul etmeye başladığında konum bazlı bildirim
gönderen Android uygulaması (Google Play).

## Nasıl çalışıyor?

```
Konum (Geolocator)
      │
      ▼
POST /dbys/v3/web/rvm/search   ← lat, lon, distance, userLat, userLon
      │
      ▼
rvmList[] → MachineModel
   status kodu (1/2/3/4)  +  binList[].state / level  +  weeklySchedule
      │
      ▼
AvailabilityTracker: "dolu → boş" geçişi var mı?
      │
      ├─ Uygulama açıkken  → 2 dakikada bir kontrol
      └─ Uygulama kapalıyken → WorkManager, ~15 dakikada bir
      │
      ▼
Yerel bildirim (yarıçap içindekiler + favoriler)
```

**Bir makine ne zaman "boşta" sayılır?** Üç koşul birden:

1. `active == true` ve `status == 1` (Aktif),
2. `binList` içinde en az bir hazne `state == true` (kabul ediyor),
3. `weeklySchedule`'a göre şu an çalışma saatleri içinde.

Takvim gelmezse (boş `weeklySchedule`) saat koşulu aranmaz — kapalı varsayıp
makineyi gizlemeyiz.

## Özellikler

- Konuma göre iade noktası listesi: durum, hazne doluluk oranları, uzaklık
- Hazne kırılımı: Plastik / Cam / Alüminyum ayrı ayrı doluluk ve kabul durumu
- Filtreler: Tümü / Boşta / Yakınımda / Favoriler + arama
- Bir makine **dolu → boş** duruma geçtiğinde bildirim
  (ayarlanabilir yarıçap; favori makineler mesafeden bağımsız bildirilir)
- Uygulama kapalıyken de arka planda doluluk kontrolü (WorkManager)
- OneSignal push altyapısı (duyuru / kampanya ve ileride sunucu tetikli bildirim)
- Servis kesintisinde son başarılı veriyi gösterme + "çevrimdışı" uyarı şeridi
- Modern yeşil tema, açık/koyu mod desteği

## Yapılandırma (.env)

Ortama göre değişen değerler `.env` dosyasında toplanır. Şablon
[.env.example](.env.example) depoda; `.env` ise `.gitignore`'dadır.

```bash
cp .env.example .env
flutter run --dart-define-from-file=.env
flutter build appbundle --release --dart-define-from-file=.env
```

| Anahtar | Ne işe yarar |
|---|---|
| `DOA_BASE_URL` | Servis kökü — kendi backend'inize geçerken değişecek tek yer |
| `DOA_SEARCH_PATH` | Arama uç noktası |
| `DOA_ORIGIN`, `DOA_REFERER` | Kılavuz 2.2'deki istek başlıkları |
| `ONESIGNAL_APP_ID` | OneSignal uygulama kimliği |
| `ADMOB_BANNER_ID` | AdMob banner reklam birimi |

Değerler **derleme zamanında** `String.fromEnvironment` ile okunur, çalışma
zamanında dosyadan değil. Bu bilinçli bir tercih: sabitler `const` kalıyor,
böylece WorkManager'ın ayrı izolatında da dosya okumadan erişilebiliyorlar
(`flutter_dotenv` gibi çalışma zamanı çözümleri orada async yükleme gerektirir).

`--dart-define-from-file` verilmezse
[app_constants.dart](lib/core/constants/app_constants.dart) içindeki
varsayılanlar kullanılır ve uygulama yine çalışır. İkisinin birbirinden
kaymaması [env_config_test.dart](test/env_config_test.dart) ile korunuyor.

> **Sırlar `.env`'e konmaz.** Buradaki değerler derlenmiş pakete gömülür ve
> paketten okunabilir. OneSignal **REST API Key**'i, imza anahtarı parolası gibi
> gizli değerler yalnızca sunucuda veya `android/key.properties` içinde durur.
> Test, `.env.example`'a sır benzeri bir anahtar eklenmesini engelliyor.

## API bağlantısı

Uygulama **DOA RVM arama servisine** doğrudan bağlıdır:

```
POST https://dbysmgw.doa.gov.tr/dbys/v3/web/rvm/search?pageNumber=1&pageSize=100
Content-Type: application/json

{"lat":39.8964,"lon":41.2729,"distance":50000,"userLat":39.8964,"userLon":41.2729}
```

`distance` metredir. Kaynak: `DOA_RVM_API_Entegrasyon_Kilavuzu.docx`.

### Yarıçap seçimi

07.08.2026'da Erzurum merkezden ölçüldü:

| `distance` | Kayıt | Küme | En uzak kayıt |
|---|---|---|---|
| 2 km | 4 | 0 | 1,5 km |
| 8 km | 14 | 0 | 6,9 km |
| 20 km | 14 | 0 | 6,9 km |
| **50 km** | **16** | **0** | **35,7 km** |
| 100 km | 31 | 0 | 98 km |
| 250 km | 0 | 98 | — (kılavuz 7'deki küme davranışı) |

Uygulama **50 km** kullanıyor: ayrıntı döndüren en geniş pratik değer, küme
davranışına düşmüyor. Daha da geniş istenirse `MachineService` zaten küme
yanıtında yarıçapı kademeli daraltıyor.

Kılavuzun uygulanan bölümleri:

| Bölüm | Nerede |
|---|---|
| 2.2 header'lar, 2.4 gövde | [api_client.dart](lib/core/network/api_client.dart), [machine_service.dart](lib/features/machines/service/machine_service.dart) |
| 4.2 alan eşlemesi, `id` ile tekilleştirme | [machine_model.dart](lib/features/machines/model/machine_model.dart), [machine_service.dart](lib/features/machines/service/machine_service.dart) |
| 5.1 `status` kodları | `MachineStatus.fromDoaCode` |
| 5.2 `binList.level` / `state` yorumu | [bin_model.dart](lib/features/machines/model/bin_model.dart) |
| 5.3 nokta türleri (dim/min/kim) | `PointType` |
| 6 il/ilçe ayrıştırma | `MachineModel._splitProvinceDistrict` |
| 7 `clusterDataList` senaryosu, oran kontrolü | `MachineService._searchNarrowing`, `ApiClient._throttle` |
| 8 önbellek + son başarılı veri | `MachineService`, `MachinesState.isStale` |
| 9 / 9.1 hata yönetimi ve yeniden deneme | [api_exception.dart](lib/core/network/api_exception.dart), `ApiClient.postJson` |
| 10 konum verisinin yuvarlanması | `PushService.updateLocationTags` |

### Bilinmesi gerekenler

- Endpoint için **kamuya açık bir geliştirici sözleşmesi veya SLA yok.** Alanlar
  ve erişim kuralları haber verilmeden değişebilir. Yayına çıkmadan önce DOA'dan
  resmî kullanım izni alınması gerekir (kılavuz, bölüm 10 ve 11).
- Kılavuzun 8. bölümü istemcinin doğrudan DOA'yı değil, **kendi backend'inizi**
  çağırmasını öneriyor. Şu an backend yok; uygulama servisi doğrudan çağırıyor
  ama önbellek, throttle, yeniden deneme ve şema toleransı istemci tarafında
  uygulanmış durumda. Backend eklendiğinde tek değişmesi gereken yer
  `AppConstants.baseUrl` ve `ApiPaths.rvmSearch`.
- Oran limiti bilinmiyor: istekler arasında en az 600 ms bırakılıyor, yanıtlar
  90 sn önbelleğe alınıyor, ön plan yenilemesi 2 dakikada bir.

### İlk açılış

Soğuk açılışta ağ yığını her zaman hazır olmuyor. İlk istek başarısız olursa
gösterilecek önbellek de bulunmadığı için kullanıcı doğrudan tam ekran
"Bağlantı kurulamadı" görürdü — sonraki açılışlarda aynı hata, kayıtlı son veri
sayesinde fark edilmiyordu.

`MachinesCubit._loadInitial` vazgeçmeden önce **3 kez** dener (0 sn, +2 sn,
+5 sn) ve denemeler sürerken hata değil yükleniyor durumu gösterir. Davranış
[initial_load_test.dart](test/initial_load_test.dart) ile test altında.

Konum izni ile konumun alınamaması da artık ayrı değerlendiriliyor: kapalı
mekânda GPS zaman aşımına uğradığında "Konum izni kapalı" uyarısı çıkmıyor.

## OneSignal

App ID `.env` içinde tutulur (`ONESIGNAL_APP_ID`), varsayılanı
`8f4fcc92-5cbc-427e-96e9-2a660ced38d4`. Bkz. [Yapılandırma](#yapılandırma-env).

Kimlik boş veya bozuk (UUID biçiminde değil) ise push sessizce devre dışı kalır
ve uygulama normal çalışmaya devam eder.

**Kapsam ayrımı — önemli:** "Makine boşaldı" bildirimini **cihaz** üretiyor
(yerel bildirim), OneSignal değil. OneSignal bir gönderim altyapısıdır; bir
makinenin boşaldığını kendi başına anlayamaz, bunun için doluluk verisini sürekli
izleyen bir sunucu gerekir. OneSignal şu an şunlar için hazır:

- panelden duyuru / kampanya gönderimi,
- `district`, `province`, `lat`, `lon`, `favorite_count`, `notify_radius_m`
  etiketleriyle bölgesel segment oluşturma,
- ileride bir backend eklenirse sunucu tetikli "boşaldı" push'ları.

Konum etiketleri gizlilik için ~1 km hassasiyetine yuvarlanır.

Google Play tarafında ayrıca **OneSignal panelinde Firebase (FCM) Service
Account** tanımlanmalıdır. Bu adım uygulama kodunda değil, OneSignal ve Firebase
konsollarında yapılır; yapılmazsa push teslim edilmez.

### Bildirim gelmiyorsa (özellikle Xiaomi / MIUI)

Xiaomi, Huawei, Oppo, Vivo ve Samsung'un agresif pil yönetimi arka plan
görevlerini durdurur. Kod tarafında yapılabilecek bir şey yoktur; kullanıcının
cihaz ayarlarından izin vermesi gerekir.

**Xiaomi (MIUI / HyperOS) adımları:**

1. Ayarlar → Uygulamalar → DOA Takip → **Otomatik başlatma: Açık**
   (kapalıysa uygulama kapatıldıktan sonra WorkManager hiç çalışmaz — en sık sebep)
2. Aynı ekranda → Pil tasarrufu → **Kısıtlama yok**
3. Son uygulamalar ekranında DOA Takip'i aşağı çekip **kilitleyin** (asma kilit)
4. Ayarlar → Bildirimler → DOA Takip → **Makine Boşluk Bildirimleri** kanalı açık,
   "Kayan bildirim" ve "Kilit ekranında göster" etkin

Doğrulama: debug derlemesinde Ayarlar'ın altında **"Test bildirimi gönder"**
satırı vardır (yayın sürümünde görünmez). Bu bildirim geliyorsa kanal, ikon ve
izin doğrudur; sorun arka plan tetiklemesindedir.

`adb shell dumpsys jobscheduler | grep com.doa_takip` ile periyodik görevin
kayıtlı olup olmadığı görülebilir.

## Doluluk uyarısı ve arıza tespiti

### "Dolmak üzere" uyarısı

Bir makinenin **ortalama hazne doluluğu** %80 eşiğini yukarı doğru geçtiğinde
uyarı gönderilir ([fill_level_tracker.dart](lib/core/service/fill_level_tracker.dart)).

Kural **eşik geçişi**, "şu kadar arttı" değil: %60 → %82 uyarır, %82 → %90
uyarmaz (zaten eşiğin üstünde). Artış miktarına bakılsaydı dolum sürerken her
yenilemede yeni bildirim çıkardı. Makine başına 6 saat bekleme var; ayrı bir
bildirim kanalı (`Doluluk Uyarıları`) kullanıldığı için kullanıcı sistem
ayarlarından yalnızca bu türü kapatabilir. Ayarlar'da da açma/kapama var.

### Arıza şüphesi

07.08.2026 ölçümü (Erzurum, 100 km, 84 hazne):

| | Doluluk aralığı |
|---|---|
| Kabul eden hazneler (`state=true`) | %0 – **%88** |
| Kabul etmeyenler (`state=false`) | **%90** – %100 |

Hiç örtüşme yok: servis ~%90'da kabulü kesiyor. Buradan çıkan kural —
`state=false` **ve** `level < 90` ise hazne dolu değildir ama kabul de etmiyor,
yani arıza/bakım/manuel kapatma söz konusudur (kılavuz 5.2 bu ihtimalleri
sayıyor ama eşik vermiyor).

Bu durumda makine `MachineStatus.faulty` alır: "Arızalı olabilir" etiketi ve
"Aktif görünüyor ama kabul etmiyor" açıklaması gösterilir. Böylece servis
`status=1` (Aktif) dese bile kullanıcı boşuna gitmez.

## Favoriler

Favoriler cihazda saklanır ([favorites_store.dart](lib/features/machines/service/favorites_store.dart)),
sunucu gerektirmez — kullanıcıya özel bir tercih verisidir.

İki parça tutulur:

| Ne | Neden |
|---|---|
| Kimlik kümesi | Hangi makineler favori. **Tek doğru kaynak burasıdır**; ekrandaki listeden türetilmez. |
| Son bilinen görüntü | Makine arama yarıçapının dışında kalsa da Favoriler sekmesi boşalmasın diye. |

Favoriye dokunmak kalıcı kümeye yalnızca **o kimliği** ekler/çıkarır. Küme
listeden yeniden türetilirse, o an yüklü olmayan favoriler (yarıçap dışındakiler,
çevrimdışıyken görünmeyenler) sessizce silinir — bu davranış
[favorites_store_test.dart](test/favorites_store_test.dart) ile test altında.

Önbellekten gelen kayıtlar `isFromCache` ile işaretlenir; kartta "Son bilinen
durum" yazar ve **bildirim üretmezler** (eski veri yanlış "yeniden açıldı"
bildirimi doğururdu).

## Reklamlar (AdMob)

Sayfaların en altında tek bir **anchored adaptive banner** var:

- **Ana kabuk** — gezinme çubuğunun hemen üstünde, yani üç sekmenin de altında.
  Sekme başına ayrı reklam yüklenmez, tek örnek paylaşılır.
- **Makine detayı** — sayfanın altında.

Reklam yüklenene kadar (veya hiç yüklenemezse) widget **sıfır yer kaplar**;
boş bir şerit kalmaz.

| Kimlik | Nerede |
|---|---|
| App ID `…~4140171505` | `AndroidManifest.xml` → `com.google.android.gms.ads.APPLICATION_ID`, `Info.plist` → `GADApplicationIdentifier` |
| Banner birimi `…/7887844827` | `.env` → `ADMOB_BANNER_ID` |

App ID `.env`'e konmaz: native SDK onu manifest'ten okur ve bulamazsa uygulama
açılışta çöker.

> **Debug'da canlı reklam gösterilmez.** [ads_service.dart](lib/core/service/ads_service.dart)
> `kDebugMode` altında Google'ın resmî test birimini kullanır. Kendi canlı
> reklamınıza tıklamak "geçersiz trafik" sayılır ve AdMob hesabının askıya
> alınmasına yol açabilir. Bu davranış [env_config_test.dart](test/env_config_test.dart)
> ile test altında.

Play Console'da **Veri güvenliği** formunda reklam kimliği (AAID) toplandığını
beyan etmeniz ve uygulama içeriğini "reklam içerir" olarak işaretlemeniz gerekir.

## Konum ve yol tarifi

Uygulama içinde harita gösterilmiyor; konum bilgisi metin olarak sunuluyor ve
navigasyon cihazdaki Google Maps'e devrediliyor. Böylece Maps API anahtarı,
Google Cloud faturalandırması ve harita SDK'sının APK yükü gerekmiyor.

Erişim noktaları:

- **Makine kartı** ve **Yakınımda** satırı — sağdaki 🧭 ikonu, tek dokunuşta yol tarifi
- **Detay → Konum** — tür, ilçe, adres, ambalaj, koordinat + "Haritada göster"
- **Detay altındaki "Yol tarifi al"** — birincil buton

[maps_launcher.dart](lib/core/service/maps_launcher.dart) adresleri sırayla dener,
ilk açılan kazanır:

| Sıra | Android | iOS | Hepsi |
|---|---|---|---|
| 1 | `google.navigation:q=…&mode=d` | `comgooglemaps://?daddr=…` | — |
| 2 | — | — | `https://www.google.com/maps/dir/?api=1&destination=…` |

Son adım https olduğu için Google Maps kurulu olmasa bile tarayıcıda açılır;
hiçbiri açılamazsa kullanıcıya SnackBar ile bildirilir. Koordinatı olmayan
kayıtlarda buton pasif ve ikon gizli.

Platform tarafı: Android manifest'e `geo` ve `https` için `<queries>` girdisi
(Android 11+ paket görünürlüğü), iOS Info.plist'e `LSApplicationQueriesSchemes`.

## Uygulama ikonu

Marka: **harita iğnesi + içine oyulmuş PET şişe** — "yakınındaki iade noktası".
Zemin uygulamanın yeşil gradyanı (`#00C98A → #00794D`).

Kaynak görseller kod ile üretiliyor: [assets/icon/make_icon.py](assets/icon/make_icon.py)
(4x süper örnekleme, sınırlayıcı kutuya göre ölçekleme). Yeniden üretmek için:

```bash
python3 assets/icon/make_icon.py     # kaynak PNG'ler (Pillow gerekir)
dart run flutter_launcher_icons      # Android mipmap + adaptive + iOS setleri
```

| Çıktı | Yer |
|---|---|
| Android legacy | `mipmap-*/ic_launcher.png` |
| Android adaptive | `mipmap-anydpi-v26/ic_launcher.xml` + `drawable-*/ic_launcher_foreground.png` |
| iOS | `Assets.xcassets/AppIcon.appiconset/` (21 boyut, alfasız) |

Adaptive ikonda marka, görünür 72dp dairenin **%60'ını** kaplar ve 66dp güvenli
alanın içinde kalır; hangi cihaz maskesi uygulanırsa uygulansın kırpılmaz.

### Bildirim ikonları

Android 5'ten beri bildirimlerin **küçük ikonu tek renge indirgenir** — yalnızca
alfa kanalı kullanılır, renkler yok sayılır. Bu yüzden ikon iki parçaya ayrıldı:

| Rol | Drawable | Görünüm |
|---|---|---|
| Küçük ikon (durum çubuğu) | `ic_stat_doa` | Beyaz siluet, sistem tarafından marka yeşiline boyanır |
| Büyük ikon (bildirim sağı) | `ic_notification_large` | Renkli yuvarlak ikon — markanın gerçek hâli |

Her ikisi de beş yoğunlukta (mdpi→xxxhdpi) üretildi.
[notification_service.dart](lib/core/service/notification_service.dart) bunları
`icon`, `largeIcon` ve `color` alanlarında kullanıyor.

OneSignal push'ları da aynı görünümü alsın diye kendi beklediği adlarla
kopyalandı (`ic_stat_onesignal_default`, `ic_onesignal_large_icon_default`) ve
manifest'e `NotificationAccentColor.DEFAULT = FF00A86B` eklendi.

## Tipografi

Yazı tipi **Manrope** (SIL Open Font License 1.1). Beş ağırlık (400/500/600/700/800)
`assets/fonts/` altına gömülü — çalışma zamanında indirme yok, uçak modunda da
çalışır. `latin + latin-ext` alt kümesi kullanıldığı için Türkçe karakterlerin
tamamı (ğ Ğ ş Ş ı İ ç Ç ö Ö ü Ü) mevcut; toplam ~275 KB.

Font adı hiçbir widget'ta yazılmaz. Tek kaynak
[app_theme.dart](lib/core/theme/app_theme.dart):

- `AppTheme.fontFamily` — tek sabit
- `AppTheme._textTheme` — display / headline / title / body / label ölçeği
  (boyut, ağırlık, satır yüksekliği, harf aralığı; **renk verilmez**, onu
  Flutter `ColorScheme`'den doldurur, böylece açık/koyu tema kendiliğinden çalışır)
- `ThemeData.fontFamily` + `textTheme` — geri kalan her şey buradan iner

Bir widget kendi `TextStyle`'ını verse bile aile bilgisi `DefaultTextStyle`'dan
miras alınır. Yeni metin eklerken `Theme.of(context).textTheme.X` kullanın;
`fontFamily` elle yazmayın. [theme_test.dart](test/theme_test.dart) bunu doğruluyor.

Lisans metni `assets/fonts/OFL.txt` olarak paketleniyor ve `main.dart` içinde
`LicenseRegistry`'ye kaydediliyor; `showLicensePage` çağrıldığında görünür.

## Arka plan kontrolü

`WorkManager` ile ~15 dakikada bir çalışır (Android'in alt sınırı). Sistem pil
optimizasyonuna göre bu süreyi uzatabilir; **kesin zamanlama garanti edilmez.**
Arka planda konum izni istenemediği için uygulamanın kaydettiği son konum
kullanılır. Ayarlar ekranından kapatılabilir.

## Klasör yapısı

```
lib/
├─ main.dart                          # Servis kurulumları ve uygulama girişi
├─ core/
│  ├─ constants/app_constants.dart    # Endpoint, yarıçaplar, aralıklar, pref anahtarları
│  ├─ network/
│  │  ├─ api_client.dart              # Dio + throttle + üstel geri çekilme
│  │  └─ api_exception.dart           # Kılavuz 9'daki hata tablosu
│  ├─ service/
│  │  ├─ availability_tracker.dart    # "dolu → boş" geçiş tespiti (ön plan + arka plan ortak)
│  │  ├─ background_service.dart      # WorkManager periyodik kontrol
│  │  ├─ location_service.dart
│  │  ├─ notification_service.dart    # Yerel bildirimler
│  │  └─ push_service.dart            # OneSignal
│  └─ theme/
└─ features/
   ├─ home/
   ├─ machines/
   │  ├─ model/                       # machine_model, bin_model, opening_hours
   │  ├─ service/                     # i_machine_service, machine_service, mock_machine_service
   │  ├─ cubit/
   │  └─ view/
   └─ settings/
```

## Çalıştırma

```bash
flutter pub get
cp .env.example .env
flutter run --dart-define-from-file=.env
flutter test
```

Ağ olmadan denemek için [main.dart](lib/main.dart) içindeki
`buildMachineService()` fonksiyonunu `MockMachineService()` döndürecek şekilde
değiştirin; sahte servis de aynı DOA JSON şemasını üretir.

## Google Play yayını

1. Yükleme anahtarı üretin:
   ```bash
   keytool -genkey -v -keystore ~/doa-takip-upload.jks \
     -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. `android/key.properties.example` dosyasını `android/key.properties` adıyla
   kopyalayıp doldurun. (Bu dosya ve `.jks` `.gitignore`'dadır.)
3. Paketi üretin:
   ```bash
   flutter build appbundle --release --dart-define-from-file=.env
   ```

`key.properties` yoksa release derlemesi debug anahtarıyla imzalanır — bu paket
Play'e **yüklenemez**, yalnızca yerel test içindir.

**Paket adı:** `com.doa_takip` (iOS: `com.doaTakip`). Bu değer Play Console'a ilk
yükleme yapıldıktan sonra **bir daha değiştirilemez**; yayına çıkmadan önce son
hâli olduğundan emin olun.

Play Console'da ayrıca beyan edilmesi gerekenler: konum izni gerekçesi (yakındaki
makineleri bulmak), bildirim izni ve veri güvenliği formu (konum verisi cihazdan
çıkmıyor; OneSignal'e yalnızca yuvarlanmış koordinat etiketi gidiyor).

## İzinler

- `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION` — mesafe ve yakınlık
- `POST_NOTIFICATIONS` — Android 13+ bildirim izni
- `INTERNET`, `ACCESS_NETWORK_STATE` — API çağrıları
- `RECEIVE_BOOT_COMPLETED`, `WAKE_LOCK` — yeniden başlatma sonrası arka plan görevi

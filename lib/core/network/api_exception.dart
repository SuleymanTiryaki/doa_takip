/// API çağrılarında oluşabilecek hata türleri.
///
/// Kılavuzun 9. bölümündeki hata tablosuyla birebir eşleşir.
enum ApiErrorType {
  /// Ağ yok, DNS çözülmedi veya zaman aşımı.
  network('Bağlantı kurulamadı. İnternetini kontrol et.'),

  /// HTTP 400 — eksik/hatalı payload (SVC1138).
  badRequest('İstek geçersiz. Konum bilgisi alınamadı.'),

  /// HTTP 401/403 — erişim kuralı değişmiş olabilir.
  unauthorized('Servise erişim izni yok. Uygulamayı güncellemen gerekebilir.'),

  /// HTTP 429 — oran limiti.
  rateLimited('Çok fazla istek gönderildi. Biraz sonra tekrar dene.'),

  /// HTTP 5xx — geçici servis sorunu.
  server('DOA servisi şu an yanıt vermiyor. Birazdan tekrar dene.'),

  /// Beklenen alanlar gelmedi; endpoint sürümü değişmiş olabilir.
  schema('Servisten beklenmeyen bir yanıt geldi.'),

  unknown('Veriler alınamadı. Daha sonra tekrar dene.');

  const ApiErrorType(this.message);

  /// Kullanıcıya gösterilebilecek Türkçe açıklama.
  final String message;

  /// Kılavuz 9.1: yalnızca ağ hataları, 429 ve geçici 5xx yeniden denenir.
  bool get isRetryable =>
      this == ApiErrorType.network ||
      this == ApiErrorType.rateLimited ||
      this == ApiErrorType.server;
}

/// Servis katmanının dışarı verdiği tek hata tipi.
class ApiException implements Exception {
  const ApiException(this.type, {this.statusCode, this.detail});

  final ApiErrorType type;
  final int? statusCode;

  /// Loglamak için ham hata metni; kullanıcıya gösterilmez.
  final String? detail;

  String get message => type.message;

  @override
  String toString() =>
      'ApiException(${type.name}, status: $statusCode, detail: $detail)';
}

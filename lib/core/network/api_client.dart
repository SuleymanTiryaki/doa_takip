import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../constants/app_constants.dart';
import 'api_exception.dart';

/// DOA servisine giden tüm istekleri yöneten Dio istemcisi.
///
/// Kılavuzun 2.2 (header'lar), 9 (hata yönetimi) ve 9.1 (yeniden deneme)
/// bölümlerini uygular:
/// * istekler arasında en az [AppConstants.minRequestGap] bekler,
/// * ağ hatası / 429 / 5xx durumunda jitter'lı üstel geri çekilme yapar,
/// * 400 gibi istemci hatalarını yeniden denemez.
class ApiClient {
  ApiClient._internal() : _dio = Dio(_baseOptions) {
    if (kDebugMode) {
      _dio.interceptors.add(
        LogInterceptor(requestBody: true, responseBody: false),
      );
    }
  }

  /// Arka plan izolatı kendi istemcisini kurabilsin diye ayrı yapıcı.
  ApiClient.isolated() : _dio = Dio(_baseOptions);

  static final ApiClient instance = ApiClient._internal();

  static BaseOptions get _baseOptions => BaseOptions(
    baseUrl: AppConstants.baseUrl,
    connectTimeout: AppConstants.connectTimeout,
    receiveTimeout: AppConstants.receiveTimeout,
    sendTimeout: AppConstants.connectTimeout,
    responseType: ResponseType.json,
    headers: <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Origin': AppConstants.originHeader,
      'Referer': AppConstants.refererHeader,
      'User-Agent': AppConstants.userAgent,
    },
    // Durum kodu yorumunu tek yerde yapabilmek için Dio'nun fırlatmasını kapat.
    validateStatus: (_) => true,
  );

  final Dio _dio;
  final Random _random = Random();

  DateTime? _lastRequestAt;

  /// Erişim kuralı ileride değişirse token buradan verilir (kılavuz 10:
  /// değerler kaynak koda gömülmez, çalışma zamanında set edilir).
  void setToken(String? token) {
    if (token == null || token.isEmpty) {
      _dio.options.headers.remove('Authorization');
    } else {
      _dio.options.headers['Authorization'] = 'Bearer $token';
    }
  }

  /// JSON gövdeli POST. Başarısızlıkta [ApiException] fırlatır.
  Future<Map<String, dynamic>> postJson(
    String path, {
    required Map<String, dynamic> body,
    Map<String, dynamic>? query,
  }) async {
    ApiException? lastError;

    for (int attempt = 0; attempt <= AppConstants.maxRetries; attempt++) {
      await _throttle();

      try {
        final Response<dynamic> response = await _dio.post<dynamic>(
          path,
          data: body,
          queryParameters: query,
        );

        final int status = response.statusCode ?? 0;
        if (status >= 200 && status < 300) {
          final dynamic data = response.data;
          if (data is Map<String, dynamic>) return data;
          throw const ApiException(ApiErrorType.schema);
        }

        lastError = ApiException(
          _typeForStatus(status),
          statusCode: status,
          detail: '${response.data}',
        );
      } on ApiException catch (e) {
        lastError = e;
      } on DioException catch (e) {
        lastError = ApiException(
          ApiErrorType.network,
          detail: '${e.type}: ${e.message}',
        );
      } catch (e) {
        lastError = ApiException(ApiErrorType.unknown, detail: '$e');
      }

      if (!lastError.type.isRetryable || attempt == AppConstants.maxRetries) {
        break;
      }
      await Future<void>.delayed(_backoffDelay(attempt));
    }

    throw lastError ?? const ApiException(ApiErrorType.unknown);
  }

  static ApiErrorType _typeForStatus(int status) {
    if (status == 400) return ApiErrorType.badRequest;
    if (status == 401 || status == 403) return ApiErrorType.unauthorized;
    if (status == 429) return ApiErrorType.rateLimited;
    if (status >= 500) return ApiErrorType.server;
    return ApiErrorType.unknown;
  }

  /// 1 sn, 2 sn, 4 sn + rastgele jitter.
  Duration _backoffDelay(int attempt) {
    final int base = AppConstants.retryBaseDelay.inMilliseconds * (1 << attempt);
    return Duration(milliseconds: base + _random.nextInt(400));
  }

  /// Kılavuz 7: istekler arasında en az yarım saniye bırak.
  Future<void> _throttle() async {
    final DateTime? last = _lastRequestAt;
    if (last != null) {
      final Duration elapsed = DateTime.now().difference(last);
      if (elapsed < AppConstants.minRequestGap) {
        await Future<void>.delayed(AppConstants.minRequestGap - elapsed);
      }
    }
    _lastRequestAt = DateTime.now();
  }
}

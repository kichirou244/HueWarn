import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

class ApiClient {
  final Dio dio;

  ApiClient({String? baseUrl})
      : dio = Dio(
          BaseOptions(
            baseUrl: baseUrl ??
                const String.fromEnvironment(
                  'API_BASE_URL',
                  defaultValue: 'https://hue-warn.spit-husc.io.vn/api',
                ),
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 15),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
          ),
        ) {
    dio.interceptors.add(
      SignatureInterceptor(
        apiKey: const String.fromEnvironment('API_KEY'),
        apiSecret: const String.fromEnvironment('API_SECRET'),
      ),
    );
  }

  void updateBaseUrl(String newUrl) {
    dio.options.baseUrl = newUrl;
  }
}

/// Signs every request with a one-time HMAC-SHA256 signature.
/// The signature is valid for exactly one call; each new request generates a
/// new nonce and must be signed again.
class SignatureInterceptor extends Interceptor {
  SignatureInterceptor({required this.apiKey, required this.apiSecret});

  final String apiKey;
  final String apiSecret;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (apiKey.isEmpty || apiSecret.isEmpty) {
      handler.reject(
        DioException(
          requestOptions: options,
          error: 'Thiếu API_KEY/API_SECRET. Truyền --dart-define=API_KEY=... '
              'và --dart-define=API_SECRET=... khi chạy app (kể cả Flutter Web).',
        ),
      );
      return;
    }

    final nonce = _newNonce();
    final timestamp = DateTime.now().toUtc().toIso8601String();
    final bodyHash = sha256.convert(utf8.encode(_bodyString(options.data))).toString();

    // Must match server/src/middleware/auth.middleware.ts exactly.
    final canonical = [
      options.method.toUpperCase(),
      _requestTarget(options),
      bodyHash,
      nonce,
      timestamp,
    ].join('\n');
    final signature = Hmac(sha256, utf8.encode(apiSecret))
        .convert(utf8.encode(canonical))
        .toString();

    options.headers.addAll({
      'x-api-key': apiKey,
      'x-nonce': nonce,
      'x-timestamp': timestamp,
      'x-signature': signature,
    });
    handler.next(options);
  }

  String _requestTarget(RequestOptions options) {
    final uri = options.uri;
    return uri.path + (uri.hasQuery ? '?${uri.query}' : '');
  }

  String _bodyString(Object? data) {
    if (data == null) return '';
    if (data is String) return data;
    return jsonEncode(data);
  }

  String _newNonce() {
    final random = Random.secure();
    return List<int>.generate(16, (_) => random.nextInt(256))
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
  }
}

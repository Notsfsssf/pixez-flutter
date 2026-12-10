import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

class TranslationFailure implements Exception {
  const TranslationFailure(this.message);

  final String message;
}

enum NiuTextApi { pro, flash, legacy }

class NiuTransClient {
  NiuTransClient({Dio? dio, DateTime Function()? now})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: 'https://api.niutrans.com',
              connectTimeout: const Duration(seconds: 10),
              sendTimeout: const Duration(seconds: 25),
              receiveTimeout: const Duration(seconds: 50),
              followRedirects: false,
            ),
          ),
      _now = now ?? DateTime.now;

  final Dio _dio;
  final DateTime Function() _now;

  Future<String> translateText(
    String text,
    String key,
    CancelToken token, {
    NiuTextApi api = NiuTextApi.pro,
    String appId = '',
  }) async {
    final legacy = api == NiuTextApi.legacy;
    final parameters = <String, String>{
      'from': 'ja',
      'to': 'zh',
      (legacy ? 'src_text' : 'srcText'): text,
    };
    if (api == NiuTextApi.flash) {
      parameters['appId'] = appId;
      parameters['timestamp'] = _now().millisecondsSinceEpoch.toString();
      parameters['authStr'] = _sign(parameters, key);
    } else {
      parameters['apikey'] = key;
    }
    try {
      final response = await _dio.post<String>(
        switch (api) {
          NiuTextApi.pro => '/v2/text/translate/llm',
          NiuTextApi.flash => '/v2/text/translate',
          NiuTextApi.legacy => '/NiuTransServer/translation',
        },
        data: parameters,
        options: Options(
          responseType: ResponseType.plain,
          contentType: legacy
              ? Headers.formUrlEncodedContentType
              : Headers.jsonContentType,
        ),
        cancelToken: token,
      );
      final data = _jsonFields(response.data);
      final code = _readCode(data);
      if (code != null) throw _textFailure(code);
      final result = data?[legacy ? 'tgt_text' : 'tgtText'];
      if (result is String && result.trim().isNotEmpty) return result;
      throw const TranslationFailure('小牛未返回有效译文');
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) rethrow;
      throw _textFailure(
        _readCode(error.response?.data) ?? error.response?.statusCode,
      );
    }
  }

  Future<Uint8List> translateImage(
    Uint8List jpeg,
    String appId,
    String key,
    CancelToken token,
  ) async {
    final parameters = {
      'from': 'ja',
      'to': 'zh',
      'appId': appId,
      'timestamp': (_now().millisecondsSinceEpoch ~/ 1000).toString(),
      'resultType': '0',
    };
    try {
      final response = await _dio.post<List<int>>(
        '/v2/image/translate/sync',
        data: FormData.fromMap({
          ...parameters,
          'authStr': _sign(parameters, key),
          'file': MultipartFile.fromBytes(
            jpeg,
            filename: 'page.jpg',
            contentType: DioMediaType('image', 'jpeg'),
          ),
        }),
        options: Options(responseType: ResponseType.bytes),
        cancelToken: token,
      );
      final bytes = response.data;
      if (bytes != null &&
          bytes.length >= 12 &&
          bytes.length <= 12 * 1024 * 1024) {
        final type = response.headers.value(Headers.contentTypeHeader) ?? '';
        if (type.contains('text/plain')) {
          try {
            final payload = utf8.decode(bytes).trim();
            final decoded = base64Decode(
              payload.startsWith('data:image/')
                  ? payload.substring(payload.indexOf(',') + 1)
                  : payload,
            );
            if (_hasImageHeader(decoded)) return decoded;
          } on FormatException {
            // The response can also be a textual error.
          }
        } else if (_hasImageHeader(bytes)) {
          return Uint8List.fromList(bytes);
        }
      }
      throw _apiFailure(_readCode(bytes));
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) rethrow;
      throw _apiFailure(
        _readCode(error.response?.data) ?? error.response?.statusCode,
      );
    }
  }

  static bool _hasImageHeader(List<int> bytes) =>
      bytes.length >= 12 &&
      ((bytes[0] == 0xff && bytes[1] == 0xd8 && bytes[2] == 0xff) ||
          (bytes[0] == 0x89 &&
              bytes[1] == 0x50 &&
              bytes[2] == 0x4e &&
              bytes[3] == 0x47) ||
          (bytes[0] == 0x42 && bytes[1] == 0x4d) ||
          (bytes[0] == 0x52 &&
              bytes[1] == 0x49 &&
              bytes[2] == 0x46 &&
              bytes[3] == 0x46 &&
              bytes[8] == 0x57 &&
              bytes[9] == 0x45 &&
              bytes[10] == 0x42 &&
              bytes[11] == 0x50));

  static String _sign(Map<String, String> parameters, String key) {
    final signed = SplayTreeMap<String, String>.of({
      ...parameters,
      'apikey': key,
    });
    final fields = signed.entries.map((e) => '${e.key}=${e.value}').join('&');
    return md5.convert(utf8.encode(fields)).toString();
  }

  static Map? _jsonFields(Object? data) {
    try {
      if (data is List<int> && data.length <= 4096) data = utf8.decode(data);
      if (data is String) data = jsonDecode(data);
    } on FormatException {
      return null;
    }
    return data is Map ? data : null;
  }

  static Object? _readCode(Object? data) {
    final fields = _jsonFields(data);
    return fields?['errorCode'] ?? fields?['error_code'] ?? fields?['code'];
  }

  static TranslationFailure _textFailure(Object? code) {
    if (code.toString() == '20001') {
      return const TranslationFailure('小牛文本接口鉴权失败（20001），请核对文本 App ID 和 Key');
    }
    return _apiFailure(code);
  }

  static TranslationFailure _apiFailure(Object? raw) {
    final code = int.tryParse(raw.toString());
    return TranslationFailure(switch (code) {
      401 || 403 => '小牛拒绝授权，请检查密钥与接口权限',
      429 || 10001 => '请求过于频繁，请稍后重试',
      10003 => '文本长度超出小牛接口限制',
      13001 => '小牛账户余额不足或没有所选文本接口的权限（13001）',
      13008 => '小牛处理超时，请重试',
      20002 || 20032 => '小牛翻译额度不足',
      20034 => '请在小牛控制台开通图片翻译 API',
      20004 || 20005 || 20029 => '小牛不支持这张图片的格式或尺寸',
      null => '翻译未完成，请检查网络或稍后重试',
      _ => '小牛翻译失败（$code），请检查配置、额度或稍后重试',
    });
  }
}

/// Prefer natural breaks but keep the request size bounded even for a long line.
Iterable<String> translationChunks(String input, {int maxChars = 1600}) sync* {
  assert(maxChars > 0);
  final chars = input.runes.toList(growable: false);
  var start = 0;
  while (start < chars.length) {
    var end = start + maxChars;
    if (end >= chars.length) {
      end = chars.length;
    } else {
      for (var i = end - 1; i > start + maxChars ~/ 2; i--) {
        if (const [10, 0x3002, 0xff01, 0xff1f].contains(chars[i])) {
          end = i + 1;
          break;
        }
      }
    }
    yield String.fromCharCodes(chars, start, end);
    start = end;
  }
}

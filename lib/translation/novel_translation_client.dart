import 'dart:convert';

import 'package:dio/dio.dart';

import 'niutrans_client.dart';

enum NovelTranslator {
  niuTrans('小牛翻译'),
  deepLFree('DeepL API Free'),
  deepLPro('DeepL API Pro'),
  azure('Azure Translator');

  const NovelTranslator(this.label);
  final String label;
}

/// Credentials and redirect policy are scoped to each request. The HTTP client
/// is independent of Pixiv's login headers, interceptors and image proxies.
class NovelTranslationClient {
  NovelTranslationClient({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 10),
              sendTimeout: const Duration(seconds: 20),
              receiveTimeout: const Duration(seconds: 45),
            ),
          );

  final Dio _dio;

  Future<String> translate(
    NovelTranslator provider,
    String source,
    String key,
    CancelToken token, {
    String region = '',
  }) async {
    if (provider == NovelTranslator.niuTrans) {
      throw ArgumentError.value(provider, 'provider');
    }
    final azure = provider == NovelTranslator.azure;
    final url = switch (provider) {
      NovelTranslator.deepLFree => 'https://api-free.deepl.com/v2/translate',
      NovelTranslator.deepLPro => 'https://api.deepl.com/v2/translate',
      _ => 'https://api.cognitive.microsofttranslator.com/translate',
    };
    try {
      final response = await _dio.post<String>(
        url,
        queryParameters: azure
            ? {'api-version': '3.0', 'from': 'ja', 'to': 'zh-Hans'}
            : null,
        data: azure
            ? [
                {'Text': source},
              ]
            : {
                'text': [source],
                'source_lang': 'JA',
                'target_lang': 'ZH-HANS',
              },
        options: Options(
          contentType: Headers.jsonContentType,
          responseType: ResponseType.plain,
          followRedirects: false,
          headers: azure
              ? {
                  'Ocp-Apim-Subscription-Key': key,
                  if (region.isNotEmpty) 'Ocp-Apim-Subscription-Region': region,
                }
              : {'Authorization': 'DeepL-Auth-Key $key'},
        ),
        cancelToken: token,
      );
      final decoded = jsonDecode(response.data ?? '');
      final entry = azure && decoded is List && decoded.length == 1
          ? decoded.first
          : decoded;
      if (entry case {'translations': [{'text': final String text}]}) {
        if (text.trim().isNotEmpty) return text;
      }
    } on FormatException {
      // Handle malformed JSON the same way as an empty translation.
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) rethrow;
      final status = error.response?.statusCode;
      throw TranslationFailure(switch (status) {
        401 || 403 => '${provider.label} 鉴权失败，请检查密钥、订阅和区域设置',
        429 || 456 => '${provider.label} 限流或额度不足',
        null => '无法连接 ${provider.label}，请检查网络或稍后重试',
        _ => '${provider.label} 请求失败（HTTP $status）',
      });
    }
    throw TranslationFailure('${provider.label} 未返回有效译文');
  }
}

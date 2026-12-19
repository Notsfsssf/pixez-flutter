import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixez/translation/niutrans_client.dart';
import 'package:pixez/translation/novel_translation_client.dart';
import 'package:pixez/translation/reader_translation.dart';
import 'package:pixez/translation/translation_service.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.respond);
  final ResponseBody Function(RequestOptions, List<int>) respond;
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    final bytes = await requestStream?.expand((chunk) => chunk).toList();
    return respond(options, bytes ?? []);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  for (final provider in [
    NovelTranslator.deepLFree,
    NovelTranslator.deepLPro,
    NovelTranslator.azure,
  ]) {
    test(
      '${provider.label} sends only the selected credential and reads the documented response',
      () async {
        final azure = provider == NovelTranslator.azure;
        final dio = Dio();
        dio.httpClientAdapter = _StubAdapter((request, body) {
          expect(request.method, 'POST');
          expect(request.followRedirects, isFalse);
          expect(request.uri.scheme, 'https');
          expect(request.uri.host, switch (provider) {
            NovelTranslator.deepLFree => 'api-free.deepl.com',
            NovelTranslator.deepLPro => 'api.deepl.com',
            _ => 'api.cognitive.microsofttranslator.com',
          });
          expect(request.uri.path, azure ? '/translate' : '/v2/translate');
          expect(
            request.uri.queryParameters,
            azure
                ? {'api-version': '3.0', 'from': 'ja', 'to': 'zh-Hans'}
                : isEmpty,
          );
          expect(
            request.headers['Authorization'],
            azure ? null : 'DeepL-Auth-Key test-key',
          );
          expect(
            request.headers['Ocp-Apim-Subscription-Key'],
            azure ? 'test-key' : null,
          );
          expect(
            request.headers['Ocp-Apim-Subscription-Region'],
            azure ? 'japaneast' : null,
          );
          expect(
            jsonDecode(utf8.decode(body)),
            azure
                ? [
                    {'Text': 'こんにちは。'},
                  ]
                : {
                    'text': ['こんにちは。'],
                    'source_lang': 'JA',
                    'target_lang': 'ZH-HANS',
                  },
          );
          return ResponseBody.fromString(
            azure
                ? '[{"translations":[{"to":"zh-Hans","text":"你好。"}]}]'
                : '{"translations":[{"text":"你好。"}]}',
            200,
          );
        });
        expect(
          await NovelTranslationClient(dio: dio).translate(
            provider,
            'こんにちは。',
            'test-key',
            CancelToken(),
            region: 'japaneast',
          ),
          '你好。',
        );
      },
    );
  }
  for (final status in [200, 302, 403, 429, 456, 500]) {
    test(
      'invalid payload or HTTP $status yields a sanitized failure',
      () async {
        final dio = Dio()
          ..httpClientAdapter = _StubAdapter(
            (_, _) =>
                ResponseBody.fromString('sensitive server message', status),
          );
        await expectLater(
          NovelTranslationClient(dio: dio).translate(
            NovelTranslator.deepLFree,
            'test',
            'test-key',
            CancelToken(),
          ),
          throwsA(
            isA<TranslationFailure>().having(
              (e) => e.message,
              'message',
              isNot(contains('sensitive')),
            ),
          ),
        );
      },
    );
  }
  test(
    'each provider requires its own key and has a separate cache namespace',
    () {
      final scopes = <String>{};
      for (final provider in NovelTranslator.values) {
        final settings = TranslationSettings(
          novelProvider: provider,
          textKey: 'niu',
          providerKeys: const {NovelTranslator.azure: 'azure'},
        );
        expect(
          settings.configured(TranslationKind.novel),
          provider == NovelTranslator.niuTrans ||
              provider == NovelTranslator.azure,
        );
        expect(scopes.add(settings.textCacheScope), isTrue);
      }
    },
  );

  test('chunks are bounded, preserve text and do not split code points', () {
    const source = '冒頭です。\n続き𠮷野家。\n最後です。';
    final chunks = translationChunks(source, maxChars: 8).toList();
    expect(chunks.join(), source);
    expect(chunks.every((chunk) => chunk.runes.length <= 8), isTrue);
    expect(chunks.first, '冒頭です。\n');
  });

  test('legacy text sends a form POST', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'));
    dio.httpClientAdapter = _StubAdapter((request, body) {
      expect(request.method, 'POST');
      expect(request.uri.path, '/NiuTransServer/translation');
      expect(request.uri.hasQuery, isFalse);
      expect(Uri.splitQueryString(utf8.decode(body)), {
        'from': 'ja',
        'to': 'zh',
        'src_text': '東京 & 大阪',
        'apikey': 'text-key',
      });
      return ResponseBody.fromString(
        '{"tgt_text":"东京和大阪"}',
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    });
    final client = NiuTransClient(dio: dio);
    expect(
      await client.translateText(
        '東京 & 大阪',
        'text-key',
        CancelToken(),
        api: NiuTextApi.legacy,
      ),
      '东京和大阪',
    );
  });

  test(
    'Pro sends JSON and reads camel-case responses even with a plain MIME type',
    () async {
      var authorized = true;
      final dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'));
      dio.httpClientAdapter = _StubAdapter((request, body) {
        expect(request.method, 'POST');
        expect(request.uri.path, '/v2/text/translate/llm');
        expect(request.uri.hasQuery, isFalse);
        expect(request.contentType, Headers.jsonContentType);
        expect(jsonDecode(utf8.decode(body)), {
          'from': 'ja',
          'to': 'zh',
          'srcText': 'こんにちは。',
          'apikey': 'text-key',
        });
        return ResponseBody.fromString(
          authorized
              ? '{"tgtText":"你好。"}'
              : '{"errorCode":"13001","errorMsg":"余额不足！"}',
          200,
          headers: {
            Headers.contentTypeHeader: ['text/plain'],
          },
        );
      });
      final client = NiuTransClient(dio: dio);
      expect(
        await client.translateText('こんにちは。', 'text-key', CancelToken()),
        '你好。',
      );
      authorized = false;
      await expectLater(
        client.translateText('こんにちは。', 'text-key', CancelToken()),
        throwsA(
          isA<TranslationFailure>().having(
            (error) => error.message,
            'message',
            contains('13001'),
          ),
        ),
      );
    },
  );

  test('Flash signs the JSON fields without sending the API Key', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'));
    dio.httpClientAdapter = _StubAdapter((request, body) {
      expect(request.uri.path, '/v2/text/translate');
      expect(jsonDecode(utf8.decode(body)), {
        'from': 'ja',
        'to': 'zh',
        'srcText': 'こんにちは。',
        'appId': 'text-app',
        'timestamp': '1689564909000',
        'authStr': '10a7f29424de5cc7a4dcc1f44e0c74b8',
      });
      return ResponseBody.fromString('{"tgtText":"你好。"}', 200);
    });
    final client = NiuTransClient(
      dio: dio,
      now: () => DateTime.fromMillisecondsSinceEpoch(1689564909000),
    );
    expect(
      await client.translateText(
        'こんにちは。',
        'text-key',
        CancelToken(),
        api: NiuTextApi.flash,
        appId: 'text-app',
      ),
      '你好。',
    );
  });

  test('image signs multipart fields and maps quota failure safely', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'));
    final adapter = _StubAdapter((request, body) {
      expect(request.uri.path, '/v2/image/translate/sync');
      expect(
        ascii.decode(body, allowInvalid: true),
        isNot(contains('image-key')),
      );
      final form = request.data as FormData;
      expect(Map.fromEntries(form.fields), {
        'from': 'ja',
        'to': 'zh',
        'appId': 'app',
        'timestamp': '1689564909',
        'resultType': '0',
        'authStr': 'd049d8be5e0fec4bdcfd794e2ed7b368',
      });
      expect(form.files.single.key, 'file');
      return ResponseBody.fromString('{"code":20032,"msg":"sensitive"}', 500);
    });
    dio.httpClientAdapter = adapter;
    final client = NiuTransClient(
      dio: dio,
      now: () => DateTime.fromMillisecondsSinceEpoch(1689564909000),
    );
    await expectLater(
      client.translateImage(Uint8List(12), 'app', 'image-key', CancelToken()),
      throwsA(
        isA<TranslationFailure>().having(
          (error) => error.message,
          'message',
          '小牛翻译额度不足',
        ),
      ),
    );
    expect(adapter.calls, 1);
  });

  test('image reads the returned PNG bytes', () async {
    final page = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aPlsAAAAASUVORK5CYII=',
    );
    final dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'));
    dio.httpClientAdapter = _StubAdapter(
      (_, _) => ResponseBody.fromBytes(
        page,
        200,
        headers: {
          Headers.contentTypeHeader: ['image/png'],
        },
      ),
    );
    expect(
      await NiuTransClient(dio: dio)
          .translateImage(page, 'app', 'key', CancelToken()),
      orderedEquals(page),
    );
  });

  testWidgets('obsolete page results cannot replace the current translation', (
    tester,
  ) async {
    final requests = <CancelToken>[];
    var page = 1;
    final reader = ReaderTranslation<int>(TranslationKind.manga, (
      _,
      token,
    ) async {
      requests.add(token);
      final current = page;
      await Future<void>.delayed(
        Duration(milliseconds: current == 1 ? 1200 : 100),
      );
      return current;
    })..enabled = true;
    reader.reload();
    await tester.pump(const Duration(milliseconds: 1));
    expect(requests, hasLength(1));
    page = 2;
    reader.reload(delay: const Duration(milliseconds: 500));
    expect(requests.single.isCancelled, isTrue);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 100));
    expect(reader.result, 2);
    await tester.pump(const Duration(milliseconds: 1000));
    expect(reader.result, 2);
    reader.dispose();
  });
}

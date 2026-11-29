import 'dart:async';

import 'package:dio/dio.dart';
import 'package:test/test.dart';
import 'package:translator/translator.dart';

void main() {
  test('取消云翻译会终止请求，也不会发送下一段或发布空结果', () async {
    final started = Completer<CancelToken?>();
    var requests = 0;
    final dio = Dio(BaseOptions(baseUrl: 'https://example.invalid'));
    addTearDown(() => dio.close(force: true));
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      requests++;
      final token = options.cancelToken;
      if (!started.isCompleted) started.complete(token);
      if (token == null) {
        handler.reject(DioException(requestOptions: options));
      } else {
        token.whenCancel.then(handler.reject);
      }
    }));
    final translator = OpenAiCompatibleTranslator(
      config: const OpenAiCompatibleConfig(
        baseUrl: 'https://example.invalid', apiKey: '', model: 'test',
      ),
      dio: dio,
    );
    final cancellation = TranslationCancellation();
    final updates = <int>[];
    final stopped = expectLater(
      translator.translateBatchIncremental(
        ['原文一', '原文二'],
        TranslateRequest(cancellation: cancellation),
        (index, _) => updates.add(index),
      ),
      throwsA(isA<TranslationCancelled>()),
    );
    try {
      expect(await started.future.timeout(const Duration(seconds: 2)),
          same(cancellation.networkToken));
    } finally {
      cancellation.cancel();
    }
    await stopped.timeout(const Duration(seconds: 2));
    expect(requests, 1);
    expect(updates, isEmpty);
  });
}

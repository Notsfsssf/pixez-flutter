import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pixez/translation/image_decode_service.dart';
import 'package:pixez/translation/translation_settings.dart';
import 'package:pixez/translation/translation_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:translator/translator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('漫画解码和 OCR 不等待模型预热结束', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = TranslationSettings(await SharedPreferences.getInstance());
    await settings.init();
    await settings.setComicModelPrewarm(true);
    final pipeline = _Pipeline(settings);
    addTearDown(pipeline.preload.complete);
    final store = ImageTranslationStore();

    await store
        .translateImage(
          url: 'test-image',
          originalWidth: 1,
          originalHeight: 1,
          pipeline: pipeline,
        )
        .timeout(const Duration(seconds: 2));

    expect(pipeline.events, ['preload', 'decode', 'ocr']);
    expect(pipeline.preload.isCompleted, isFalse);
    expect(store.state, TranslatedImageState.done);
    expect(store.noTextFound.value, isTrue);
  });
}

class _Pipeline with TranslationPipeline {
  @override
  final TranslationSettings settings;
  final events = <String>[];
  final preload = Completer<void>();

  _Pipeline(this.settings);

  @override
  Future<void> prewarmComicModel({TranslationCancellation? cancellation}) {
    events.add('preload');
    return preload.future;
  }

  @override
  ImageDecodeService get decodeService => _Decoder(events);

  @override
  Future<TranslateRequest> buildRequest({
    List<String> currentPage = const [],
  }) async => const TranslateRequest();

  @override
  Future<ImageTranslator> get imageTranslator async => ImageTranslator(
    ocrEngine: _EmptyOcr(events),
    translator: _UnusedTranslator(),
  );
}

class _Decoder extends ImageDecodeService {
  final List<String> events;

  _Decoder(this.events);

  @override
  Future<DecodedImageResult> decode(
    String url,
    OcrResolution resolution, {
    List<String> cachedFallbackUrls = const [],
    TranslationCancellation? cancellation,
  }) async {
    events.add('decode');
    return DecodedImageResult(
      bytes: Uint8List(0),
      decodedWidth: 1,
      decodedHeight: 1,
      originalWidth: 1,
      originalHeight: 1,
      resolution: resolution,
    );
  }
}

class _EmptyOcr implements OcrEngine {
  final List<String> events;

  _EmptyOcr(this.events);

  @override
  Future<List<TextBlock>> recognize(
    DecodedImage image, {
    OcrOptions? options,
    TranslationCancellation? cancellation,
  }) async {
    events.add('ocr');
    return const [];
  }

  @override
  Future<void> close() async {}
}

class _UnusedTranslator implements Translator {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

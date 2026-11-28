import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pixez/translation/image_decode_service.dart';
import 'package:pixez/translation/thumbnail_translation.dart';
import 'package:pixez/translation/translation_settings.dart';
import 'package:pixez/translation/translation_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:translator/translator.dart';

const _deadline = Duration(seconds: 2);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Pipeline pipeline;
  late ThumbnailTranslationService service;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final settings = TranslationSettings(await SharedPreferences.getInstance());
    await settings.init();
    pipeline = _Pipeline(settings);
    service = ThumbnailTranslationService.forPipeline(pipeline);
  });
  tearDown(() => service.dispose());

  test('前页翻译未完成时识别下一页，仅提前准备一页', () async {
    final first = service.translate('1');
    final second = service.translate('2');
    final third = service.translate('3');
    expect(service.translate('2'), same(second));

    try {
      await service.whenRecognized('2').timeout(_deadline);
      expect(pipeline.events, ['ocr:1', 'translate:1', 'ocr:2']);
      final preview = service.entryFor('2');
      expect(preview.state, ThumbTranslationState.running);
      expect(preview.blocks.single.block.text, '2');
      expect(preview.blocks.single.block.polygon.last.y, 20);
      expect(preview.blocks.single.translated, isNull);
      expect(service.entryFor('3').state, ThumbTranslationState.idle);
    } finally {
      pipeline.firstTranslation.complete();
      await Future.wait([first, second, third]).timeout(_deadline);
    }

    expect(pipeline.events.where((e) => e.startsWith('translate:')), [
      'translate:1',
      'translate:2',
      'translate:3',
    ]);
    expect(service.entryFor('2').blocks.single.translated, '译文 2');
  });

  test('跳页时丢弃已识别的旧预取，不等前页译完即可识别新页', () async {
    final first = service.translate('1');
    final obsolete = service.translate('2', prefetch: true);
    Future<void>? visible;

    try {
      await service.whenRecognized('2').timeout(_deadline);
      service.cancelPrefetch('2');
      visible = service.translate('3');
      await service.whenRecognized('3').timeout(_deadline);
      expect(pipeline.events, ['ocr:1', 'translate:1', 'ocr:2', 'ocr:3']);
      expect(service.entryFor('2').state, ThumbTranslationState.idle);
    } finally {
      pipeline.firstTranslation.complete();
      await Future.wait([
        first,
        obsolete,
        if (visible != null) visible,
      ]).timeout(_deadline);
    }

    expect(pipeline.events, isNot(contains('translate:2')));
    expect(service.entryFor('3').state, ThumbTranslationState.done);
  });
  test('识别出错或没识别到文本会放行后续页且不触发翻译', () async {
    final bad = service.translate('4');
    final empty = service.translate('5');
    final valid = service.translate('6');
    await Future.wait([
      service.whenRecognized('4'),
      service.whenRecognized('5'),
      bad,
      empty,
      valid,
    ]).timeout(_deadline);

    expect(service.entryFor('4').state, ThumbTranslationState.error);
    expect(service.entryFor('5').state, ThumbTranslationState.empty);
    expect(service.entryFor('6').state, ThumbTranslationState.done);
    expect(pipeline.events, ['ocr:4', 'ocr:5', 'ocr:6', 'translate:6']);
  });
}

class _Pipeline with TranslationPipeline {
  @override
  final TranslationSettings settings;
  final events = <String>[];
  final firstTranslation = Completer<void>();

  _Pipeline(this.settings);

  @override
  final ImageDecodeService decodeService = _Decoder();

  @override
  Future<void> prewarmComicModel() async {}

  @override
  Future<TranslateRequest> buildRequest({
    List<String> currentPage = const [],
  }) async => const TranslateRequest();

  @override
  Future<ImageTranslator> get imageTranslator async => ImageTranslator.deferred(
    ocrEngine: _Ocr(events),
    buildTranslator: () async => _Translator(events, firstTranslation.future),
  );
}

class _Decoder extends ImageDecodeService {
  @override
  Future<DecodedImageResult> decode(
    String url,
    OcrResolution resolution, {
    List<String> cachedFallbackUrls = const [],
  }) async => DecodedImageResult(
    bytes: Uint8List.fromList([int.parse(url)]),
    decodedWidth: 10,
    decodedHeight: 10,
    originalWidth: 20,
    originalHeight: 20,
    resolution: resolution,
  );
}

class _Ocr implements OcrEngine {
  final List<String> events;

  _Ocr(this.events);

  @override
  Future<List<TextBlock>> recognize(
    DecodedImage image, {
    OcrOptions? options,
  }) async {
    final id = image.bytes.single;
    events.add('ocr:$id');
    if (id == 4) throw StateError('测试识别错误');
    if (id == 5) return [];
    return [
      TextBlock(
        text: '$id',
        polygon: const [
          Offset2D(0, 0),
          Offset2D(10, 0),
          Offset2D(10, 10),
          Offset2D(0, 10),
        ],
        confidence: 1,
        orientation: TextOrientation.horizontal,
      ),
    ];
  }

  @override
  Future<void> close() async {}
}

class _Translator implements Translator {
  final List<String> events;
  final Future<void> firstTranslation;

  _Translator(this.events, this.firstTranslation);

  @override
  Future<List<String?>> translateBatchIncremental(
    List<String> sources,
    TranslateRequest request,
    void Function(int index, String? text) onUpdate,
  ) async {
    final id = sources.single;
    events.add('translate:$id');
    if (id == '1') await firstTranslation;
    final result = '译文 $id';
    onUpdate(0, result);
    return [result];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

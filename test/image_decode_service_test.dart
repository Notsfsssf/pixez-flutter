import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:pixez/translation/image_decode_service.dart';
import 'package:translator/translator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late File preview;
  late File large;
  const reset = SocketException('Connection reset');

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('comic-image-decode-');
    preview = await _image(dir, 'preview', 4);
    large = await _image(dir, 'large', 8);
  });
  tearDownAll(() => dir.delete(recursive: true));

  test('高清图下载失败时，复用同页预览缓存进入解码', () async {
    final calls = <String>[];
    final service = ImageDecodeService(
      findCachedFile: (url) async {
        calls.add('cache:$url');
        return url == 'preview' ? preview : null;
      },
      downloadFile: (url) async {
        calls.add('download:$url');
        throw reset;
      },
    );

    final result = await service.decode(
      'large',
      OcrResolution.low,
      cachedFallbackUrls: ['original', '', 'large', 'preview'],
    );
    expect(result.originalWidth, 4);
    expect(result.usedFallback, isTrue);
    expect(result.decodedWidth, 4);
    expect(calls, [
      'cache:large',
      'download:large',
      'cache:large',
      'cache:original',
      'cache:preview',
    ]);
  });

  test('高清下载成功则不降画质', () async {
    final service = ImageDecodeService(
      findCachedFile: (url) async => url == 'preview' ? preview : null,
      downloadFile: (_) async => large,
    );
    final result = await service.decode(
      'large',
      OcrResolution.low,
      cachedFallbackUrls: ['preview'],
    );
    expect(result.originalWidth, 8);
    expect(result.usedFallback, isFalse);
  });

  test('高清图下载迟迟未完成时，限时回退到同页缓存', () async {
    final downloading = Completer<File>();
    final service = ImageDecodeService(
      findCachedFile: (url) async => url == 'preview' ? preview : null,
      downloadFile: (_) => downloading.future,
      preferredDownloadWait: Duration.zero,
    );
    final result = await service.decode(
      'large',
      OcrResolution.low,
      cachedFallbackUrls: ['preview'],
    );
    expect(result.originalWidth, 4);
    expect(downloading.isCompleted, isFalse);
    downloading.complete(large);
  });

  test('高清图下载期间页面写入预览缓存，也按短时限回退', () async {
    final downloading = Completer<File>();
    var cached = false;
    final service = ImageDecodeService(
      findCachedFile: (url) async =>
          url == 'preview' && cached ? preview : null,
      downloadFile: (_) {
        scheduleMicrotask(() => cached = true);
        return downloading.future;
      },
      preferredDownloadWait: Duration.zero,
    );
    final result = await service.decode(
      'large',
      OcrResolution.low,
      cachedFallbackUrls: ['preview'],
    );
    expect(result.originalWidth, 4);
    expect(downloading.isCompleted, isFalse);
    downloading.complete(large);
  });
  test('无同页缓存且下载无响应时，返回超时而不是卡住', () async {
    final downloading = Completer<File>();
    final service = ImageDecodeService(
      findCachedFile: (_) async => null,
      downloadFile: (_) => downloading.future,
      downloadTimeout: Duration.zero,
    );
    await expectLater(
      service.decode('large', OcrResolution.low),
      throwsA(isA<TimeoutException>()),
    );
    downloading.complete(large);
  });
  test('没有缓存时保留原始取图错误', () async {
    final service = ImageDecodeService(
      findCachedFile: (_) async => null,
      downloadFile: (_) async => throw reset,
    );
    await expectLater(
      service.decode(
        'large',
        OcrResolution.low,
        cachedFallbackUrls: ['preview'],
      ),
      throwsA(same(reset)),
    );
  });

  test('取消 OCR 等待后，共享下载仍可为图片浏览器完成', () async {
    final download = Completer<File>();
    final started = Completer<void>();
    final service = ImageDecodeService(
      findCachedFile: (_) async => null,
      downloadFile: (_) {
        started.complete();
        return download.future;
      },
    );
    final cancellation = TranslationCancellation();
    final awaited = expectLater(
      service.decode('url', OcrResolution.low, cancellation: cancellation),
      throwsA(isA<TranslationCancelled>()),
    );
    await started.future;
    cancellation.cancel();
    await awaited.timeout(const Duration(seconds: 1));
    expect(download.isCompleted, isFalse);
    final sharedFile = File('image-browser-shared.png');
    download.complete(sharedFile);
    expect(await download.future, same(sharedFile));
  });
}

Future<File> _image(Directory dir, String name, int size) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(const ui.Color(0xFFFFFFFF), ui.BlendMode.src);
  final picture = recorder.endRecording();
  final image = await picture.toImage(size, size);
  picture.dispose();
  try {
    final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    final file = File('${dir.path}/$name.png');
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    return await file.writeAsBytes(bytes);
  } finally {
    image.dispose();
  }
}

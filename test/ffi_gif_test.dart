import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:pixez_gif/pixez_gif.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pixez_gif_test_');
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  File writeFrame(String name, int width, int red, int blue) {
    final frame = image.Image(width: width, height: 8);
    image.fill(frame, color: image.ColorRgb8(red, 0, blue));
    final bytes = name.endsWith('.jpg')
        ? image.encodeJpg(frame)
        : image.encodePng(frame);
    return File.fromUri(tempDir.uri.resolve(name))..writeAsBytesSync(bytes);
  }

  test(
    'encodes PNG and JPEG in the supplied order with per-frame delays',
    () async {
      final red = writeFrame('z.png', 8, 255, 0);
      final blue = writeFrame('a.jpg', 8, 0, 255);
      final gif = File.fromUri(tempDir.uri.resolve('动画.gif'));

      await encodeGifFrames(
        framePaths: [red.path, blue.path],
        frameDelays: [80, 130],
        outputPath: gif.path,
      );

      final decoded = image.decodeGif(gif.readAsBytesSync())!;
      expect(decoded.numFrames, 2);
      expect(decoded.frames.map((frame) => frame.frameDuration), [80, 130]);
      final firstPixel = decoded.frames.first.getPixel(0, 0);
      final secondPixel = decoded.frames.last.getPixel(0, 0);
      expect(firstPixel.r, greaterThan(firstPixel.b));
      expect(secondPixel.b, greaterThan(secondPixel.r));
    },
  );

  test('discards incomplete output when frame dimensions differ', () async {
    final first = writeFrame('first.png', 8, 255, 0);
    final second = writeFrame('second.png', 10, 0, 255);
    final gif = File.fromUri(tempDir.uri.resolve('incomplete.gif'));

    await expectLater(
      encodeGifFrames(
        framePaths: [first.path, second.path],
        frameDelays: [80, 130],
        outputPath: gif.path,
      ),
      throwsFormatException,
    );
    expect(gif.existsSync(), isFalse);
  });
}

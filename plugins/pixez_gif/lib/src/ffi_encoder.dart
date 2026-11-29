import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';
import 'package:image/image.dart' as image;

final class _GifEncoder extends Opaque {}

@Native<Pointer<_GifEncoder> Function(Pointer<Utf8>, Uint16, Uint16)>(
  symbol: 'pixez_gif_open',
)
external Pointer<_GifEncoder> _open(Pointer<Utf8> path, int width, int height);

@Native<Int32 Function(Pointer<_GifEncoder>, Pointer<Uint32>, Int32)>(
  symbol: 'pixez_gif_add_frame',
)
external int _addFrame(
  Pointer<_GifEncoder> encoder,
  Pointer<Uint32> pixels,
  int delayMs,
);

@Native<Int32 Function(Pointer<_GifEncoder>)>(symbol: 'pixez_gif_finish')
external int _finish(Pointer<_GifEncoder> encoder);

@Native<Void Function(Pointer<_GifEncoder>)>(symbol: 'pixez_gif_destroy')
external void _destroy(Pointer<_GifEncoder> encoder);

Future<void> encodeGifFrames({
  required List<String> framePaths,
  required List<int> frameDelays,
  required String outputPath,
}) {
  return Isolate.run(() => _encode(framePaths, frameDelays, outputPath));
}

void _encode(
  List<String> framePaths,
  List<int> frameDelays,
  String outputPath,
) {
  if (framePaths.isEmpty || framePaths.length != frameDelays.length) {
    throw ArgumentError('Provide one delay per frame and at least one frame');
  }
  if (frameDelays.any((delay) => delay < 0 || delay > 655359)) {
    throw ArgumentError('Frame delays must fit the GIF delay field');
  }

  final output = File(outputPath);
  output.createSync(exclusive: true);
  try {
    using((arena) {
      final firstFrame = _decodeFrame(framePaths.first);
      final width = firstFrame.width;
      final height = firstFrame.height;
      final pixelCount = width * height;
      if (width > 65535 ||
          height > 65535 ||
          pixelCount > 0x7fffffff ||
          pixelCount * framePaths.length > 0xffffffff) {
        throw ArgumentError(
          'GIF dimensions or total pixel count are too large',
        );
      }

      final pixels = arena<Uint32>(pixelCount);
      final rgba = pixels.cast<Uint8>().asTypedList(pixelCount * 4);
      final encoder = _open(
        outputPath.toNativeUtf8(allocator: arena),
        width,
        height,
      );
      if (encoder == nullptr) {
        throw FileSystemException('Could not open GIF output', outputPath);
      }
      try {
        for (var index = 0; index < framePaths.length; index++) {
          final frame = index == 0
              ? firstFrame
              : _decodeFrame(framePaths[index]);
          if (frame.width != width || frame.height != height) {
            throw FormatException(
              'Frame dimensions differ: ${framePaths[index]}',
            );
          }
          rgba.setAll(0, frame.getBytes(order: image.ChannelOrder.rgba));
          if (_addFrame(encoder, pixels, frameDelays[index]) == 0) {
            throw StateError('Could not encode frame ${index + 1}');
          }
        }
        if (_finish(encoder) == 0) {
          throw FileSystemException('Could not write GIF output', outputPath);
        }
      } finally {
        _destroy(encoder);
      }
    });
  } catch (_) {
    if (output.existsSync()) output.deleteSync();
    rethrow;
  }
}

image.Image _decodeFrame(String path) {
  final frame = image.decodeImage(File(path).readAsBytesSync());
  if (frame == null || !frame.isValid) {
    throw FormatException('Could not decode frame: $path');
  }
  if (frame.format == image.Format.uint8 && !frame.hasPalette) return frame;
  return frame.convert(
    format: image.Format.uint8,
    numChannels: 4,
    noAnimation: true,
  );
}

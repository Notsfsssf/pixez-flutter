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

typedef _PlannedFrame = ({String path, int delayMs});

const int _maxGifFrameCs = 65535;
const int _maxGifFrameDelayMs = _maxGifFrameCs * 10;

Future<void> encodeGifFrames({
  required List<String> framePaths,
  required List<int> frameDelays,
  required String outputPath,
  int minFrameDelayMs = 20,
}) {
  return Isolate.run(
    () => _encode(framePaths, frameDelays, outputPath, minFrameDelayMs),
  );
}

/// Resamples frame timestamps onto GIF's 10 ms grid while enforcing [minFrameDelayMs].
List<_PlannedFrame> _planFrames(
  List<String> framePaths,
  List<int> frameDelays,
  int minFrameDelayMs,
) {
  if (minFrameDelayMs <= 0) {
    return [
      for (var i = 0; i < framePaths.length; i++)
        (path: framePaths[i], delayMs: frameDelays[i]),
    ];
  }

  final minCs = (minFrameDelayMs + 9) ~/ 10;
  final endMs = List<int>.filled(framePaths.length, 0);
  var accumMs = 0;
  for (var i = 0; i < framePaths.length; i++) {
    accumMs += frameDelays[i];
    endMs[i] = accumMs;
  }

  final totalCs = (accumMs + 5) ~/ 10;
  if (totalCs < minCs) {
    var bestIndex = 0;
    for (var i = 1; i < frameDelays.length; i++) {
      if (frameDelays[i] > frameDelays[bestIndex]) bestIndex = i;
    }
    return [(path: framePaths[bestIndex], delayMs: minCs * 10)];
  }

  final planned = <_PlannedFrame>[];
  var idx = 0;
  while (idx + 1 < framePaths.length && ((endMs[idx] + 5) ~/ 10) == 0) {
    idx++;
  }

  var cursorCs = 0;
  while (cursorCs < totalCs) {
    final idealEndCs = (endMs[idx] + 5) ~/ 10;
    var nextCs = idealEndCs < cursorCs + minCs ? cursorCs + minCs : idealEndCs;
    if (nextCs > totalCs) {
      nextCs = totalCs;
    }
    if (nextCs - cursorCs > _maxGifFrameCs) {
      nextCs = cursorCs + _maxGifFrameCs;
    }

    // Avoid a trailing sub-minimum frame unless extending would overflow 16-bit centiseconds.
    final remainingCs = totalCs - nextCs;
    if (remainingCs > 0 && remainingCs < minCs) {
      if (totalCs - cursorCs <= _maxGifFrameCs) {
        nextCs = totalCs;
      } else if (totalCs - minCs >= cursorCs + minCs) {
        nextCs = totalCs - minCs;
      }
    }

    planned.add((path: framePaths[idx], delayMs: (nextCs - cursorCs) * 10));
    cursorCs = nextCs;
    if (cursorCs >= totalCs) break;

    if (idx + 1 < framePaths.length) {
      idx++;
      while (idx + 1 < framePaths.length &&
          ((endMs[idx] + 5) ~/ 10) <= cursorCs) {
        idx++;
      }
    }
  }
  return planned;
}

void _encode(
  List<String> framePaths,
  List<int> frameDelays,
  String outputPath,
  int minFrameDelayMs,
) {
  if (framePaths.isEmpty || framePaths.length != frameDelays.length) {
    throw ArgumentError('Provide one delay per frame and at least one frame');
  }
  if (frameDelays.any((delay) => delay < 0 || delay > _maxGifFrameDelayMs)) {
    throw ArgumentError('Frame delays must fit the GIF delay field');
  }
  if (minFrameDelayMs < 0 || minFrameDelayMs > _maxGifFrameDelayMs) {
    throw ArgumentError('Minimum frame delay must fit the GIF delay field');
  }

  final plannedFrames = _planFrames(framePaths, frameDelays, minFrameDelayMs);

  final output = File(outputPath);
  output.createSync(exclusive: true);
  try {
    using((arena) {
      final firstFrame = _decodeFrame(plannedFrames.first.path);
      final width = firstFrame.width;
      final height = firstFrame.height;
      final pixelCount = width * height;
      if (width > 65535 ||
          height > 65535 ||
          pixelCount > 0x7fffffff ||
          pixelCount * plannedFrames.length > 0xffffffff) {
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
        for (var index = 0; index < plannedFrames.length; index++) {
          final planned = plannedFrames[index];
          final frame = index == 0 ? firstFrame : _decodeFrame(planned.path);
          if (frame.width != width || frame.height != height) {
            throw FormatException('Frame dimensions differ: ${planned.path}');
          }
          rgba.setAll(0, frame.getBytes(order: image.ChannelOrder.rgba));
          if (_addFrame(encoder, pixels, planned.delayMs) == 0) {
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

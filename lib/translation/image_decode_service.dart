/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful, but WITHOUT ANY
 * WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 * FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License along with
 * this program. If not, see <http://www.gnu.org/licenses/>.
 *
 */

/// 图片解码服务：按用户设定分辨率「解码即缩放」（规格 §5）。
///
/// 禁止「先解全尺寸再缩小」——用 `instantiateImageCodecWithSize` 在解析阶段
/// 就拿到原图尺寸并指定目标尺寸（峰值内存 ≈ 目标尺寸 × 4B）。
/// 位图取完字节后立即 dispose，不与 OCR / LLM 争大位图。
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/hoster.dart';
import 'package:translator/translator.dart';

/// 解码结果：字节 + 解码尺寸 + 原图尺寸。
class DecodedImageResult {
  final Uint8List bytes;
  final int decodedWidth;
  final int decodedHeight;
  final int originalWidth;
  final int originalHeight;
  final OcrResolution resolution;
  final bool usedFallback;

  const DecodedImageResult({
    required this.bytes,
    required this.decodedWidth,
    required this.decodedHeight,
    required this.originalWidth,
    required this.originalHeight,
    required this.resolution,
    this.usedFallback = false,
  });
}

class ImageDecodeService {
  final Future<File?> Function(String) _findCachedFile;
  final Future<File> Function(String) _downloadFile;
  final Duration _preferredDownloadWait;
  final Duration _downloadTimeout;

  ImageDecodeService({
    Future<File?> Function(String)? findCachedFile,
    Future<File> Function(String)? downloadFile,
    Duration preferredDownloadWait = const Duration(seconds: 2),
    Duration downloadTimeout = const Duration(seconds: 20),
  }) : _findCachedFile = findCachedFile ?? _lookupPixivCache,
       _downloadFile = downloadFile ?? _downloadPixivImage,
       _preferredDownloadWait = preferredDownloadWait,
       _downloadTimeout = downloadTimeout;

  static Future<File?> _lookupPixivCache(String url) async =>
      (await pixivCacheManager!.getFileFromCache(url))?.file;

  static Future<File> _downloadPixivImage(String url) async =>
      (await pixivCacheManager!.downloadFile(
        url,
        authHeaders: Hoster.header(url: url),
      )).file;

  Future<bool> hasCachedImage(String url) async {
    try {
      return await _findCachedFile(url) != null;
    } on Exception {
      return false;
    }
  }

  /// 优先用清晰图，但已有同页缓存时不为下载清晰图长时间阻塞 OCR。
  Future<DecodedImageResult> decode(
    String url,
    OcrResolution resolution, {
    List<String> cachedFallbackUrls = const [],
    TranslationCancellation? cancellation,
  }) async {
    final candidates = cachedFallbackUrls.toSet()
      ..remove(url)
      ..remove('');
    var usedFallback = false;
    Future<File?> findFallback() async {
      for (final candidate in candidates) {
        cancellation?.check();
        final file = await _findCachedFile(candidate);
        if (file != null) {
          usedFallback = true;
          return file;
        }
      }
      return null;
    }

    var file = await _findCachedFile(url);
    cancellation?.check();
    if (file == null) {
      try {
        // 同一份共享下载，短等待点先复查缓存，没命中再等剩余时间。
        final download = _downloadFile(
          url,
        ).then<File>((file) => file).timeout(_downloadTimeout);
        final preferred = candidates.isEmpty
            ? download
            : download.timeout(
                _preferredDownloadWait,
                onTimeout: () async {
                  cancellation?.check();
                  return await _findCachedFile(url) ??
                      await findFallback() ??
                      await download;
                },
              );
        final signal = cancellation;
        if (signal == null) {
          file = await preferred;
        } else {
          // 只结束翻译这边的等待，保留图片浏览器共享的下载。
          final cancelled = Completer<File>();
          final remove = signal.onCancel(
            () => cancelled.completeError(const TranslationCancelled()),
          );
          try {
            file = await Future.any([preferred, cancelled.future]);
          } finally {
            remove();
          }
        }
      } catch (_) {
        cancellation?.check();
        file = await _findCachedFile(url) ?? await findFallback();
        if (file == null) rethrow;
      }
    }
    cancellation?.check();
    if (file == null) throw StateError('image file unavailable: $url');
    final bytes = await file.readAsBytes();
    cancellation?.check();
    return decodeBytes(bytes, resolution, usedFallback: usedFallback,
        cancellation: cancellation);
  }

  /// 从字节按档解码。
  Future<DecodedImageResult> decodeBytes(
    Uint8List bytes,
    OcrResolution resolution, {
    bool usedFallback = false,
    TranslationCancellation? cancellation,
  }) async {
    // 用 ImageDescriptor 链（buffer → descriptor → codec → frame）代替
    // instantiateImageCodecWithSize：各原生对象的生命周期边界明确，
    // 且原图尺寸直接来自 descriptor（不再依赖 getTargetSize 回调顺带记录）。
    int originalWidth = 0;
    int originalHeight = 0;
    cancellation?.check();
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    try {
      cancellation?.check();
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      cancellation?.check();
      originalWidth = descriptor.width;
      originalHeight = descriptor.height;
      final size = ImageTranslator.computeDecodeSize(
        resolution,
        originalWidth,
        originalHeight,
      );
      codec = await descriptor.instantiateCodec(
        targetWidth: size.$1,
        targetHeight: size.$2,
      );
      cancellation?.check();
      final frame = await codec.getNextFrame();
      final image = frame.image;
      try {
        cancellation?.check();
        final decodedWidth = image.width;
        final decodedHeight = image.height;
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        cancellation?.check();
        if (png == null) {
          throw StateError('image decode failed: toByteData returned null');
        }
        return DecodedImageResult(
          bytes: png.buffer.asUint8List(),
          decodedWidth: decodedWidth,
          decodedHeight: decodedHeight,
          originalWidth: originalWidth,
          originalHeight: originalHeight,
          resolution: resolution,
          usedFallback: usedFallback,
        );
      } finally {
        // 取完 PNG 立刻释放，不与 OCR / LLM 争大位图
        image.dispose();
      }
    } finally {
      codec?.dispose();
      descriptor?.dispose();
      // descriptor 持有 buffer 的引用，最后释放 buffer 才安全
      buffer.dispose();
    }
  }
}

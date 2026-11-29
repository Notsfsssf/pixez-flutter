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

/// 信息流缩略图的「就地翻译」（不进入详情 / 看图页）。
///
/// 与 [ImageTranslationStore] 的分工：
/// - 那个是「一个页面一份」的 mobx 状态，页面销毁即释放；
/// - 这里的状态必须活在全局——信息流卡片会被 ListView 回收重建，
///   状态挂在卡片 State 上会在滚动时丢失，滚回来又要重跑十几秒推理。
///
/// 翻译结果按图片 URL 缓存（原图像素坐标 + 原图尺寸），滚动时覆盖层
/// 直接复用缓存重新贴回卡片，不重新推理。
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Size;
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/translation/translation_service.dart';
import 'package:pixez/translation/translation_store.dart'
    show TranslatedBlockData, TranslationPipeline;
import 'package:translator/translator.dart';

/// 单张缩略图的翻译状态。
enum ThumbTranslationState { idle, running, done, empty, error }

/// 一张图的翻译结果快照（不可变，UI 直接读取）。
class ThumbTranslationEntry {
  final ThumbTranslationState state;

  /// 已定位的文本块（坐标为**原图像素**，与卡片显示尺寸解耦）。
  final List<TranslatedBlockData> blocks;

  /// 原图像素尺寸（覆盖层缩放基准）。
  final Size originalSize;

  /// state == error 时的原因（直接展示给用户，便于排障）。
  final String? error;
  final bool retryWithPreferredImage;

  const ThumbTranslationEntry({
    required this.state,
    required this.blocks,
    required this.originalSize,
    this.error,
    this.retryWithPreferredImage = false,
  });

  static const idle = ThumbTranslationEntry(
    state: ThumbTranslationState.idle,
    blocks: [],
    originalSize: Size.zero,
  );
}

/// 信息流就地翻译服务（进程内单例）。
///
/// 下载和 OCR 串行，最多提前准备一页，不必等上一页推理完成。
/// 翻译仍逐页串行，避免同时发出多个端侧或云端批次。
class ThumbnailTranslationService extends ChangeNotifier {
  ThumbnailTranslationService._(this._loadPipeline);

  @visibleForTesting
  ThumbnailTranslationService.forPipeline(TranslationPipeline pipeline)
    : this._(() async => pipeline);

  static final ThumbnailTranslationService instance =
      ThumbnailTranslationService._(() async {
        final service = TranslationService.instance;
        await service.ensureInitialized();
        return service;
      });

  final Future<TranslationPipeline> Function() _loadPipeline;

  /// 缓存上限：信息流可能滑过几百张，只保留最近若干张的译文。
  static const int _cacheLimit = 24;

  /// 插入顺序即 LRU 顺序（Dart 的 Map 是 LinkedHashMap）。
  final Map<String, ThumbTranslationEntry> _entries = {};

  /// 按 URL 去重；分别通知调用方 OCR 已结束和翻译已结束。
  final _inflight = <String, _ThumbnailJob>{};
  final _queue = <String, _ThumbnailJob>{};
  _ThumbnailJob? _preparing;
  _ThumbnailJob? _translating;
  _PreparedThumbnail? _ready;
  int _nextJobId = 0;

  ThumbTranslationEntry entryFor(String url) {
    final entry = _entries[url];
    if (entry != null && _entries.length > 1) {
      // 访问即刷新插入顺序，淘汰时优先丢最久没看过的那页。
      _entries.remove(url);
      _entries[url] = entry;
    }
    return entry ?? ThumbTranslationEntry.idle;
  }

  bool isRunning(String url) => _inflight.containsKey(url);

  /// 是否有可显示的译文块。
  bool hasBlocks(String url) => (_entries[url]?.blocks.isNotEmpty ?? false);

  /// 触发一张图的翻译。
  ///
  /// 已有结果时直接返回（由 UI 切换译文 / 原文）；进行中重复点击忽略。
  /// 返回的 Future 在这次任务真正跑完时结束（排在前面的任务会拖慢它）。
  Future<void> translate(
    String url, {
    List<String> cachedFallbackUrls = const [],
    bool prefetch = false,
    Object? owner,
  }) {
    final running = _inflight[url];
    if (running != null) {
      running.addOwner(owner, prefetch);
      return running.done.future;
    }
    final cached = _entries[url];
    if (cached != null && cached.state == ThumbTranslationState.done) {
      return Future<void>.value();
    }

    final job = _ThumbnailJob(
      ++_nextJobId,
      url,
      List.unmodifiable(cachedFallbackUrls),
    )..addOwner(owner, prefetch);
    _inflight[url] = _queue[url] = job;
    _pump();
    return job.done.future;
  }

  /// 若已入队，等到 OCR 结束（含空结果和错误），不等译文。
  Future<void> whenRecognized(String url) =>
      _inflight[url]?.recognized.future ?? Future<void>.value();

  Future<bool> hasPreferredImageCached(String url) async =>
      (await _loadPipeline()).decodeService.hasCachedImage(url);

  void _pump() {
    final ready = _ready;
    if (_translating == null && ready != null) {
      _ready = null;
      _translating = ready.job;
      unawaited(_runTranslation(ready));
    }
    if (_preparing == null && _ready == null && _queue.isNotEmpty) {
      // 已进入视口的页面优先于纯预取。
      final job = _queue.values.firstWhere(
        (job) => !job.prefetch,
        orElse: () => _queue.values.first,
      );
      _queue.remove(job.url);
      _preparing = job;
      unawaited(_prepare(job));
    }
  }

  Future<void> _prepare(_ThumbnailJob job) async {
    final timer = Stopwatch()..start();
    try {
      _put(
        job.url,
        const ThumbTranslationEntry(
          state: ThumbTranslationState.running,
          blocks: [],
          originalSize: Size.zero,
        ),
      );
      final pipeline = await _loadPipeline();
      job.cancellation.check();
      unawaited(pipeline.prewarmComicModel(cancellation: job.prewarmCancellation));
      LPrinter.d(
        'perf> comic job=${job.id} fetch_decode start queueMs=${job.age.elapsedMilliseconds}',
      );
      final decoded = await pipeline.decodeService.decode(
        job.url,
        OcrResolution.values[pipeline.settings.ocrResolutionIndex],
        cachedFallbackUrls: job.cachedFallbackUrls,
        cancellation: job.cancellation,
      );
      job.cancellation.check();
      LPrinter.d(
        'perf> comic job=${job.id} fetch_decode end ms=${timer.elapsedMilliseconds}',
      );
      final request = await pipeline.buildRequest();
      final translator = await pipeline.imageTranslator;
      job.cancellation.check();
      final size = Size(
        decoded.originalWidth.toDouble(),
        decoded.originalHeight.toDouble(),
      );
      timer.reset();
      LPrinter.d('perf> comic job=${job.id} ocr start');
      job.ocrRunning = true;
      final blocks = await translator.recognize(
        cancellation: job.cancellation,
        image: DecodedImage(
          width: decoded.decodedWidth,
          height: decoded.decodedHeight,
          bytes: decoded.bytes,
          format: DecodedImageFormat.png,
        ),
        originalWidth: decoded.originalWidth,
        originalHeight: decoded.originalHeight,
      );
      job.ocrRunning = false;
      LPrinter.d(
        'perf> comic job=${job.id} ocr end ms=${timer.elapsedMilliseconds} blocks=${blocks.length}',
      );
      job.cancellation.check();
      if (job.owners.isEmpty) {
        _cancelJob(job);
        return;
      }
      if (blocks.isEmpty) {
        _put(
          job.url,
          ThumbTranslationEntry(
            state: ThumbTranslationState.empty,
            blocks: const [],
            originalSize: size,
            retryWithPreferredImage: decoded.usedFallback,
          ),
        );
        _finish(job);
        return;
      }
      // OCR 一结束就显示原文，即便译文仍在排队。
      _put(
        job.url,
        ThumbTranslationEntry(
          state: ThumbTranslationState.running,
          blocks: [
            for (final block in blocks) TranslatedBlockData(block, null),
          ],
          originalSize: size,
        ),
      );
      job.cancellation.check();
      _ready = _PreparedThumbnail(
        job, translator, request.withCancellation(job.cancellation), blocks, size,
      );
      job.recognized.complete();
    } catch (e, st) {
      if (!job.cancellation.isCancelled) {
        if (job.owners.isEmpty) {
          _cancelJob(job);
        } else {
          _fail(job, 'ocr', e, st);
          _finish(job);
        }
      }
    } finally {
      _preparing = null;
      _pump();
    }
  }

  Future<void> _runTranslation(_PreparedThumbnail prepared) async {
    final job = prepared.job;
    final timer = Stopwatch()..start();
    LPrinter.d('perf> comic job=${job.id} translate start');
    try {
      job.cancellation.check();
      final blocks = prepared.blocks;
      var current = [
        for (final block in blocks) TranslatedBlockData(block, null),
      ];
      final result = await prepared.translator.translateBlocks(
        blocks,
        prepared.request,
        onBlockTranslated: (index, text) {
          if (index < 0 || index >= blocks.length) return;
          current = List<TranslatedBlockData>.of(current)
            ..[index] = TranslatedBlockData(blocks[index], text);
          _put(
            job.url,
            ThumbTranslationEntry(
              state: ThumbTranslationState.running,
              blocks: current,
              originalSize: prepared.size,
            ),
          );
        },
      );
      job.cancellation.check();
      _put(
        job.url,
        ThumbTranslationEntry(
          state: ThumbTranslationState.done,
          blocks: [
            for (var i = 0; i < blocks.length; i++)
              TranslatedBlockData(blocks[i], result.translations[i]),
          ],
          originalSize: prepared.size,
        ),
      );
    } catch (e, st) {
      if (!job.cancellation.isCancelled) _fail(job, 'translate', e, st);
    } finally {
      LPrinter.d(
        'perf> comic job=${job.id} translate end ms=${timer.elapsedMilliseconds}',
      );
      _finish(job);
      _translating = null;
      _pump();
    }
  }

  void _fail(_ThumbnailJob job, String phase, Object error, StackTrace stack) {
    LPrinter.i('thumbnail job=${job.id} $phase failed: $error\n$stack');
    _put(
      job.url,
      ThumbTranslationEntry(
        state: ThumbTranslationState.error,
        blocks: const [],
        originalSize: Size.zero,
        error: '$error',
      ),
    );
  }

  void _finish(_ThumbnailJob job, {bool cancelled = false}) {
    if (!identical(_inflight[job.url], job)) return;
    _inflight.remove(job.url);
    if (!job.recognized.isCompleted) job.recognized.complete();
    job.done.complete();
    if (cancelled) job.cancellation.cancel();
    job.prewarmCancellation.cancel();
    notifyListeners();
  }

  /// 滚出视口后释放本页面的过期预取，不影响其他页面。
  void cancelPrefetch(String url, {Object? owner}) {
    final job = _inflight[url];
    if (job == null || job.owners[owner] != true) return;
    _releasePending(job, owner);
  }

  /// 跳页时跳过未开始翻译的旧页；已开始的仍由页面持有，直到完成或退页。
  void cancelPending(String url, {Object? owner}) {
    final job = _inflight[url];
    if (job != null) _releasePending(job, owner);
  }

  void _releasePending(_ThumbnailJob job, Object? owner) {
    if (identical(_translating, job)) return;
    if (job.owners.remove(owner) == null) return;
    if (job.ocrRunning) {
      // 原生 OCR 无法撤回；允许快速滑回时复用这次识别。
      job.suspendedOwners.add(owner);
      return;
    }
    if (job.owners.isEmpty) {
      _cancelJob(job);
      _pump();
    }
  }

  /// 退出页面时释放该页面的排队、预取和正在运行的任务，不清除已完成缓存。
  void cancelOwner(Object owner) {
    for (final job in _inflight.values.toList()) {
      final owned = job.owners.remove(owner) != null;
      final suspended = job.suspendedOwners.remove(owner);
      if ((owned || suspended) && job.owners.isEmpty) _cancelJob(job);
    }
    _pump();
  }

  void _cancelJob(_ThumbnailJob job) {
    if (!identical(_inflight[job.url], job)) return;
    _queue.remove(job.url);
    if (identical(_ready?.job, job)) _ready = null;
    _entries.remove(job.url);
    // 先释放 UI 等待；串行工作槽等已发出的原生调用实际返回才可复用。
    _finish(job, cancelled: true);
  }

  /// 丢弃一张图的缓存（长按按钮「重译」用）。
  void forget(String url) {
    // 还在排队但没开跑：直接从队列摘掉并把等待者放行，避免白跑一次推理。
    final pending = _queue.remove(url);
    _entries.remove(url);
    if (pending != null) {
      _finish(pending);
      return;
    }
    notifyListeners();
  }

  void _put(String url, ThumbTranslationEntry entry) {
    _entries[url] = entry;
    _evictIfNeeded(keep: url);
    notifyListeners();
  }

  /// 超限时按插入顺序淘汰最旧的已完成项（不动进行中的任务）。
  void _evictIfNeeded({required String keep}) {
    if (_entries.length <= _cacheLimit) return;
    final removable = _entries.keys
        .where((k) => k != keep && !_inflight.containsKey(k))
        .toList(growable: false);
    var overflow = _entries.length - _cacheLimit;
    for (final key in removable) {
      if (overflow <= 0) break;
      _entries.remove(key);
      overflow--;
    }
  }
}

class _ThumbnailJob {
  final int id;
  final String url;
  final List<String> cachedFallbackUrls;
  final age = Stopwatch()..start();
  final recognized = Completer<void>();
  final done = Completer<void>();

  final cancellation = TranslationCancellation();
  final prewarmCancellation = TranslationCancellation();
  final owners = <Object?, bool>{};
  final suspendedOwners = <Object?>{};
  bool ocrRunning = false;
  bool get prefetch => owners.values.every((prefetch) => prefetch);

  void addOwner(Object? owner, bool prefetch) {
    suspendedOwners.remove(owner);
    owners[owner] = (owners[owner] ?? true) && prefetch;
  }

  _ThumbnailJob(this.id, this.url, this.cachedFallbackUrls);
}

class _PreparedThumbnail {
  final _ThumbnailJob job;
  final ImageTranslator translator;
  final TranslateRequest request;
  final List<TextBlock> blocks;
  final Size size;

  _PreparedThumbnail(
    this.job,
    this.translator,
    this.request,
    this.blocks,
    this.size,
  );
}

/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful, but WITHOUT ANY
 * WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A
 * PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License along with
 * this program. If not, see <http://www.gnu.org/licenses/>.
 */

/// llama.cpp 端侧推理引擎（实现 translator 包 [LlmGenerationEngine]）。
///
/// 架构：
/// - 权重加载与逐 token 推理都在长驻 **worker isolate** 内同步 FFI 调用
///   （单 token 50-200ms，放主 isolate 会卡 UI）；
/// - 生成循环每 token 之间 `await Future.delayed(Duration.zero)` 让出事件
///   循环，使取消（stop）消息得以插入——这是取消能生效的关键；
/// - token 的 UTF-8 piece 可能跨多字节（中文 BPE 常见），用 chunked
///   UTF-8 解码器增量拼接，不完整序列自动挂起等下一个 piece；
/// - host（LlmEngineHost）保证请求串行，engine 内不做排队。
///
/// 原生侧契约见 android/app/src/main/cpp/llama_shim.cpp。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:translator/translator.dart';

import 'llama_ffi_bindings.dart';

/// piece 输出缓冲（字节）；llama.cpp 常规 BPE piece 远小于此。
const int _kPieceBufBytes = 64;

/// 多序列批量生成的输出缓冲（字节）：上限 8 段 × 每段数百 token 的
/// UTF-8 译文，64KB 富余；native 侧超出返回 -5（调用方回退逐段）。
const int _kMultiOutBytes = 64 * 1024;

class LlamaFfiEngine implements LlmGenerationEngine {
  /// 采样温度；<= 0 为贪心解码（翻译任务要稳定输出，默认贪心）。
  final double temperature;
  final double topP;

  LlamaFfiEngine({this.temperature = 0, this.topP = 0.9});

  LlmEngineState _state = LlmEngineState.unloaded;

  @override
  LlmEngineState get state => _state;

  Completer<void>? _workerExit;
  SendPort? _workerPort;
  StreamSubscription<dynamic>? _workerSub;
  static int _requestId = 0;
  static final _cancelNative = LlamaFfiBindings().cancel;

  static void _cancelRequest(int id) {
    try {
      _cancelNative(id);
    } on ArgumentError {
      // 缺失原生库时由 worker 报告加载失败；没有可运行的任务可取消。
    }
  }
  Completer<void>? _loadCompleter;
  Completer<List<String>>? _multiCompleter;
  StreamController<String>? _activeGen;

  /// 实际生效的上下文容量（load 时记录），报错消息用它而非硬编码数字。
  int _loadedContextSize = 0;

  @override
  Future<void> loadModel(
    String modelPath, {
    required int contextSize,
    int? threads,
    bool flashAttn = false,
    TranslationCancellation? cancellation,
  }) async {
    await _shutdownWorker();
    cancellation?.check();
    final id = ++_requestId;
    _state = LlmEngineState.loading;
    _loadedContextSize = contextSize;
    final loaded = Completer<void>();
    _loadCompleter = loaded;

    final port = ReceivePort();
    final exit = Completer<void>();
    _workerExit = exit;
    _workerSub = port.listen(_onWorkerMessage);
    _pendingLoad = (
      path: modelPath,
      contextSize: contextSize,
      threads: threads ?? 0,
      flashAttn: flashAttn,
      id: id,
    );
    final remove = cancellation?.onCancel(() => _cancelRequest(id));
    try {
      try {
        await Isolate.spawn(
          _workerMain,
          [port.sendPort, temperature, topP],
          onError: port.sendPort,
          onExit: port.sendPort,
          debugName: 'llama.cpp',
        );
      } catch (e) {
        exit.complete();
        _state = LlmEngineState.error;
        throw LlmModelNotReadyException('无法启动推理线程：$e');
      }
      await loaded.future;
    } catch (_) {
      await _shutdownWorker();
      rethrow;
    } finally {
      remove?.call();
    }
    _state = LlmEngineState.ready;
  }

  ({String path, int contextSize, int threads, bool flashAttn, int id})?
      _pendingLoad;

  @override
  Stream<String> generateStream(
    String prompt, {
    required int maxTokens,
    TranslationCancellation? cancellation,
  }) {
    if (cancellation?.isCancelled ?? false) {
      return Stream.error(const TranslationCancelled());
    }
    if (_state != LlmEngineState.ready || _workerPort == null) {
      return Stream.error(
        LlmModelNotReadyException('模型未加载，无法生成'),
      );
    }
    final controller = StreamController<String>();
    final id = ++_requestId;
    void Function()? remove;
    controller.onListen = () {
      _activeGen = controller;
      remove = cancellation?.onCancel(() => _cancelRequest(id));
      _workerPort!.send(['gen', prompt, maxTokens, id]);
    };
    controller.onCancel = () {
      remove?.call();
      if (identical(_activeGen, controller)) _cancelRequest(id);
    };
    return controller.stream;
  }

  /// 批量生成在同一次 FFI 调用内推进；取消经线程安全的原生信号传递。
  @override
  Future<List<String>> generateBatch(
    List<String> prompts, {
    required int maxTokens,
    TranslationCancellation? cancellation,
  }) async {
    if (_state != LlmEngineState.ready || _workerPort == null) {
      throw LlmModelNotReadyException('模型未加载，无法生成');
    }
    cancellation?.check();
    final done = Completer<List<String>>();
    final id = ++_requestId;
    _multiCompleter = done;
    final remove = cancellation?.onCancel(() => _cancelRequest(id));
    try {
      _workerPort!.send(['genMulti', prompts, maxTokens, id]);
      return await done.future;
    } finally {
      remove?.call();
    }
  }

  @override
  Future<void> cleanUp() async {
    await _shutdownWorker();
    _state = LlmEngineState.unloaded;
  }

  // ---- 主 isolate 侧消息处理 ----

  void _onWorkerMessage(dynamic raw) {
    if (raw == null) {
      _workerPort = null;
      _state = LlmEngineState.error;
      _workerExit?.complete();
      if (_loadCompleter != null || _multiCompleter != null || _activeGen != null) {
        _failPending(LlmModelNotReadyException('推理线程意外退出'));
      }
      return;
    }
    final msg = raw as List<Object>;
    switch (msg[0] as String) {
      case 'port':
        _workerPort = msg[1] as SendPort;
        final pending = _pendingLoad;
        _pendingLoad = null;
        if (pending != null) {
          _workerPort!.send([
            'load',
            pending.path,
            pending.contextSize,
            pending.threads,
            pending.flashAttn ? 1 : 0,
            pending.id,
          ]);
        }
        break;
      case 'ready':
        _loadCompleter?.complete();
        _loadCompleter = null;
        break;
      case 'loadfail':
        if (msg[1] == kLlamaCancelled) {
          _loadCompleter?.completeError(const TranslationCancelled());
          _loadCompleter = null;
          _state = LlmEngineState.unloaded;
          break;
        }
        _loadCompleter?.completeError(
          LlmModelNotReadyException(
            '模型加载失败：文件损坏、量化不受支持或内存不足（code=${msg[1]}）',
          ),
        );
        _loadCompleter = null;
        _state = LlmEngineState.error;
        break;
      case 'nolib':
        _loadCompleter?.completeError(
          LlmModelNotReadyException('原生推理库不可用（libllamashim.so 加载失败）'),
        );
        _loadCompleter = null;
        _state = LlmEngineState.error;
        break;
      case 'tok':
        final gen = _activeGen;
        if (gen != null && gen.hasListener) gen.add(msg[1] as String);
        break;
      case 'done':
        _finishGen();
        break;
      case 'multiDone':
        final c = _multiCompleter;
        _multiCompleter = null;
        c?.complete(msg[1] as List<String>);
        break;
      case 'multiErr':
        final c = _multiCompleter;
        _multiCompleter = null;
        c?.completeError(
          msg[1] == kLlamaCancelled
              ? const TranslationCancelled()
              : LlmModelNotReadyException('批量推理失败（native code=${msg[1]}）'),
        );
        break;
      case 'err':
        // 先 addError 再 close：反过来 addError 会落在已关闭的 controller
        // 上抛 "Cannot add event after closing"，错误丢失、上层只见流静默关闭。
        final gen = _activeGen;
        _activeGen = null;
        if (gen != null && !gen.isClosed) {
          gen.addError(_translateGenError(msg[1]));
          gen.close();
        }
        break;
      case 'workerError':
        _failPending(LlmModelNotReadyException('推理线程异常：${msg[1]}'));
        break;
      default:
        // Isolate.spawn 的 onError 使用同一个端口发送 [error, stack]。
        _failPending(LlmModelNotReadyException('推理线程异常：${msg[0]}'));
    }
  }

  void _failPending(Exception error) {
    _state = LlmEngineState.error;
    final load = _loadCompleter;
    final batch = _multiCompleter;
    final gen = _activeGen;
    _loadCompleter = null;
    _multiCompleter = null;
    _activeGen = null;
    load?.completeError(error);
    batch?.completeError(error);
    if (gen != null) {
      if (gen.hasListener) gen.addError(error);
      unawaited(gen.close());
    }
  }

  void _finishGen() {
    final gen = _activeGen;
    _activeGen = null;
    if (gen != null && !gen.isClosed) gen.close();
  }

  Exception _translateGenError(Object code) {
    switch (code) {
      case kLlamaCancelled:
        return const TranslationCancelled();
      case -2:
        // 上下文容量用 load 时记录的真实值：数字写死会误导排障
        // （配置明明是 4096，报错却显示 2048）。
        return LlmModelNotReadyException(
          '提示词超出上下文容量（$_loadedContextSize），请减少同页上下文',
        );
      case -3:
        return LlmModelNotReadyException('推理解码失败（可能内存不足）');
      default:
        return LlmModelNotReadyException('推理失败：$code');
    }
  }

  Future<void> _shutdownWorker() async {
    // 共享 C++ 状态只能在旧 worker 真正退出后交给下一个宿主。
    _workerPort?.send(['free']);
    await _workerExit?.future;
    _workerExit = null;
    await _workerSub?.cancel();
    _workerSub = null;
    _workerPort = null;
    _activeGen = null;
    _loadCompleter = null;
    _multiCompleter = null;
    _pendingLoad = null;
  }
}

// ---- worker isolate（加载 + 推理都在这里，同步 FFI）----

void _workerMain(List<Object> args) {
  final mainPort = args[0] as SendPort;
  final temp = args[1] as double;
  final topP = args[2] as double;
  final port = ReceivePort();
  mainPort.send(['port', port.sendPort]);

  final LlamaFfiBindings bindings;
  try {
    bindings = LlamaFfiBindings();
  } catch (e) {
    mainPort.send(['nolib']);
    port.close();
    return;
  }
  final buf = calloc<Uint8>(_kPieceBufBytes);
  final multiOut = calloc<Uint8>(_kMultiOutBytes);

  port.listen((dynamic raw) {
    try {
      final msg = raw as List<Object>;
      switch (msg[0] as String) {
        case 'load':
          final ok = bindings.load(
            msg[1] as String,
            msg[2] as int,
            temp,
            topP,
            msg[3] as int,
            msg[5] as int,
            flashAttn: (msg[4] as int) != 0,
          );
          mainPort.send(ok == 1 ? ['ready'] : ['loadfail', ok]);
          break;
        case 'gen':
          _runGeneration(
            bindings: bindings,
            buf: buf,
            mainPort: mainPort,
            prompt: msg[1] as String,
            maxTokens: msg[2] as int,
            requestId: msg[3] as int,
          );
          break;
        case 'genMulti':
          // 同步 FFI：整批完成才返回（native 内部并行 decode）。
          // 这里必须自己 catch：外层 catch 发的 'err' 走单序列流分支，
          // 批量调用的 Completer 收不到。
          try {
            final outputs = bindings.generateMulti(
              (msg[1] as List<Object>).cast<String>(),
              msg[2] as int,
              multiOut,
              _kMultiOutBytes,
              msg[3] as int,
            );
            mainPort.send(['multiDone', outputs]);
          } on LlamaMultiGenerateException catch (e) {
            mainPort.send(['multiErr', e.code]);
          } catch (e) {
            mainPort.send(['multiErr', '$e']);
          }
          break;
        case 'free':
          try {
            bindings.freeModel();
          } finally {
            malloc.free(buf);
            malloc.free(multiOut);
            port.close();
          }
          break;
      }
    } catch (e) {
      mainPort.send(['workerError', '$e']);
    }
  });
}

/// 同步生成；主 isolate 通过原生取消标记在 token 边界打断。
void _runGeneration({
  required LlamaFfiBindings bindings,
  required Pointer<Uint8> buf,
  required SendPort mainPort,
  required String prompt,
  required int maxTokens,
  required int requestId,
}) {
  final rc = bindings.start(prompt, requestId);
  if (rc != 0) {
    mainPort.send(['err', rc]);
    return;
  }
  // chunked UTF-8 解码：跨 piece 的多字节序列自动挂起拼装。
  final out = StringBuffer();
  final decoder = const Utf8Decoder(allowMalformed: true);
  final sink = decoder.startChunkedConversion(_StringBufferSink(out));
  var count = 0;
  while (count < maxTokens) {
    final n = bindings.next(buf, _kPieceBufBytes, requestId);
    if (n == 0) break; // EOG：模型认为输出完整
    if (n < 0) {
      sink.close();
      mainPort.send(['err', n]);
      return;
    }
    sink.add(Uint8List.fromList(buf.asTypedList(n)));
    final text = out.toString();
    if (text.isNotEmpty) {
      out.clear();
      mainPort.send(['tok', text]);
    }
    count++;
  }
  sink.close();
  final tail = out.toString();
  if (tail.isNotEmpty) {
    mainPort.send(['tok', tail]);
  }
  mainPort.send(['done']);
}

/// 把 chunked UTF-8 解码器的输出攒进 [buf]（StringBuffer 不是 Sink）。
class _StringBufferSink implements Sink<String> {
  final StringBuffer buf;
  _StringBufferSink(this.buf);

  @override
  void add(String data) => buf.write(data);

  @override
  void close() {}
}

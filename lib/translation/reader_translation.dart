import 'dart:async';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';

import 'translation_service.dart';

/// Binds one translation request to the current chapter or page.
class ReaderTranslation<T> extends ChangeNotifier {
  ReaderTranslation(this.kind, this._translate, {this.available});

  final TranslationKind kind;
  final Future<T> Function(TranslationSettings, CancelToken) _translate;
  final bool Function()? available;
  TranslationSettings settings = const TranslationSettings();
  bool enabled = false;
  bool busy = false;
  T? result;
  String? error;
  bool _disposed = false;
  CancelToken? _token;
  Timer? _debounce;

  Future<void> initialize({bool allowAutomatic = true}) async {
    try {
      final loaded = await TranslationSettings.load();
      if (_disposed) return;
      settings = loaded;
      enabled = allowAutomatic && loaded.automatic(kind);
      reload();
    } catch (_) {
      if (_disposed) return;
      error = '无法读取翻译设置，请在应用设置中检查';
      notifyListeners();
    }
  }

  void toggle() {
    enabled = !enabled;
    reload();
  }

  void reload({Duration delay = Duration.zero}) {
    _invalidate();
    result = null;
    error = null;
    busy = enabled && (available?.call() ?? true);
    if (busy) {
      final token = _token = CancelToken();
      _debounce = Timer(delay, () => _run(token));
    }
    notifyListeners();
  }

  Future<void> _run(CancelToken token) async {
    try {
      final value = await _translate(settings, token);
      if (_token != token) return;
      result = value;
    } catch (failure) {
      if (_token != token) return;
      error = failure is TranslationFailure ? failure.message : '翻译未完成，请稍后重试';
    }
    busy = false;
    notifyListeners();
  }

  void _invalidate() {
    _debounce?.cancel();
    final previous = _token;
    _token = null;
    previous?.cancel();
  }

  @override
  void dispose() {
    _disposed = true;
    _invalidate();
    super.dispose();
  }
}

enum _Action { toggle, retry }

class TranslationMenu<T> extends StatelessWidget {
  const TranslationMenu({super.key, required this.state, this.color});

  final ReaderTranslation<T> state;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final error = state.error;
    final configured = state.settings.configured(state.kind);
    return PopupMenuButton<_Action>(
      tooltip: error ?? (state.busy ? '正在翻译' : '阅读翻译'),
      icon: state.busy
          ? SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: color),
            )
          : Icon(
              error != null ? Icons.error_outline : Icons.translate,
              color: color,
            ),
      itemBuilder: (_) => [
        if (configured)
          PopupMenuItem(
            value: _Action.toggle,
            child: Text(state.enabled ? '查看原文' : '翻译成简体中文'),
          )
        else
          const PopupMenuItem(
            enabled: false,
            child: Text('请先在「设置 → 阅读翻译」填写凭据'),
          ),
        if (error != null)
          PopupMenuItem<_Action>(enabled: false, child: Text(error)),
        if (error != null && configured)
          const PopupMenuItem(value: _Action.retry, child: Text('重试翻译')),
      ],
      onSelected: (action) {
        switch (action) {
          case _Action.toggle:
            state.toggle();
          case _Action.retry:
            state.reload();
        }
      },
    );
  }
}

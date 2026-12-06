import 'dart:async';

import 'package:pixez/er/lprinter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'top_store.g.dart';

/// Tab-switch event bus shared across the hello/ranking pages.
class TopStore {
  final StreamController<String> _streamController =
      StreamController<String>.broadcast();

  Stream<String> get topStream => _streamController.stream;

  void setTop(String name) {
    LPrinter.d(name);
    _streamController.add(name);
  }

  void dispose() {
    _streamController.close();
  }
}

@Riverpod(keepAlive: true)
TopStore topStore(Ref ref) {
  final store = TopStore();
  ref.onDispose(store.dispose);
  return store;
}

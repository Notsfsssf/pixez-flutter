import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'fullscreen_store.g.dart';

@Riverpod(keepAlive: true)
class FullScreenStore extends _$FullScreenStore {
  @override
  bool build() {
    return false;
  }

  void toggle() {
    state = !state;
  }
}

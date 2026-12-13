// The native plugin shows the GTK window during registration. On Wayland this
// can dispatch Dart messages before other plugins have registered (#1467).
abstract final class FlutterAcrylicLinuxStub {
  static void registerWith() {}
}

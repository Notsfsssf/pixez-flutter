import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/messages.g.dart',
    dartPackageName: 'pixez_win32',
    cppHeaderOut: 'windows/messages.g.h',
    cppSourceOut: 'windows/messages.g.cpp',
    cppOptions: CppOptions(namespace: 'pixez_win32'),
  ),
)
enum WindowEffect {
  disabled,
  tabbed,
  mica,
  acrylic,
}

@HostApi()
abstract class Win32Api {
  bool isBuildOrGreater(int build);

  @async
  void migrationAppData();

  void setEffect(WindowEffect effect, bool dark);

  void hideWindowControls();
}

import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/messages.g.dart',
    dartPackageName: 'pixez_weiss',
    kotlinOut: 'android/src/main/kotlin/com/perol/pixez/weiss/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.perol.pixez.weiss'),
    gobjectHeaderOut: 'linux/messages.g.h',
    gobjectSourceOut: 'linux/messages.g.cc',
    gobjectOptions: GObjectOptions(module: 'PixezWeiss'),
    cppHeaderOut: 'windows/messages.g.h',
    cppSourceOut: 'windows/messages.g.cpp',
    cppOptions: CppOptions(namespace: 'pixez_weiss'),
  ),
)
@HostApi()
abstract class WeissApi {
  void start(String port, String config);
  void stop();
  void proxy();
}

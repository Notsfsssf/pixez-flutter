import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/messages.g.dart',
    dartPackageName: 'pixez_gif',
    kotlinOut: 'android/src/main/kotlin/com/perol/pixez/gif/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.perol.pixez.gif'),
    swiftOut: 'ios/pixez_gif/Sources/pixez_gif/Messages.g.swift',
  ),
)
@HostApi()
abstract class GifApi {
  @async
  String? encodeGif(String path, int delay, List<int> frameDelays);
}

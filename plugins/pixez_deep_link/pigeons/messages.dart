import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/messages.g.dart',
    dartPackageName: 'pixez_deep_link',
    kotlinOut:
        'android/src/main/kotlin/com/perol/pixez/deep_link/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.perol.pixez.deep_link'),
    swiftOut: 'darwin/pixez_deep_link/Sources/pixez_deep_link/Messages.g.swift',
  ),
)
@HostApi()
abstract class DeepLinkApi {
  String? getInitialLink();
  String? getLatestLink();
}

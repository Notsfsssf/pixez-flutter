import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/messages.g.dart',
    dartPackageName: 'pixez_secure',
    kotlinOut: 'android/src/main/kotlin/com/perol/pixez/secure/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.perol.pixez.secure'),
  ),
)
@HostApi()
abstract class SecureApi {
  void configSecureWindow(bool enabled);
}

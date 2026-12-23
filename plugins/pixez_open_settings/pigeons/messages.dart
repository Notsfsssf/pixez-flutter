import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/messages.g.dart',
    dartPackageName: 'pixez_open_settings',
    kotlinOut:
        'android/src/main/kotlin/com/perol/pixez/open_settings/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.perol.pixez.open_settings'),
  ),
)
@HostApi()
abstract class OpenSettingsApi {
  void open();
}

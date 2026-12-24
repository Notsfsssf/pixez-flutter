import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/messages.g.dart',
    dartPackageName: 'pixez_custom_tab',
    kotlinOut:
        'android/src/main/kotlin/com/perol/pixez/custom_tab/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.perol.pixez.custom_tab'),
  ),
)
@HostApi()
abstract class CustomTabApi {
  void launch(String url);
}

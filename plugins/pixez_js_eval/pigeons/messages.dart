import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/messages.g.dart',
    dartPackageName: 'pixez_js_eval',
    kotlinOut: 'android/src/main/kotlin/com/perol/pixez/js_eval/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.perol.pixez.js_eval'),
  ),
)
@HostApi()
abstract class JsEvalApi {
  @async
  String? eval(String json, String function, int part, String mime);
}

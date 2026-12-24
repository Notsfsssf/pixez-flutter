import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/messages.g.dart',
    dartPackageName: 'pixez_text_processing',
    kotlinOut:
        'android/src/main/kotlin/com/perol/pixez/text_processing/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.perol.pixez.text_processing'),
  ),
)
@HostApi()
abstract class TextProcessingApi {
  bool canProcessText();
  void processText(String text);
}

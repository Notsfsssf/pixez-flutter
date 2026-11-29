import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/messages.g.dart',
    dartPackageName: 'pixez_saf',
    kotlinOut: 'android/src/main/kotlin/com/perol/pixez/saf/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.perol.pixez.saf'),
  ),
)
@HostApi()
abstract class SafApi {
  @async
  String? createFile(String name, String mimeType);

  @async
  void writeUri(String uri, Uint8List data);

  @async
  Uint8List? openFile(String mimeType);
}

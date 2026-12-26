import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/messages.g.dart',
    dartPackageName: 'pixez_document',
    kotlinOut: 'android/src/main/kotlin/com/perol/pixez/document/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.perol.pixez.document'),
    swiftOut: 'darwin/pixez_document/Sources/pixez_document/Messages.g.swift',
    gobjectHeaderOut: 'linux/messages.g.h',
    gobjectSourceOut: 'linux/messages.g.cc',
    gobjectOptions: GObjectOptions(module: 'PixezDocument'),
    cppHeaderOut: 'windows/messages.g.h',
    cppSourceOut: 'windows/messages.g.cpp',
    cppOptions: CppOptions(namespace: 'pixez_document'),
  ),
)
@HostApi()
abstract class DocumentApi {
  @async
  bool save(Uint8List data, String name, int saveMode, bool clearOld);

  @async
  bool saveFromPath(
    String sourcePath,
    String name,
    int saveMode,
    bool clearOld,
  );

  @async
  bool openSave(Uint8List data, String name);

  bool? permissionStatus();

  @async
  bool? requestPermission();

  @async
  bool exist(String name, int saveMode);

  @async
  int deleteFiles(List<String> names, int saveMode);

  @async
  String? getPath(int saveMode);

  @async
  String? choiceFolder(int saveMode);
}

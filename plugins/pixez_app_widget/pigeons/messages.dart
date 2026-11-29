import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/messages.g.dart',
    dartPackageName: 'pixez_app_widget',
    kotlinOut:
        'android/src/main/kotlin/com/perol/pixez/app_widget/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.perol.pixez.app_widget'),
    swiftOut: 'ios/pixez_app_widget/Sources/pixez_app_widget/Messages.g.swift',
  ),
)
@HostApi()
abstract class AppWidgetApi {
  void setRecommendType(String type);
}

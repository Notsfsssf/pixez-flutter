import Foundation
import Flutter
import WidgetKit

public final class PixezAppWidgetPlugin: NSObject, FlutterPlugin {
    public static func register(with registrar: FlutterPluginRegistrar) {
        AppWidgetApiSetup.setUp(binaryMessenger: registrar.messenger(), api: AppWidgetHandler())
    }
}

private struct AppWidgetHandler: AppWidgetApi {
    func setRecommendType(type: String) {
        UserDefaults(suiteName: "group.pixez")?.set(type, forKey: "widget_illust_type")
        WidgetCenter.shared.reloadAllTimelines()
    }
}

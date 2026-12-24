import Foundation
#if os(iOS)
import Flutter
import UIKit
#elseif os(macOS)
import FlutterMacOS
#endif

public final class PixezDeepLinkPlugin: NSObject, FlutterPlugin {
    public static func register(with registrar: FlutterPluginRegistrar) {
        DeepLinkHandler.register(with: registrar)
    }

    #if os(iOS)
    public static func handleSceneConnection(_ options: UIScene.ConnectionOptions) {
        DeepLinkHandler.shared.handle(connectionOptions: options)
    }
    #endif
}

import Foundation
import Flutter

public final class PixezGifPlugin: NSObject, FlutterPlugin {
    public static func register(with registrar: FlutterPluginRegistrar) {
        GifApiSetup.setUp(binaryMessenger: registrar.messenger(), api: GifHandler())
    }
}

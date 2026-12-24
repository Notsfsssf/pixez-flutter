package com.perol.pixez.app_widget

import io.flutter.embedding.engine.plugins.FlutterPlugin

class PixezAppWidgetPlugin : FlutterPlugin {
    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        AppWidgetApi.setUp(binding.binaryMessenger, AppWidgetHandler(binding.applicationContext))
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        AppWidgetApi.setUp(binding.binaryMessenger, null)
    }
}

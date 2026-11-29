package com.perol.pixez.gif

import io.flutter.embedding.engine.plugins.FlutterPlugin

class PixezGifPlugin : FlutterPlugin {
    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        GifApi.setUp(binding.binaryMessenger, GifHandler(binding.applicationContext))
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        GifApi.setUp(binding.binaryMessenger, null)
    }
}

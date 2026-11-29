package com.perol.pixez.weiss

import io.flutter.embedding.engine.plugins.FlutterPlugin

class PixezWeissPlugin : FlutterPlugin {
    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        WeissApi.setUp(binding.binaryMessenger, Weiss())
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        WeissApi.setUp(binding.binaryMessenger, null)
    }
}

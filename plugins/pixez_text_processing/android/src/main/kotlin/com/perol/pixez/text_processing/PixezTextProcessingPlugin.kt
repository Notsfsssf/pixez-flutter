package com.perol.pixez.text_processing

import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.BinaryMessenger

class PixezTextProcessingPlugin : FlutterPlugin, ActivityAware {
    private lateinit var messenger: BinaryMessenger

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        messenger = binding.binaryMessenger
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) = onDetachedFromActivity()

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        val api = SupporterPlugin(binding.activity)
        TextProcessingApi.setUp(messenger, api)
    }

    override fun onDetachedFromActivity() {
        TextProcessingApi.setUp(messenger, null)
    }

    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)
}

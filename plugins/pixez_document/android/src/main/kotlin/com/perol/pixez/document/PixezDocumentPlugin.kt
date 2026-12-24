package com.perol.pixez.document

import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.BinaryMessenger

class PixezDocumentPlugin : FlutterPlugin, ActivityAware {
    private lateinit var messenger: BinaryMessenger
    private var activityBinding: ActivityPluginBinding? = null
    private var handler: DocumentHandler? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        messenger = binding.binaryMessenger
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) = onDetachedFromActivity()

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        val api = DocumentHandler(binding.activity)
        activityBinding = binding
        binding.addActivityResultListener(api)
        handler = api
        DocumentApi.setUp(messenger, api)
    }

    override fun onDetachedFromActivity() {
        handler?.let { activityBinding?.removeActivityResultListener(it) }
        activityBinding = null
        handler?.cancelSelections()
        handler = null
        DocumentApi.setUp(messenger, null)
    }

    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)
}

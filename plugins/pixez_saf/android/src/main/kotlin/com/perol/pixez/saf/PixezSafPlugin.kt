package com.perol.pixez.saf

import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.BinaryMessenger

class PixezSafPlugin : FlutterPlugin, ActivityAware {
    private lateinit var messenger: BinaryMessenger
    private var activityBinding: ActivityPluginBinding? = null
    private var handler: Safer? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        messenger = binding.binaryMessenger
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) = onDetachedFromActivity()

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        val api = Safer(binding.activity)
        activityBinding = binding
        binding.addActivityResultListener(api)
        handler = api
        SafApi.setUp(messenger, api)
    }

    override fun onDetachedFromActivity() {
        handler?.let { activityBinding?.removeActivityResultListener(it) }
        activityBinding = null
        handler?.cancelSelection()
        handler = null
        SafApi.setUp(messenger, null)
    }

    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)
}

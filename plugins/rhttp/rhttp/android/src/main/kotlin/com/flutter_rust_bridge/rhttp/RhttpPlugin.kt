package com.flutter_rust_bridge.rhttp

import android.content.Context
import io.flutter.embedding.engine.plugins.FlutterPlugin

/** RhttpPlugin */
class RhttpPlugin : FlutterPlugin {
    companion object {
        init {
            System.loadLibrary("rhttp")
        }
    }

    private external fun initAndroid(ctx: Context)

    private external fun deinitAndroid()

    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        initAndroid(flutterPluginBinding.applicationContext)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        deinitAndroid()
    }
}

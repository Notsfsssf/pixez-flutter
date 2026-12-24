package com.perol.pixez.js_eval

import android.annotation.SuppressLint
import android.app.Activity
import android.webkit.WebView
import kotlin.coroutines.resume
import kotlin.coroutines.suspendCoroutine

@SuppressLint("SetJavaScriptEnabled")
internal class JsEvalPlugin(private val activity: Activity) : JsEvalApi {
    private val webview = lazy {
        WebView(activity).also {
            it.settings.javaScriptEnabled = true
        }
    }

    fun dispose() {
        if (webview.isInitialized()) webview.value.destroy()
    }

    override suspend fun eval(json: String, function: String, part: Long, mime: String): String = suspendCoroutine { continuation ->
        val escapedJson = json.replace("\\", "\\\\").replace("'", "\\'")
        val extension = mime.replace(".", "")
        webview.value.evaluateJavascript(
            """
        $function
        javascript:eval(JSON.parse('$escapedJson'), $part, '$extension')
        """.trimIndent()
        ) { value ->
            continuation.resume((value ?: "").trim('"'))
        }
    }
}

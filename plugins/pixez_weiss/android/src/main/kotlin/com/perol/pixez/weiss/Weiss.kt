package com.perol.pixez.weiss

//import androidx.webkit.ProxyConfig
//import androidx.webkit.ProxyController
//import androidx.webkit.WebViewFeature

internal class Weiss : WeissApi {
    var port = "9876"

    override fun start(port: String, config: String) {
        this.port = port
//        try {
//            weiss.Weiss.start(port, config)
//        } catch (e: Throwable) {
//        }
    }

    override fun stop() {
//        try {
//            weiss.Weiss.close()
//        } catch (e: Throwable) {
//        }
    }

    override fun proxy() {
//        if (WebViewFeature.isFeatureSupported(WebViewFeature.PROXY_OVERRIDE)) {
//            val proxyUrl = "127.0.0.1:$port"
//            val proxyConfig: ProxyConfig = ProxyConfig.Builder()
//                    .addProxyRule(proxyUrl)
//                    .addDirect()
//                    .build()
//            ProxyController.getInstance().setProxyOverride(proxyConfig, { command -> command?.run() }, { android.util.Log.w("d", "WebView proxy") })
//        } else {
//        }
    }
}

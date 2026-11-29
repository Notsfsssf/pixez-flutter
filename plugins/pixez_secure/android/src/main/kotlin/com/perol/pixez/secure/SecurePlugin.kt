package com.perol.pixez.secure

import android.app.Activity
import android.os.Build
import android.view.WindowManager.LayoutParams

internal class SecurePlugin(private val activity: Activity) : SecureApi {
    override fun configSecureWindow(enabled: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            activity.setRecentsScreenshotEnabled(!enabled)
        }
        if (enabled) {
            activity.window?.addFlags(LayoutParams.FLAG_SECURE)
        } else {
            activity.window?.clearFlags(LayoutParams.FLAG_SECURE)
        }
    }
}

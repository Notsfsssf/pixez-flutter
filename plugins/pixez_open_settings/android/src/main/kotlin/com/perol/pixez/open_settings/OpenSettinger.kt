package com.perol.pixez.open_settings

import android.app.Activity
import android.content.Intent
import android.os.Build
internal class OpenSettinger(private val activity: Activity) : OpenSettingsApi {
    override fun open() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
        try {
            val intent = Intent().apply {
                action = android.provider.Settings.ACTION_APP_OPEN_BY_DEFAULT_SETTINGS
                addCategory(Intent.CATEGORY_DEFAULT)
                data = android.net.Uri.parse("package:${activity.packageName}")
                addFlags(Intent.FLAG_ACTIVITY_NO_HISTORY)
                addFlags(Intent.FLAG_ACTIVITY_EXCLUDE_FROM_RECENTS)
            }
            activity.startActivity(intent)
        } catch (_: Throwable) {
        }
    }
}

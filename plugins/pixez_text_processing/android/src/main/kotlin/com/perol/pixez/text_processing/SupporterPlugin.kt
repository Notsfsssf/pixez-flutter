package com.perol.pixez.text_processing

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build

internal class SupporterPlugin(private val activity: Activity) : TextProcessingApi {
    override fun canProcessText(): Boolean {
        val intent = Intent(Intent.ACTION_PROCESS_TEXT).setType("text/plain")
        return try {
            val packageManager = activity.packageManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                val flags = PackageManager.ResolveInfoFlags.of(PackageManager.MATCH_DEFAULT_ONLY.toLong())
                packageManager.queryIntentActivities(intent, flags).isNotEmpty()
            } else {
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) intent.action = Intent.ACTION_SEND
                packageManager.queryIntentActivities(intent, 0).isNotEmpty()
            }
        } catch (_: Throwable) {
            false
        }
    }

    override fun processText(text: String) {
        val intent = Intent().setType("text/plain")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            intent.action = Intent.ACTION_PROCESS_TEXT
            intent.putExtra(Intent.EXTRA_PROCESS_TEXT, text)
        } else {
            intent.action = Intent.ACTION_SEND
            intent.putExtra(Intent.EXTRA_TEXT, text)
        }
        try {
            activity.startActivity(intent)
        } catch (_: Throwable) {
        }
    }
}

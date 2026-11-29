package com.perol.pixez.custom_tab

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.browser.customtabs.CustomTabsIntent


internal class CustomTab(private val context: Context) : CustomTabApi {
    override fun launch(url: String) = context.launchUrl(url)

    private fun Context.launchUrl(url: String) {
        try {
            val customTabsIntent = CustomTabsIntent.Builder();
            customTabsIntent.build().launchUrl(this, Uri.parse(url));
        } catch (e: Throwable) {
            val uri = Uri.parse(url)
            val intent = Intent(Intent.ACTION_VIEW, uri)
            startActivity(intent)
        }
    }
}

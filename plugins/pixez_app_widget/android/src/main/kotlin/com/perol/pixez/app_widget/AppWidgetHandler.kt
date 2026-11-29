package com.perol.pixez.app_widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.os.Build

internal class AppWidgetHandler(private val applicationContext: Context) : AppWidgetApi {
    private val sharedPreferences = applicationContext.getSharedPreferences(
        "FlutterSharedPreferences", Context.MODE_PRIVATE
    )

    override fun setRecommendType(type: String) {
        sharedPreferences.edit().putString("flutter.widget_illust_type", type).apply()
        refreshAppWidgets()
    }

    private fun refreshAppWidgets() {
        val appWidgetManager = AppWidgetManager.getInstance(applicationContext)
        val providers = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            appWidgetManager.getInstalledProvidersForPackage(applicationContext.packageName, null)
        } else {
            appWidgetManager.installedProviders.filter { it.provider.packageName == applicationContext.packageName }
        }
        providers.forEach { provider ->
            val componentName = provider.provider
            val widgetIds = appWidgetManager.getAppWidgetIds(componentName)
            if (widgetIds.isNotEmpty()) {
                applicationContext.sendBroadcast(Intent(AppWidgetManager.ACTION_APPWIDGET_UPDATE).apply {
                    component = componentName
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, widgetIds)
                })
            }
        }
    }
}

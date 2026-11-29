package com.perol.pixez.saf

import android.app.Activity
import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.PluginRegistry.ActivityResultListener
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

class Safer(private val activity: Activity) : SafApi, ActivityResultListener {
    private companion object {
        const val CREATE_FILE_CODE = 1111
        const val OPEN_FILE_CODE = 2222
    }

    private class Selection(val requestCode: Int, val result: CompletableDeferred<Uri?>)

    private var pendingSelection: Selection? = null

    override suspend fun createFile(name: String, mimeType: String): String? {
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = mimeType
            putExtra(Intent.EXTRA_TITLE, name)
        }
        return select(intent, CREATE_FILE_CODE)?.toString()
    }

    override suspend fun writeUri(uri: String, data: ByteArray) = withContext(Dispatchers.IO) {
        val stream = activity.contentResolver.openOutputStream(Uri.parse(uri), "wt")
            ?: throw FlutterError("WRITE_FAILED", "Unable to open the selected file")
        stream.use { it.write(data) }
    }

    override suspend fun openFile(mimeType: String): ByteArray? {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = mimeType
        }
        val uri = select(intent, OPEN_FILE_CODE) ?: return null
        return withContext(Dispatchers.IO) {
            activity.contentResolver.openInputStream(uri)?.use { it.readBytes() }
                ?: throw FlutterError("READ_FAILED", "Unable to open the selected file")
        }
    }

    private suspend fun select(intent: Intent, requestCode: Int): Uri? {
        if (pendingSelection != null) throw FlutterError("PICKER_BUSY", "File picker is already open")
        val selection = Selection(requestCode, CompletableDeferred())
        pendingSelection = selection
        try {
            activity.startActivityForResult(intent, requestCode)
            return selection.result.await()
        } finally {
            pendingSelection = null
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        val selection = pendingSelection ?: return false
        if (selection.requestCode != requestCode) return false
        selection.result.complete(if (resultCode == Activity.RESULT_OK) data?.data else null)
        return true
    }

    fun cancelSelection() {
        pendingSelection?.result?.complete(null)
    }
}

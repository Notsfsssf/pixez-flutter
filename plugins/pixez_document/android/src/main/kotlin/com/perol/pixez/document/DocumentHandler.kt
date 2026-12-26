/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful, but WITHOUT ANY
 * WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 * FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License along with
 * this program. If not, see <http://www.gnu.org/licenses/>.
 *
 */

package com.perol.pixez.document

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.DocumentsContract
import android.webkit.MimeTypeMap
import android.widget.Toast
import androidx.core.content.ContextCompat
import androidx.documentfile.provider.DocumentFile
import io.flutter.Log
import io.flutter.plugin.common.PluginRegistry.ActivityResultListener
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File

internal class DocumentHandler(private val activity: Activity) :
    DocumentApi, ActivityResultListener {
    private val OPEN_DOCUMENT_TREE_CODE = 190
    private var pendingFolder: CompletableDeferred<String?>? = null
    private var folderPickerOpen = false
    private val applicationContext = activity.applicationContext
    private val contentResolver = applicationContext.contentResolver
    private val sharedPreferences = applicationContext.getSharedPreferences(
        "FlutterSharedPreferences", Context.MODE_PRIVATE
    )
    private var helplessPath = sharedPreferences.getString("flutter.store_path", null)
    private val isGooglePlay = applicationContext.packageManager.getApplicationInfo(
        applicationContext.packageName, PackageManager.GET_META_DATA
    ).metaData?.getBoolean("com.perol.pixez.platform.IS_GOOGLEPLAY") == true

    private val savingPools = mutableSetOf<String>()

    // Saves run concurrently on Dispatchers.IO; finding or creating a SAF
    // folder must not interleave, or the provider creates "name (1)" copies.
    private val safFolderLock = Any()

    fun cancelSelections() {
        pendingFolder?.complete(null)
    }

    override fun permissionStatus(): Boolean {
        if (Build.VERSION.SDK_INT < 33 || isGooglePlay) return true
        return ContextCompat.checkSelfPermission(activity, Manifest.permission.READ_MEDIA_IMAGES) ==
            PackageManager.PERMISSION_GRANTED
    }

    override suspend fun requestPermission(): Boolean = true

    override suspend fun save(data: ByteArray, name: String, saveMode: Long, clearOld: Boolean): Boolean =
        saveDocument(name, saveMode, clearOld, { data }) { target ->
            target.writeBytesOrDelete(data)
            if (clearOld && name.contains("_p0")) {
                File(storageDirectory(), name.replace("_p0", "")).delete()
            }
        }

    override suspend fun saveFromPath(sourcePath: String, name: String, saveMode: Long, clearOld: Boolean): Boolean {
        val source = File(sourcePath)
        val saved = saveDocument(name, saveMode, clearOld, source::readBytes) { target ->
            try {
                source.copyTo(target, overwrite = true)
            } catch (error: Throwable) {
                target.delete()
                throw error
            }
        }
        if (saved) withContext(Dispatchers.IO) { source.delete() }
        return saved
    }

    private fun storageDirectory(): String = helplessPath ?: sharedPreferences.getString(
        "flutter.store_path", "/storage/emulated/0/Pictures/pixez"
    ) ?: "/storage/emulated/0/Pictures/pixez"

    private suspend fun saveDocument(
        name: String,
        saveMode: Long,
        clearOld: Boolean,
        readData: () -> ByteArray,
        writeFile: (File) -> Unit,
    ): Boolean {
        if (!savingPools.add(name)) return false
        return try {
            withContext(Dispatchers.IO) {
                val path = when (saveMode) {
                    0L -> applicationContext.save(readData(), name) ?: return@withContext false
                    1L -> {
                        val uri = writeFileUri(name, clearOld) ?: return@withContext false
                        wr(readData(), uri)
                        return@withContext true
                    }
                    2L -> {
                        val target = File(storageDirectory(), name)
                        target.parentFile?.mkdirs()
                        writeFile(target)
                        target.path
                    }
                    else -> return@withContext false
                }
                MediaScannerConnection.scanFile(
                    applicationContext,
                    arrayOf(path),
                    arrayOf(MimeTypeMap.getSingleton().getMimeTypeFromExtension(File(path).extension)),
                    null,
                )
                true
            }
        } catch (error: Exception) {
            Log.d("Save", "${error.message}")
            false
        } finally {
            savingPools.remove(name)
        }
    }

    override suspend fun openSave(data: ByteArray, name: String): Boolean = false

    override suspend fun exist(name: String, saveMode: Long): Boolean = withContext(Dispatchers.IO) {
        runCatching { isFileExist(name, saveMode) }.getOrDefault(false)
    }

    override suspend fun deleteFiles(names: List<String>, saveMode: Long): Long =
        withContext(Dispatchers.IO) {
            names.count { runCatching { deleteFile(it, saveMode) }.getOrDefault(false) }.toLong()
        }

    private fun deleteFile(name: String, saveMode: Long): Boolean {
        if (name.split("/").any { it.isEmpty() || it == "." || it == ".." }) return false
        val directory = when (saveMode) {
            0L -> File(
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES),
                "pixez"
            )
            1L -> return deleteTreeFile(name)
            2L -> File(storageDirectory())
            else -> return false
        }
        val target = File(directory, name)
        if (!target.isFile || !target.delete()) return false
        MediaScannerConnection.scanFile(applicationContext, arrayOf(target.path), null, null)
        return true
    }

    private fun deleteTreeFile(name: String): Boolean {
        val treeUri = contentResolver.persistedUriPermissions
            .firstOrNull { it.isReadPermission && it.isWritePermission }?.uri ?: return false
        val fileId = splicingUrl(DocumentsContract.getTreeDocumentId(treeUri), name)
        val fileUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, fileId)
        val file = DocumentFile.fromSingleUri(applicationContext, fileUri) ?: return false
        return file.isFile && file.delete()
    }

    override suspend fun getPath(saveMode: Long): String? = withContext(Dispatchers.IO) {
        storagePath(saveMode)
    }

    override suspend fun choiceFolder(saveMode: Long): String? {
        if (saveMode != 1L) return getPath(saveMode)
        if (pendingFolder != null) throw FlutterError("PICKER_BUSY", "Folder picker is already open")
        val selection = CompletableDeferred<String?>()
        pendingFolder = selection
        return try {
            showFolderPicker()
            selection.await()
        } finally {
            pendingFolder = null
        }
    }

    override fun onActivityResult(
        requestCode: Int, resultCode: Int,
        data: Intent?
    ): Boolean {
        if (requestCode != OPEN_DOCUMENT_TREE_CODE) {
            return false
        }
        folderPickerOpen = false
        val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
        if (uri == null) {
            Toast.makeText(
                applicationContext,
                activity.getString(R.string.failure_to_obtain_authorization_may_cause_some_functions_to_fail_or_crash),
                Toast.LENGTH_SHORT
            ).show()
            pendingFolder?.complete(null)
            return true
        }
        try {
            if (uri.toString().lowercase().contains("download")) {
                Toast.makeText(
                    applicationContext,
                    activity.getString(R.string.do_not_choice_download_folder_message),
                    Toast.LENGTH_LONG
                ).show()
                showFolderPicker(needHint = false)
                return true
            }
            val takeFlags = Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
            contentResolver.takePersistableUriPermission(uri, takeFlags)
            for (permission in contentResolver.persistedUriPermissions) {
                if (permission.isReadPermission && permission.isWritePermission && permission.uri != uri) {
                    contentResolver.releasePersistableUriPermission(permission.uri, takeFlags)
                }
            }
            pendingFolder?.complete(uri.toString())
        } catch (error: Exception) {
            Log.d("Save", "${error.message}")
            pendingFolder?.completeExceptionally(error)
        }
        return true
    }

    private fun storagePath(saveMode: Long): String? {
        if (saveMode == 0L) {
            return "Pictures/PixEz"
        }
        if (saveMode == 2L) {
            helplessPath = sharedPreferences.getString("flutter.store_path", "")
            return helplessPath
        }
        val list =
            contentResolver.persistedUriPermissions.takeWhile { it.isReadPermission && it.isWritePermission }
        if (list.isEmpty()) {
            return null
        }
        return list.first().uri.toString()
    }

    private fun splicingUrl(parentUri: String, fileName: String) = if (parentUri.endsWith(":")) {
        parentUri + fileName
    } else {
        "$parentUri/$fileName"
    }

    private fun showFolderPicker(needHint: Boolean = true) {
        if (folderPickerOpen) return
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            flags = Intent.FLAG_GRANT_READ_URI_PERMISSION
        }
        if (needHint)
            Toast.makeText(
                activity,
                activity.getString(R.string.choose_a_suitable_image_storage_directory),
                Toast.LENGTH_SHORT
            ).show()
        activity.startActivityForResult(intent, OPEN_DOCUMENT_TREE_CODE)
        folderPickerOpen = true
    }

    private fun isFileExist(name: String, saveMode: Long): Boolean {
        when (saveMode) {
            0L -> {
                return applicationContext.exist(name)
            }

            2L -> {
                return File(storageDirectory(), name).exists()
            }

            else -> {
                val treeDocument = DocumentFile.fromTreeUri(
                    applicationContext,
                    contentResolver.persistedUriPermissions.takeWhile { it.isReadPermission && it.isWritePermission }
                        .first().uri
                )!!
                if (name.contains("/")) {
                    val names = name.split("/")
                    if (names.size >= 2) {
                        val treeId = DocumentsContract.getTreeDocumentId(treeDocument.uri)
                        val folderName = names.first()
                        val fName = names.last()
                        val dirId = splicingUrl(treeId, folderName)
                        val dirUri =
                            DocumentsContract.buildDocumentUriUsingTree(treeDocument.uri, dirId)
                        val dirDocument = DocumentFile.fromSingleUri(applicationContext, dirUri)
                        return if (dirDocument == null || !dirDocument.exists()) {
                            false
                        } else if (dirDocument.isFile) {
                            dirDocument.delete()
                            false
                        } else {
                            val fileId = splicingUrl(dirId, fName)
                            val fileUri =
                                DocumentsContract.buildDocumentUriUsingTree(
                                    treeDocument.uri,
                                    fileId
                                )
                            val targetFile = DocumentFile.fromSingleUri(applicationContext, fileUri)
                            targetFile != null && targetFile.exists()
                        }
                    } else {
                        return false
                    }
                }
                val treeId = DocumentsContract.getTreeDocumentId(treeDocument.uri)
                val fileId = splicingUrl(treeId, name)
                val fileUri = DocumentsContract.buildDocumentUriUsingTree(treeDocument.uri, fileId)
                val targetFile = DocumentFile.fromSingleUri(applicationContext, fileUri)
                return targetFile != null && targetFile.exists()
            }
        }
    }

    private suspend fun writeFileUri(fileName: String, clearOld: Boolean): Uri? {
        val mimeType = if (fileName.endsWith("jpg", ignoreCase = true) || fileName.endsWith(
                "jpeg",
                ignoreCase = true
            )
        ) {
            "image/jpg"
        } else {
            if (fileName.endsWith("png")) {
                "image/png"
            } else {
                "image/gif"
            }
        }
        val permissions =
            contentResolver.persistedUriPermissions.takeWhile { it.isReadPermission && it.isWritePermission }
        if (permissions.isEmpty()) {
            withContext(Dispatchers.Main) { showFolderPicker() }
            return null
        }
        val parentUri =
            permissions
                .first().uri
        val treeDocument = DocumentFile.fromTreeUri(applicationContext, parentUri)!!
        val treeId = DocumentsContract.getTreeDocumentId(treeDocument.uri)

        if (fileName.contains("/")) {
            val names = fileName.split("/")
            if (names.size >= 2) {
                try {
                    var folderDocument: DocumentFile? = treeDocument
                    val fName = names.last()
                    val list = names.subList(0, names.size - 1)
                    synchronized(safFolderLock) {
                        for (name in list) {
                            folderDocument = folderDocument!!.findFile(name)
                                ?: folderDocument!!.createDirectory(name)!!
                        }
                    }
                    return folderDocument?.createFile(mimeType, fName)?.uri
                } catch (e: Throwable) {
                    return null
                }
            }
        }
        if (clearOld && fileName.contains("_p0"))
            treeDocument.findFile(fileName.replace("_p0", ""))
        val fileId = splicingUrl(treeId, fileName)
        val fileUri = DocumentsContract.buildDocumentUriUsingTree(treeDocument.uri, fileId)
        val targetFile = DocumentFile.fromSingleUri(applicationContext, fileUri)
        if (targetFile != null) {
            if (targetFile.exists()) {
                targetFile.delete()
            }
        }
        return treeDocument.createFile(mimeType, fileName)?.uri
    }

    private fun wr(data: ByteArray, uri: Uri) {
        try {
            contentResolver.openOutputStream(uri, "w")?.use {
                it.write(data)
            }
        } catch (e: Throwable) {
            // Don't leave an empty document behind, e.g. when out of space.
            try {
                DocumentsContract.deleteDocument(contentResolver, uri)
            } catch (_: Throwable) {
            }
            throw e
        }
    }
}

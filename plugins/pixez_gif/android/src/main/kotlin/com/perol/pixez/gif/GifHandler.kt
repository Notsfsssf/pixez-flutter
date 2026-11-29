package com.perol.pixez.gif

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import com.waynejo.androidndkgif.GifEncoder
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File

internal class GifHandler(private val applicationContext: Context) : GifApi {
    override suspend fun encodeGif(path: String, delay: Long, frameDelays: List<Long>): String =
        withContext(Dispatchers.IO) {
            encodeGif(path, delay.toInt(), frameDelays.map(Long::toInt))
                ?: throw FlutterError("ENCODE_FAILED", "GIF encoding failed")
        }

    private fun encodeGif(path: String, delay: Int, delayArray: List<Int>): String? {
        val file = File(path)
        val tempFile = File.createTempFile("encode_", ".gif", applicationContext.cacheDir)
        try {
            val listFiles = file.listFiles()
            if (listFiles == null || listFiles.isEmpty()) {
                throw RuntimeException("unzip files not found")
            }
            val arrayFile = mutableListOf<File>()
            for (i in listFiles) {
                val ext = i.extension.lowercase()
                if (ext == "jpg" || ext == "jpeg" || ext == "png") {
                    arrayFile.add(i)
                }
            }
            arrayFile.sortWith { o1, o2 -> o1.name.compareTo(o2.name) }
            val bitmap: Bitmap = BitmapFactory.decodeFile(arrayFile.first().path)
            val encoder = GifEncoder()
            encoder.init(
                bitmap.width,
                bitmap.height,
                tempFile.path,
                GifEncoder.EncodingType.ENCODING_TYPE_STABLE_HIGH_MEMORY
            )
            for (i in arrayFile.indices) {
                val trueDelay = if (i < delayArray.size) {
                    delayArray[i]
                } else {
                    delay
                }
                if (i != 0) {
                    val bmp = BitmapFactory.decodeFile(arrayFile[i].path)
                    encoder.encodeFrame(bmp, trueDelay)
                    bmp.recycle()
                } else encoder.encodeFrame(bitmap, trueDelay)
            }
            encoder.close()
            bitmap.recycle()
            return tempFile.absolutePath
        } catch (e: Throwable) {
            e.printStackTrace()
            tempFile.delete()
            return null
        }
    }
}

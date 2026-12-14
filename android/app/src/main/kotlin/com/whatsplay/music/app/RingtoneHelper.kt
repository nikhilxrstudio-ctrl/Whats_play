package com.whatsplay.music.app

import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer

object RingtoneHelper {
    fun canWriteSettings(context: Context): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Settings.System.canWrite(context)
        } else {
            true
        }
    }

    fun openWriteSettings(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val intent = Intent(
                Settings.ACTION_MANAGE_WRITE_SETTINGS,
                Uri.parse("package:${context.packageName}"),
            ).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
        }
    }

    fun trimAndSetRingtone(
        context: Context,
        sourcePath: String,
        title: String,
        startMs: Long,
        endMs: Long,
    ): String {
        if (!canWriteSettings(context)) {
            return "PERMISSION_REQUIRED"
        }
        val srcFile = File(sourcePath)
        if (!srcFile.exists()) {
            return "SOURCE_NOT_FOUND"
        }

        val safeTitle = title.replace(Regex("[^a-zA-Z0-9 _-]"), "").trim().ifEmpty { "WhatsPlay_Ringtone" }
        val extractor = MediaExtractor()
        return try {
            extractor.setDataSource(srcFile.absolutePath)
            var audioTrackIndex = -1
            var audioFormat: MediaFormat? = null
            for (i in 0 until extractor.trackCount) {
                val format = extractor.getTrackFormat(i)
                val mime = format.getString(MediaFormat.KEY_MIME) ?: ""
                if (mime.startsWith("audio/")) {
                    audioTrackIndex = i
                    audioFormat = format
                    break
                }
            }
            if (audioTrackIndex == -1 || audioFormat == null) {
                return "NO_AUDIO_TRACK"
            }

            extractor.selectTrack(audioTrackIndex)
            val mime = audioFormat.getString(MediaFormat.KEY_MIME) ?: ""
            val isMp3 = mime.equals("audio/mpeg", ignoreCase = true)
            val ext = if (isMp3) "mp3" else "m4a"
            val outMime = if (isMp3) "audio/mpeg" else "audio/mp4"

            val tempOut = File(context.cacheDir, "ringtone_${System.currentTimeMillis()}.$ext")
            val startUs = (startMs.coerceAtLeast(0L)) * 1000L
            val endUs = (endMs.coerceAtLeast(startMs + 1000L)) * 1000L
            extractor.seekTo(startUs, MediaExtractor.SEEK_TO_CLOSEST_SYNC)

            if (isMp3) {
                // Direct frame slice for MP3
                val buffer = ByteBuffer.allocate(256 * 1024)
                FileOutputStream(tempOut).use { fos ->
                    val chunk = ByteArray(256 * 1024)
                    while (true) {
                        val sampleSize = extractor.readSampleData(buffer, 0)
                        if (sampleSize < 0) break
                        val sampleTime = extractor.sampleTime
                        if (sampleTime > endUs) break
                        if (sampleTime >= startUs) {
                            buffer.position(0)
                            buffer.get(chunk, 0, sampleSize)
                            fos.write(chunk, 0, sampleSize)
                        }
                        extractor.advance()
                    }
                }
            } else {
                // MediaMuxer container trim for AAC / MP4 / M4A
                val muxer = MediaMuxer(tempOut.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
                val muxTrack = muxer.addTrack(audioFormat)
                muxer.start()

                val buffer = ByteBuffer.allocate(256 * 1024)
                val bufferInfo = MediaCodec.BufferInfo()
                while (true) {
                    val sampleSize = extractor.readSampleData(buffer, 0)
                    if (sampleSize < 0) break
                    val sampleTime = extractor.sampleTime
                    if (sampleTime > endUs) break
                    if (sampleTime >= startUs) {
                        bufferInfo.offset = 0
                        bufferInfo.size = sampleSize
                        bufferInfo.presentationTimeUs = sampleTime - startUs
                        bufferInfo.flags = extractor.sampleFlags
                        muxer.writeSampleData(muxTrack, buffer, bufferInfo)
                    }
                    extractor.advance()
                }
                muxer.stop()
                muxer.release()
            }

            if (!tempOut.exists() || tempOut.length() == 0L) {
                return "TRIM_EMPTY"
            }

            val fileName = "${safeTitle}_Ringtone_${System.currentTimeMillis()}.$ext"
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                put(MediaStore.MediaColumns.TITLE, "$safeTitle (WhatsPlay)")
                put(MediaStore.MediaColumns.MIME_TYPE, outMime)
                put(MediaStore.Audio.Media.IS_RINGTONE, true)
                put(MediaStore.Audio.Media.IS_NOTIFICATION, false)
                put(MediaStore.Audio.Media.IS_ALARM, false)
                put(MediaStore.Audio.Media.IS_MUSIC, false)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_RINGTONES)
                    put(MediaStore.MediaColumns.IS_PENDING, 1)
                }
            }

            val resolver = context.contentResolver
            val uri = resolver.insert(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, values)
                ?: return "MEDIASTORE_INSERT_FAILED"

            resolver.openOutputStream(uri)?.use { out ->
                tempOut.inputStream().use { input ->
                    input.copyTo(out)
                }
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val done = ContentValues().apply {
                    put(MediaStore.MediaColumns.IS_PENDING, 0)
                }
                resolver.update(uri, done, null, null)
            }

            RingtoneManager.setActualDefaultRingtoneUri(
                context,
                RingtoneManager.TYPE_RINGTONE,
                uri,
            )
            tempOut.delete()
            "OK"
        } catch (e: Exception) {
            "ERROR:${e.message ?: "unknown"}"
        } finally {
            try {
                extractor.release()
            } catch (_: Exception) {
            }
        }
    }
}

package com.whatsplay.music.app

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaRecorder
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : AudioServiceActivity() {
    companion object {
        private const val DEVICE_ACTIONS_CHANNEL = "com.whatsplay.music.app/device_actions"
        private const val DOWNLOAD_PERMISSION_REQUEST_CODE = 4201
        private const val MIC_PERMISSION_REQUEST_CODE = 4202
        private const val PREFS_NAME = "whatsplay_permissions"
        private const val KEY_DOWNLOAD_PERMISSION_ASKED = "download_permission_asked"
        private const val KEY_MIC_PERMISSION_ASKED = "mic_permission_asked"
    }

    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingMicPermissionResult: MethodChannel.Result? = null
    private var activeRecorder: MediaRecorder? = null
    private var stopRecorderRunnable: Runnable? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DEVICE_ACTIONS_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getAppInfo" -> {
                    result.success(readInstalledAppInfo())
                }

                "getUpdatesDirectory" -> {
                    val dir = File(cacheDir, "updates").apply { mkdirs() }
                    result.success(dir.absolutePath)
                }

                "installApk" -> {
                    val filePath = call.argument<String>("filePath").orEmpty().trim()
                    result.success(installDownloadedApk(filePath))
                }

                "checkDownloadPermission" -> {
                    result.success(checkDownloadPermissionStatus())
                }

                "requestDownloadPermission" -> {
                    if (pendingPermissionResult != null) {
                        result.error("ALREADY_REQUESTING", "Permission request already in progress", null)
                    } else {
                        val permission = requiredDownloadPermission()
                        if (ContextCompat.checkSelfPermission(this, permission) == PackageManager.PERMISSION_GRANTED) {
                            result.success("granted")
                        } else {
                            pendingPermissionResult = result
                            getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                                .edit()
                                .putBoolean(KEY_DOWNLOAD_PERMISSION_ASKED, true)
                                .apply()
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(permission),
                                DOWNLOAD_PERMISSION_REQUEST_CODE,
                            )
                        }
                    }
                }

                "openAppSettings" -> {
                    val settingsIntent = Intent(
                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.parse("package:$packageName"),
                    )
                    result.success(tryStartActivity(settingsIntent))
                }

                "checkMicPermission" -> {
                    result.success(checkMicPermissionStatus())
                }

                "requestMicPermission" -> {
                    if (pendingMicPermissionResult != null) {
                        result.error("ALREADY_REQUESTING", "Mic permission request already in progress", null)
                    } else if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
                        result.success("granted")
                    } else {
                        pendingMicPermissionResult = result
                        getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                            .edit()
                            .putBoolean(KEY_MIC_PERMISSION_ASKED, true)
                            .apply()
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(Manifest.permission.RECORD_AUDIO),
                            MIC_PERMISSION_REQUEST_CODE,
                        )
                    }
                }

                "recordAudioSnippet" -> {
                    val durationMs = (call.argument<Int>("durationMs") ?: 6000).coerceIn(2000, 12000)
                    recordAudioSnippet(durationMs, result)
                }

                "cancelAudioRecording" -> {
                    stopAndReleaseRecorder()
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun readInstalledAppInfo(): Map<String, Any> {
        return try {
            val packageInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.getPackageInfo(
                    packageName,
                    PackageManager.PackageInfoFlags.of(0),
                )
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(packageName, 0)
            }
            val versionName = packageInfo.versionName ?: "1.0.0"
            val buildNumber = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                packageInfo.longVersionCode.toInt()
            } else {
                @Suppress("DEPRECATION")
                packageInfo.versionCode
            }
            mapOf(
                "versionName" to versionName,
                "buildNumber" to buildNumber,
            )
        } catch (_: Exception) {
            emptyMap()
        }
    }

    private fun installDownloadedApk(filePath: String): String {
        if (filePath.isEmpty()) {
            return "FAILED"
        }
        val apkFile = File(filePath)
        if (!apkFile.exists() || !apkFile.isFile) {
            return "FAILED"
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            !packageManager.canRequestPackageInstalls()
        ) {
            val permissionIntent = Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:$packageName"),
            ).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            tryStartActivity(permissionIntent)
            return "PERMISSION_REQUIRED"
        }

        return try {
            val contentUri = FileProvider.getUriForFile(
                this,
                "$packageName.fileprovider",
                apkFile,
            )
            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(contentUri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            if (tryStartActivity(installIntent)) {
                "LAUNCHED"
            } else {
                "FAILED"
            }
        } catch (_: Exception) {
            "FAILED"
        }
    }

    private fun requiredDownloadPermission(): String {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Manifest.permission.READ_MEDIA_AUDIO
        } else {
            Manifest.permission.READ_EXTERNAL_STORAGE
        }
    }

    private fun checkDownloadPermissionStatus(): String {
        val permission = requiredDownloadPermission()
        if (ContextCompat.checkSelfPermission(this, permission) == PackageManager.PERMISSION_GRANTED) {
            return "granted"
        }
        val askedBefore = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getBoolean(KEY_DOWNLOAD_PERMISSION_ASKED, false)
        val showRationale = ActivityCompat.shouldShowRequestPermissionRationale(this, permission)
        return if (askedBefore && !showRationale) "permanentlyDenied" else "denied"
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (requestCode == DOWNLOAD_PERMISSION_REQUEST_CODE) {
            val pending = pendingPermissionResult
            pendingPermissionResult = null
            if (pending != null) {
                val granted = grantResults.isNotEmpty() &&
                    grantResults[0] == PackageManager.PERMISSION_GRANTED
                if (granted) {
                    pending.success("granted")
                } else {
                    val permission = requiredDownloadPermission()
                    val showRationale = ActivityCompat.shouldShowRequestPermissionRationale(this, permission)
                    pending.success(if (showRationale) "denied" else "permanentlyDenied")
                }
            }
            return
        }
        if (requestCode == MIC_PERMISSION_REQUEST_CODE) {
            val pending = pendingMicPermissionResult
            pendingMicPermissionResult = null
            if (pending != null) {
                val granted = grantResults.isNotEmpty() &&
                    grantResults[0] == PackageManager.PERMISSION_GRANTED
                if (granted) {
                    pending.success("granted")
                } else {
                    val showRationale = ActivityCompat.shouldShowRequestPermissionRationale(
                        this,
                        Manifest.permission.RECORD_AUDIO,
                    )
                    pending.success(if (showRationale) "denied" else "permanentlyDenied")
                }
            }
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    private fun checkMicPermissionStatus(): String {
        val permission = Manifest.permission.RECORD_AUDIO
        if (ContextCompat.checkSelfPermission(this, permission) == PackageManager.PERMISSION_GRANTED) {
            return "granted"
        }
        val askedBefore = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getBoolean(KEY_MIC_PERMISSION_ASKED, false)
        val showRationale = ActivityCompat.shouldShowRequestPermissionRationale(this, permission)
        return if (askedBefore && !showRationale) "permanentlyDenied" else "denied"
    }

    private fun recordAudioSnippet(durationMs: Int, result: MethodChannel.Result) {
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            result.error("PERMISSION_DENIED", "Microphone permission not granted", null)
            return
        }
        stopAndReleaseRecorder()
        val outputFile = File(cacheDir, "song_recognize.m4a")
        if (outputFile.exists()) {
            outputFile.delete()
        }
        try {
            val recorder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                MediaRecorder(this)
            } else {
                @Suppress("DEPRECATION")
                MediaRecorder()
            }
            recorder.apply {
                setAudioSource(MediaRecorder.AudioSource.MIC)
                setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                setAudioEncodingBitRate(96000)
                setAudioSamplingRate(44100)
                setOutputFile(outputFile.absolutePath)
                prepare()
                start()
            }
            activeRecorder = recorder
            val runnable = Runnable {
                try {
                    stopAndReleaseRecorder()
                    if (outputFile.exists() && outputFile.length() > 0L) {
                        result.success(outputFile.absolutePath)
                    } else {
                        result.error("EMPTY_RECORDING", "No audio captured", null)
                    }
                } catch (e: Exception) {
                    result.error("STOP_FAILED", e.message ?: "Failed to stop recording", null)
                }
            }
            stopRecorderRunnable = runnable
            mainHandler.postDelayed(runnable, durationMs.toLong())
        } catch (e: Exception) {
            stopAndReleaseRecorder()
            result.error("RECORD_FAILED", e.message ?: "Unable to start microphone recording", null)
        }
    }

    private fun stopAndReleaseRecorder() {
        stopRecorderRunnable?.let { mainHandler.removeCallbacks(it) }
        stopRecorderRunnable = null
        val rec = activeRecorder
        activeRecorder = null
        if (rec != null) {
            try {
                rec.stop()
            } catch (_: Exception) {
            }
            try {
                rec.reset()
                rec.release()
            } catch (_: Exception) {
            }
        }
    }

    override fun onDestroy() {
        stopAndReleaseRecorder()
        super.onDestroy()
    }

    private fun tryStartActivity(intent: Intent): Boolean {
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return try {
            if (intent.resolveActivity(packageManager) == null) {
                false
            } else {
                startActivity(intent)
                true
            }
        } catch (_: ActivityNotFoundException) {
            false
        }
    }
}

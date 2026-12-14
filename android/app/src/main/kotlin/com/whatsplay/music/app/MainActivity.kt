package com.whatsplay.music.app

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import java.io.ByteArrayOutputStream
import kotlin.math.sqrt
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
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
        private const val HOME_WIDGET_CHANNEL = "com.whatsplay.music.app/home_widget"
        private const val RINGTONE_CHANNEL = "com.whatsplay.music.app/ringtone"
        private const val DRIVING_MODE_CHANNEL = "com.whatsplay.music.app/driving_mode"
        private const val DOWNLOAD_PERMISSION_REQUEST_CODE = 4201
        private const val MIC_PERMISSION_REQUEST_CODE = 4202
        private const val SYSTEM_SPEECH_REQUEST_CODE = 4203
        private const val PREFS_NAME = "whatsplay_permissions"
        private const val KEY_DOWNLOAD_PERMISSION_ASKED = "download_permission_asked"
        private const val KEY_MIC_PERMISSION_ASKED = "mic_permission_asked"
        private const val KEY_PENDING_ICON_ALIAS = "pending_app_icon_alias"
        @Volatile
        var isEngineActive: Boolean = false
    }

    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingMicPermissionResult: MethodChannel.Result? = null
    private var activeRecorder: MediaRecorder? = null
    private var stopRecorderRunnable: Runnable? = null
    @Volatile
    private var isPcmRecordingCancelled: Boolean = false
    private var activeAudioRecord: AudioRecord? = null
    private var activeSpeechRecognizer: SpeechRecognizer? = null
    private var pendingSpeechResult: MethodChannel.Result? = null
    private var pendingSystemSpeechResult: MethodChannel.Result? = null
    private var pendingIdentifySongIntent: Boolean = false
    private var deviceActionsChannel: MethodChannel? = null
    private var homeWidgetChannel: MethodChannel? = null
    private var drivingModeChannel: MethodChannel? = null
    private var widgetActionReceiver: android.content.BroadcastReceiver? = null
    private var carModeReceiver: android.content.BroadcastReceiver? = null
    private var audioDeviceCallback: android.media.AudioDeviceCallback? = null
    private var drivingModeSettingsObserver: android.database.ContentObserver? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        applyPendingAppIconIfNeeded()
        super.onCreate(savedInstanceState)
        if (isIdentifySongIntent(intent)) {
            pendingIdentifySongIntent = true
        }
    }

    override fun onResume() {
        super.onResume()
        drivingModeChannel?.let { channel ->
            val active = checkCarOrDrivingActive()
            mainHandler.post {
                channel.invokeMethod("onDrivingStateChanged", active)
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (isIdentifySongIntent(intent)) {
            val channel = deviceActionsChannel
            if (channel != null) {
                mainHandler.post {
                    channel.invokeMethod("onIdentifySongIntent", null)
                }
            } else {
                pendingIdentifySongIntent = true
            }
        }
    }

    private fun isIdentifySongIntent(intent: Intent?): Boolean {
        if (intent == null) return false
        return intent.action == IdentifySongTileService.ACTION_IDENTIFY_SONG ||
            intent.getStringExtra(IdentifySongTileService.EXTRA_ACTION) ==
            IdentifySongTileService.EXTRA_VALUE_IDENTIFY_SONG
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DEVICE_ACTIONS_CHANNEL,
        )
        deviceActionsChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getAppInfo" -> {
                    result.success(readInstalledAppInfo())
                }

                "setAppIcon" -> {
                    val aliasName = call.argument<String>("alias").orEmpty().trim()
                    result.success(queueLauncherIconSwitch(aliasName))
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

                "recordPcmSnippet" -> {
                    val durationMs = (call.argument<Int>("durationMs") ?: 6000).coerceIn(3000, 10000)
                    recordPcmSnippet(durationMs, result)
                }

                "cancelPcmRecording" -> {
                    isPcmRecordingCancelled = true
                    try {
                        activeAudioRecord?.stop()
                    } catch (_: Exception) {
                    }
                    result.success(true)
                }

                "listenSpeechText" -> {
                    val lang = call.argument<String>("languageCode")?.trim().orEmpty()
                        .ifEmpty { "en-IN" }
                    startSpeechRecognition(lang, result)
                }

                "listenViaSystemDialog" -> {
                    val lang = call.argument<String>("languageCode")?.trim().orEmpty()
                        .ifEmpty { "en-IN" }
                    launchSystemSpeechDialog(lang, result)
                }

                "cancelSpeechListening" -> {
                    stopAndReleaseSpeechRecognizer()
                    result.success(true)
                }

                "consumePendingIdentifyIntent" -> {
                    val value = pendingIdentifySongIntent
                    pendingIdentifySongIntent = false
                    result.success(value)
                }

                else -> result.notImplemented()
            }
        }

        val widgetCh = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            HOME_WIDGET_CHANNEL,
        )
        homeWidgetChannel = widgetCh
        widgetCh.setMethodCallHandler { call, result ->
            when (call.method) {
                "updateMusicWidget" -> {
                    val prefs = getSharedPreferences(
                        MusicWidgetHelper.PREFS_NAME,
                        Context.MODE_PRIVATE,
                    ).edit()
                    prefs.putString("title", call.argument<String>("title") ?: "WhatsPlay Music")
                    prefs.putString("artist", call.argument<String>("artist") ?: "Tap to play music")
                    prefs.putBoolean("isPlaying", call.argument<Boolean>("isPlaying") ?: false)
                    prefs.putBoolean("isLight", call.argument<Boolean>("isLight") ?: false)
                    prefs.putInt("bgStart", call.argument<Number>("bgStart")?.toInt() ?: android.graphics.Color.parseColor("#1E2028"))
                    prefs.putInt("bgEnd", call.argument<Number>("bgEnd")?.toInt() ?: android.graphics.Color.parseColor("#111216"))
                    prefs.putInt("textColor", call.argument<Number>("textColor")?.toInt() ?: android.graphics.Color.WHITE)
                    prefs.putInt("subColor", call.argument<Number>("subColor")?.toInt() ?: android.graphics.Color.parseColor("#B8BCC6"))
                    prefs.putString("artPath", call.argument<String>("artPath"))
                    prefs.putString("titleImgPath", call.argument<String>("titleImgPath"))
                    prefs.putString("artistImgPath", call.argument<String>("artistImgPath"))
                    prefs.putString("aiHeaderImgPath", call.argument<String>("aiHeaderImgPath"))
                    prefs.putString("playlist1", call.argument<String>("playlist1"))
                    prefs.putString("playlist2", call.argument<String>("playlist2"))
                    prefs.putString("playlist3", call.argument<String>("playlist3"))
                    prefs.putString("playlist4", call.argument<String>("playlist4"))
                    prefs.putString("playlist1ImgPath", call.argument<String>("playlist1ImgPath"))
                    prefs.putString("playlist2ImgPath", call.argument<String>("playlist2ImgPath"))
                    prefs.putString("playlist3ImgPath", call.argument<String>("playlist3ImgPath"))
                    prefs.putString("playlist4ImgPath", call.argument<String>("playlist4ImgPath"))
                    prefs.apply()
                    MusicWidgetHelper.updateAllWidgets(applicationContext)
                    result.success(true)
                }

                "pinMusicWidget" -> {
                    val style = call.argument<String>("style") ?: "compact"
                    result.success(requestPinMusicWidget(style))
                }

                "consumePendingWidgetAction" -> {
                    val prefs = getSharedPreferences(
                        MusicWidgetHelper.PREFS_NAME,
                        Context.MODE_PRIVATE,
                    )
                    val action = prefs.getString("pending_widget_action", null)
                    val ts = prefs.getLong("pending_widget_action_ts", 0L)
                    prefs.edit()
                        .remove("pending_widget_action")
                        .remove("pending_widget_action_ts")
                        .apply()
                    val isFresh = action != null && (System.currentTimeMillis() - ts) < 15_000L
                    result.success(if (isFresh) action else null)
                }

                else -> result.notImplemented()
            }
        }
        isEngineActive = true
        registerWidgetActionReceiver()

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            RINGTONE_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "canWriteSettings" -> {
                    result.success(RingtoneHelper.canWriteSettings(applicationContext))
                }

                "openWriteSettings" -> {
                    RingtoneHelper.openWriteSettings(this)
                    result.success(true)
                }

                "trimAndSetRingtone" -> {
                    val sourcePath = call.argument<String>("sourcePath").orEmpty()
                    val title = call.argument<String>("title").orEmpty()
                    val startMs = call.argument<Number>("startMs")?.toLong() ?: 0L
                    val endMs = call.argument<Number>("endMs")?.toLong() ?: 30_000L
                    Thread {
                        val status = RingtoneHelper.trimAndSetRingtone(
                            applicationContext,
                            sourcePath,
                            title,
                            startMs,
                            endMs,
                        )
                        mainHandler.post {
                            result.success(status)
                        }
                    }.start()
                }

                else -> result.notImplemented()
            }
        }

        val drivingCh = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DRIVING_MODE_CHANNEL,
        )
        drivingModeChannel = drivingCh
        drivingCh.setMethodCallHandler { call, result ->
            when (call.method) {
                "setKeepScreenOn" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    mainHandler.post {
                        if (enabled) {
                            window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        } else {
                            window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }
                    }
                    result.success(true)
                }

                "isCarOrDrivingActive" -> {
                    result.success(checkCarOrDrivingActive())
                }

                else -> result.notImplemented()
            }
        }
        registerDrivingModeListeners()
    }

    private fun checkCarOrDrivingActive(): Boolean {
        val uiModeMgr = getSystemService(Context.UI_MODE_SERVICE) as? android.app.UiModeManager
        if (uiModeMgr?.currentModeType == android.content.res.Configuration.UI_MODE_TYPE_CAR) {
            return true
        }
        // Samsung One UI Modes & Routines ("Driving" mode)
        try {
            val modeEnabled = Settings.Global.getInt(contentResolver, "mode_enabled", 0) == 1
            val modeName = Settings.Global.getString(contentResolver, "mode_display_name").orEmpty()
            if (modeEnabled && modeName.contains("driving", ignoreCase = true)) {
                return true
            }
        } catch (_: Exception) {
        }
        // Android Auto / Google Assistant Driving Mode
        try {
            if (Settings.System.getInt(contentResolver, "gearhead:driving_mode_settings_enabled", 0) == 1) {
                return true
            }
        } catch (_: Exception) {
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val audioMgr = getSystemService(Context.AUDIO_SERVICE) as? android.media.AudioManager
            val devices = audioMgr?.getDevices(android.media.AudioManager.GET_DEVICES_OUTPUTS)
            if (devices != null) {
                for (dev in devices) {
                    if (dev.type == android.media.AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
                        (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                            dev.type == android.media.AudioDeviceInfo.TYPE_BLE_HEADSET)
                    ) {
                        return true
                    }
                }
            }
        }
        return false
    }

    private fun registerDrivingModeListeners() {
        if (carModeReceiver == null) {
            val receiver = object : android.content.BroadcastReceiver() {
                override fun onReceive(context: Context?, intent: Intent?) {
                    val active = checkCarOrDrivingActive()
                    mainHandler.post {
                        drivingModeChannel?.invokeMethod("onDrivingStateChanged", active)
                    }
                }
            }
            val filter = android.content.IntentFilter().apply {
                addAction(android.app.UiModeManager.ACTION_ENTER_CAR_MODE)
                addAction(android.app.UiModeManager.ACTION_EXIT_CAR_MODE)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                registerReceiver(receiver, filter, Context.RECEIVER_EXPORTED)
            } else {
                @Suppress("UnspecifiedRegisterReceiverFlag")
                registerReceiver(receiver, filter)
            }
            carModeReceiver = receiver
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && audioDeviceCallback == null) {
            val audioMgr = getSystemService(Context.AUDIO_SERVICE) as? android.media.AudioManager
            val cb = object : android.media.AudioDeviceCallback() {
                override fun onAudioDevicesAdded(addedDevices: Array<out android.media.AudioDeviceInfo>?) {
                    val active = checkCarOrDrivingActive()
                    if (active) {
                        mainHandler.post {
                            drivingModeChannel?.invokeMethod("onDrivingStateChanged", true)
                        }
                    }
                }

                override fun onAudioDevicesRemoved(removedDevices: Array<out android.media.AudioDeviceInfo>?) {
                    val active = checkCarOrDrivingActive()
                    mainHandler.post {
                        drivingModeChannel?.invokeMethod("onDrivingStateChanged", active)
                    }
                }
            }
            audioMgr?.registerAudioDeviceCallback(cb, mainHandler)
            audioDeviceCallback = cb
        }

        if (drivingModeSettingsObserver == null) {
            val observer = object : android.database.ContentObserver(mainHandler) {
                override fun onChange(selfChange: Boolean) {
                    val active = checkCarOrDrivingActive()
                    drivingModeChannel?.invokeMethod("onDrivingStateChanged", active)
                }
            }
            try {
                Settings.Global.getUriFor("mode_enabled")?.let {
                    contentResolver.registerContentObserver(it, false, observer)
                }
                Settings.Global.getUriFor("mode_display_name")?.let {
                    contentResolver.registerContentObserver(it, false, observer)
                }
                Settings.System.getUriFor("gearhead:driving_mode_settings_enabled")?.let {
                    contentResolver.registerContentObserver(it, false, observer)
                }
                drivingModeSettingsObserver = observer
            } catch (_: Exception) {
            }
        }
    }

    private fun registerWidgetActionReceiver() {
        if (widgetActionReceiver != null) return
        val receiver = object : android.content.BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                val action = intent?.action ?: return
                val mapped = when (action) {
                    MusicWidgetHelper.ACTION_PLAY_PAUSE -> "play_pause"
                    MusicWidgetHelper.ACTION_NEXT -> "next"
                    MusicWidgetHelper.ACTION_PREV -> "prev"
                    else -> return
                }
                mainHandler.post {
                    homeWidgetChannel?.invokeMethod("onWidgetAction", mapped)
                }
            }
        }
        val filter = android.content.IntentFilter().apply {
            addAction(MusicWidgetHelper.ACTION_PLAY_PAUSE)
            addAction(MusicWidgetHelper.ACTION_NEXT)
            addAction(MusicWidgetHelper.ACTION_PREV)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            registerReceiver(receiver, filter)
        }
        widgetActionReceiver = receiver
    }

    private fun requestPinMusicWidget(style: String): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        val mgr = android.appwidget.AppWidgetManager.getInstance(this)
        if (!mgr.isRequestPinAppWidgetSupported) return false
        val cls = when (style) {
            "square" -> MusicWidgetSquareProvider::class.java
            "editorial" -> MusicWidgetEditorialProvider::class.java
            "ai_playlist" -> MusicWidgetAiPlaylistProvider::class.java
            else -> MusicWidgetCompactProvider::class.java
        }
        return try {
            mgr.requestPinAppWidget(android.content.ComponentName(this, cls), null, null)
        } catch (_: Exception) {
            false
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

    private fun recordPcmSnippet(durationMs: Int, result: MethodChannel.Result) {
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            result.error("PERMISSION_DENIED", "Microphone permission not granted", null)
            return
        }
        isPcmRecordingCancelled = false
        Thread {
            val sampleRate = 16000
            val channelConfig = AudioFormat.CHANNEL_IN_MONO
            val audioFormat = AudioFormat.ENCODING_PCM_16BIT
            val minBuf = AudioRecord.getMinBufferSize(sampleRate, channelConfig, audioFormat)
            if (minBuf <= 0) {
                mainHandler.post {
                    result.error("AUDIO_INIT_FAILED", "Invalid AudioRecord buffer size", null)
                }
                return@Thread
            }
            val bufferSize = maxOf(minBuf * 2, sampleRate)
            var recorder: AudioRecord? = null
            try {
                recorder = AudioRecord(
                    MediaRecorder.AudioSource.MIC,
                    sampleRate,
                    channelConfig,
                    audioFormat,
                    bufferSize,
                )
                if (recorder.state != AudioRecord.STATE_INITIALIZED) {
                    recorder.release()
                    mainHandler.post {
                        result.error("AUDIO_INIT_FAILED", "Microphone could not initialize", null)
                    }
                    return@Thread
                }
                activeAudioRecord = recorder
                recorder.startRecording()

                val output = ByteArrayOutputStream()
                val readBuf = ByteArray(2048)
                val targetBytes = (sampleRate * 2L * durationMs) / 1000L
                val startTime = System.currentTimeMillis()
                var lastRmsTime = 0L

                while (!isPcmRecordingCancelled &&
                    output.size() < targetBytes &&
                    (System.currentTimeMillis() - startTime) < (durationMs + 2000L)
                ) {
                    val read = recorder.read(readBuf, 0, readBuf.size)
                    if (read > 0) {
                        output.write(readBuf, 0, read)
                        val now = System.currentTimeMillis()
                        if (now - lastRmsTime >= 90L) {
                            lastRmsTime = now
                            var sumSq = 0.0
                            val sampleCount = read / 2
                            var i = 0
                            while (i + 1 < read) {
                                val lo = readBuf[i].toInt() and 0xFF
                                val hi = readBuf[i + 1].toInt()
                                val sample = (hi shl 8) or lo
                                sumSq += (sample * sample).toDouble()
                                i += 2
                            }
                            if (sampleCount > 0) {
                                val rms = sqrt(sumSq / sampleCount) / 32768.0
                                val normalized = (rms * 5.0).coerceIn(0.0, 1.0)
                                mainHandler.post {
                                    deviceActionsChannel?.invokeMethod("onSpeechRms", normalized)
                                }
                            }
                        }
                    } else if (read < 0) {
                        break
                    }
                }

                try {
                    recorder.stop()
                } catch (_: Exception) {
                }
                recorder.release()
                activeAudioRecord = null

                val bytes = output.toByteArray()
                val cancelled = isPcmRecordingCancelled
                mainHandler.post {
                    if (cancelled) {
                        result.error("CANCELLED", "Listening cancelled", null)
                    } else if (bytes.size >= sampleRate * 2) {
                        result.success(bytes)
                    } else {
                        result.error("EMPTY_RECORDING", "Not enough audio captured. Please try again.", null)
                    }
                }
            } catch (e: Exception) {
                try {
                    recorder?.stop()
                } catch (_: Exception) {
                }
                try {
                    recorder?.release()
                } catch (_: Exception) {
                }
                activeAudioRecord = null
                mainHandler.post {
                    result.error("RECORD_FAILED", e.message ?: "Failed to capture audio", null)
                }
            }
        }.start()
    }

    override fun onDestroy() {
        isPcmRecordingCancelled = true
        try {
            activeAudioRecord?.stop()
        } catch (_: Exception) {
        }
        stopAndReleaseRecorder()
        stopAndReleaseSpeechRecognizer()
        widgetActionReceiver?.let {
            try {
                unregisterReceiver(it)
            } catch (_: Exception) {
            }
        }
        widgetActionReceiver = null
        carModeReceiver?.let {
            try {
                unregisterReceiver(it)
            } catch (_: Exception) {
            }
        }
        carModeReceiver = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && audioDeviceCallback != null) {
            val audioMgr = getSystemService(Context.AUDIO_SERVICE) as? android.media.AudioManager
            audioMgr?.unregisterAudioDeviceCallback(audioDeviceCallback)
            audioDeviceCallback = null
        }
        drivingModeSettingsObserver?.let {
            try {
                contentResolver.unregisterContentObserver(it)
            } catch (_: Exception) {
            }
        }
        drivingModeSettingsObserver = null
        isEngineActive = false
        applyPendingAppIconIfNeeded()
        super.onDestroy()
    }

    private fun launchSystemSpeechDialog(languageCode: String, result: MethodChannel.Result) {
        if (pendingSystemSpeechResult != null) {
            result.error("ALREADY_LISTENING", "Voice dialog already open", null)
            return
        }
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, languageCode)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, languageCode)
            putExtra(RecognizerIntent.EXTRA_PROMPT, "Sing, play vocals, or say song name...")
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5)
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_MINIMUM_LENGTH_MILLIS, 8000L)
            putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS, 4000L)
            putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, 5000L)
        }
        try {
            pendingSystemSpeechResult = result
            @Suppress("DEPRECATION")
            startActivityForResult(intent, SYSTEM_SPEECH_REQUEST_CODE)
        } catch (e: ActivityNotFoundException) {
            pendingSystemSpeechResult = null
            result.error("UNAVAILABLE", "Google Voice Search is not available on this device", null)
        } catch (e: Exception) {
            pendingSystemSpeechResult = null
            result.error("START_FAILED", e.message ?: "Unable to open voice search", null)
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == SYSTEM_SPEECH_REQUEST_CODE) {
            val cb = pendingSystemSpeechResult
            pendingSystemSpeechResult = null
            if (cb != null) {
                if (resultCode == android.app.Activity.RESULT_OK && data != null) {
                    val matches = data.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
                        ?.map { it.trim() }
                        ?.filter { it.isNotEmpty() }
                        ?.distinct()
                        .orEmpty()
                    if (matches.isNotEmpty()) {
                        cb.success(matches.joinToString("|||"))
                    } else {
                        cb.error("NO_MATCH", "No lyrics or song name heard. Please try again.", null)
                    }
                } else {
                    cb.error("CANCELLED", "Listening cancelled.", null)
                }
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun startSpeechRecognition(languageCode: String, result: MethodChannel.Result) {
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            result.error("PERMISSION_DENIED", "Microphone permission not granted", null)
            return
        }
        if (!SpeechRecognizer.isRecognitionAvailable(this)) {
            result.error("UNAVAILABLE", "Speech recognition is not available on this device", null)
            return
        }
        mainHandler.post {
            stopAndReleaseSpeechRecognizer(cancelFirst = true)
            pendingSpeechResult = result
            var lastPartialText = ""
            val recognizer = SpeechRecognizer.createSpeechRecognizer(this)
            activeSpeechRecognizer = recognizer
            recognizer.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: android.os.Bundle?) {}
                override fun onBeginningOfSpeech() {}
                override fun onBufferReceived(buffer: ByteArray?) {}
                override fun onEndOfSpeech() {}
                override fun onEvent(eventType: Int, params: android.os.Bundle?) {}

                override fun onRmsChanged(rmsdB: Float) {
                    val normalized = ((rmsdB + 2f) / 12f).coerceIn(0f, 1f)
                    deviceActionsChannel?.invokeMethod("onSpeechRms", normalized.toDouble())
                }

                override fun onPartialResults(partialResults: android.os.Bundle?) {
                    val matches = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    val partial = matches?.firstOrNull()?.trim().orEmpty()
                    if (partial.isNotEmpty()) {
                        lastPartialText = partial
                        deviceActionsChannel?.invokeMethod("onSpeechPartial", partial)
                    }
                }

                override fun onError(error: Int) {
                    val cb = pendingSpeechResult
                    pendingSpeechResult = null
                    stopAndReleaseSpeechRecognizer(cancelFirst = false)
                    if (lastPartialText.isNotEmpty() &&
                        (error == SpeechRecognizer.ERROR_NO_MATCH ||
                            error == SpeechRecognizer.ERROR_SPEECH_TIMEOUT)
                    ) {
                        cb?.success(lastPartialText)
                        return
                    }
                    cb?.error("SPEECH_ERROR_$error", speechErrorMessage(error), null)
                }

                override fun onResults(results: android.os.Bundle?) {
                    val matches = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                        ?.map { it.trim() }
                        ?.filter { it.isNotEmpty() }
                        ?.distinct()
                        .orEmpty()
                    val cb = pendingSpeechResult
                    pendingSpeechResult = null
                    stopAndReleaseSpeechRecognizer(cancelFirst = false)
                    if (matches.isNotEmpty()) {
                        cb?.success(matches.joinToString("|||"))
                    } else if (lastPartialText.isNotEmpty()) {
                        cb?.success(lastPartialText)
                    } else {
                        cb?.error("NO_MATCH", "No speech or lyrics heard", null)
                    }
                }
            })

            val speechIntent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(
                    RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                    RecognizerIntent.LANGUAGE_MODEL_FREE_FORM,
                )
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, languageCode)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, languageCode)
                putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, false)
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5)
                putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_MINIMUM_LENGTH_MILLIS, 8000L)
                putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS, 4000L)
                putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, 5000L)
            }
            try {
                recognizer.startListening(speechIntent)
            } catch (e: Exception) {
                val cb = pendingSpeechResult
                pendingSpeechResult = null
                stopAndReleaseSpeechRecognizer()
                cb?.error("START_FAILED", e.message ?: "Could not start listening", null)
            }
        }
    }

    private fun speechErrorMessage(code: Int): String = when (code) {
        SpeechRecognizer.ERROR_AUDIO -> "Audio recording error"
        SpeechRecognizer.ERROR_NETWORK, SpeechRecognizer.ERROR_NETWORK_TIMEOUT ->
            "Network error. Please check your internet connection."
        SpeechRecognizer.ERROR_NO_MATCH ->
            "No lyrics or song name heard. Try singing or speaking closer to the mic."
        SpeechRecognizer.ERROR_SPEECH_TIMEOUT ->
            "No speech detected. Try again closer to the music."
        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS ->
            "Microphone permission denied."
        else -> "Could not hear clearly. Please try again."
    }

    private fun stopAndReleaseSpeechRecognizer(cancelFirst: Boolean = true) {
        val rec = activeSpeechRecognizer
        activeSpeechRecognizer = null
        if (rec != null) {
            if (cancelFirst) {
                try {
                    rec.cancel()
                } catch (_: Exception) {
                }
            }
            try {
                rec.destroy()
            } catch (_: Exception) {
            }
        }
    }

    private fun queueLauncherIconSwitch(aliasName: String): Boolean {
        val validAliases = listOf(
            "com.whatsplay.music.app.MainActivityDefault",
            "com.whatsplay.music.app.MainActivityVinyl",
            "com.whatsplay.music.app.MainActivityMinimal",
            "com.whatsplay.music.app.MainActivityGold",
            "com.whatsplay.music.app.MainActivityCyber",
            "com.whatsplay.music.app.MainActivityCrimson",
            "com.whatsplay.music.app.MainActivityOcean",
            "com.whatsplay.music.app.MainActivitySunset",
        )
        if (!validAliases.contains(aliasName)) return false
        getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_PENDING_ICON_ALIAS, aliasName)
            .commit()
        return true
    }

    private fun applyPendingAppIconIfNeeded() {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val pendingAlias = prefs.getString(KEY_PENDING_ICON_ALIAS, null)?.trim()
        if (pendingAlias.isNullOrEmpty()) return
        prefs.edit().remove(KEY_PENDING_ICON_ALIAS).commit()
        switchLauncherIcon(pendingAlias)
    }

    private fun switchLauncherIcon(aliasName: String): Boolean {
        val aliases = listOf(
            "com.whatsplay.music.app.MainActivityDefault",
            "com.whatsplay.music.app.MainActivityVinyl",
            "com.whatsplay.music.app.MainActivityMinimal",
            "com.whatsplay.music.app.MainActivityGold",
            "com.whatsplay.music.app.MainActivityCyber",
            "com.whatsplay.music.app.MainActivityCrimson",
            "com.whatsplay.music.app.MainActivityOcean",
            "com.whatsplay.music.app.MainActivitySunset",
        )
        if (!aliases.contains(aliasName)) return false
        return try {
            val pm = applicationContext.packageManager
            for (alias in aliases) {
                val state = if (alias == aliasName) {
                    PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                } else {
                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                }
                pm.setComponentEnabledSetting(
                    android.content.ComponentName(applicationContext, alias),
                    state,
                    PackageManager.DONT_KILL_APP,
                )
            }
            true
        } catch (_: Exception) {
            false
        }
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

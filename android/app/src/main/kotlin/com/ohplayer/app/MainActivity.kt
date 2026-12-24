package com.ohplayer.app

import android.app.PendingIntent
import android.app.PictureInPictureParams
import android.app.RemoteAction
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.database.ContentObserver
import android.graphics.drawable.Icon
import android.hardware.display.DisplayManager
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.storage.StorageManager
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.provider.Settings
import android.util.Rational
import android.view.Display
import android.view.InputDevice
import android.view.KeyEvent
import android.view.View
import android.view.WindowManager
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors
import kotlin.math.roundToInt

class MainActivity : FlutterFragmentActivity() {

    private val methodChannelName = "com.ohplayer.app/platform"
    private val eventChannelName = "com.ohplayer.app/events"
    private var eventSink: EventChannel.EventSink? = null
    private var initialExternalUri: String? = null
    private var initialExternalUriQueue: List<String>? = null
    private var initialQuickAction: String? = null
    private var isKidsLockActive: Boolean = false
    private var autoPipEnabled: Boolean = false
    private var autoPipW: Int = 16
    private var autoPipH: Int = 9
    private var pipIsPlaying: Boolean = true
    private var pipPlaybackSpeed: Double = 1.0
    private var pipSkipBackwardSec: Int = 10
    private var pipSkipForwardSec: Int = 10
    private var pipTitle: String = ""
    private var pipReceiverRegistered: Boolean = false
    private val callExecutor = PlatformCallExecutor()
    private val ioExecutor get() = callExecutor.ioExecutor
    private val mediaScanner by lazy { LocalMediaScanner(applicationContext) }
    private val fileManager by lazy { VideoFileManager(applicationContext) }
    private val thumbnailEngine by lazy { NativeThumbnailEngine(applicationContext) }
    private val silenceAnalyzer by lazy { NativeSilenceAnalyzer(applicationContext) }
    private val clipExporter by lazy { NativeClipExporter(applicationContext) }
    private var mediaObserver: ContentObserver? = null

    private var pendingDeleteResult: MethodChannel.Result? = null
    private var pendingDeleteSucceeded: Int = 0
    private var pendingDeleteFailed: Int = 0
    private var pendingDeleteAlreadyDeleted: List<String> = emptyList()
    private var pendingDeleteConsentUris: List<String> = emptyList()
    private var pendingDeleteFolderPath: String? = null
    private var pendingDeleteFolderRemoveDir: Boolean = false
    private var pendingDeleteIsFolderOp: Boolean = false
    private var pendingWriteResult: MethodChannel.Result? = null
    private var pendingWriteSucceeded: Int = 0
    private var pendingWriteFailed: Int = 0
    private var pendingWriteMovedMap: Map<String, String> = emptyMap()
    private var pendingWriteConsentItems: List<Map<String, String>> = emptyList()
    private var pendingWriteTargetDir: String = ""
    private var pendingWriteSourceFolderPath: String? = null
    private var pendingWriteIsFolderOp: Boolean = false

    companion object {
        private const val REQ_DELETE_VIDEOS = 4101
        private const val REQ_WRITE_VIDEOS = 4102
        private const val REQ_PIP_REWIND = 4201
        private const val REQ_PIP_TOGGLE_PLAY = 4202
        private const val REQ_PIP_FORWARD = 4203
        private const val REQ_PIP_CYCLE_SPEED = 4204
        private const val ACTION_PIP_REWIND = "com.ohplayer.app.ACTION_PIP_REWIND"
        private const val ACTION_PIP_TOGGLE_PLAY = "com.ohplayer.app.ACTION_PIP_TOGGLE_PLAY"
        private const val ACTION_PIP_FORWARD = "com.ohplayer.app.ACTION_PIP_FORWARD"
        private const val ACTION_PIP_CYCLE_SPEED = "com.ohplayer.app.ACTION_PIP_CYCLE_SPEED"
    }

    private val pipActionReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            val cmd = when (intent?.action) {
                ACTION_PIP_REWIND -> "skipBackward"
                ACTION_PIP_TOGGLE_PLAY -> "togglePlayPause"
                ACTION_PIP_FORWARD -> "skipForward"
                ACTION_PIP_CYCLE_SPEED -> "cycleSpeed"
                else -> return
            }
            runOnUiThread {
                eventSink?.success(mapOf("type" to "remoteCommand", "command" to cmd))
            }
        }
    }

    private val remoteCommandListener: (String) -> Unit = { cmd ->
        runOnUiThread {
            eventSink?.success(mapOf("type" to "remoteCommand", "command" to cmd))
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        initialExternalUri = extractSafeUri(intent)
        initialExternalUriQueue = extractSafeUriList(intent)
        initialQuickAction = intent?.getStringExtra("oh_quick_action")
        BackgroundPlaybackService.commandListener = remoteCommandListener
        registerPipActionReceiver()
    }

    private fun registerPipActionReceiver() {
        if (pipReceiverRegistered) return
        val filter = IntentFilter().apply {
            addAction(ACTION_PIP_REWIND)
            addAction(ACTION_PIP_TOGGLE_PLAY)
            addAction(ACTION_PIP_FORWARD)
            addAction(ACTION_PIP_CYCLE_SPEED)
        }
        runCatching {
            ContextCompat.registerReceiver(
                this,
                pipActionReceiver,
                filter,
                ContextCompat.RECEIVER_NOT_EXPORTED
            )
            pipReceiverRegistered = true
        }
    }

    override fun getInitialRoute(): String = "/"

    override fun onNewIntent(intent: Intent) {
        val quickAction = intent.getStringExtra("oh_quick_action")
        val uriQueue = extractSafeUriList(intent)
        val uri = extractSafeUri(intent)
        if (quickAction != null && quickAction.isNotBlank()) {
            super.onNewIntent(intent)
            setIntent(intent)
            val sink = eventSink
            if (sink != null) {
                initialQuickAction = null
                sink.success(mapOf("type" to "quickAction", "action" to quickAction))
            } else {
                initialQuickAction = quickAction
            }
        } else if (!uriQueue.isNullOrEmpty()) {
            super.onNewIntent(intent)
            setIntent(intent)
            val sink = eventSink
            if (sink != null) {
                initialExternalUriQueue = null
                sink.success(mapOf("type" to "externalUriQueue", "uris" to uriQueue))
            } else {
                initialExternalUriQueue = uriQueue
            }
        } else if (uri != null) {
            super.onNewIntent(Intent(intent).setData(null))
            setIntent(intent)
            val sink = eventSink
            if (sink != null) {
                initialExternalUri = null
                sink.success(mapOf("type" to "externalUri", "uri" to uri))
            } else {
                initialExternalUri = uri
            }
        } else {
            super.onNewIntent(intent)
            setIntent(intent)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, eventChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, methodChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getDeviceCapabilities" -> result.success(readDeviceCapabilities())
                    "isAndroidEmulator" -> result.success(isAndroidEmulator())
                    "setSecureScreen" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        runOnUiThread {
                            if (enabled) {
                                window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                            } else {
                                window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                            }
                        }
                        result.success(null)
                    }
                    "setKidsLock" -> {
                        isKidsLockActive = call.argument<Boolean>("enabled") ?: false
                        result.success(null)
                    }
                    "getAudioOutputName" -> {
                        result.success(readAudioOutputName())
                    }
                    "setHdrMode" -> {
                        val forceSdr = call.argument<Boolean>("forceSdr") ?: false
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            runOnUiThread {
                                window.colorMode = if (forceSdr) {
                                    android.content.pm.ActivityInfo.COLOR_MODE_DEFAULT
                                } else {
                                    android.content.pm.ActivityInfo.COLOR_MODE_HDR
                                }
                            }
                        }
                        result.success(null)
                    }
                    "enterPip" -> {
                        val w = (call.argument<Int>("aspectWidth") ?: 16).coerceAtLeast(1)
                        val h = (call.argument<Int>("aspectHeight") ?: 9).coerceAtLeast(1)
                        autoPipW = w
                        autoPipH = h
                        call.argument<Boolean>("isPlaying")?.let { pipIsPlaying = it }
                        call.argument<Number>("playbackSpeed")?.toDouble()?.let { pipPlaybackSpeed = it }
                        call.argument<Int>("skipBackwardSeconds")?.let { pipSkipBackwardSec = it.coerceIn(1, 300) }
                        call.argument<Int>("skipForwardSeconds")?.let { pipSkipForwardSec = it.coerceIn(1, 300) }
                        call.argument<String>("title")?.let { pipTitle = it }
                        val ok = enterSystemPip(w, h)
                        result.success(mapOf("supported" to ok, "fallback" to if (ok) "none" else "in_app_mini_player"))
                    }
                    "setAutoPip" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        val w = (call.argument<Int>("aspectWidth") ?: 16).coerceAtLeast(1)
                        val h = (call.argument<Int>("aspectHeight") ?: 9).coerceAtLeast(1)
                        autoPipEnabled = enabled
                        autoPipW = w
                        autoPipH = h
                        updateAutoPip(enabled, w, h)
                        result.success(null)
                    }
                    "updatePipState" -> {
                        call.argument<Boolean>("isPlaying")?.let { pipIsPlaying = it }
                        call.argument<Int>("aspectWidth")?.let { autoPipW = it.coerceAtLeast(1) }
                        call.argument<Int>("aspectHeight")?.let { autoPipH = it.coerceAtLeast(1) }
                        call.argument<Number>("playbackSpeed")?.toDouble()?.let { pipPlaybackSpeed = it }
                        call.argument<Int>("skipBackwardSeconds")?.let { pipSkipBackwardSec = it.coerceIn(1, 300) }
                        call.argument<Int>("skipForwardSeconds")?.let { pipSkipForwardSec = it.coerceIn(1, 300) }
                        call.argument<String>("title")?.let { pipTitle = it }
                        runOnUiThread { refreshPipParams() }
                        result.success(null)
                    }
                    "startBackgroundAudio" -> {
                        val title = call.argument<String>("title") ?: "OH Player"
                        val isPlaying = call.argument<Boolean>("isPlaying") ?: true
                        val moveToBack = call.argument<Boolean>("moveToBack") ?: false
                        val intent = Intent(this, BackgroundPlaybackService::class.java).apply {
                            action = BackgroundPlaybackService.ACTION_START
                            putExtra(BackgroundPlaybackService.EXTRA_TITLE, title)
                            putExtra(BackgroundPlaybackService.EXTRA_IS_PLAYING, isPlaying)
                        }
                        runCatching { ContextCompat.startForegroundService(this, intent) }
                        if (moveToBack) {
                            runOnUiThread { moveTaskToBack(true) }
                        }
                        result.success(null)
                    }
                    "updateNowPlaying" -> {
                        if (BackgroundPlaybackService.isRunning) {
                            val title = call.argument<String>("title") ?: "OH Player"
                            val isPlaying = call.argument<Boolean>("isPlaying") ?: true
                            val intent = Intent(this, BackgroundPlaybackService::class.java).apply {
                                action = BackgroundPlaybackService.ACTION_UPDATE
                                putExtra(BackgroundPlaybackService.EXTRA_TITLE, title)
                                putExtra(BackgroundPlaybackService.EXTRA_IS_PLAYING, isPlaying)
                            }
                            runCatching { startService(intent) }
                        }
                        result.success(null)
                    }
                    "stopBackgroundAudio" -> {
                        if (BackgroundPlaybackService.isRunning) {
                            BackgroundPlaybackService.isRunning = false
                            runCatching {
                                stopService(Intent(this, BackgroundPlaybackService::class.java))
                            }
                        }
                        result.success(null)
                    }
                    "getInitialExternalUri" -> {
                        result.success(initialExternalUri)
                        initialExternalUri = null
                    }
                    "getInitialExternalUriQueue" -> {
                        result.success(initialExternalUriQueue)
                        initialExternalUriQueue = null
                    }
                    "getInitialQuickAction" -> {
                        result.success(initialQuickAction)
                        initialQuickAction = null
                    }
                    "updateContinueWatchingWidget" -> {
                        val uri = call.argument<String>("uri").orEmpty()
                        val title = call.argument<String>("title").orEmpty()
                        val positionMs = (call.argument<Number>("positionMs")?.toLong()) ?: 0L
                        val durationMs = (call.argument<Number>("durationMs")?.toLong()) ?: 0L
                        val folderName = call.argument<String>("folderName").orEmpty()
                        ioExecutor.execute {
                            ContinueWatchingWidgetProvider.updateWidgetState(
                                applicationContext,
                                uri,
                                title,
                                positionMs,
                                durationMs,
                                folderName
                            )
                            runOnUiThread { result.success(null) }
                        }
                    }
                    "setWidgetAccentColor" -> {
                        val colorInt = (call.argument<Number>("colorInt")?.toInt()) ?: 0xFF4C9AFF.toInt()
                        ioExecutor.execute {
                            ContinueWatchingWidgetProvider.updateAccentColor(
                                applicationContext,
                                colorInt
                            )
                            runOnUiThread { result.success(null) }
                        }
                    }
                    "pinContinueWatchingWidget" -> {
                        runOnUiThread {
                            val requested = ContinueWatchingWidgetProvider.requestPinWidget(this)
                            result.success(requested)
                        }
                    }
                    "getDeviceAbis" -> {
                        result.success(Build.SUPPORTED_ABIS.toList())
                    }
                    "canInstallPackages" -> {
                        val canInstall = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            packageManager.canRequestPackageInstalls()
                        } else {
                            true
                        }
                        result.success(canInstall)
                    }
                    "openInstallUnknownAppsSettings" -> {
                        val opened = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            runCatching {
                                val intent = Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName")
                                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                startActivity(intent)
                                true
                            }.getOrDefault(false)
                        } else {
                            false
                        }
                        result.success(opened)
                    }
                    "installDownloadedApk" -> {
                        val rawPath = call.argument<String>("filePath").orEmpty()
                        val launched = runCatching {
                            if (rawPath.isBlank()) return@runCatching false
                            val updatesRoot = File(cacheDir, "updates").canonicalPath + File.separator
                            val apkFile = File(rawPath).canonicalFile
                            if (!apkFile.path.startsWith(updatesRoot) ||
                                !apkFile.name.lowercase().endsWith(".apk") ||
                                !apkFile.exists() ||
                                !apkFile.isFile
                            ) {
                                return@runCatching false
                            }
                            val apkUri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                apkFile
                            )
                            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(apkUri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(installIntent)
                            true
                        }.getOrDefault(false)
                        result.success(launched)
                    }
                    "getExternalStorageVolumes" -> {
                        ioExecutor.execute {
                            val volumes = readExternalStorageVolumes()
                            runOnUiThread { result.success(volumes) }
                        }
                    }
                    "browseDirectory" -> {
                        val dirPath = call.argument<String>("path").orEmpty()
                        ioExecutor.execute {
                            val entries = browseSafeDirectory(dirPath)
                            runOnUiThread { result.success(entries) }
                        }
                    }
                    "resolveUriDisplayName" -> {
                        val rawUri = call.argument<String>("uri").orEmpty()
                        ioExecutor.execute {
                            val name = resolveSafeDisplayName(rawUri)
                            runOnUiThread { result.success(name) }
                        }
                    }
                    "getIosDocumentsDirectory" -> result.success(null)
                    "getTargetFolders" -> {
                        ioExecutor.execute {
                            val list = fileManager.getTargetFolders()
                            runOnUiThread { result.success(list) }
                        }
                    }
                    "createVideoFolder" -> {
                        val parentPath = call.argument<String>("parentPath").orEmpty()
                        val folderName = call.argument<String>("folderName").orEmpty()
                        ioExecutor.execute {
                            val created = fileManager.createVideoFolder(parentPath, folderName)
                            runOnUiThread { result.success(created) }
                        }
                    }
                    "moveFolder" -> {
                        val sourceFolderPath = call.argument<String>("sourceFolderPath").orEmpty()
                        val folderName = call.argument<String>("folderName").orEmpty()
                        val targetParentPath = call.argument<String>("targetParentPath").orEmpty()
                        val rawItems = call.argument<List<Map<String, String>>>("items").orEmpty()
                        if (pendingWriteResult != null) {
                            result.success(
                                mapOf(
                                    "success" to false,
                                    "succeededCount" to 0,
                                    "failedCount" to rawItems.size,
                                    "movedUriMap" to emptyMap<String, String>(),
                                    "errorMessage" to "Another file operation is awaiting confirmation"
                                )
                            )
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            val outcome = fileManager.moveFolder(
                                sourceFolderPath = sourceFolderPath,
                                rawFolderName = folderName,
                                targetParentPath = targetParentPath,
                                items = rawItems
                            )
                            runOnUiThread {
                                if (outcome.pendingConsentUris.isNotEmpty() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                                    val consentSet = outcome.pendingConsentUris.map { it.toString() }.toSet()
                                    val consentItems = rawItems.filter { it["contentUri"] in consentSet }
                                    pendingWriteResult = result
                                    pendingWriteSucceeded = outcome.succeededCount
                                    pendingWriteFailed = outcome.failedCount
                                    pendingWriteMovedMap = outcome.movedUriMap
                                    pendingWriteConsentItems = consentItems.ifEmpty { rawItems }
                                    pendingWriteTargetDir = outcome.newFolderPath.orEmpty()
                                    pendingWriteSourceFolderPath = sourceFolderPath
                                    pendingWriteIsFolderOp = true
                                    runCatching {
                                        val pi = MediaStore.createWriteRequest(contentResolver, outcome.pendingConsentUris)
                                        startIntentSenderForResult(pi.intentSender, REQ_WRITE_VIDEOS, null, 0, 0, 0)
                                    }.onFailure {
                                        pendingWriteResult = null
                                        pendingWriteSucceeded = 0
                                        pendingWriteFailed = 0
                                        pendingWriteMovedMap = emptyMap()
                                        pendingWriteConsentItems = emptyList()
                                        pendingWriteTargetDir = ""
                                        pendingWriteSourceFolderPath = null
                                        pendingWriteIsFolderOp = false
                                        result.success(
                                            mapOf(
                                                "success" to false,
                                                "succeededCount" to outcome.succeededCount,
                                                "failedCount" to (outcome.failedCount + outcome.pendingConsentUris.size),
                                                "newFolderPath" to outcome.newFolderPath,
                                                "movedUriMap" to outcome.movedUriMap,
                                                "errorMessage" to it.message
                                            )
                                        )
                                    }
                                } else {
                                    result.success(
                                        mapOf(
                                            "success" to outcome.success,
                                            "succeededCount" to outcome.succeededCount,
                                            "failedCount" to outcome.failedCount,
                                            "newFolderPath" to outcome.newFolderPath,
                                            "movedUriMap" to outcome.movedUriMap,
                                            "errorMessage" to outcome.errorMessage
                                        )
                                    )
                                }
                            }
                        }
                    }
                    "deleteFolder" -> {
                        val folderPath = call.argument<String>("folderPath").orEmpty()
                        val deleteDirectory = call.argument<Boolean>("deleteDirectory") ?: false
                        val rawItems = call.argument<List<Map<String, String>>>("items").orEmpty()
                        if (pendingDeleteResult != null) {
                            result.success(
                                mapOf(
                                    "success" to false,
                                    "deletedCount" to 0,
                                    "failedCount" to rawItems.size,
                                    "errorMessage" to "Another file operation is awaiting confirmation"
                                )
                            )
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            val outcome = fileManager.deleteFolder(folderPath, deleteDirectory, rawItems)
                            runOnUiThread {
                                if (outcome.pendingConsentUris.isNotEmpty() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                                    pendingDeleteResult = result
                                    pendingDeleteSucceeded = outcome.succeededCount
                                    pendingDeleteFailed = outcome.failedCount
                                    pendingDeleteAlreadyDeleted = outcome.deletedUris
                                    pendingDeleteConsentUris = outcome.pendingConsentUris.map { it.toString() }
                                    pendingDeleteFolderPath = folderPath
                                    pendingDeleteFolderRemoveDir = deleteDirectory
                                    pendingDeleteIsFolderOp = true
                                    runCatching {
                                        val pi = MediaStore.createDeleteRequest(contentResolver, outcome.pendingConsentUris)
                                        startIntentSenderForResult(pi.intentSender, REQ_DELETE_VIDEOS, null, 0, 0, 0)
                                    }.onFailure {
                                        pendingDeleteResult = null
                                        pendingDeleteSucceeded = 0
                                        pendingDeleteFailed = 0
                                        pendingDeleteAlreadyDeleted = emptyList()
                                        pendingDeleteConsentUris = emptyList()
                                        pendingDeleteFolderPath = null
                                        pendingDeleteFolderRemoveDir = false
                                        pendingDeleteIsFolderOp = false
                                        result.success(
                                            mapOf(
                                                "success" to false,
                                                "deletedCount" to outcome.succeededCount,
                                                "failedCount" to (outcome.failedCount + outcome.pendingConsentUris.size),
                                                "errorMessage" to it.message
                                            )
                                        )
                                    }
                                } else {
                                    result.success(
                                        mapOf(
                                            "success" to (outcome.failedCount == 0),
                                            "deletedCount" to outcome.succeededCount,
                                            "failedCount" to outcome.failedCount,
                                            "errorMessage" to outcome.errorMessage
                                        )
                                    )
                                }
                            }
                        }
                    }
                    "moveVideos" -> {
                        val rawItems = call.argument<List<Map<String, String>>>("items").orEmpty()
                        val targetDirPath = call.argument<String>("targetDirPath").orEmpty()
                        if (pendingWriteResult != null) {
                            result.success(
                                mapOf(
                                    "succeededCount" to 0,
                                    "failedCount" to rawItems.size,
                                    "movedUriMap" to emptyMap<String, String>(),
                                    "errorMessage" to "Another file operation is awaiting confirmation"
                                )
                            )
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            val outcome = fileManager.moveVideos(rawItems, targetDirPath)
                            runOnUiThread {
                                if (outcome.pendingConsentUris.isNotEmpty() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                                    val consentSet = outcome.pendingConsentUris.map { it.toString() }.toSet()
                                    val consentItems = rawItems.filter { it["contentUri"] in consentSet }
                                    pendingWriteResult = result
                                    pendingWriteSucceeded = outcome.succeededCount
                                    pendingWriteFailed = outcome.failedCount
                                    pendingWriteMovedMap = outcome.movedUriMap
                                    pendingWriteConsentItems = consentItems.ifEmpty { rawItems }
                                    pendingWriteTargetDir = targetDirPath
                                    runCatching {
                                        val pi = MediaStore.createWriteRequest(contentResolver, outcome.pendingConsentUris)
                                        startIntentSenderForResult(pi.intentSender, REQ_WRITE_VIDEOS, null, 0, 0, 0)
                                    }.onFailure {
                                        pendingWriteResult = null
                                        pendingWriteSucceeded = 0
                                        pendingWriteFailed = 0
                                        pendingWriteMovedMap = emptyMap()
                                        pendingWriteConsentItems = emptyList()
                                        pendingWriteTargetDir = ""
                                        result.success(
                                            mapOf(
                                                "succeededCount" to outcome.succeededCount,
                                                "failedCount" to (outcome.failedCount + outcome.pendingConsentUris.size),
                                                "movedUriMap" to outcome.movedUriMap,
                                                "errorMessage" to it.message
                                            )
                                        )
                                    }
                                } else {
                                    result.success(
                                        mapOf(
                                            "succeededCount" to outcome.succeededCount,
                                            "failedCount" to outcome.failedCount,
                                            "movedUriMap" to outcome.movedUriMap,
                                            "errorMessage" to outcome.errorMessage
                                        )
                                    )
                                }
                            }
                        }
                    }
                    "deleteVideos" -> {
                        val rawItems = call.argument<List<Map<String, String>>>("items").orEmpty()
                        if (pendingDeleteResult != null) {
                            result.success(
                                mapOf(
                                    "succeededCount" to 0,
                                    "failedCount" to rawItems.size,
                                    "deletedUris" to emptyList<String>(),
                                    "errorMessage" to "Another file operation is awaiting confirmation"
                                )
                            )
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            val outcome = fileManager.deleteVideos(rawItems)
                            runOnUiThread {
                                if (outcome.pendingConsentUris.isNotEmpty() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                                    pendingDeleteResult = result
                                    pendingDeleteSucceeded = outcome.succeededCount
                                    pendingDeleteFailed = outcome.failedCount
                                    pendingDeleteAlreadyDeleted = outcome.deletedUris
                                    pendingDeleteConsentUris = outcome.pendingConsentUris.map { it.toString() }
                                    runCatching {
                                        val pi = MediaStore.createDeleteRequest(contentResolver, outcome.pendingConsentUris)
                                        startIntentSenderForResult(pi.intentSender, REQ_DELETE_VIDEOS, null, 0, 0, 0)
                                    }.onFailure {
                                        pendingDeleteResult = null
                                        pendingDeleteSucceeded = 0
                                        pendingDeleteFailed = 0
                                        pendingDeleteAlreadyDeleted = emptyList()
                                        pendingDeleteConsentUris = emptyList()
                                        result.success(
                                            mapOf(
                                                "succeededCount" to outcome.succeededCount,
                                                "failedCount" to (outcome.failedCount + outcome.pendingConsentUris.size),
                                                "deletedUris" to outcome.deletedUris,
                                                "errorMessage" to it.message
                                            )
                                        )
                                    }
                                } else {
                                    result.success(
                                        mapOf(
                                            "succeededCount" to outcome.succeededCount,
                                            "failedCount" to outcome.failedCount,
                                            "deletedUris" to outcome.deletedUris,
                                            "errorMessage" to outcome.errorMessage
                                        )
                                    )
                                }
                            }
                        }
                    }
                    "scanLocalVideos" -> {
                        ioExecutor.execute {
                            val list = mediaScanner.scanLocalVideos()
                            runOnUiThread { result.success(list) }
                        }
                    }
                    "scanLocalAudio" -> {
                        ioExecutor.execute {
                            val list = mediaScanner.scanLocalAudio()
                            runOnUiThread { result.success(list) }
                        }
                    }
                    "findSidecarSubtitle" -> {
                        val title = call.argument<String>("title").orEmpty()
                        ioExecutor.execute {
                            val sub = mediaScanner.findSidecarSubtitle(title)
                            runOnUiThread { result.success(sub) }
                        }
                    }
                    "getVideoThumbnail" -> {
                        val uri = call.argument<String>("uri").orEmpty()
                        val timeMs = (call.argument<Number>("timeMs")?.toLong()) ?: 1000L
                        val width = (call.argument<Number>("width")?.toInt()) ?: 480
                        val height = (call.argument<Number>("height")?.toInt()) ?: 270
                        ioExecutor.execute {
                            val bytes = if (uri.isNotBlank()) {
                                thumbnailEngine.getThumbnailBytes(uri, timeMs, width, height)
                            } else null
                            runOnUiThread { result.success(bytes) }
                        }
                    }
                    "startSilenceAnalysis" -> {
                        val analysisId = call.argument<String>("analysisId").orEmpty()
                        val uri = call.argument<String>("uri").orEmpty()
                        val startFromMs = (call.argument<Number>("startFromMs")?.toLong()) ?: 0L
                        val audioTrackIndex = (call.argument<Number>("audioTrackIndex")?.toInt()) ?: 1
                        if (analysisId.isNotBlank() && uri.isNotBlank()) {
                            silenceAnalyzer.startAnalysis(
                                analysisId = analysisId,
                                uriString = uri,
                                startFromMs = startFromMs,
                                audioTrackIndex = audioTrackIndex,
                                onBatch = { id, batch ->
                                    runOnUiThread {
                                        eventSink?.success(
                                            mapOf(
                                                "type" to "silenceIntervals",
                                                "analysisId" to id,
                                                "intervals" to batch
                                            )
                                        )
                                    }
                                },
                                onDone = { id, supported ->
                                    runOnUiThread {
                                        eventSink?.success(
                                            mapOf(
                                                "type" to "silenceAnalysisDone",
                                                "analysisId" to id,
                                                "supported" to supported
                                            )
                                        )
                                    }
                                }
                            )
                        }
                        result.success(null)
                    }
                    "cancelSilenceAnalysis" -> {
                        val analysisId = call.argument<String>("analysisId")
                        silenceAnalyzer.cancel(analysisId)
                        result.success(null)
                    }
                    "trimVideoClip" -> {
                        val uri = call.argument<String>("uri").orEmpty()
                        val startMs = (call.argument<Number>("startMs")?.toLong()) ?: 0L
                        val endMs = (call.argument<Number>("endMs")?.toLong()) ?: 0L
                        val outputPath = call.argument<String>("outputPath").orEmpty()
                        ioExecutor.execute {
                            val outPath = clipExporter.trimVideoClip(uri, startMs, endMs, outputPath)
                            runOnUiThread { result.success(outPath) }
                        }
                    }
                    "extractAudioTrack" -> {
                        val uri = call.argument<String>("uri").orEmpty()
                        val outputFileName = call.argument<String>("outputFileName").orEmpty()
                        ioExecutor.execute {
                            val outPath = clipExporter.extractAudioTrack(uri, outputFileName)
                            runOnUiThread { result.success(outPath) }
                        }
                    }
                    "extractClipFrames" -> {
                        val uri = call.argument<String>("uri").orEmpty()
                        val startMs = (call.argument<Number>("startMs")?.toLong()) ?: 0L
                        val endMs = (call.argument<Number>("endMs")?.toLong()) ?: 0L
                        val fps = (call.argument<Number>("fps")?.toInt()) ?: 8
                        val maxWidth = (call.argument<Number>("maxWidth")?.toInt()) ?: 360
                        ioExecutor.execute {
                            val frames = clipExporter.extractClipFrames(uri, startMs, endMs, fps, maxWidth)
                            runOnUiThread { result.success(frames) }
                        }
                    }
                    "readUriBytes" -> {
                        val rawUri = call.argument<String>("uri").orEmpty()
                        ioExecutor.execute {
                            val bytes = readSafeUriBytes(rawUri)
                            runOnUiThread { result.success(bytes) }
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        registerMediaObserver()
    }

    private fun registerMediaObserver() {
        if (mediaObserver != null) return
        val observer = object : ContentObserver(Handler(Looper.getMainLooper())) {
            override fun onChange(selfChange: Boolean) {
                eventSink?.success(mapOf("type" to "mediaChanged"))
            }
        }
        runCatching {
            contentResolver.registerContentObserver(
                MediaStore.Video.Media.EXTERNAL_CONTENT_URI,
                true,
                observer
            )
            mediaObserver = observer
        }
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S && autoPipEnabled) {
            enterSystemPip(autoPipW, autoPipH)
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            REQ_DELETE_VIDEOS -> {
                val res = pendingDeleteResult ?: return
                val alreadySucceeded = pendingDeleteSucceeded
                val alreadyFailed = pendingDeleteFailed
                val alreadyDeleted = pendingDeleteAlreadyDeleted
                val consentUris = pendingDeleteConsentUris
                val folderPath = pendingDeleteFolderPath
                val removeDir = pendingDeleteFolderRemoveDir
                val isFolderOp = pendingDeleteIsFolderOp
                pendingDeleteResult = null
                pendingDeleteSucceeded = 0
                pendingDeleteFailed = 0
                pendingDeleteAlreadyDeleted = emptyList()
                pendingDeleteConsentUris = emptyList()
                pendingDeleteFolderPath = null
                pendingDeleteFolderRemoveDir = false
                pendingDeleteIsFolderOp = false
                if (isFolderOp) {
                    if (resultCode == RESULT_OK) {
                        if (removeDir && !folderPath.isNullOrBlank()) {
                            ioExecutor.execute {
                                fileManager.tryDeleteEmptyDirectory(folderPath)
                                runOnUiThread {
                                    res.success(
                                        mapOf(
                                            "success" to (alreadyFailed == 0),
                                            "deletedCount" to (alreadySucceeded + consentUris.size),
                                            "failedCount" to alreadyFailed
                                        )
                                    )
                                }
                            }
                        } else {
                            res.success(
                                mapOf(
                                    "success" to (alreadyFailed == 0),
                                    "deletedCount" to (alreadySucceeded + consentUris.size),
                                    "failedCount" to alreadyFailed
                                )
                            )
                        }
                    } else {
                        res.success(
                            mapOf(
                                "success" to false,
                                "deletedCount" to alreadySucceeded,
                                "failedCount" to (alreadyFailed + consentUris.size)
                            )
                        )
                    }
                } else if (resultCode == RESULT_OK) {
                    res.success(
                        mapOf(
                            "succeededCount" to (alreadySucceeded + consentUris.size),
                            "failedCount" to alreadyFailed,
                            "deletedUris" to (alreadyDeleted + consentUris)
                        )
                    )
                } else {
                    res.success(
                        mapOf(
                            "succeededCount" to alreadySucceeded,
                            "failedCount" to (alreadyFailed + consentUris.size),
                            "deletedUris" to alreadyDeleted
                        )
                    )
                }
            }
            REQ_WRITE_VIDEOS -> {
                val res = pendingWriteResult ?: return
                val prevSucceeded = pendingWriteSucceeded
                val prevFailed = pendingWriteFailed
                val prevMovedMap = pendingWriteMovedMap
                val consentItems = pendingWriteConsentItems
                val targetDir = pendingWriteTargetDir
                val sourceFolderPath = pendingWriteSourceFolderPath
                val isFolderOp = pendingWriteIsFolderOp
                pendingWriteResult = null
                pendingWriteSucceeded = 0
                pendingWriteFailed = 0
                pendingWriteMovedMap = emptyMap()
                pendingWriteConsentItems = emptyList()
                pendingWriteTargetDir = ""
                pendingWriteSourceFolderPath = null
                pendingWriteIsFolderOp = false
                if (resultCode == RESULT_OK) {
                    ioExecutor.execute {
                        val outcome = fileManager.moveVideos(consentItems, targetDir)
                        val totalFailed = prevFailed + outcome.failedCount
                        if (isFolderOp && totalFailed == 0 && !sourceFolderPath.isNullOrBlank()) {
                            fileManager.tryDeleteEmptyDirectory(sourceFolderPath)
                        }
                        runOnUiThread {
                            if (isFolderOp) {
                                res.success(
                                    mapOf(
                                        "success" to (totalFailed == 0),
                                        "succeededCount" to (prevSucceeded + outcome.succeededCount),
                                        "failedCount" to totalFailed,
                                        "newFolderPath" to targetDir,
                                        "movedUriMap" to (prevMovedMap + outcome.movedUriMap),
                                        "errorMessage" to outcome.errorMessage
                                    )
                                )
                            } else {
                                res.success(
                                    mapOf(
                                        "succeededCount" to (prevSucceeded + outcome.succeededCount),
                                        "failedCount" to totalFailed,
                                        "movedUriMap" to (prevMovedMap + outcome.movedUriMap),
                                        "errorMessage" to outcome.errorMessage
                                    )
                                )
                            }
                        }
                    }
                } else {
                    if (isFolderOp) {
                        res.success(
                            mapOf(
                                "success" to false,
                                "succeededCount" to prevSucceeded,
                                "failedCount" to (prevFailed + consentItems.size),
                                "newFolderPath" to targetDir,
                                "movedUriMap" to prevMovedMap
                            )
                        )
                    } else {
                        res.success(
                            mapOf(
                                "succeededCount" to prevSucceeded,
                                "failedCount" to (prevFailed + consentItems.size),
                                "movedUriMap" to prevMovedMap
                            )
                        )
                    }
                }
            }
        }
    }

    override fun onDestroy() {
        if (BackgroundPlaybackService.commandListener === remoteCommandListener) {
            BackgroundPlaybackService.commandListener = null
        }
        pendingDeleteResult?.error("DESTROYED", "Activity destroyed before consent completed", null)
        pendingDeleteResult = null
        pendingDeleteFolderPath = null
        pendingDeleteFolderRemoveDir = false
        pendingDeleteIsFolderOp = false
        pendingWriteResult?.error("DESTROYED", "Activity destroyed before consent completed", null)
        pendingWriteResult = null
        pendingWriteSourceFolderPath = null
        pendingWriteIsFolderOp = false
        if (pipReceiverRegistered) {
            runCatching { unregisterReceiver(pipActionReceiver) }
            pipReceiverRegistered = false
        }
        mediaObserver?.let { obs ->
            runCatching { contentResolver.unregisterContentObserver(obs) }
        }
        mediaObserver = null
        silenceAnalyzer.cancelAll()
        callExecutor.shutdown()
        super.onDestroy()
    }

    override fun onStop() {
        super.onStop()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && isInPictureInPictureMode) {
            eventSink?.success(mapOf("type" to "remoteCommand", "command" to "pipDismissed"))
        }
    }

    override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
        if (isKidsLockActive &&
            (keyCode == KeyEvent.KEYCODE_VOLUME_UP || keyCode == KeyEvent.KEYCODE_VOLUME_DOWN)
        ) {
            return true
        }
        return super.onKeyDown(keyCode, event)
    }

    override fun onPictureInPictureModeChanged(
        isInPictureInPictureMode: Boolean,
        newConfig: Configuration
    ) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        if (isInPictureInPictureMode) {
            refreshPipParams()
        }
        eventSink?.success(
            mapOf("type" to "pipChanged", "isInPip" to isInPictureInPictureMode)
        )
    }

    private fun isAndroidEmulator(): Boolean {
        return (Build.BRAND.startsWith("generic") && Build.DEVICE.startsWith("generic")) ||
            Build.FINGERPRINT.startsWith("generic") ||
            Build.FINGERPRINT.startsWith("unknown") ||
            Build.HARDWARE.contains("goldfish", ignoreCase = true) ||
            Build.HARDWARE.contains("ranchu", ignoreCase = true) ||
            Build.MODEL.contains("google_sdk", ignoreCase = true) ||
            Build.MODEL.contains("Emulator", ignoreCase = true) ||
            Build.MODEL.contains("Android SDK built for x86", ignoreCase = true) ||
            Build.MANUFACTURER.contains("Genymotion", ignoreCase = true) ||
            Build.PRODUCT.contains("sdk_gphone", ignoreCase = true) ||
            Build.PRODUCT.contains("emulator", ignoreCase = true) ||
            Build.PRODUCT.contains("simulator", ignoreCase = true)
    }

    private fun readAudioOutputName(): String {
        val am = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return "Speaker"
        val outputs = am.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        val btDevice = outputs.firstOrNull {
            it.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
                it.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO ||
                (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                    it.type == AudioDeviceInfo.TYPE_BLE_HEADSET)
        }
        if (btDevice != null) {
            return btDevice.productName?.toString()?.takeIf { it.isNotBlank() } ?: "Bluetooth"
        }
        val wiredDevice = outputs.firstOrNull {
            it.type == AudioDeviceInfo.TYPE_WIRED_HEADSET ||
                it.type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES ||
                (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                    it.type == AudioDeviceInfo.TYPE_USB_HEADSET)
        }
        if (wiredDevice != null) {
            return wiredDevice.productName?.toString()?.takeIf { it.isNotBlank() } ?: "Wired Headset"
        }
        return "Speaker"
    }

    private fun readDeviceCapabilities(): Map<String, Any> {
        val dm = getSystemService(Context.DISPLAY_SERVICE) as? DisplayManager
        val displayObj = dm?.getDisplay(Display.DEFAULT_DISPLAY)
            ?: if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) display else @Suppress("DEPRECATION") windowManager.defaultDisplay
        val metrics = resources.displayMetrics
        val widthPx = displayObj?.mode?.physicalWidth ?: metrics.widthPixels
        val heightPx = displayObj?.mode?.physicalHeight ?: metrics.heightPixels
        val refreshRate = displayObj?.supportedModes
            ?.maxOfOrNull { it.refreshRate }?.roundToInt()
            ?: displayObj?.mode?.refreshRate?.roundToInt()
            ?: 60
        val supportsHdr = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            displayObj?.isHdr == true
        } else {
            false
        }
        val supportsHdr10Plus = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            @Suppress("DEPRECATION")
            displayObj?.hdrCapabilities?.supportedHdrTypes?.contains(4) == true
        } else {
            false
        }
        val supportsPip = packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)
        val hasRealStylus = InputDevice.getDeviceIds().any { id ->
            val dev = InputDevice.getDevice(id)
            dev != null && (dev.sources and InputDevice.SOURCE_STYLUS) == InputDevice.SOURCE_STYLUS
        }
        val manufacturer = Build.MANUFACTURER.orEmpty()
        val model = Build.MODEL.orEmpty()
        val isSamsungStylus = manufacturer.contains("samsung", ignoreCase = true) &&
            (model.contains("S918", ignoreCase = true) ||
                model.contains("S928", ignoreCase = true) ||
                model.contains("S908", ignoreCase = true) ||
                model.contains("Ultra", ignoreCase = true) ||
                model.contains("Note", ignoreCase = true))
        val hasStylus = hasRealStylus || isSamsungStylus
        val isFlagship = refreshRate >= 120 || supportsHdr || maxOf(widthPx, heightPx) >= 2800
        return mapOf(
            "refreshRateHz" to refreshRate,
            "widthPx" to widthPx,
            "heightPx" to heightPx,
            "supportsHdr" to supportsHdr,
            "supportsHdr10Plus" to supportsHdr10Plus,
            "supportsPip" to supportsPip,
            "isFlagship" to isFlagship,
            "hasStylus" to hasStylus,
            "osLabel" to "Android ${Build.VERSION.RELEASE} (API ${Build.VERSION.SDK_INT})",
            "platformName" to "android",
            "manufacturer" to manufacturer,
            "deviceModel" to "$manufacturer $model".trim(),
            "audioEngineLabel" to "libmpv + FFmpeg"
        )
    }

    private fun buildPipActions(): List<RemoteAction> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return emptyList()
        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

        fun makeAction(
            iconRes: Int,
            title: String,
            actionName: String,
            requestCode: Int
        ): RemoteAction {
            val intent = Intent(actionName).setPackage(packageName)
            val pending = PendingIntent.getBroadcast(this, requestCode, intent, piFlags)
            val icon = Icon.createWithResource(this, iconRes)
            return RemoteAction(icon, title, title, pending)
        }

        val rewindLabel = getString(R.string.pip_action_rewind, pipSkipBackwardSec)
        val forwardLabel = getString(R.string.pip_action_forward, pipSkipForwardSec)
        val playPauseIcon = if (pipIsPlaying) R.drawable.ic_pip_pause else R.drawable.ic_pip_play
        val playPauseLabel = getString(
            if (pipIsPlaying) R.string.pip_action_pause else R.string.pip_action_play
        )

        val rewindAction = makeAction(
            R.drawable.ic_pip_rewind,
            rewindLabel,
            ACTION_PIP_REWIND,
            REQ_PIP_REWIND
        )
        val playPauseAction = makeAction(
            playPauseIcon,
            playPauseLabel,
            ACTION_PIP_TOGGLE_PLAY,
            REQ_PIP_TOGGLE_PLAY
        )
        val forwardAction = makeAction(
            R.drawable.ic_pip_forward,
            forwardLabel,
            ACTION_PIP_FORWARD,
            REQ_PIP_FORWARD
        )
        val isRtl = resources.configuration.layoutDirection == View.LAYOUT_DIRECTION_RTL
        return if (isRtl) {
            listOf(forwardAction, playPauseAction, rewindAction)
        } else {
            listOf(rewindAction, playPauseAction, forwardAction)
        }
    }

    private fun buildPipParams(
        aspectW: Int,
        aspectH: Int,
        autoEnter: Boolean
    ): PictureInPictureParams {
        val builder = PictureInPictureParams.Builder()
            .setAspectRatio(Rational(16, 9))
            .setActions(buildPipActions())
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setAutoEnterEnabled(autoEnter)
            builder.setSeamlessResizeEnabled(true)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && pipTitle.isNotBlank()) {
            builder.setTitle(pipTitle)
        }
        return builder.build()
    }

    private fun refreshPipParams() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        if (!packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)) return
        val canUpdate = isInPictureInPictureMode || Build.VERSION.SDK_INT >= Build.VERSION_CODES.S
        if (!canUpdate) return
        runCatching {
            setPictureInPictureParams(buildPipParams(autoPipW, autoPipH, autoPipEnabled))
        }
    }

    private fun enterSystemPip(aspectW: Int, aspectH: Int): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        if (!packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)) return false
        return runCatching {
            val params = buildPipParams(aspectW, aspectH, autoPipEnabled)
            enterPictureInPictureMode(params)
        }.getOrDefault(false)
    }

    private fun updateAutoPip(enabled: Boolean, aspectW: Int, aspectH: Int) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        if (!packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)) return
        val canUpdate = isInPictureInPictureMode || Build.VERSION.SDK_INT >= Build.VERSION_CODES.S
        if (!canUpdate) return
        runCatching {
            setPictureInPictureParams(buildPipParams(aspectW, aspectH, enabled))
        }
    }

    private fun clampAspectRatio(w: Int, h: Int): Rational {
        val ratio = w.toFloat() / h.toFloat()
        return when {
            ratio < 0.42f -> Rational(42, 100)
            ratio > 2.38f -> Rational(238, 100)
            else -> Rational(w, h)
        }
    }

    private fun readSafeUriBytes(rawUri: String): ByteArray? {
        if (!UriSafetyGuard.isPlayableOrReadableUri(this, rawUri)) return null
        return runCatching {
            val uri = Uri.parse(rawUri)
            val maxBytes = 5 * 1024 * 1024
            contentResolver.openInputStream(uri)?.use { input ->
                val out = java.io.ByteArrayOutputStream()
                val buf = ByteArray(8192)
                var total = 0
                while (true) {
                    val n = input.read(buf)
                    if (n <= 0) break
                    total += n
                    if (total > maxBytes) return@runCatching null
                    out.write(buf, 0, n)
                }
                out.toByteArray()
            }
        }.getOrNull()
    }

    private fun resolveSafeDisplayName(rawUri: String): String? {
        if (rawUri.isBlank()) return null
        return runCatching {
            val uri = Uri.parse(rawUri)
            if (uri.scheme.equals("content", ignoreCase = true)) {
                contentResolver.query(
                    uri,
                    arrayOf(OpenableColumns.DISPLAY_NAME),
                    null,
                    null,
                    null
                )?.use { cursor ->
                    val col = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (col >= 0 && cursor.moveToFirst()) {
                        val name = cursor.getString(col)
                        if (!name.isNullOrBlank()) return@runCatching name
                    }
                }
            }
            if (uri.scheme.equals("file", ignoreCase = true) && !uri.path.isNullOrBlank()) {
                return@runCatching File(uri.path!!).name
            }
            uri.lastPathSegment?.takeIf { it.isNotBlank() }
        }.getOrNull()
    }

    private fun extractSafeUri(intent: Intent?): String? {
        val widgetUri = intent?.getStringExtra(ContinueWatchingWidgetProvider.EXTRA_WIDGET_URI)
        if (!widgetUri.isNullOrBlank() && UriSafetyGuard.isPlayableOrReadableUri(this, widgetUri)) {
            return widgetUri
        }
        if (intent?.action != Intent.ACTION_VIEW) return null
        val uri: Uri = intent.data ?: return null
        val raw = uri.toString()
        return if (UriSafetyGuard.isPlayableOrReadableUri(this, raw)) raw else null
    }

    @Suppress("DEPRECATION")
    private fun extractSafeUriList(intent: Intent?): List<String>? {
        if (intent?.action != Intent.ACTION_SEND_MULTIPLE) return null
        val collected = ArrayList<String>()
        val seen = HashSet<String>()
        val streamList = intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
        if (streamList != null) {
            for (u in streamList) {
                val raw = u.toString()
                if (UriSafetyGuard.isPlayableOrReadableUri(this, raw) && seen.add(raw)) {
                    collected.add(raw)
                }
            }
        }
        val clip = intent.clipData
        if (clip != null) {
            for (i in 0 until clip.itemCount) {
                val raw = clip.getItemAt(i).uri?.toString().orEmpty()
                if (raw.isNotEmpty() &&
                    UriSafetyGuard.isPlayableOrReadableUri(this, raw) &&
                    seen.add(raw)
                ) {
                    collected.add(raw)
                }
            }
        }
        return if (collected.isNotEmpty()) collected else null
    }

    private fun readExternalStorageVolumes(): List<Map<String, Any>> {
        val results = ArrayList<Map<String, Any>>()
        val sm = getSystemService(Context.STORAGE_SERVICE) as? StorageManager ?: return results
        val volumes = sm.storageVolumes
        for (vol in volumes) {
            val path = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                vol.directory?.absolutePath
            } else {
                runCatching {
                    val m = vol.javaClass.getMethod("getPath")
                    m.invoke(vol) as? String
                }.getOrNull()
            }
            if (path.isNullOrBlank()) continue
            val desc = runCatching { vol.getDescription(this) }.getOrNull()
                ?.takeIf { it.isNotBlank() } ?: File(path).name.ifBlank { "Storage" }
            results.add(
                mapOf(
                    "name" to desc,
                    "path" to path,
                    "isRemovable" to vol.isRemovable,
                    "isPrimary" to vol.isPrimary
                )
            )
        }
        return results
    }

    private fun browseSafeDirectory(dirPath: String): List<Map<String, Any>> {
        if (dirPath.isBlank() ||
            UriSafetyGuard.hasTraversalSegment(dirPath) ||
            UriSafetyGuard.isInsideAppPrivateDir(this, dirPath)
        ) {
            return emptyList()
        }
        val dir = File(dirPath)
        if (!dir.exists() || !dir.isDirectory) return emptyList()
        val mediaExts = setOf(
            "mp4", "mkv", "mov", "webm", "avi", "ts", "flv", "wmv", "m4v", "3gp",
            "mp3", "m4a", "flac", "wav", "ogg", "aac", "opus"
        )
        val entries = dir.listFiles() ?: return emptyList()
        val out = ArrayList<Map<String, Any>>()
        for (f in entries.sortedWith(compareBy({ !it.isDirectory }, { it.name.lowercase() }))) {
            if (f.name.startsWith(".")) continue
            if (!f.isDirectory) {
                val ext = f.extension.lowercase()
                if (ext !in mediaExts) continue
            }
            out.add(
                mapOf(
                    "name" to f.name,
                    "path" to f.absolutePath,
                    "contentUri" to Uri.fromFile(f).toString(),
                    "isDirectory" to f.isDirectory,
                    "sizeBytes" to if (f.isDirectory) 0L else f.length(),
                    "modifiedAtSec" to (f.lastModified() / 1000L)
                )
            )
        }
        return out
    }
}

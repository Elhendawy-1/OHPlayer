package com.ohplayer.app

import android.app.NotificationChannel
import android.app.NotificationManager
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
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.provider.Settings
import android.util.Rational
import android.view.Display
import android.view.InputDevice
import android.view.KeyEvent
import android.view.View
import android.view.WindowManager
import androidx.activity.result.IntentSenderRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import androidx.core.graphics.drawable.IconCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.roundToInt

class MainActivity : FlutterFragmentActivity() {

    private val methodChannelName = "com.ohplayer.app/platform"
    private val eventChannelName = "com.ohplayer.app/events"
    private val mainHandler = Handler(Looper.getMainLooper())

    private var eventSink: EventChannel.EventSink? = null
    private var initialExternalUri: String? = null
    private var initialExternalUriQueue: List<String>? = null
    private var initialExternalPayload: Map<String, Any?>? = null
    private var initialQuickAction: String? = null
    @Volatile
    private var initialShortcutPayload: Map<String, Any>? = null
    private val bufferedNewIntentEvents = mutableListOf<Map<String, Any?>>()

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

    private val callExecutor = PlatformCallExecutor(mainHandler)
    private val mediaScanner by lazy { LocalMediaScanner(applicationContext) }
    private val volumeRegistry by lazy { StorageVolumeRegistry(applicationContext) }
    private val fileOps by lazy { UnifiedFileOpsManager(applicationContext, volumeRegistry) }
    private val recycleBin by lazy { RecycleBinNativeManager(applicationContext, volumeRegistry, fileOps) }
    private val shareBridge by lazy { ShareBridge(applicationContext) }
    private val legacyFileManager by lazy { VideoFileManager(applicationContext) }
    private val thumbnailEngine by lazy { NativeThumbnailEngine(applicationContext) }
    private val silenceAnalyzer by lazy { NativeSilenceAnalyzer(applicationContext) }
    private val loudnessAnalyzer by lazy { NativeAudioLoudnessAnalyzer(applicationContext) }
    private val clipExporter by lazy { NativeClipExporter(applicationContext) }
    private val audioLyricsAndTags by lazy { NativeAudioLyricsAndTags(applicationContext) }
    private val audioCutter by lazy { NativeAudioCutter(applicationContext) }

    private var videoMediaObserver: ContentObserver? = null
    private var audioMediaObserver: ContentObserver? = null
    private val activeFileOps = ConcurrentHashMap<String, AtomicBoolean>()

    // Modern ActivityResult state slots (zero deprecated startIntentSenderForResult / onActivityResult)
    private var pendingConsentAction: ((Boolean) -> Unit)? = null
    private var pendingConsentResult: MethodChannel.Result? = null
    private var pendingSafTreeResult: MethodChannel.Result? = null
    private var pendingPickDocResult: MethodChannel.Result? = null

    private val intentSenderLauncher = registerForActivityResult(
        ActivityResultContracts.StartIntentSenderForResult()
    ) { res ->
        val action = pendingConsentAction
        pendingConsentAction = null
        pendingConsentResult = null
        action?.invoke(res.resultCode == RESULT_OK)
    }

    private val openDocumentTreeLauncher = registerForActivityResult(
        ActivityResultContracts.StartActivityForResult()
    ) { res ->
        val result = pendingSafTreeResult ?: return@registerForActivityResult
        pendingSafTreeResult = null
        val treeUri = res.data?.data
        if (res.resultCode != RESULT_OK || treeUri == null) {
            result.success(null)
            return@registerForActivityResult
        }
        val flags = res.data?.flags ?: (
            Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
            )
        callExecutor.runAsync(result, callExecutor.ioExecutor) {
            volumeRegistry.takePersistableTreePermission(treeUri.toString(), flags)
        }
    }

    private val openDocumentLauncher = registerForActivityResult(
        ActivityResultContracts.StartActivityForResult()
    ) { res ->
        val result = pendingPickDocResult ?: return@registerForActivityResult
        pendingPickDocResult = null
        if (res.resultCode != RESULT_OK || res.data == null) {
            result.success(emptyList<Map<String, Any>>())
            return@registerForActivityResult
        }
        val uris = ArrayList<Uri>()
        res.data?.data?.let { uris.add(it) }
        val clip = res.data?.clipData
        if (clip != null) {
            for (i in 0 until clip.itemCount) {
                clip.getItemAt(i).uri?.let { u ->
                    if (u !in uris) uris.add(u)
                }
            }
        }
        val takeFlags = (res.data?.flags ?: 0) and Intent.FLAG_GRANT_READ_URI_PERMISSION
        callExecutor.runAsync(result, callExecutor.ioExecutor) {
            val picked = ArrayList<Map<String, Any>>()
            for (u in uris) {
                if (takeFlags != 0) {
                    runCatching {
                        contentResolver.takePersistableUriPermission(u, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                }
                val info = volumeRegistry.inspectStreamableUri(u.toString())
                if (info != null) {
                    picked.add(info)
                }
            }
            picked
        }
    }

    companion object {
        private const val REQ_PIP_REWIND = 4201
        private const val REQ_PIP_TOGGLE_PLAY = 4202
        private const val REQ_PIP_FORWARD = 4203
        private const val REQ_PIP_CYCLE_SPEED = 4204
        private const val REQ_OPEN_UPDATE_SHEET = 4205
        private const val UPDATE_AVAILABLE_CHANNEL_ID = "oh_app_updates"
        private const val UPDATE_AVAILABLE_NOTIFICATION_ID = 1005
        private const val EXTRA_OPEN_UPDATE_SHEET = "oh_open_update_sheet"
        private const val ACTION_PIP_REWIND = "com.ohplayer.app.ACTION_PIP_REWIND"
        private const val ACTION_PIP_TOGGLE_PLAY = "com.ohplayer.app.ACTION_PIP_TOGGLE_PLAY"
        private const val ACTION_PIP_FORWARD = "com.ohplayer.app.ACTION_PIP_FORWARD"
        private const val ACTION_PIP_CYCLE_SPEED = "com.ohplayer.app.ACTION_PIP_CYCLE_SPEED"

        const val EXTRA_SHORTCUT_TYPE = "oh_shortcut_type"
        const val EXTRA_SHORTCUT_ID = "oh_shortcut_id"
        const val EXTRA_SHORTCUT_LABEL = "oh_shortcut_label"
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
            emitEvent(mapOf("type" to "remoteCommand", "command" to cmd))
        }
    }

    private val remoteCommandListener: (String) -> Unit = { cmd ->
        emitEvent(mapOf("type" to "remoteCommand", "command" to cmd))
    }

    private val richMediaCommandListener: (Map<String, Any>) -> Unit = { payload ->
        val event = LinkedHashMap<String, Any>(payload.size + 1)
        event["type"] = "media_command"
        event.putAll(payload)
        emitEvent(event)
    }

    private val clipExportCancelListener: (String) -> Unit = { exportId ->
        NativeClipExporter.cancelExportStatic(exportId)
        emitEvent(mapOf("type" to "clipExportCancelled", "exportId" to exportId))
    }

    private val updateDownloadEventListener: (Map<String, Any?>) -> Unit = { payload ->
        runOnUiThread { eventSink?.success(payload) }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        captureColdStartIntent(intent)
        BackgroundPlaybackService.commandListener = remoteCommandListener
        BackgroundPlaybackService.richCommandListener = richMediaCommandListener
        ClipExportForegroundService.cancelListener = clipExportCancelListener
        UpdateDownloadService.eventListener = updateDownloadEventListener
        registerPipActionReceiver()
        scheduleStartupTempCleanup()
        handleInstallApkExtra(intent)
    }

    private fun scheduleStartupTempCleanup() {
        runCatching {
            callExecutor.ioExecutor.execute {
                runCatching { NativeClipExporter.cleanupStaleExportTempFiles(applicationContext) }
                runCatching { shareBridge.cleanupSharedArchives() }
            }
        }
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
        val quickAction = intent.getStringExtra("oh_quick_action")?.takeIf { it.isNotBlank() }
        val shortcutLaunch = extractShortcutLaunchPayload(intent)
        val openUpdateSheet = intent.getBooleanExtra(EXTRA_OPEN_UPDATE_SHEET, false)
        val payload = extractIncomingPayload(intent)
        if (shortcutLaunch != null) {
            super.onNewIntent(intent)
            clearShortcutLaunchExtras(intent)
            setIntent(intent)
            dispatchOrBufferNewIntentEvent(
                mapOf(
                    "type" to "shortcut_launch",
                    "targetType" to shortcutLaunch["targetType"],
                    "targetId" to shortcutLaunch["targetId"],
                    "label" to shortcutLaunch["label"]
                )
            )
        } else if (quickAction != null) {
            super.onNewIntent(intent)
            setIntent(intent)
            dispatchOrBufferNewIntentEvent(mapOf("type" to "quickAction", "action" to quickAction))
        } else if (openUpdateSheet) {
            super.onNewIntent(intent)
            intent.removeExtra(EXTRA_OPEN_UPDATE_SHEET)
            setIntent(intent)
            dispatchOrBufferNewIntentEvent(mapOf("type" to "openUpdateSheet"))
        } else if (payload != null) {
            // Strip intent data before super.onNewIntent so Flutter's deep-link router ignores content:// URIs
            super.onNewIntent(Intent(intent).setData(null))
            setIntent(intent)
            @Suppress("UNCHECKED_CAST")
            val uris = (payload["uris"] as? List<String>).orEmpty()
            val isQueue = payload["isQueue"] == true && uris.size > 1
            val event = LinkedHashMap<String, Any?>(payload)
            if (isQueue) {
                event["type"] = "externalUriQueue"
                event["uris"] = uris
            } else if (uris.isNotEmpty()) {
                event["type"] = "externalUri"
                event["uri"] = uris.first()
            }
            dispatchOrBufferNewIntentEvent(event)
        } else {
            super.onNewIntent(intent)
            setIntent(intent)
            handleInstallApkExtra(intent)
        }
    }

    private fun handleInstallApkExtra(intent: Intent?) {
        val apkPath = intent?.getStringExtra(UpdateDownloadService.EXTRA_INSTALL_APK_PATH)
        if (!apkPath.isNullOrBlank()) {
            intent.removeExtra(UpdateDownloadService.EXTRA_INSTALL_APK_PATH)
            launchSafeApkInstaller(apkPath)
        }
    }

    private fun captureColdStartIntent(intent: Intent?) {
        if (intent?.getBooleanExtra(EXTRA_OPEN_UPDATE_SHEET, false) == true) {
            intent.removeExtra(EXTRA_OPEN_UPDATE_SHEET)
            dispatchOrBufferNewIntentEvent(mapOf("type" to "openUpdateSheet"))
        }
        initialQuickAction = intent?.getStringExtra("oh_quick_action")?.takeIf { it.isNotBlank() }
        initialShortcutPayload = extractShortcutLaunchPayload(intent)
        val payload = extractIncomingPayload(intent)
        initialExternalPayload = payload
        @Suppress("UNCHECKED_CAST")
        val uris = (payload?.get("uris") as? List<String>).orEmpty()
        if (payload?.get("isQueue") == true && uris.size > 1) {
            initialExternalUriQueue = uris
            initialExternalUri = null
        } else if (uris.isNotEmpty()) {
            initialExternalUri = uris.first()
            initialExternalUriQueue = null
        }
    }

    private fun extractIncomingPayload(intent: Intent?): Map<String, Any?>? {
        if (intent == null) return null
        val widgetUri = intent.getStringExtra(ContinueWatchingWidgetProvider.EXTRA_WIDGET_URI)
        if (!widgetUri.isNullOrBlank() && UriSafetyGuard.isPlayableOrReadableUri(this, widgetUri)) {
            val mediaType = intent.getStringExtra(ContinueWatchingWidgetProvider.EXTRA_WIDGET_MEDIA_TYPE)
                ?.takeIf { it.isNotBlank() } ?: "video"
            val title = intent.getStringExtra(ContinueWatchingWidgetProvider.EXTRA_WIDGET_TITLE)
                ?.takeIf { it.isNotBlank() } ?: resolveSafeDisplayName(widgetUri) ?: "Media"
            val posMs = intent.getLongExtra(ContinueWatchingWidgetProvider.EXTRA_WIDGET_POSITION_MS, 0L)
                .coerceAtLeast(0L)
            val item = mapOf<String, Any>(
                "uri" to widgetUri,
                "displayName" to title,
                "mimeType" to if (mediaType == "audio") "audio/*" else "video/*",
                "mediaType" to mediaType,
                "sizeBytes" to 0L,
                "positionMs" to posMs
            )
            return mapOf(
                "source" to "widget",
                "action" to (intent.action ?: "WIDGET_RESUME"),
                "isQueue" to false,
                "items" to listOf(item),
                "uris" to listOf(widgetUri),
                "mediaType" to mediaType,
                "positionMs" to posMs,
                "title" to title,
                "rejectedCount" to 0
            )
        }
        val parsed = shareBridge.parseIncomingIntent(intent) ?: return null
        return parsed + mapOf("source" to "intent")
    }

    private fun dispatchOrBufferNewIntentEvent(event: Map<String, Any?>) {
        mainHandler.post {
            val sink = eventSink
            if (sink != null) {
                sink.success(event)
            } else {
                bufferedNewIntentEvents.add(event)
            }
        }
    }

    private fun emitEvent(event: Map<String, Any?>) {
        mainHandler.post {
            runCatching { eventSink?.success(event) }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val videoPlugin = com.alexmercerind.media_kit_video.MediaKitVideoPlugin::class.java
        if (flutterEngine.plugins.has(videoPlugin)) {
            flutterEngine.plugins.remove(videoPlugin)
            flutterEngine.plugins.add(SessionVideoPlugin())
        }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, eventChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    if (events != null && bufferedNewIntentEvents.isNotEmpty()) {
                        val pending = ArrayList(bufferedNewIntentEvents)
                        bufferedNewIntentEvents.clear()
                        for (evt in pending) {
                            events.success(evt)
                        }
                    }
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, methodChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // --- Device & Display ---
                    "getDeviceCapabilities" -> result.success(readDeviceCapabilities())
                    "isAndroidEmulator" -> result.success(isAndroidEmulator())
                    "getDeviceAbis" -> result.success(Build.SUPPORTED_ABIS.toList())
                    "getAudioOutputName" -> result.success(readAudioOutputName())
                    "getIosDocumentsDirectory" -> result.success(null)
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

                    // --- Picture-in-Picture ---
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
                        result.success(
                            mapOf(
                                "supported" to ok,
                                "fallback" to if (ok) "none" else "in_app_mini_player"
                            )
                        )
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

                    // --- Background Audio / MediaSession ---
                    "startBackgroundAudio" -> {
                        val intent = buildBackgroundServiceIntent(BackgroundPlaybackService.ACTION_START, call)
                        runCatching { ContextCompat.startForegroundService(this, intent) }
                        if (call.argument<Boolean>("moveToBack") == true) {
                            runOnUiThread { moveTaskToBack(true) }
                        }
                        result.success(null)
                    }
                    "updateNowPlaying", "updateBackgroundNowPlaying" -> {
                        if (BackgroundPlaybackService.isRunning) {
                            val intent = buildBackgroundServiceIntent(BackgroundPlaybackService.ACTION_UPDATE, call)
                            runCatching { startService(intent) }
                        }
                        result.success(null)
                    }
                    "stopBackgroundAudio" -> {
                        if (BackgroundPlaybackService.isRunning) {
                            BackgroundPlaybackService.isRunning = false
                            runCatching { stopService(Intent(this, BackgroundPlaybackService::class.java)) }
                        }
                        result.success(null)
                    }

                    // --- Incoming Intents & URI Resolution ---
                    "getInitialExternalUri" -> {
                        result.success(initialExternalUri)
                        initialExternalUri = null
                    }
                    "getInitialExternalUriQueue" -> {
                        result.success(initialExternalUriQueue)
                        initialExternalUriQueue = null
                    }
                    "getInitialExternalPayload" -> {
                        val payload = initialExternalPayload
                        initialExternalPayload = null
                        initialExternalUri = null
                        initialExternalUriQueue = null
                        result.success(payload)
                    }
                    "getInitialQuickAction" -> {
                        result.success(initialQuickAction)
                        initialQuickAction = null
                    }
                    "resolveUriDisplayName" -> {
                        val rawUri = call.argument<String>("uri").orEmpty()
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            resolveSafeDisplayName(rawUri)
                        }
                    }
                    "readUriBytes" -> {
                        val rawUri = call.argument<String>("uri").orEmpty()
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            readSafeUriBytes(rawUri)
                        }
                    }

                    // --- Continue Watching Widget (Single + Multi-Item Video & Audio) ---
                    "updateContinueWatchingWidget" -> {
                        val uri = call.argument<String>("uri").orEmpty()
                        val title = call.argument<String>("title").orEmpty()
                        val positionMs = (call.argument<Number>("positionMs")?.toLong()) ?: 0L
                        val durationMs = (call.argument<Number>("durationMs")?.toLong()) ?: 0L
                        val folderName = call.argument<String>("folderName").orEmpty()
                        val mediaType = call.argument<String>("mediaType") ?: "video"
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            ContinueWatchingWidgetProvider.saveAndRefresh(
                                context = applicationContext,
                                uri = uri,
                                title = title,
                                positionMs = positionMs,
                                durationMs = durationMs,
                                folderName = folderName,
                                mediaType = mediaType
                            )
                            null
                        }
                    }
                    "updateContinueWatchingWidgetItems" -> {
                        val itemsJson = call.argument<String>("itemsJson") ?: "[]"
                        val maxItems = (call.argument<Number>("maxItems")?.toInt()) ?: 5
                        val accentColor = call.argument<Number>("accentColorInt")?.toInt()
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            ContinueWatchingWidgetProvider.saveItemsAndRefresh(
                                context = applicationContext,
                                itemsJson = itemsJson,
                                maxItems = maxItems,
                                accentColorInt = accentColor
                            )
                            null
                        }
                    }
                    "clearContinueWatchingWidget" -> {
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            ContinueWatchingWidgetProvider.clearWidget(applicationContext)
                            null
                        }
                    }
                    "setWidgetMaxItems" -> {
                        val maxItems = (call.argument<Number>("maxItems")?.toInt()) ?: 5
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            ContinueWatchingWidgetProvider.setMaxItems(applicationContext, maxItems)
                            null
                        }
                    }
                    "setWidgetAccentColor" -> {
                        val colorInt = (call.argument<Number>("colorInt")?.toInt()) ?: 0xFF4C9AFF.toInt()
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            ContinueWatchingWidgetProvider.updateAccentColor(applicationContext, colorInt)
                            null
                        }
                    }
                    "pinContinueWatchingWidget" -> {
                        runOnUiThread {
                            result.success(ContinueWatchingWidgetProvider.requestPinWidget(this))
                        }
                    }

                    // --- App Updates ---
                    "canInstallPackages" -> {
                        val canInstall = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            packageManager.canRequestPackageInstalls()
                        } else true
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
                        } else false
                        result.success(opened)
                    }
                    "installDownloadedApk" -> {
                        val rawPath = call.argument<String>("filePath").orEmpty()
                        result.success(launchSafeApkInstaller(rawPath))
                    }

                    // --- External Storage & SAF ---
                    "getExternalStorageVolumes" -> {
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            volumeRegistry.getStorageVolumes()
                        }
                    }
                    "requestSafTreeAccess" -> {
                        val initialUuid = call.argument<String>("volumeUuid")
                        if (pendingSafTreeResult != null) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        pendingSafTreeResult = result
                        runCatching {
                            val intent = volumeRegistry.buildOpenDocumentTreeIntent(initialUuid)
                            openDocumentTreeLauncher.launch(intent)
                        }.onFailure {
                            pendingSafTreeResult = null
                            result.success(null)
                        }
                    }
                    "releaseSafTreeAccess" -> {
                        val treeUri = call.argument<String>("treeUri").orEmpty()
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            volumeRegistry.releasePersistableTreePermission(treeUri)
                        }
                    }
                    "listPersistedSafTrees" -> {
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            volumeRegistry.listPersistedTreeUris()
                        }
                    }
                    "pickDocumentZeroCopy" -> {
                        val allowMultiple = call.argument<Boolean>("allowMultiple") ?: false
                        val mimeTypes = call.argument<List<String>>("mimeTypes")
                            ?.filter { it.isNotBlank() }
                            ?.toTypedArray()
                            ?: arrayOf("video/*", "audio/*", "application/x-matroska", "application/mp4", "application/ogg")
                        if (pendingPickDocResult != null) {
                            result.success(emptyList<Map<String, Any>>())
                            return@setMethodCallHandler
                        }
                        pendingPickDocResult = result
                        runCatching {
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "*/*"
                                putExtra(Intent.EXTRA_MIME_TYPES, mimeTypes)
                                putExtra(Intent.EXTRA_ALLOW_MULTIPLE, allowMultiple)
                                addFlags(
                                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                        Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
                                )
                            }
                            openDocumentLauncher.launch(intent)
                        }.onFailure {
                            pendingPickDocResult = null
                            result.success(emptyList<Map<String, Any>>())
                        }
                    }
                    "browseDirectory", "browseSafeDirectory" -> {
                        val dirPath = call.argument<String>("path")
                            ?: call.argument<String>("dirPath")
                            ?: ""
                        val treeUri = call.argument<String>("treeUri")
                        val parentDocId = call.argument<String>("parentDocumentId")
                        val includeNonMedia = call.argument<Boolean>("includeNonMedia") ?: false
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            volumeRegistry.browseDirectory(
                                dirPath = dirPath,
                                treeUri = treeUri,
                                parentDocumentId = parentDocId,
                                includeNonMedia = includeNonMedia
                            )
                        }
                    }
                    "inspectStreamableUri" -> {
                        val rawUri = call.argument<String>("uri").orEmpty()
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            volumeRegistry.inspectStreamableUri(rawUri)
                        }
                    }

                    // --- Media Scanner & Dedicated Thumbnail Executor ---
                    "scanLocalVideos" -> {
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            mediaScanner.scanLocalVideos()
                        }
                    }
                    "scanLocalAudio" -> {
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            mediaScanner.scanLocalAudio()
                        }
                    }
                    "findSidecarSubtitle" -> {
                        val title = call.argument<String>("title").orEmpty()
                        val filePath = call.argument<String>("filePath")
                        val parentTreeUri = call.argument<String>("parentTreeUri")
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            mediaScanner.findSidecarSubtitle(
                                videoTitleOrFileName = title,
                                videoFilePath = filePath,
                                videoParentTreeUri = parentTreeUri
                            )
                        }
                    }
                    "getVideoThumbnail", "extractVideoFrame" -> {
                        val uri = call.argument<String>("uri").orEmpty()
                        val timeMs = (call.argument<Number>("timeMs")?.toLong()) ?: 1000L
                        val width = (call.argument<Number>("width")?.toInt()) ?: 480
                        val height = (call.argument<Number>("height")?.toInt()) ?: 270
                        callExecutor.runAsync(result, callExecutor.thumbnailExecutor) {
                            if (uri.isNotBlank()) {
                                thumbnailEngine.getThumbnailBytes(uri, timeMs, width, height)
                            } else null
                        }
                    }

                    // --- Unified File & Folder Operations ---
                    "getTargetFolders" -> {
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            fileOps.getTargetFolders()
                        }
                    }
                    "createVideoFolder" -> {
                        val parentPath = call.argument<String>("parentPath").orEmpty()
                        val folderName = call.argument<String>("folderName").orEmpty()
                        val parentTreeUri = call.argument<String>("parentTreeUri")
                        val parentDocId = call.argument<String>("parentDocumentId")
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            val res = fileOps.createFolder(
                                parentPath = parentPath,
                                rawFolderName = folderName,
                                parentTreeUri = parentTreeUri,
                                parentDocumentId = parentDocId
                            )
                            if (res["success"] == true) res else null
                        }
                    }
                    "createFolder" -> {
                        val parentPath = call.argument<String>("parentPath").orEmpty()
                        val folderName = call.argument<String>("folderName").orEmpty()
                        val parentTreeUri = call.argument<String>("parentTreeUri")
                        val parentDocId = call.argument<String>("parentDocumentId")
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            fileOps.createFolder(parentPath, folderName, parentTreeUri, parentDocId)
                        }
                    }
                    "renameVideo" -> handleRenameVideo(call, result)
                    "renameFolder" -> handleRenameFolder(call, result)
                    "checkFileConflicts" -> {
                        val items = call.argument<List<Map<String, String>>>("items").orEmpty()
                        val targetDirPath = call.argument<String>("targetDirPath").orEmpty()
                        val targetTreeUri = call.argument<String>("targetTreeUri")
                        val targetDocId = call.argument<String>("targetDocumentId")
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            fileOps.checkConflicts(items, targetDirPath, targetTreeUri, targetDocId)
                        }
                    }
                    "copyFiles" -> handleCopyFiles(call, result)
                    "moveVideos" -> handleMoveVideos(call, result)
                    "moveFolder" -> handleMoveFolder(call, result)
                    "getFolderStats" -> {
                        val folderPath = call.argument<String>("folderPath").orEmpty()
                        val treeUri = call.argument<String>("treeUri")
                        val documentId = call.argument<String>("documentId")
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            fileOps.getFolderStats(folderPath, treeUri, documentId)
                        }
                    }
                    "cancelFileOperation" -> {
                        val opId = call.argument<String>("opId")
                        if (opId.isNullOrBlank()) {
                            activeFileOps.values.forEach { it.set(true) }
                        } else {
                            activeFileOps[opId]?.set(true)
                        }
                        result.success(true)
                    }

                    // --- Legacy Direct Delete (Preserved for compatibility) ---
                    "deleteVideos" -> handleLegacyDeleteVideos(call, result)
                    "deleteFolder" -> handleLegacyDeleteFolder(call, result)

                    // --- 30-Day Recycle Bin ---
                    "moveToRecycleBin" -> handleMoveToRecycleBin(call, result)
                    "restoreFromRecycleBin" -> handleRestoreFromRecycleBin(call, result)
                    "permanentlyDeleteStaged" -> {
                        val stagedPaths = call.argument<List<String>>("stagedPaths").orEmpty()
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            recycleBin.permanentlyDelete(stagedPaths)
                        }
                    }
                    "purgeExpiredRecycleBin" -> {
                        val expiredPaths = call.argument<List<String>>("expiredStagedPaths").orEmpty()
                        val activePaths = call.argument<List<String>>("activeStagedPaths").orEmpty().toSet()
                        val sweepOrphans = call.argument<Boolean>("sweepOrphans") ?: false
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            recycleBin.purgeOrphanedAndExpired(expiredPaths, activePaths, sweepOrphans)
                        }
                    }

                    // --- Native Android Sharesheet ---
                    "shareMedia" -> {
                        val items = call.argument<List<Map<String, String>>>("items").orEmpty()
                        val chooserTitle = call.argument<String>("chooserTitle")?.ifBlank { "Share" } ?: "Share"
                        runOnUiThread {
                            result.success(shareBridge.shareMedia(this, items, chooserTitle))
                        }
                    }
                    "shareFolderAsZip" -> handleShareFolderAsZip(call, result)

                    // --- Silence Analysis ---
                    "startSilenceAnalysis" -> {
                        val analysisId = call.argument<String>("analysisId").orEmpty()
                        val uri = call.argument<String>("uri").orEmpty()
                        val startFromMs = (call.argument<Number>("startFromMs")?.toLong()) ?: 0L
                        val audioTrackIndex = (call.argument<Number>("audioTrackIndex")?.toInt()) ?: 1
                        val configMap = call.argument<Map<String, Any?>>("config")
                        if (analysisId.isNotBlank() && uri.isNotBlank()) {
                            if (configMap != null) {
                                val config = SkipSilenceConfig(
                                    sensitivity = configMap["sensitivity"] as? String ?: "balanced",
                                    minSilenceMs = (configMap["minSilenceMs"] as? Number)?.toLong() ?: 650L,
                                    retainedPauseMs = (configMap["retainedPauseMs"] as? Number)?.toLong() ?: 200L,
                                    speechPaddingMs = (configMap["speechPaddingMs"] as? Number)?.toLong() ?: 150L,
                                    musicAware = configMap["musicAware"] as? Boolean ?: true
                                )
                                silenceAnalyzer.startAnalysis(
                                    analysisId = analysisId,
                                    uriString = uri,
                                    startFromMs = startFromMs,
                                    audioTrackIndex = audioTrackIndex,
                                    config = config,
                                    onBatch = { id, batch ->
                                        emitEvent(
                                            mapOf(
                                                "type" to "silenceIntervals",
                                                "analysisId" to id,
                                                "intervals" to batch
                                            )
                                        )
                                    },
                                    onDone = { id, supported ->
                                        emitEvent(
                                            mapOf(
                                                "type" to "silenceAnalysisDone",
                                                "analysisId" to id,
                                                "supported" to supported
                                            )
                                        )
                                    }
                                )
                            } else {
                                silenceAnalyzer.startAnalysis(
                                    analysisId = analysisId,
                                    uriString = uri,
                                    startFromMs = startFromMs,
                                    audioTrackIndex = audioTrackIndex,
                                    onBatch = { id, batch ->
                                        emitEvent(
                                            mapOf(
                                                "type" to "silenceIntervals",
                                                "analysisId" to id,
                                                "intervals" to batch
                                            )
                                        )
                                    },
                                    onDone = { id, supported ->
                                        emitEvent(
                                            mapOf(
                                                "type" to "silenceAnalysisDone",
                                                "analysisId" to id,
                                                "supported" to supported
                                            )
                                        )
                                    }
                                )
                            }
                        }
                        result.success(null)
                    }
                    "cancelSilenceAnalysis" -> {
                        val analysisId = call.argument<String>("analysisId")
                        silenceAnalyzer.cancel(analysisId)
                        result.success(null)
                    }

                    // --- Audio Loudness & ReplayGain Analysis ---
                    "analyzeAudioLoudness" -> {
                        val uri = call.argument<String>("uri").orEmpty()
                        val targetDbfs = (call.argument<Number>("targetDbfs")?.toDouble()) ?: -18.0
                        if (uri.isBlank()) {
                            result.success(null)
                        } else {
                            callExecutor.runAsync(result, callExecutor.ioExecutor) {
                                loudnessAnalyzer.analyzeLoudness(uri, targetDbfs)
                            }
                        }
                    }

                    // --- Clip Export (Legacy + V2 Progress/Cancel/Transcode/Disk-GIF) ---
                    "trimVideoClip" -> {
                        val uri = call.argument<String>("uri").orEmpty()
                        val startMs = (call.argument<Number>("startMs")?.toLong()) ?: 0L
                        val endMs = (call.argument<Number>("endMs")?.toLong()) ?: 0L
                        val outputPath = call.argument<String>("outputPath").orEmpty()
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            clipExporter.trimVideoClip(uri, startMs, endMs, outputPath)
                        }
                    }
                    "extractAudioTrack" -> {
                        val uri = call.argument<String>("uri").orEmpty()
                        val outputFileName = call.argument<String>("outputFileName").orEmpty()
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            clipExporter.extractAudioTrack(uri, outputFileName)
                        }
                    }
                    "extractClipFrames" -> {
                        val uri = call.argument<String>("uri").orEmpty()
                        val startMs = (call.argument<Number>("startMs")?.toLong()) ?: 0L
                        val endMs = (call.argument<Number>("endMs")?.toLong()) ?: 0L
                        val fps = (call.argument<Number>("fps")?.toInt()) ?: 8
                        val maxWidth = (call.argument<Number>("maxWidth")?.toInt()) ?: 360
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            clipExporter.extractClipFrames(uri, startMs, endMs, fps, maxWidth)
                        }
                    }
                    "exportMp4Clip" -> {
                        val exportId = call.argument<String>("exportId")?.ifBlank { null } ?: "mp4_${UUID.randomUUID()}"
                        val uri = call.argument<String>("uri").orEmpty()
                        val startMs = (call.argument<Number>("startMs")?.toLong()) ?: 0L
                        val endMs = (call.argument<Number>("endMs")?.toLong()) ?: 0L
                        val outputPath = call.argument<String>("outputPath").orEmpty()
                        val mode = call.argument<String>("mode") ?: NativeClipExporter.MODE_FAST_REMUX
                        val maxHeight = (call.argument<Number>("maxHeight")?.toInt()) ?: 0
                        val videoBitrateMbps = (call.argument<Number>("videoBitrateMbps")?.toDouble()) ?: 0.0
                        val fps = (call.argument<Number>("fps")?.toInt()) ?: 0
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            clipExporter.exportMp4Clip(
                                exportId = exportId,
                                uriString = uri,
                                startMs = startMs,
                                endMs = endMs,
                                outputPath = outputPath,
                                mode = mode,
                                maxHeight = maxHeight,
                                videoBitrateMbps = videoBitrateMbps,
                                fps = fps,
                                onProgress = { pct, status, etaMs ->
                                    emitEvent(
                                        mapOf(
                                            "type" to "clipExportProgress",
                                            "exportId" to exportId,
                                            "format" to "mp4",
                                            "percent" to pct,
                                            "status" to status,
                                            "etaMs" to etaMs
                                        )
                                    )
                                }
                            )
                        }
                    }
                    "exportGifToFile" -> {
                        val exportId = call.argument<String>("exportId")?.ifBlank { null } ?: "gif_${UUID.randomUUID()}"
                        val uri = call.argument<String>("uri").orEmpty()
                        val startMs = (call.argument<Number>("startMs")?.toLong()) ?: 0L
                        val endMs = (call.argument<Number>("endMs")?.toLong()) ?: 0L
                        val outputPath = call.argument<String>("outputPath").orEmpty()
                        val fps = (call.argument<Number>("fps")?.toInt()) ?: 10
                        val maxWidth = (call.argument<Number>("maxWidth")?.toInt()) ?: 480
                        val quality = call.argument<String>("quality") ?: "medium"
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            clipExporter.exportGifToFile(
                                exportId = exportId,
                                uriString = uri,
                                startMs = startMs,
                                endMs = endMs,
                                outputPath = outputPath,
                                fps = fps,
                                maxWidth = maxWidth,
                                quality = quality,
                                onProgress = { pct, status, etaMs ->
                                    emitEvent(
                                        mapOf(
                                            "type" to "clipExportProgress",
                                            "exportId" to exportId,
                                            "format" to "gif",
                                            "percent" to pct,
                                            "status" to status,
                                            "etaMs" to etaMs
                                        )
                                    )
                                }
                            )
                        }
                    }
                    "exportGifFramesToDisk" -> {
                        val exportId = call.argument<String>("exportId")?.ifBlank { null } ?: "gif_frames_${UUID.randomUUID()}"
                        val uri = call.argument<String>("uri").orEmpty()
                        val startMs = (call.argument<Number>("startMs")?.toLong()) ?: 0L
                        val endMs = (call.argument<Number>("endMs")?.toLong()) ?: 0L
                        val fps = (call.argument<Number>("fps")?.toInt()) ?: 10
                        val maxWidth = (call.argument<Number>("maxWidth")?.toInt()) ?: 480
                        val quality = call.argument<String>("quality") ?: "medium"
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            clipExporter.exportGifFramesToDisk(
                                exportId = exportId,
                                uriString = uri,
                                startMs = startMs,
                                endMs = endMs,
                                fps = fps,
                                maxWidth = maxWidth,
                                quality = quality,
                                onProgress = { pct, status, etaMs ->
                                    emitEvent(
                                        mapOf(
                                            "type" to "clipExportProgress",
                                            "exportId" to exportId,
                                            "format" to "gif",
                                            "percent" to pct,
                                            "status" to status,
                                            "etaMs" to etaMs
                                        )
                                    )
                                }
                            )
                        }
                    }
                    "extractAudioTrackV2" -> {
                        val exportId = call.argument<String>("exportId")?.ifBlank { null } ?: "audio_${UUID.randomUUID()}"
                        val uri = call.argument<String>("uri").orEmpty()
                        val outputFileName = call.argument<String>("outputFileName").orEmpty()
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            clipExporter.extractAudioTrack(
                                exportId = exportId,
                                uriString = uri,
                                outputFileName = outputFileName,
                                onProgress = { pct, status, etaMs ->
                                    emitEvent(
                                        mapOf(
                                            "type" to "clipExportProgress",
                                            "exportId" to exportId,
                                            "format" to "audio",
                                            "percent" to pct,
                                            "status" to status,
                                            "etaMs" to etaMs
                                        )
                                    )
                                }
                            )
                        }
                    }
                    "cancelClipExport" -> {
                        val exportId = call.argument<String>("exportId")
                        val cancelled = if (exportId.isNullOrBlank()) {
                            NativeClipExporter.cancelAllExportsStatic()
                            true
                        } else {
                            NativeClipExporter.cancelExportStatic(exportId)
                        }
                        result.success(cancelled)
                    }

                    // --- Audio Artwork & Dynamic Accent ---
                    "getAudioArtwork" -> {
                        val uri = call.argument<String>("uri").orEmpty()
                        val albumId = (call.argument<Number>("albumId")?.toLong()) ?: 0L
                        val maxDim = (call.argument<Number>("maxDim")?.toInt()) ?: 512
                        callExecutor.runAsync(result, callExecutor.thumbnailExecutor) {
                            mediaScanner.getAudioArtwork(uri, albumId, maxDim)
                        }
                    }

                    // --- Pro Audio: Lyrics, Tag Editor+, Audio Cutter, Widget, Notification & Shortcuts ---
                    "readAudioLyrics" -> {
                        val uri = call.argument<String>("uri").orEmpty()
                        val filePath = call.argument<String>("filePath").orEmpty()
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            audioLyricsAndTags.readAudioLyrics(uri, filePath)
                        }
                    }
                    "writeSidecarLyrics" -> {
                        val filePath = call.argument<String>("filePath").orEmpty()
                        val content = call.argument<String>("content").orEmpty()
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            audioLyricsAndTags.writeSidecarLyrics(filePath, content)
                        }
                    }
                    "writeAudioTags" -> {
                        val uri = call.argument<String>("uri").orEmpty()
                        val filePath = call.argument<String>("filePath").orEmpty()
                        val nestedTags = call.argument<Map<String, Any?>>("tags")
                        val tagsMap: Map<String, Any?> = nestedTags ?: linkedMapOf<String, Any?>().apply {
                            val keys = listOf(
                                "title", "artist", "album", "albumArtist",
                                "genre", "year", "trackNumber", "comment",
                                "coverPath", "clearCover"
                            )
                            for (k in keys) {
                                if (call.hasArgument(k)) {
                                    put(k, call.argument<Any?>(k))
                                }
                            }
                        }
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            audioLyricsAndTags.writeAudioTags(uri, filePath, tagsMap)
                        }
                    }
                    "extractAudioWaveform" -> {
                        val uri = call.argument<String>("uri").orEmpty()
                        val sampleCount = (call.argument<Number>("sampleCount")?.toInt()) ?: 72
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            audioCutter.extractAudioWaveform(uri, sampleCount)
                        }
                    }
                    "cutAudioFile" -> {
                        val uri = call.argument<String>("uri").orEmpty()
                        val startMs = (call.argument<Number>("startMs")?.toLong()) ?: 0L
                        val endMs = (call.argument<Number>("endMs")?.toLong()) ?: 0L
                        val outputName = call.argument<String>("outputName").orEmpty()
                        val format = call.argument<String>("format") ?: "m4a"
                        val fadeInMs = (call.argument<Number>("fadeInMs")?.toInt()) ?: 0
                        val fadeOutMs = (call.argument<Number>("fadeOutMs")?.toInt()) ?: 0
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            audioCutter.cutAudioFile(
                                uriString = uri,
                                startMs = startMs,
                                endMs = endMs,
                                outputName = outputName,
                                format = format,
                                fadeInMs = fadeInMs,
                                fadeOutMs = fadeOutMs
                            )
                        }
                    }
                    "updateAudioNotificationActions" -> {
                        val isFavorite = call.argument<Boolean>("isFavorite") ?: false
                        val shuffleEnabled = call.argument<Boolean>("shuffleEnabled") ?: false
                        val repeatMode = call.argument<String>("repeatMode") ?: "off"
                        val showFavorite = call.argument<Boolean>("showFavorite") ?: true
                        val showShuffle = call.argument<Boolean>("showShuffle") ?: true
                        val showRepeat = call.argument<Boolean>("showRepeat") ?: false
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            BackgroundPlaybackService.updateCustomActionConfig(
                                context = applicationContext,
                                isFavorite = isFavorite,
                                shuffleEnabled = shuffleEnabled,
                                repeatMode = repeatMode,
                                showFavorite = showFavorite,
                                showShuffle = showShuffle,
                                showRepeat = showRepeat
                            )
                        }
                    }
                    "updateAudioWidget" -> {
                        val uri = call.argument<String>("uri").orEmpty()
                        val title = call.argument<String>("title").orEmpty()
                        val artist = call.argument<String>("artist").orEmpty()
                        val album = call.argument<String>("album").orEmpty()
                        val isPlaying = call.argument<Boolean>("isPlaying") ?: false
                        val isFavorite = call.argument<Boolean>("isFavorite") ?: false
                        val shuffleEnabled = call.argument<Boolean>("shuffleEnabled") ?: false
                        val repeatMode = call.argument<String>("repeatMode") ?: "off"
                        val positionMs = (call.argument<Number>("positionMs")?.toLong()) ?: 0L
                        val durationMs = (call.argument<Number>("durationMs")?.toLong()) ?: 0L
                        val customCoverPath = call.argument<String>("customCoverPath")
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            OHAudioWidgetProvider.saveAndRefresh(
                                context = applicationContext,
                                uri = uri,
                                title = title,
                                artist = artist,
                                album = album,
                                isPlaying = isPlaying,
                                isFavorite = isFavorite,
                                shuffleEnabled = shuffleEnabled,
                                repeatMode = repeatMode,
                                positionMs = positionMs,
                                durationMs = durationMs,
                                customCoverPath = customCoverPath
                            )
                            true
                        }
                    }
                    "requestPinAudioWidget" -> {
                        runOnUiThread {
                            result.success(OHAudioWidgetProvider.requestPinWidget(this))
                        }
                    }
                    "consumePendingWidgetFavorite" -> {
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            OHAudioWidgetProvider.consumePendingFavorite(applicationContext)
                        }
                    }
                    "pinAudioShortcut" -> {
                        val shortcutId = call.argument<String>("shortcutId").orEmpty()
                        val label = call.argument<String>("label").orEmpty()
                        val targetType = call.argument<String>("targetType").orEmpty()
                        val targetId = call.argument<String>("targetId").orEmpty()
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            pinAudioHomeShortcut(shortcutId, label, targetType, targetId)
                        }
                    }
                    "renameAudioFolder" -> {
                        val folderPath = call.argument<String>("folderPath").orEmpty()
                        val newName = call.argument<String>("newName").orEmpty()
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            renameAudioFolderSafely(folderPath, newName)
                        }
                    }
                    "getInitialShortcutLaunch" -> {
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            val payload = initialShortcutPayload
                            initialShortcutPayload = null
                            payload
                        }
                    }
                    "getSystemDynamicAccentColor" -> {
                        val colorInt = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            runCatching {
                                ContextCompat.getColor(this, android.R.color.system_accent1_500)
                            }.getOrNull()
                        } else null
                        result.success(colorInt)
                    }

                    // --- Native MediaStore Trash (API 30+) ---
                    "isMediaStoreTrashSupported" -> {
                        val uri = call.argument<String>("uri").orEmpty()
                        result.success(recycleBin.isMediaStoreTrashSupported(uri))
                    }
                    "queryNativeTrashState" -> {
                        val uris = call.argument<List<String>>("uris").orEmpty()
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            recycleBin.queryNativeTrashState(uris)
                        }
                    }
                    "requestNativeTrash" -> {
                        val uris = call.argument<List<String>>("uris").orEmpty()
                            .mapNotNull { runCatching { Uri.parse(it) }.getOrNull() }
                        val trashed = call.argument<Boolean>("trashed") ?: true
                        val sender = recycleBin.buildNativeTrashIntent(uris, trashed)
                        if (sender == null) {
                            result.success(false)
                        } else if (pendingConsentAction != null) {
                            result.success(false)
                        } else {
                            pendingConsentResult = result
                            pendingConsentAction = { approved -> result.success(approved) }
                            runCatching {
                                intentSenderLauncher.launch(IntentSenderRequest.Builder(sender).build())
                            }.onFailure {
                                pendingConsentAction = null
                                pendingConsentResult = null
                                result.success(false)
                            }
                        }
                    }
                    "requestNativeDelete" -> {
                        val uris = call.argument<List<String>>("uris").orEmpty()
                            .mapNotNull { runCatching { Uri.parse(it) }.getOrNull() }
                        val sender = recycleBin.buildNativeDeleteIntent(uris)
                        if (sender == null) {
                            result.success(false)
                        } else if (pendingConsentAction != null) {
                            result.success(false)
                        } else {
                            pendingConsentResult = result
                            pendingConsentAction = { approved -> result.success(approved) }
                            runCatching {
                                intentSenderLauncher.launch(IntentSenderRequest.Builder(sender).build())
                            }.onFailure {
                                pendingConsentAction = null
                                pendingConsentResult = null
                                result.success(false)
                            }
                        }
                    }

                    // --- Background Update Download Service & Verified External Browser ---
                    "openExternalUrl" -> {
                        val rawUrl = call.argument<String>("url").orEmpty()
                        result.success(openValidatedExternalUrl(rawUrl))
                    }
                    "startUpdateDownload" -> {
                        val url = call.argument<String>("url").orEmpty()
                        val version = call.argument<String>("version").orEmpty()
                        val fileName = call.argument<String>("fileName").orEmpty()
                        val sha256 = call.argument<String>("sha256").orEmpty()
                        if (!UpdateDownloadService.isAllowedUpdateUrl(url)) {
                            result.success(false)
                        } else {
                            UpdateDownloadService.startDownload(this, url, version, fileName, sha256)
                            result.success(true)
                        }
                    }
                    "pauseUpdateDownload" -> {
                        UpdateDownloadService.pauseDownload(this)
                        result.success(true)
                    }
                    "resumeUpdateDownload" -> {
                        val url = call.argument<String>("url")
                        val version = call.argument<String>("version")
                        val fileName = call.argument<String>("fileName")
                        val sha256 = call.argument<String>("sha256")
                        if (!url.isNullOrBlank() && !UpdateDownloadService.isAllowedUpdateUrl(url)) {
                            result.success(false)
                        } else {
                            UpdateDownloadService.resumeDownload(this, url, version, fileName, sha256)
                            result.success(true)
                        }
                    }
                    "cancelUpdateDownload" -> {
                        UpdateDownloadService.cancelDownload(this)
                        result.success(true)
                    }
                    "showUpdateAvailableNotification" -> {
                        val version = call.argument<String>("version").orEmpty().trim()
                        val title = call.argument<String>("title").orEmpty().trim()
                        val body = call.argument<String>("body").orEmpty().trim()
                        val isUrgent = call.argument<Boolean>("isUrgent") ?: false
                        result.success(showUpdateAvailableNotification(version, title, body, isUrgent))
                    }

                    else -> result.notImplemented()
                }
            }

        registerMediaObservers()
        startStorageMonitoring()
    }

    // --- File Ops, Recycle Bin & Share Handlers with Safe Async & Consent Round-Trip ---

    private fun handleRenameVideo(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        val contentUri = call.argument<String>("contentUri").orEmpty()
        val filePath = call.argument<String>("filePath").orEmpty()
        val newDisplayName = call.argument<String>("newDisplayName").orEmpty()
        val treeUri = call.argument<String>("treeUri")
        runOnIoSafe(result) {
            val outcome = fileOps.renameFile(contentUri, filePath, newDisplayName, treeUri)
            @Suppress("UNCHECKED_CAST")
            val consentList = (outcome["pendingConsentUris"] as? List<String>).orEmpty().mapNotNull {
                runCatching { Uri.parse(it) }.getOrNull()
            }
            if (consentList.isNotEmpty() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                launchWriteConsent(
                    result = result,
                    uris = consentList,
                    onApproved = {
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            fileOps.renameFile(contentUri, filePath, newDisplayName, treeUri)
                        }
                    },
                    onDenied = {
                        result.success(
                            mapOf(
                                "success" to false,
                                "errorCode" to "consent_denied",
                                "errorMessage" to "Permission denied"
                            )
                        )
                    }
                )
            } else {
                mainHandler.post { result.success(outcome) }
            }
        }
    }

    private fun handleRenameFolder(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        val folderPath = call.argument<String>("folderPath").orEmpty()
        val newFolderName = call.argument<String>("newFolderName").orEmpty()
        val childItems = call.argument<List<Map<String, String>>>("items").orEmpty()
        val treeUri = call.argument<String>("treeUri")
        val folderDocUri = call.argument<String>("folderDocumentUri")
        runOnIoSafe(result) {
            val outcome = fileOps.renameFolder(folderPath, newFolderName, childItems, treeUri, folderDocUri)
            @Suppress("UNCHECKED_CAST")
            val consentList = (outcome["pendingConsentUris"] as? List<String>).orEmpty().mapNotNull {
                runCatching { Uri.parse(it) }.getOrNull()
            }
            if (consentList.isNotEmpty() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                launchWriteConsent(
                    result = result,
                    uris = consentList,
                    onApproved = {
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            fileOps.renameFolder(folderPath, newFolderName, childItems, treeUri, folderDocUri)
                        }
                    },
                    onDenied = {
                        result.success(
                            mapOf(
                                "success" to false,
                                "errorCode" to "consent_denied",
                                "errorMessage" to "Permission denied"
                            )
                        )
                    }
                )
            } else {
                mainHandler.post { result.success(outcome) }
            }
        }
    }

    private fun handleCopyFiles(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        val opId = call.argument<String>("opId")?.ifBlank { null } ?: "copy_${UUID.randomUUID()}"
        val items = call.argument<List<Map<String, String>>>("items").orEmpty()
        val targetDirPath = call.argument<String>("targetDirPath").orEmpty()
        val targetTreeUri = call.argument<String>("targetTreeUri")
        val targetDocId = call.argument<String>("targetDocumentId")
        val conflictPolicy = call.argument<String>("conflictPolicy") ?: "keepBoth"
        val includeSidecars = call.argument<Boolean>("includeSidecars") ?: true
        val cancelFlag = AtomicBoolean(false)
        activeFileOps[opId] = cancelFlag

        callExecutor.runAsync(result, callExecutor.ioExecutor) {
            try {
                fileOps.copyItems(
                    items = items,
                    targetDirPath = targetDirPath,
                    targetTreeUri = targetTreeUri,
                    targetDocumentId = targetDocId,
                    conflictPolicy = conflictPolicy,
                    includeSidecars = includeSidecars,
                    progressCb = { done, total, bytes, totalBytes, name ->
                        emitEvent(
                            mapOf(
                                "type" to "fileOpProgress",
                                "opId" to opId,
                                "operation" to "copy",
                                "completed" to done,
                                "total" to total,
                                "bytesCopied" to bytes,
                                "totalBytes" to totalBytes,
                                "currentName" to name
                            )
                        )
                    },
                    cancelFlag = cancelFlag
                ).toMap()
            } finally {
                activeFileOps.remove(opId)
            }
        }
    }

    private fun handleMoveVideos(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        val opId = call.argument<String>("opId")?.ifBlank { null } ?: "move_${UUID.randomUUID()}"
        val items = call.argument<List<Map<String, String>>>("items").orEmpty()
        val targetDirPath = call.argument<String>("targetDirPath").orEmpty()
        val targetTreeUri = call.argument<String>("targetTreeUri")
        val targetDocId = call.argument<String>("targetDocumentId")
        val conflictPolicy = call.argument<String>("conflictPolicy") ?: "keepBoth"
        val includeSidecars = call.argument<Boolean>("includeSidecars") ?: true
        val cancelFlag = AtomicBoolean(false)
        activeFileOps[opId] = cancelFlag

        runOnIoSafe(result) {
            val outcome = try {
                fileOps.moveItems(
                    items = items,
                    targetDirPath = targetDirPath,
                    targetTreeUri = targetTreeUri,
                    targetDocumentId = targetDocId,
                    conflictPolicy = conflictPolicy,
                    includeSidecars = includeSidecars,
                    progressCb = { done, total, bytes, totalBytes, name ->
                        emitEvent(
                            mapOf(
                                "type" to "fileOpProgress",
                                "opId" to opId,
                                "operation" to "move",
                                "completed" to done,
                                "total" to total,
                                "bytesCopied" to bytes,
                                "totalBytes" to totalBytes,
                                "currentName" to name
                            )
                        )
                    },
                    cancelFlag = cancelFlag
                )
            } finally {
                activeFileOps.remove(opId)
            }

            if (outcome.pendingConsentUris.isNotEmpty() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val retryItems = outcome.pendingConsentItems
                val verifiedCopies = retryItems.filter { !it["_verifiedDestPath"].isNullOrBlank() || !it["_verifiedDestUri"].isNullOrBlank() }
                if (verifiedCopies.size == retryItems.size && verifiedCopies.isNotEmpty()) {
                    // Cross-storage verified copies only need OS delete consent on the original source URIs
                    launchDeleteConsent(
                        result = result,
                        uris = outcome.pendingConsentUris,
                        onApproved = {
                            val mergedUris = LinkedHashMap(outcome.migratedUriMap)
                            val mergedPaths = LinkedHashMap(outcome.migratedPathMap)
                            for (it in verifiedCopies) {
                                val oldU = it["contentUri"].orEmpty()
                                val newU = it["_verifiedDestUri"].orEmpty()
                                val oldP = it["filePath"].orEmpty()
                                val newP = it["_verifiedDestPath"].orEmpty()
                                if (oldU.isNotEmpty() && newU.isNotEmpty()) mergedUris[oldU] = newU
                                if (oldP.isNotEmpty() && newP.isNotEmpty()) mergedPaths[oldP] = newP
                            }
                            result.success(
                                FileBatchOutcome(
                                    success = outcome.failedCount == 0 && outcome.conflicts.isEmpty(),
                                    succeededCount = outcome.succeededCount + verifiedCopies.size,
                                    failedCount = outcome.failedCount,
                                    skippedCount = outcome.skippedCount,
                                    migratedUriMap = mergedUris,
                                    migratedPathMap = mergedPaths,
                                    conflicts = outcome.conflicts
                                ).toMap()
                            )
                        },
                        onDenied = {
                            // Rollback verified copies on denied source delete consent
                            callExecutor.runAsync(result, callExecutor.ioExecutor) {
                                for (it in verifiedCopies) {
                                    val destP = it["_verifiedDestPath"].orEmpty()
                                    val destU = it["_verifiedDestUri"].orEmpty()
                                    if (!targetTreeUri.isNullOrBlank() && destU.startsWith("content://")) {
                                        runCatching { android.provider.DocumentsContract.deleteDocument(contentResolver, Uri.parse(destU)) }
                                    } else if (destP.isNotBlank()) {
                                        runCatching { File(destP).delete() }
                                    }
                                }
                                outcome.copy(
                                    success = false,
                                    failedCount = outcome.failedCount + verifiedCopies.size,
                                    pendingConsentUris = emptyList(),
                                    errorCode = "consent_denied"
                                ).toMap()
                            }
                        }
                    )
                } else {
                    launchWriteConsent(
                        result = result,
                        uris = outcome.pendingConsentUris,
                        onApproved = {
                            callExecutor.runAsync(result, callExecutor.ioExecutor) {
                                val retry = fileOps.moveItems(
                                    items = retryItems,
                                    targetDirPath = targetDirPath,
                                    targetTreeUri = targetTreeUri,
                                    targetDocumentId = targetDocId,
                                    conflictPolicy = conflictPolicy,
                                    includeSidecars = includeSidecars
                                )
                                val totalFailed = outcome.failedCount + retry.failedCount + retry.pendingConsentUris.size
                                FileBatchOutcome(
                                    success = totalFailed == 0 && retry.conflicts.isEmpty() && outcome.conflicts.isEmpty(),
                                    succeededCount = outcome.succeededCount + retry.succeededCount,
                                    failedCount = totalFailed,
                                    skippedCount = outcome.skippedCount + retry.skippedCount,
                                    migratedUriMap = outcome.migratedUriMap + retry.migratedUriMap,
                                    migratedPathMap = outcome.migratedPathMap + retry.migratedPathMap,
                                    conflicts = outcome.conflicts + retry.conflicts,
                                    errorMessage = retry.errorMessage ?: outcome.errorMessage
                                ).toMap()
                            }
                        },
                        onDenied = {
                            result.success(
                                outcome.copy(
                                    success = false,
                                    failedCount = outcome.failedCount + retryItems.size,
                                    pendingConsentUris = emptyList(),
                                    errorCode = "consent_denied"
                                ).toMap()
                            )
                        }
                    )
                }
            } else {
                mainHandler.post { result.success(outcome.toMap()) }
            }
        }
    }

    private fun handleMoveFolder(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        val sourceFolderPath = call.argument<String>("sourceFolderPath").orEmpty()
        val folderName = call.argument<String>("folderName").orEmpty()
        val targetParentPath = call.argument<String>("targetParentPath").orEmpty()
        val targetTreeUri = call.argument<String>("targetTreeUri")
        val targetDocId = call.argument<String>("targetDocumentId")
        val sourceTreeUri = call.argument<String>("sourceTreeUri").orEmpty()
        val sourceDocId = call.argument<String>("sourceDocumentId").orEmpty()
        val conflictPolicy = call.argument<String>("conflictPolicy") ?: "keepBoth"

        val folderItem = mapOf(
            "contentUri" to sourceFolderPath,
            "filePath" to sourceFolderPath,
            "displayName" to folderName,
            "isDirectory" to "true",
            "treeUri" to sourceTreeUri,
            "documentId" to sourceDocId
        )

        runOnIoSafe(result) {
            val outcome = fileOps.moveItems(
                items = listOf(folderItem),
                targetDirPath = targetParentPath,
                targetTreeUri = targetTreeUri,
                targetDocumentId = targetDocId,
                conflictPolicy = conflictPolicy,
                includeSidecars = true
            )
            val cleanName = UriSafetyGuard.sanitizeFolderName(folderName)
            val newFolderPath = if (targetTreeUri.isNullOrBlank()) {
                File(targetParentPath.trim().ifEmpty {
                    File(android.os.Environment.getExternalStorageDirectory(), "Movies").absolutePath
                }, cleanName).absolutePath
            } else {
                cleanName
            }
            if (outcome.pendingConsentUris.isNotEmpty() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val retryItems = outcome.pendingConsentItems
                launchWriteConsent(
                    result = result,
                    uris = outcome.pendingConsentUris,
                    onApproved = {
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            val retry = fileOps.moveItems(
                                items = retryItems,
                                targetDirPath = targetParentPath,
                                targetTreeUri = targetTreeUri,
                                targetDocumentId = targetDocId,
                                conflictPolicy = conflictPolicy,
                                includeSidecars = true
                            )
                            val totalFailed = outcome.failedCount + retry.failedCount + retry.pendingConsentUris.size
                            retry.copy(
                                success = totalFailed == 0,
                                succeededCount = outcome.succeededCount + retry.succeededCount,
                                failedCount = totalFailed,
                                migratedUriMap = outcome.migratedUriMap + retry.migratedUriMap,
                                migratedPathMap = outcome.migratedPathMap + retry.migratedPathMap
                            ).toMap() + mapOf("newFolderPath" to newFolderPath)
                        }
                    },
                    onDenied = {
                        result.success(
                            outcome.copy(
                                success = false,
                                failedCount = outcome.failedCount + retryItems.size,
                                pendingConsentUris = emptyList(),
                                errorCode = "consent_denied"
                            ).toMap() + mapOf("newFolderPath" to newFolderPath)
                        )
                    }
                )
            } else {
                mainHandler.post { result.success(outcome.toMap() + mapOf("newFolderPath" to newFolderPath)) }
            }
        }
    }

    private fun handleMoveToRecycleBin(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        val opId = call.argument<String>("opId")?.ifBlank { null } ?: "trash_${UUID.randomUUID()}"
        @Suppress("UNCHECKED_CAST")
        val items = (call.argument<List<Map<String, Any?>>>("items")).orEmpty()
        val cancelFlag = AtomicBoolean(false)
        activeFileOps[opId] = cancelFlag

        runOnIoSafe(result) {
            val outcome = try {
                recycleBin.moveToRecycleBin(
                    items = items,
                    progressCb = { done, total, bytes, totalBytes, name ->
                        emitEvent(
                            mapOf(
                                "type" to "fileOpProgress",
                                "opId" to opId,
                                "operation" to "trash",
                                "completed" to done,
                                "total" to total,
                                "bytesCopied" to bytes,
                                "totalBytes" to totalBytes,
                                "currentName" to name
                            )
                        )
                    },
                    cancelFlag = cancelFlag
                )
            } finally {
                activeFileOps.remove(opId)
            }

            if (outcome.pendingConsentUris.isNotEmpty() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                launchDeleteConsent(
                    result = result,
                    uris = outcome.pendingConsentUris,
                    onApproved = {
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            recycleBin.finalizePendingTrashConsent(outcome.pendingConsentEntries, approved = true)
                            val allEntries = outcome.stagedEntries + outcome.pendingConsentEntries
                            mapOf(
                                "success" to (outcome.failedCount == 0),
                                "stagedEntries" to allEntries,
                                "succeededCount" to allEntries.size,
                                "failedCount" to outcome.failedCount,
                                "cancelled" to false,
                                "errorCode" to null,
                                "errorMessage" to outcome.errorMessage
                            )
                        }
                    },
                    onDenied = {
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            recycleBin.finalizePendingTrashConsent(outcome.pendingConsentEntries, approved = false)
                            mapOf(
                                "success" to false,
                                "stagedEntries" to outcome.stagedEntries,
                                "succeededCount" to outcome.stagedEntries.size,
                                "failedCount" to (outcome.failedCount + outcome.pendingConsentEntries.size),
                                "cancelled" to false,
                                "errorCode" to "consent_denied",
                                "errorMessage" to "Delete permission denied"
                            )
                        }
                    }
                )
            } else {
                mainHandler.post { result.success(outcome.toMap()) }
            }
        }
    }

    private fun handleRestoreFromRecycleBin(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        val opId = call.argument<String>("opId")?.ifBlank { null } ?: "restore_${UUID.randomUUID()}"
        @Suppress("UNCHECKED_CAST")
        val entries = (call.argument<List<Map<String, Any?>>>("entries")).orEmpty()
        val conflictPolicy = call.argument<String>("conflictPolicy") ?: "ask"
        val fallbackDir = call.argument<String>("fallbackDir")
        val cancelFlag = AtomicBoolean(false)
        activeFileOps[opId] = cancelFlag

        callExecutor.runAsync(result, callExecutor.ioExecutor) {
            try {
                recycleBin.restoreFromRecycleBin(
                    entries = entries,
                    conflictPolicy = conflictPolicy,
                    fallbackDir = fallbackDir,
                    progressCb = { done, total, name ->
                        emitEvent(
                            mapOf(
                                "type" to "fileOpProgress",
                                "opId" to opId,
                                "operation" to "restore",
                                "completed" to done,
                                "total" to total,
                                "bytesCopied" to 0L,
                                "totalBytes" to 0L,
                                "currentName" to name
                            )
                        )
                    },
                    cancelFlag = cancelFlag
                ).toMap()
            } finally {
                activeFileOps.remove(opId)
            }
        }
    }

    private fun handleShareFolderAsZip(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        val opId = call.argument<String>("opId")?.ifBlank { null } ?: "zip_${UUID.randomUUID()}"
        val folderPath = call.argument<String>("folderPath").orEmpty()
        val items = call.argument<List<Map<String, String>>>("items").orEmpty()
        val archiveName = call.argument<String>("archiveName")?.ifBlank { null } ?: "OHPlayer_Folder"
        val chooserTitle = call.argument<String>("chooserTitle")?.ifBlank { null } ?: "Share Archive"
        val cancelFlag = AtomicBoolean(false)
        activeFileOps[opId] = cancelFlag

        callExecutor.runAsync(result, callExecutor.ioExecutor) {
            try {
                shareBridge.shareFolderAsZip(
                    activity = this,
                    folderPath = folderPath,
                    items = items,
                    archiveName = archiveName,
                    chooserTitle = chooserTitle,
                    progressCb = { done, total, bytes, name ->
                        emitEvent(
                            mapOf(
                                "type" to "fileOpProgress",
                                "opId" to opId,
                                "operation" to "share_zip",
                                "completed" to done,
                                "total" to total,
                                "bytesCopied" to bytes,
                                "totalBytes" to 0L,
                                "currentName" to name
                            )
                        )
                    },
                    cancelFlag = cancelFlag
                )
            } finally {
                activeFileOps.remove(opId)
            }
        }
    }

    private fun handleLegacyDeleteVideos(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        val rawItems = call.argument<List<Map<String, String>>>("items").orEmpty()
        runOnIoSafe(result) {
            val outcome = legacyFileManager.deleteVideos(rawItems)
            if (outcome.pendingConsentUris.isNotEmpty() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val consentStrings = outcome.pendingConsentUris.map { it.toString() }
                launchDeleteConsent(
                    result = result,
                    uris = outcome.pendingConsentUris,
                    onApproved = {
                        result.success(
                            mapOf(
                                "succeededCount" to (outcome.succeededCount + consentStrings.size),
                                "failedCount" to outcome.failedCount,
                                "deletedUris" to (outcome.deletedUris + consentStrings)
                            )
                        )
                    },
                    onDenied = {
                        result.success(
                            mapOf(
                                "succeededCount" to outcome.succeededCount,
                                "failedCount" to (outcome.failedCount + consentStrings.size),
                                "deletedUris" to outcome.deletedUris
                            )
                        )
                    }
                )
            } else {
                mainHandler.post {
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

    private fun handleLegacyDeleteFolder(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        val folderPath = call.argument<String>("folderPath").orEmpty()
        val deleteDirectory = call.argument<Boolean>("deleteDirectory") ?: false
        val rawItems = call.argument<List<Map<String, String>>>("items").orEmpty()
        runOnIoSafe(result) {
            val outcome = legacyFileManager.deleteFolder(folderPath, deleteDirectory, rawItems)
            if (outcome.pendingConsentUris.isNotEmpty() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val consentSize = outcome.pendingConsentUris.size
                launchDeleteConsent(
                    result = result,
                    uris = outcome.pendingConsentUris,
                    onApproved = {
                        callExecutor.runAsync(result, callExecutor.ioExecutor) {
                            if (deleteDirectory && folderPath.isNotBlank()) {
                                legacyFileManager.tryDeleteEmptyDirectory(folderPath)
                            }
                            mapOf(
                                "success" to (outcome.failedCount == 0),
                                "deletedCount" to (outcome.succeededCount + consentSize),
                                "failedCount" to outcome.failedCount
                            )
                        }
                    },
                    onDenied = {
                        result.success(
                            mapOf(
                                "success" to false,
                                "deletedCount" to outcome.succeededCount,
                                "failedCount" to (outcome.failedCount + consentSize)
                            )
                        )
                    }
                )
            } else {
                mainHandler.post {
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

    private fun runOnIoSafe(result: MethodChannel.Result, block: () -> Unit) {
        try {
            callExecutor.ioExecutor.execute {
                try {
                    block()
                } catch (t: Throwable) {
                    mainHandler.post {
                        result.error("NATIVE_ERROR", t.message ?: t.javaClass.simpleName, null)
                    }
                }
            }
        } catch (t: Throwable) {
            mainHandler.post {
                result.error("EXECUTOR_SHUTDOWN", t.message ?: "Activity destroyed", null)
            }
        }
    }

    private fun launchWriteConsent(
        result: MethodChannel.Result,
        uris: List<Uri>,
        onApproved: () -> Unit,
        onDenied: () -> Unit
    ) {
        mainHandler.post {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
                onDenied()
                return@post
            }
            if (pendingConsentAction != null) {
                result.success(
                    mapOf(
                        "success" to false,
                        "errorCode" to "busy",
                        "errorMessage" to "Another confirmation dialog is already active"
                    )
                )
                return@post
            }
            runCatching {
                val pi = MediaStore.createWriteRequest(contentResolver, uris)
                pendingConsentResult = result
                pendingConsentAction = { ok -> if (ok) onApproved() else onDenied() }
                intentSenderLauncher.launch(IntentSenderRequest.Builder(pi.intentSender).build())
            }.onFailure {
                pendingConsentAction = null
                pendingConsentResult = null
                onDenied()
            }
        }
    }

    private fun launchDeleteConsent(
        result: MethodChannel.Result,
        uris: List<Uri>,
        onApproved: () -> Unit,
        onDenied: () -> Unit
    ) {
        mainHandler.post {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
                onDenied()
                return@post
            }
            if (pendingConsentAction != null) {
                result.success(
                    mapOf(
                        "success" to false,
                        "errorCode" to "busy",
                        "errorMessage" to "Another confirmation dialog is already active"
                    )
                )
                return@post
            }
            runCatching {
                val pi = MediaStore.createDeleteRequest(contentResolver, uris)
                pendingConsentResult = result
                pendingConsentAction = { ok -> if (ok) onApproved() else onDenied() }
                intentSenderLauncher.launch(IntentSenderRequest.Builder(pi.intentSender).build())
            }.onFailure {
                pendingConsentAction = null
                pendingConsentResult = null
                onDenied()
            }
        }
    }

    private fun buildBackgroundServiceIntent(
        actionName: String,
        call: io.flutter.plugin.common.MethodCall
    ): Intent {
        return Intent(this, BackgroundPlaybackService::class.java).apply {
            action = actionName
            putExtra(BackgroundPlaybackService.EXTRA_TITLE, call.argument<String>("title") ?: "OH Player")
            putExtra(BackgroundPlaybackService.EXTRA_ARTIST, call.argument<String>("artist").orEmpty())
            putExtra(BackgroundPlaybackService.EXTRA_ALBUM, call.argument<String>("album").orEmpty())
            putExtra(BackgroundPlaybackService.EXTRA_MEDIA_TYPE, call.argument<String>("mediaType") ?: "video")
            putExtra(BackgroundPlaybackService.EXTRA_IS_PLAYING, call.argument<Boolean>("isPlaying") ?: true)
            putExtra(BackgroundPlaybackService.EXTRA_POSITION_MS, (call.argument<Number>("positionMs")?.toLong()) ?: 0L)
            putExtra(BackgroundPlaybackService.EXTRA_DURATION_MS, (call.argument<Number>("durationMs")?.toLong()) ?: 0L)
            putExtra(BackgroundPlaybackService.EXTRA_SPEED, (call.argument<Number>("speed")?.toFloat()) ?: 1.0f)
            putExtra(BackgroundPlaybackService.EXTRA_ARTWORK_URI, call.argument<String>("artworkUri").orEmpty())
            if (call.hasArgument("customCoverPath")) {
                putExtra(
                    BackgroundPlaybackService.EXTRA_CUSTOM_COVER_PATH,
                    call.argument<String>("customCoverPath").orEmpty()
                )
            }
            putExtra(BackgroundPlaybackService.EXTRA_HAS_PREV, call.argument<Boolean>("hasPrev") ?: false)
            putExtra(BackgroundPlaybackService.EXTRA_HAS_NEXT, call.argument<Boolean>("hasNext") ?: false)
            call.argument<String>("uri")?.let { putExtra(BackgroundPlaybackService.EXTRA_URI, it) }
            call.argument<Boolean>("isFavorite")?.let { putExtra(BackgroundPlaybackService.EXTRA_IS_FAVORITE, it) }
            call.argument<Boolean>("shuffleEnabled")?.let { putExtra(BackgroundPlaybackService.EXTRA_SHUFFLE_ENABLED, it) }
            call.argument<String>("repeatMode")?.let { putExtra(BackgroundPlaybackService.EXTRA_REPEAT_MODE, it) }
            call.argument<Boolean>("showFavorite")?.let { putExtra(BackgroundPlaybackService.EXTRA_SHOW_FAVORITE, it) }
            call.argument<Boolean>("showShuffle")?.let { putExtra(BackgroundPlaybackService.EXTRA_SHOW_SHUFFLE, it) }
            call.argument<Boolean>("showRepeat")?.let { putExtra(BackgroundPlaybackService.EXTRA_SHOW_REPEAT, it) }
        }
    }

    private fun extractShortcutLaunchPayload(intent: Intent?): Map<String, Any>? {
        if (intent == null) return null
        val targetType = intent.getStringExtra(EXTRA_SHORTCUT_TYPE)?.trim().orEmpty()
        if (targetType.isEmpty()) return null
        val targetId = intent.getStringExtra(EXTRA_SHORTCUT_ID)?.trim().orEmpty()
        val label = intent.getStringExtra(EXTRA_SHORTCUT_LABEL)?.trim().orEmpty()
        return mapOf(
            "targetType" to targetType,
            "targetId" to targetId,
            "label" to label
        )
    }

    private fun clearShortcutLaunchExtras(intent: Intent) {
        intent.removeExtra(EXTRA_SHORTCUT_TYPE)
        intent.removeExtra(EXTRA_SHORTCUT_ID)
        intent.removeExtra(EXTRA_SHORTCUT_LABEL)
    }

    private fun pinAudioHomeShortcut(
        rawShortcutId: String,
        rawLabel: String,
        rawTargetType: String,
        rawTargetId: String
    ): Map<String, Any?> {
        val supported = runCatching {
            ShortcutManagerCompat.isRequestPinShortcutSupported(applicationContext)
        }.getOrDefault(false)
        if (!supported) {
            return mapOf(
                "supported" to false,
                "requested" to false,
                "error" to "pin_shortcut_unsupported"
            )
        }

        val targetType = rawTargetType.trim().ifEmpty { "audio_player" }
        val targetId = rawTargetId.trim()
        val safeLabel = rawLabel.trim().take(64).ifEmpty { "OH Audio" }
        val safeId = UriSafetyGuard.sanitizeFileName(rawShortcutId.trim())
            .replace(" ", "_")
            .take(64)
            .ifEmpty { "oh_audio_${UUID.randomUUID().toString().take(8)}" }

        return try {
            val launchIntent = Intent(applicationContext, MainActivity::class.java).apply {
                action = Intent.ACTION_VIEW
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
                putExtra(EXTRA_SHORTCUT_TYPE, targetType)
                putExtra(EXTRA_SHORTCUT_ID, targetId)
                putExtra(EXTRA_SHORTCUT_LABEL, safeLabel)
            }
            val shortcutInfo = ShortcutInfoCompat.Builder(applicationContext, safeId)
                .setShortLabel(safeLabel.take(24))
                .setLongLabel(safeLabel)
                .setIcon(IconCompat.createWithResource(applicationContext, R.mipmap.ic_launcher))
                .setIntent(launchIntent)
                .build()
            val requested = ShortcutManagerCompat.requestPinShortcut(
                applicationContext,
                shortcutInfo,
                null
            )
            mapOf(
                "supported" to true,
                "requested" to requested,
                "error" to if (requested) null else "pin_request_declined"
            )
        } catch (t: Throwable) {
            mapOf(
                "supported" to true,
                "requested" to false,
                "error" to (t.message ?: t.javaClass.simpleName)
            )
        }
    }

    private fun renameAudioFolderSafely(rawFolderPath: String, rawNewName: String): Map<String, Any?> {
        val folderPath = rawFolderPath.trim()
        if (folderPath.isEmpty() ||
            !UriSafetyGuard.isSafeExternalFilePath(applicationContext, folderPath) ||
            UriSafetyGuard.isProtectedStorageRoot(folderPath)
        ) {
            return mapOf(
                "success" to false,
                "renamedOnDisk" to false,
                "newPath" to "",
                "error" to "invalid_folder_path"
            )
        }

        val cleanName = UriSafetyGuard.sanitizeFolderName(rawNewName)
        if (cleanName.isBlank() || cleanName == "." || cleanName == "..") {
            return mapOf(
                "success" to false,
                "renamedOnDisk" to false,
                "newPath" to "",
                "error" to "invalid_folder_name"
            )
        }

        return try {
            val srcDir = File(folderPath)
            if (!srcDir.exists() || !srcDir.isDirectory) {
                return mapOf(
                    "success" to false,
                    "renamedOnDisk" to false,
                    "newPath" to "",
                    "error" to "folder_not_found"
                )
            }
            val parentDir = srcDir.parentFile ?: return mapOf(
                "success" to false,
                "renamedOnDisk" to false,
                "newPath" to "",
                "error" to "parent_not_found"
            )
            if (UriSafetyGuard.isInsideAppPrivateDir(applicationContext, parentDir.absolutePath)) {
                return mapOf(
                    "success" to false,
                    "renamedOnDisk" to false,
                    "newPath" to "",
                    "error" to "unsafe_parent_path"
                )
            }

            val destDir = File(parentDir, cleanName)
            val parentCanonical = UriSafetyGuard.canonicalOrNull(parentDir.absolutePath)
            val destCanonical = UriSafetyGuard.canonicalOrNull(destDir.absolutePath)
            if (parentCanonical == null ||
                destCanonical == null ||
                !destCanonical.startsWith("$parentCanonical/") ||
                !UriSafetyGuard.isSafeExternalFilePath(applicationContext, destDir.absolutePath)
            ) {
                return mapOf(
                    "success" to false,
                    "renamedOnDisk" to false,
                    "newPath" to "",
                    "error" to "unsafe_destination_path"
                )
            }

            if (destDir.absolutePath.equals(srcDir.absolutePath, ignoreCase = false)) {
                return mapOf(
                    "success" to true,
                    "renamedOnDisk" to true,
                    "newPath" to destDir.absolutePath,
                    "error" to null
                )
            }
            if (destDir.exists()) {
                return mapOf(
                    "success" to false,
                    "renamedOnDisk" to false,
                    "newPath" to "",
                    "error" to "destination_exists"
                )
            }

            val renamed = srcDir.canWrite() && parentDir.canWrite() && srcDir.renameTo(destDir)
            if (!renamed) {
                return mapOf(
                    "success" to false,
                    "renamedOnDisk" to false,
                    "newPath" to "",
                    "error" to "rename_not_permitted"
                )
            }

            // Re-index renamed folder & immediate/nested audio files in MediaStore
            val pathsToScan = ArrayList<String>()
            pathsToScan.add(srcDir.absolutePath)
            pathsToScan.add(destDir.absolutePath)
            runCatching {
                destDir.walkTopDown().maxDepth(4).forEach { f ->
                    if (f.isFile && pathsToScan.size < 256) {
                        pathsToScan.add(f.absolutePath)
                    }
                }
            }
            runCatching {
                MediaScannerConnection.scanFile(
                    applicationContext,
                    pathsToScan.toTypedArray(),
                    null,
                    null
                )
            }

            mapOf(
                "success" to true,
                "renamedOnDisk" to true,
                "newPath" to destDir.absolutePath,
                "error" to null
            )
        } catch (se: SecurityException) {
            mapOf(
                "success" to false,
                "renamedOnDisk" to false,
                "newPath" to "",
                "error" to (se.message ?: "permission_denied")
            )
        } catch (t: Throwable) {
            mapOf(
                "success" to false,
                "renamedOnDisk" to false,
                "newPath" to "",
                "error" to (t.message ?: t.javaClass.simpleName)
            )
        }
    }

    private fun registerMediaObservers() {
        if (videoMediaObserver == null) {
            val obs = object : ContentObserver(mainHandler) {
                override fun onChange(selfChange: Boolean) {
                    emitEvent(mapOf("type" to "mediaChanged", "mediaType" to "video"))
                }
            }
            runCatching {
                contentResolver.registerContentObserver(
                    MediaStore.Video.Media.EXTERNAL_CONTENT_URI,
                    true,
                    obs
                )
                videoMediaObserver = obs
            }
        }
        if (audioMediaObserver == null) {
            val obs = object : ContentObserver(mainHandler) {
                override fun onChange(selfChange: Boolean) {
                    emitEvent(mapOf("type" to "audioLibraryChanged", "mediaType" to "audio"))
                }
            }
            runCatching {
                contentResolver.registerContentObserver(
                    MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                    true,
                    obs
                )
                audioMediaObserver = obs
            }
        }
    }

    private fun startStorageMonitoring() {
        volumeRegistry.startMonitoring { eventType, payload ->
            val evt = LinkedHashMap<String, Any>(payload.size + 2)
            evt["type"] = "storageVolumeChanged"
            evt["event"] = eventType
            evt.putAll(payload)
            emitEvent(evt)
        }
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S && autoPipEnabled) {
            enterSystemPip(autoPipW, autoPipH)
        }
    }

    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)
        if (level >= TRIM_MEMORY_BACKGROUND) {
            thumbnailEngine.trimMemory(0.5f)
        } else if (level >= TRIM_MEMORY_UI_HIDDEN) {
            thumbnailEngine.trimMemory(0.25f)
        }
    }

    override fun onLowMemory() {
        super.onLowMemory()
        thumbnailEngine.clear()
    }

    override fun onDestroy() {
        if (BackgroundPlaybackService.commandListener === remoteCommandListener) {
            BackgroundPlaybackService.commandListener = null
        }
        if (BackgroundPlaybackService.richCommandListener === richMediaCommandListener) {
            BackgroundPlaybackService.richCommandListener = null
        }
        if (ClipExportForegroundService.cancelListener === clipExportCancelListener) {
            ClipExportForegroundService.cancelListener = null
        }
        if (UpdateDownloadService.eventListener === updateDownloadEventListener) {
            UpdateDownloadService.eventListener = null
        }
        pendingConsentResult?.error("DESTROYED", "Activity destroyed before consent completed", null)
        pendingConsentResult = null
        pendingConsentAction = null
        pendingSafTreeResult?.success(null)
        pendingSafTreeResult = null
        pendingPickDocResult?.success(emptyList<Map<String, Any>>())
        pendingPickDocResult = null

        activeFileOps.values.forEach { it.set(true) }
        activeFileOps.clear()

        if (pipReceiverRegistered) {
            runCatching { unregisterReceiver(pipActionReceiver) }
            pipReceiverRegistered = false
        }
        videoMediaObserver?.let { obs -> runCatching { contentResolver.unregisterContentObserver(obs) } }
        videoMediaObserver = null
        audioMediaObserver?.let { obs -> runCatching { contentResolver.unregisterContentObserver(obs) } }
        audioMediaObserver = null
        volumeRegistry.stopMonitoring()
        silenceAnalyzer.cancelAll()
        callExecutor.shutdown()
        super.onDestroy()
    }

    override fun onStop() {
        super.onStop()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && isInPictureInPictureMode) {
            emitEvent(mapOf("type" to "remoteCommand", "command" to "pipDismissed"))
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
        emitEvent(mapOf("type" to "pipChanged", "isInPip" to isInPictureInPictureMode))
    }

    private fun showUpdateAvailableNotification(
        version: String,
        title: String,
        body: String,
        isUrgent: Boolean
    ): Boolean {
        if (version.isBlank()) return false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java) ?: return false
            if (manager.getNotificationChannel(UPDATE_AVAILABLE_CHANNEL_ID) == null) {
                val channel = NotificationChannel(
                    UPDATE_AVAILABLE_CHANNEL_ID,
                    "App Updates",
                    NotificationManager.IMPORTANCE_DEFAULT
                ).apply {
                    description = "Available app update notifications"
                }
                manager.createNotificationChannel(channel)
            }
        }
        val compatManager = NotificationManagerCompat.from(this)
        if (!compatManager.areNotificationsEnabled()) {
            return false
        }
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_OPEN_UPDATE_SHEET, true)
        }
        val openPending = PendingIntent.getActivity(
            this,
            REQ_OPEN_UPDATE_SHEET,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val safeTitle = title.ifBlank { "Update v$version is available" }
        val safeBody = body.ifBlank { "Tap to review and install OH Player v$version" }
        val notification = NotificationCompat.Builder(this, UPDATE_AVAILABLE_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_clip_export)
            .setContentTitle(safeTitle)
            .setContentText(safeBody)
            .setStyle(NotificationCompat.BigTextStyle().bigText(safeBody))
            .setContentIntent(openPending)
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            .setPriority(
                if (isUrgent) NotificationCompat.PRIORITY_HIGH
                else NotificationCompat.PRIORITY_DEFAULT
            )
            .build()
        return runCatching {
            compatManager.notify(UPDATE_AVAILABLE_NOTIFICATION_ID, notification)
            true
        }.getOrDefault(false)
    }

    private fun openValidatedExternalUrl(rawUrl: String): Boolean {
        val trimmed = rawUrl.trim()
        if (!UpdateDownloadService.isAllowedBrowserUpdateUrl(trimmed)) {
            return false
        }
        return runCatching {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(trimmed)).apply {
                addCategory(Intent.CATEGORY_BROWSABLE)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        }.getOrDefault(false)
    }

    private fun launchSafeApkInstaller(rawPath: String): Boolean {
        return runCatching {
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
            val apkUri = FileProvider.getUriForFile(this, "$packageName.fileprovider", apkFile)
            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(apkUri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(installIntent)
            true
        }.getOrDefault(false)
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
        } else false
        val supportsHdr10Plus = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            @Suppress("DEPRECATION")
            displayObj?.hdrCapabilities?.supportedHdrTypes?.contains(4) == true
        } else false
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

        val rewindAction = makeAction(R.drawable.ic_pip_rewind, rewindLabel, ACTION_PIP_REWIND, REQ_PIP_REWIND)
        val playPauseAction = makeAction(playPauseIcon, playPauseLabel, ACTION_PIP_TOGGLE_PLAY, REQ_PIP_TOGGLE_PLAY)
        val forwardAction = makeAction(R.drawable.ic_pip_forward, forwardLabel, ACTION_PIP_FORWARD, REQ_PIP_FORWARD)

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
            enterPictureInPictureMode(buildPipParams(aspectW, aspectH, autoPipEnabled))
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

    private fun readSafeUriBytes(rawUri: String): ByteArray? {
        if (!UriSafetyGuard.isPlayableOrReadableUri(this, rawUri)) return null
        return runCatching {
            val uri = if (rawUri.startsWith("/")) Uri.fromFile(File(rawUri)) else Uri.parse(rawUri)
            val maxBytes = 5 * 1024 * 1024
            contentResolver.openInputStream(uri)?.use { input ->
                val out = ByteArrayOutputStream()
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
}

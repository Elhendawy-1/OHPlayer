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
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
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
    private val clipExporter by lazy { NativeClipExporter(applicationContext) }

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

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        captureColdStartIntent(intent)
        BackgroundPlaybackService.commandListener = remoteCommandListener
        BackgroundPlaybackService.richCommandListener = richMediaCommandListener
        ClipExportForegroundService.cancelListener = clipExportCancelListener
        UpdateDownloadService.eventListener = { payload ->
            runOnUiThread { eventSink?.success(payload) }
        }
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
        val payload = extractIncomingPayload(intent)
        if (quickAction != null) {
            super.onNewIntent(intent)
            setIntent(intent)
            dispatchOrBufferNewIntentEvent(mapOf("type" to "quickAction", "action" to quickAction))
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
        initialQuickAction = intent?.getStringExtra("oh_quick_action")?.takeIf { it.isNotBlank() }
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
                    "updateNowPlaying" -> {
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
                        callExecutor.runAsync(result, callExecutor.thumbnailExecutor) {
                            mediaScanner.getAudioArtwork(uri, albumId)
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

                    // --- Background Update Download Service ---
                    "startUpdateDownload" -> {
                        val url = call.argument<String>("url").orEmpty()
                        val version = call.argument<String>("version").orEmpty()
                        val fileName = call.argument<String>("fileName").orEmpty()
                        val sha256 = call.argument<String>("sha256").orEmpty()
                        UpdateDownloadService.startDownload(this, url, version, fileName, sha256)
                        result.success(true)
                    }
                    "pauseUpdateDownload" -> {
                        UpdateDownloadService.pauseDownload(this)
                        result.success(true)
                    }
                    "resumeUpdateDownload" -> {
                        UpdateDownloadService.resumeDownload(this)
                        result.success(true)
                    }
                    "cancelUpdateDownload" -> {
                        UpdateDownloadService.cancelDownload(this)
                        result.success(true)
                    }

                    // --- Offline Speech-to-Text (Whisper) ---
                    "isTranscriptionEngineAvailable" -> {
                        result.success(WhisperLib.isLibraryLoaded())
                    }
                    "listWhisperModels" -> {
                        result.success(NativeSpeechTranscriber.listDownloadedModelIds(this))
                    }
                    "deleteWhisperModel" -> {
                        val modelId = call.argument<String>("modelId").orEmpty()
                        result.success(NativeSpeechTranscriber.deleteModel(this, modelId))
                    }
                    "downloadWhisperModel" -> {
                        val modelId = call.argument<String>("modelId").orEmpty()
                        val url = call.argument<String>("url").orEmpty()
                        val expectedBytes = (call.argument<Number>("expectedBytes") ?: 0L).toLong()
                        callExecutor.ioExecutor.execute {
                            try {
                                val ok = NativeSpeechTranscriber.downloadModel(
                                    context = this,
                                    modelId = modelId,
                                    url = url,
                                    expectedBytes = expectedBytes,
                                    onProgress = { downloaded, total, pct ->
                                        runOnUiThread {
                                            eventSink?.success(
                                                mapOf(
                                                    "type" to "sttModelDownloadProgress",
                                                    "modelId" to modelId,
                                                    "bytesDownloaded" to downloaded,
                                                    "totalBytes" to total,
                                                    "percent" to pct
                                                )
                                            )
                                        }
                                    }
                                )
                                runOnUiThread { result.success(ok) }
                            } catch (e: Throwable) {
                                runOnUiThread { result.error("STT_DOWNLOAD_ERROR", e.message, null) }
                            }
                        }
                    }
                    "cancelWhisperModelDownload" -> {
                        val modelId = call.argument<String>("modelId").orEmpty()
                        NativeSpeechTranscriber.cancelDownload(modelId)
                        result.success(true)
                    }
                    "startTranscription" -> {
                        val jobId = call.argument<String>("jobId").orEmpty()
                        val contentUri = call.argument<String>("contentUri").orEmpty()
                        val title = call.argument<String>("title").orEmpty()
                        val modelId = call.argument<String>("modelId").orEmpty()
                        val language = call.argument<String>("language") ?: "en"
                        val initialPrompt = call.argument<String>("initialPrompt").orEmpty()
                        val translate = call.argument<Boolean>("translate") ?: false
                        TranscriptionForegroundService.start(this, jobId, title)
                        callExecutor.ioExecutor.execute {
                            try {
                                val res = NativeSpeechTranscriber.transcribe(
                                    context = this,
                                    jobId = jobId,
                                    contentUri = contentUri,
                                    modelId = modelId,
                                    language = language,
                                    initialPrompt = initialPrompt,
                                    translate = translate,
                                    onProgress = { pct, status ->
                                        TranscriptionForegroundService.updateProgress(this, jobId, pct, status)
                                        runOnUiThread {
                                            eventSink?.success(
                                                mapOf(
                                                    "type" to "transcriptionProgress",
                                                    "jobId" to jobId,
                                                    "percent" to pct,
                                                    "statusText" to status
                                                )
                                            )
                                        }
                                    },
                                    onPartialSegments = { partial ->
                                        runOnUiThread {
                                            eventSink?.success(
                                                mapOf(
                                                    "type" to "transcriptionPartialSegments",
                                                    "jobId" to jobId,
                                                    "segments" to partial.map { it.toMap() }
                                                )
                                            )
                                        }
                                    }
                                )
                                runOnUiThread { result.success(res.toMap()) }
                            } catch (e: Throwable) {
                                runOnUiThread { result.error("STT_ERROR", e.message, null) }
                            } finally {
                                TranscriptionForegroundService.finish(this, jobId)
                            }
                        }
                    }
                    "translateTranscriptText" -> {
                        val texts = call.argument<List<String>>("texts").orEmpty()
                        val sourceLang = call.argument<String>("sourceLang") ?: "en"
                        val targetLang = call.argument<String>("targetLang") ?: "ar"
                        if (texts.isEmpty()) {
                            result.success(emptyList<String>())
                        } else {
                            val src = if (sourceLang.startsWith("ar")) {
                                com.google.mlkit.nl.translate.TranslateLanguage.ARABIC
                            } else {
                                com.google.mlkit.nl.translate.TranslateLanguage.ENGLISH
                            }
                            val dst = if (targetLang.startsWith("ar")) {
                                com.google.mlkit.nl.translate.TranslateLanguage.ARABIC
                            } else {
                                com.google.mlkit.nl.translate.TranslateLanguage.ENGLISH
                            }
                            val options = com.google.mlkit.nl.translate.TranslatorOptions.Builder()
                                .setSourceLanguage(src)
                                .setTargetLanguage(dst)
                                .build()
                            val translator = com.google.mlkit.nl.translate.Translation.getClient(options)
                            val conditions = com.google.mlkit.common.model.DownloadConditions.Builder().build()
                            translator.downloadModelIfNeeded(conditions)
                                .addOnSuccessListener {
                                    callExecutor.ioExecutor.execute {
                                        try {
                                            val out = texts.map { line ->
                                                if (line.isBlank()) {
                                                    ""
                                                } else {
                                                    com.google.android.gms.tasks.Tasks.await(
                                                        translator.translate(line)
                                                    )
                                                }
                                            }
                                            translator.close()
                                            runOnUiThread { result.success(out) }
                                        } catch (e: Throwable) {
                                            translator.close()
                                            runOnUiThread {
                                                result.error("TRANSLATE_ERROR", e.message, null)
                                            }
                                        }
                                    }
                                }
                                .addOnFailureListener { e ->
                                    translator.close()
                                    runOnUiThread {
                                        result.error("TRANSLATE_MODEL_ERROR", e.message, null)
                                    }
                                }
                        }
                    }
                    "cancelTranscription" -> {
                        val jobId = call.argument<String>("jobId").orEmpty()
                        NativeSpeechTranscriber.cancel(jobId)
                        TranscriptionForegroundService.finish(this, jobId)
                        result.success(true)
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
            putExtra(BackgroundPlaybackService.EXTRA_HAS_PREV, call.argument<Boolean>("hasPrev") ?: false)
            putExtra(BackgroundPlaybackService.EXTRA_HAS_NEXT, call.argument<Boolean>("hasNext") ?: false)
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

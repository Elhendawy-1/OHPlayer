package com.ohplayer.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.usb.UsbConstants
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.ParcelFileDescriptor
import android.os.StatFs
import android.os.storage.StorageManager
import android.os.storage.StorageVolume
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import androidx.core.content.ContextCompat
import androidx.documentfile.provider.DocumentFile
import java.io.File
import java.util.Locale
import java.util.concurrent.Executors

/**
 * Unified external storage discovery, live connect/disconnect monitoring,
 * SAF persistable tree permission registry, fast DocumentsContract browsing,
 * and zero-copy ParcelFileDescriptor inspection for Internal, SD, USB OTG,
 * External HDD/SSD, and MTP devices.
 */
class StorageVolumeRegistry(private val context: Context) {

    private var eventCallback: ((String, Map<String, Any>) -> Unit)? = null
    private var mediaReceiverRegistered = false
    private var usbReceiverRegistered = false
    private var storageVolumeCallback: Any? = null
    private val callbackExecutor = Executors.newSingleThreadExecutor()

    private val mediaBroadcastReceiver = object : BroadcastReceiver() {
        override fun onReceive(ctx: Context?, intent: Intent?) {
            val action = intent?.action ?: return
            val path = intent.data?.path.orEmpty()
            val eventType = when (action) {
                Intent.ACTION_MEDIA_MOUNTED -> "storageMounted"
                Intent.ACTION_MEDIA_UNMOUNTED,
                Intent.ACTION_MEDIA_REMOVED,
                Intent.ACTION_MEDIA_EJECT,
                Intent.ACTION_MEDIA_BAD_REMOVAL -> "storageDisconnected"
                else -> "storageChanged"
            }
            val uuid = deriveUuidFromPath(path)
            val pendingResult = goAsync()
            runCatching {
                callbackExecutor.execute {
                    try {
                        val volumes = getStorageVolumes()
                        eventCallback?.invoke(
                            eventType,
                            mapOf(
                                "action" to action,
                                "path" to path,
                                "uuid" to uuid,
                                "isMtp" to false,
                                "volumes" to volumes
                            )
                        )
                    } finally {
                        runCatching { pendingResult.finish() }
                    }
                }
            }.onFailure {
                runCatching { pendingResult.finish() }
            }
        }
    }

    private val usbBroadcastReceiver = object : BroadcastReceiver() {
        override fun onReceive(ctx: Context?, intent: Intent?) {
            val action = intent?.action ?: return
            val eventType = when (action) {
                UsbManager.ACTION_USB_DEVICE_ATTACHED -> "storageMounted"
                UsbManager.ACTION_USB_DEVICE_DETACHED -> "storageDisconnected"
                else -> return
            }
            val device: UsbDevice? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                intent.getParcelableExtra(UsbManager.EXTRA_DEVICE, UsbDevice::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableExtra(UsbManager.EXTRA_DEVICE)
            }
            val isMtp = device != null && isMtpOrImageDevice(device)
            val uuid = if (device != null) {
                "usb_${device.vendorId}_${device.productId}_${device.deviceId}"
            } else {
                ""
            }
            val name = device?.productName?.takeIf { it.isNotBlank() }
                ?: device?.manufacturerName?.takeIf { it.isNotBlank() }
                ?: "USB Storage"
            val pendingResult = goAsync()
            runCatching {
                callbackExecutor.execute {
                    try {
                        val volumes = getStorageVolumes()
                        eventCallback?.invoke(
                            eventType,
                            mapOf(
                                "action" to action,
                                "uuid" to uuid,
                                "name" to name,
                                "isMtp" to isMtp,
                                "volumes" to volumes
                            )
                        )
                    } finally {
                        runCatching { pendingResult.finish() }
                    }
                }
            }.onFailure {
                runCatching { pendingResult.finish() }
            }
        }
    }

    fun startMonitoring(onEvent: (eventType: String, payload: Map<String, Any>) -> Unit) {
        eventCallback = onEvent

        if (!mediaReceiverRegistered) {
            val mediaFilter = IntentFilter().apply {
                addAction(Intent.ACTION_MEDIA_MOUNTED)
                addAction(Intent.ACTION_MEDIA_UNMOUNTED)
                addAction(Intent.ACTION_MEDIA_REMOVED)
                addAction(Intent.ACTION_MEDIA_EJECT)
                addAction(Intent.ACTION_MEDIA_BAD_REMOVAL)
                addDataScheme("file")
            }
            runCatching {
                ContextCompat.registerReceiver(
                    context,
                    mediaBroadcastReceiver,
                    mediaFilter,
                    ContextCompat.RECEIVER_EXPORTED
                )
                mediaReceiverRegistered = true
            }
        }

        if (!usbReceiverRegistered) {
            val usbFilter = IntentFilter().apply {
                addAction(UsbManager.ACTION_USB_DEVICE_ATTACHED)
                addAction(UsbManager.ACTION_USB_DEVICE_DETACHED)
            }
            runCatching {
                ContextCompat.registerReceiver(
                    context,
                    usbBroadcastReceiver,
                    usbFilter,
                    ContextCompat.RECEIVER_EXPORTED
                )
                usbReceiverRegistered = true
            }
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && storageVolumeCallback == null) {
            val sm = context.getSystemService(Context.STORAGE_SERVICE) as? StorageManager
            if (sm != null) {
                val cb = object : StorageManager.StorageVolumeCallback() {
                    override fun onStateChanged(volume: StorageVolume) {
                        val eventType = when (volume.state) {
                            Environment.MEDIA_MOUNTED,
                            Environment.MEDIA_MOUNTED_READ_ONLY -> "storageMounted"
                            Environment.MEDIA_UNMOUNTED,
                            Environment.MEDIA_REMOVED,
                            Environment.MEDIA_BAD_REMOVAL,
                            Environment.MEDIA_EJECTING,
                            Environment.MEDIA_UNMOUNTABLE -> "storageDisconnected"
                            else -> "storageChanged"
                        }
                        val path = volume.directory?.absolutePath.orEmpty()
                        val uuid = volume.uuid ?: deriveUuidFromPath(path)
                        val name = runCatching { volume.getDescription(context) }.getOrNull().orEmpty()
                        eventCallback?.invoke(
                            eventType,
                            mapOf(
                                "state" to volume.state,
                                "path" to path,
                                "uuid" to uuid,
                                "name" to name,
                                "isRemovable" to volume.isRemovable,
                                "isMtp" to false,
                                "volumes" to getStorageVolumes()
                            )
                        )
                    }
                }
                runCatching {
                    sm.registerStorageVolumeCallback(callbackExecutor, cb)
                    storageVolumeCallback = cb
                }
            }
        }
    }

    fun stopMonitoring() {
        eventCallback = null
        if (mediaReceiverRegistered) {
            runCatching { context.unregisterReceiver(mediaBroadcastReceiver) }
            mediaReceiverRegistered = false
        }
        if (usbReceiverRegistered) {
            runCatching { context.unregisterReceiver(usbBroadcastReceiver) }
            usbReceiverRegistered = false
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && storageVolumeCallback != null) {
            val sm = context.getSystemService(Context.STORAGE_SERVICE) as? StorageManager
            val cb = storageVolumeCallback as? StorageManager.StorageVolumeCallback
            if (sm != null && cb != null) {
                runCatching { sm.unregisterStorageVolumeCallback(cb) }
            }
            storageVolumeCallback = null
        }
        runCatching { callbackExecutor.shutdownNow() }
    }

    /**
     * Lists all mounted storage volumes (Internal, SD Card, USB Flash, External HDD/SSD),
     * connected MTP USB devices, and active persisted SAF tree grants.
     */
    fun getStorageVolumes(): List<Map<String, Any>> {
        val results = mutableListOf<Map<String, Any>>()
        val persistedGrants = listPersistedTreeUris()
        val grantByUuid = linkedMapOf<String, Map<String, Any>>()
        val usedTreeUris = mutableSetOf<String>()

        for (grant in persistedGrants) {
            val uuid = grant["uuid"]?.toString().orEmpty().lowercase(Locale.ROOT)
            if (uuid.isNotEmpty()) {
                grantByUuid[uuid] = grant
            }
        }

        val usbDevices = readAttachedUsbDevices()
        val hasUsbMassStorage = usbDevices.any { isMassStorageDevice(it) }

        val sm = context.getSystemService(Context.STORAGE_SERVICE) as? StorageManager
        val volumes = sm?.storageVolumes.orEmpty()
        for (vol in volumes) {
            val state = vol.state
            val isMounted = state == Environment.MEDIA_MOUNTED ||
                state == Environment.MEDIA_MOUNTED_READ_ONLY
            if (!isMounted) continue

            val path = resolveVolumePath(vol).orEmpty()
            val uuid = vol.uuid?.takeIf { it.isNotBlank() }
                ?: if (vol.isPrimary) "primary" else deriveUuidFromPath(path)
            val desc = runCatching { vol.getDescription(context) }.getOrNull()
                ?.takeIf { it.isNotBlank() }
                ?: File(path).name.ifBlank { if (vol.isPrimary) "Internal Storage" else "External Storage" }

            val (totalBytes, availableBytes) = readStatFs(path)
            val storageType = classifyStorageType(vol, desc, path, totalBytes, hasUsbMassStorage)
            val matchedGrant = grantByUuid[uuid.lowercase(Locale.ROOT)]
            val treeUri = matchedGrant?.get("treeUri")?.toString().orEmpty()
            val hasSafAccess = matchedGrant?.get("isAccessible") == true
            if (treeUri.isNotEmpty()) {
                usedTreeUris.add(treeUri)
            }
            val directReadable = path.isNotEmpty() && runCatching {
                val f = File(path)
                f.exists() && f.isDirectory && f.canRead() && (f.list() != null)
            }.getOrDefault(false)

            results.add(
                mapOf(
                    "name" to desc,
                    "path" to path,
                    "uuid" to uuid,
                    "state" to state,
                    "isMounted" to true,
                    "isReadOnly" to (state == Environment.MEDIA_MOUNTED_READ_ONLY),
                    "isRemovable" to vol.isRemovable,
                    "isPrimary" to vol.isPrimary,
                    "storageType" to storageType,
                    "totalBytes" to totalBytes,
                    "availableBytes" to availableBytes,
                    "treeUri" to treeUri,
                    "hasSafAccess" to hasSafAccess,
                    "requiresSafGrant" to (!vol.isPrimary && !hasSafAccess && !directReadable),
                    "isMtp" to false
                )
            )
        }

        // Include connected MTP / PTP phones & cameras via UsbManager
        for (device in usbDevices) {
            if (!isMtpOrImageDevice(device)) continue
            val uuid = "usb_${device.vendorId}_${device.productId}_${device.deviceId}"
            val name = listOfNotNull(
                device.manufacturerName?.trim()?.takeIf { it.isNotEmpty() },
                device.productName?.trim()?.takeIf { it.isNotEmpty() }
            ).distinct().joinToString(" ").ifBlank { "MTP Device" }

            val matchedMtpGrant = persistedGrants.firstOrNull { grant ->
                val uri = grant["treeUri"]?.toString().orEmpty().lowercase(Locale.ROOT)
                uri.contains("mtp") && grant["isAccessible"] == true
            }
            val treeUri = matchedMtpGrant?.get("treeUri")?.toString().orEmpty()
            if (treeUri.isNotEmpty()) usedTreeUris.add(treeUri)

            results.add(
                mapOf(
                    "name" to name,
                    "path" to "",
                    "uuid" to uuid,
                    "state" to Environment.MEDIA_MOUNTED,
                    "isMounted" to true,
                    "isReadOnly" to false,
                    "isRemovable" to true,
                    "isPrimary" to false,
                    "storageType" to "mtp_device",
                    "totalBytes" to 0L,
                    "availableBytes" to 0L,
                    "treeUri" to treeUri,
                    "hasSafAccess" to (matchedMtpGrant != null),
                    "requiresSafGrant" to (matchedMtpGrant == null),
                    "isMtp" to true
                )
            )
        }

        // Surface any remaining persisted SAF tree grants (e.g., MTP or custom DocumentsProvider)
        for (grant in persistedGrants) {
            val treeUri = grant["treeUri"]?.toString().orEmpty()
            if (treeUri.isEmpty() || treeUri in usedTreeUris) continue
            val accessible = grant["isAccessible"] == true
            if (!accessible) continue
            results.add(
                mapOf(
                    "name" to (grant["displayName"]?.toString()?.ifBlank { "SAF Storage" } ?: "SAF Storage"),
                    "path" to "",
                    "uuid" to (grant["uuid"]?.toString().orEmpty()),
                    "state" to Environment.MEDIA_MOUNTED,
                    "isMounted" to true,
                    "isReadOnly" to (grant["canWrite"] != true),
                    "isRemovable" to true,
                    "isPrimary" to false,
                    "storageType" to (grant["storageType"]?.toString() ?: "usb_flash"),
                    "totalBytes" to ((grant["totalBytes"] as? Number)?.toLong() ?: 0L),
                    "availableBytes" to ((grant["availableBytes"] as? Number)?.toLong() ?: 0L),
                    "treeUri" to treeUri,
                    "hasSafAccess" to true,
                    "requiresSafGrant" to false,
                    "isMtp" to treeUri.lowercase(Locale.ROOT).contains("mtp")
                )
            )
        }

        return results
    }

    /**
     * Builds an ACTION_OPEN_DOCUMENT_TREE intent, optionally scoped to a specific volume UUID on API 29+.
     */
    fun buildOpenDocumentTreeIntent(initialVolumeUuid: String? = null): Intent {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && !initialVolumeUuid.isNullOrBlank()) {
            val sm = context.getSystemService(Context.STORAGE_SERVICE) as? StorageManager
            val match = sm?.storageVolumes?.firstOrNull { vol ->
                val volUuid = vol.uuid ?: deriveUuidFromPath(resolveVolumePath(vol).orEmpty())
                volUuid.equals(initialVolumeUuid, ignoreCase = true)
            }
            if (match != null) {
                return match.createOpenDocumentTreeIntent().apply {
                    addFlags(
                        Intent.FLAG_GRANT_READ_URI_PERMISSION or
                            Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                            Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION or
                            Intent.FLAG_GRANT_PREFIX_URI_PERMISSION
                    )
                }
            }
        }
        return Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION or
                    Intent.FLAG_GRANT_PREFIX_URI_PERMISSION
            )
        }
    }

    fun takePersistableTreePermission(
        treeUriString: String,
        intentFlags: Int = Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
    ): Map<String, Any>? {
        if (treeUriString.isBlank()) return null
        val uri = runCatching { Uri.parse(treeUriString) }.getOrNull() ?: return null
        if (!UriSafetyGuard.isPlayableOrReadableUri(context, treeUriString)) return null

        val desiredFlags = intentFlags and (
            Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
            )
        val effectiveFlags = if (desiredFlags == 0) {
            Intent.FLAG_GRANT_READ_URI_PERMISSION
        } else {
            desiredFlags
        }
        runCatching {
            context.contentResolver.takePersistableUriPermission(uri, effectiveFlags)
        }.onFailure {
            // Fall back to read-only persistable permission for read-only USB/SD/MTP roots
            runCatching {
                context.contentResolver.takePersistableUriPermission(
                    uri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION
                )
            }
        }
        return describeTreeUri(uri)
    }

    fun releasePersistableTreePermission(treeUriString: String): Boolean {
        if (treeUriString.isBlank()) return false
        val uri = runCatching { Uri.parse(treeUriString) }.getOrNull() ?: return false
        return runCatching {
            context.contentResolver.releasePersistableUriPermission(
                uri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
            )
            true
        }.getOrElse {
            runCatching {
                context.contentResolver.releasePersistableUriPermission(
                    uri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION
                )
                true
            }.getOrDefault(false)
        }
    }

    fun listPersistedTreeUris(): List<Map<String, Any>> {
        val perms = runCatching { context.contentResolver.persistedUriPermissions }.getOrNull().orEmpty()
        val out = mutableListOf<Map<String, Any>>()
        for (perm in perms) {
            val uri = perm.uri
            if (!DocumentsContract.isTreeUri(uri)) continue
            val desc = describeTreeUri(
                uri = uri,
                canReadFlag = perm.isReadPermission,
                canWriteFlag = perm.isWritePermission
            )
            if (desc != null) {
                out.add(desc)
            }
        }
        return out
    }

    fun isTreeAccessible(treeUriString: String): Boolean {
        if (treeUriString.isBlank()) return false
        return runCatching {
            val uri = Uri.parse(treeUriString)
            val doc = DocumentFile.fromTreeUri(context, uri) ?: return@runCatching false
            doc.exists() && doc.canRead()
        }.getOrDefault(false)
    }

    fun findPersistedTreeForVolumeUuid(volumeUuid: String): String? {
        if (volumeUuid.isBlank()) return null
        return listPersistedTreeUris()
            .firstOrNull {
                it["uuid"]?.toString().equals(volumeUuid, ignoreCase = true) &&
                    it["isAccessible"] == true
            }
            ?.get("treeUri")
            ?.toString()
    }

    fun resolveDocumentFile(treeUriString: String, relativePath: String = ""): DocumentFile? {
        if (treeUriString.isBlank() || UriSafetyGuard.hasTraversalSegment(relativePath)) return null
        return runCatching {
            val rootUri = Uri.parse(treeUriString)
            // If caller passed a SAF documentId (e.g., "XXXX-XXXX:Movies/Sub"), resolve directly via tree
            if (relativePath.contains(':') && !relativePath.startsWith("content://")) {
                val directDocUri = DocumentsContract.buildDocumentUriUsingTree(rootUri, relativePath)
                val direct = DocumentFile.fromTreeUri(context, directDocUri)
                if (direct != null && direct.exists()) return@runCatching direct
            }
            var current = DocumentFile.fromTreeUri(context, rootUri) ?: return@runCatching null
            val cleaned = relativePath.substringAfter(':')
            val segments = cleaned
                .replace('\\', '/')
                .split('/')
                .map { it.trim() }
                .filter { it.isNotEmpty() && it != "." }
            for (seg in segments) {
                val next = current.findFile(seg)
                    ?: current.listFiles().firstOrNull { it.name.equals(seg, ignoreCase = true) }
                    ?: return@runCatching null
                current = next
            }
            current
        }.getOrNull()
    }

    /**
     * Browses either a SAF tree/document directory (using fast single-cursor DocumentsContract query)
     * or a validated POSIX directory, returning folders + ALL supported video & audio files.
     */
    fun browseDirectory(
        dirPath: String,
        treeUri: String? = null,
        parentDocumentId: String? = null,
        includeNonMedia: Boolean = false
    ): List<Map<String, Any>> {
        if (!treeUri.isNullOrBlank()) {
            return browseSafDirectory(
                treeUriString = treeUri,
                parentDocumentId = parentDocumentId,
                relativePath = if (parentDocumentId.isNullOrBlank() && !dirPath.startsWith("content://")) dirPath else "",
                includeNonMedia = includeNonMedia
            )
        }
        if (dirPath.startsWith("content://", ignoreCase = true)) {
            return browseSafDirectory(
                treeUriString = dirPath,
                parentDocumentId = parentDocumentId,
                relativePath = "",
                includeNonMedia = includeNonMedia
            )
        }
        return browseDirectDirectory(dirPath, includeNonMedia)
    }

    private fun browseSafDirectory(
        treeUriString: String,
        parentDocumentId: String?,
        relativePath: String,
        includeNonMedia: Boolean
    ): List<Map<String, Any>> {
        if (!UriSafetyGuard.isPlayableOrReadableUri(context, treeUriString)) return emptyList()
        val treeUri = runCatching { Uri.parse(treeUriString) }.getOrNull() ?: return emptyList()

        val resolvedDocId = when {
            !parentDocumentId.isNullOrBlank() -> parentDocumentId
            relativePath.isNotBlank() -> {
                val target = resolveDocumentFile(treeUriString, relativePath) ?: return emptyList()
                runCatching { DocumentsContract.getDocumentId(target.uri) }.getOrNull()
            }
            else -> runCatching { DocumentsContract.getTreeDocumentId(treeUri) }.getOrNull()
        }

        if (!resolvedDocId.isNullOrBlank()) {
            val fastEntries = querySafChildrenFast(treeUri, resolvedDocId, includeNonMedia)
            if (fastEntries != null) return fastEntries
        }

        // Fallback via DocumentFile when provider doesn't support standard child cursor
        return runCatching {
            val dir = if (relativePath.isNotBlank()) {
                resolveDocumentFile(treeUriString, relativePath)
            } else {
                DocumentFile.fromTreeUri(context, treeUri)
            } ?: return@runCatching emptyList()

            val out = ArrayList<Map<String, Any>>()
            for (child in dir.listFiles()) {
                val name = child.name ?: continue
                if (name.startsWith(".")) continue
                val isDir = child.isDirectory
                val mime = child.type.orEmpty()
                val mediaType = classifyEntryMediaType(name, mime, isDir)
                if (!isDir && !includeNonMedia && mediaType == "other") continue
                val docId = runCatching { DocumentsContract.getDocumentId(child.uri) }.getOrDefault("")
                val childRelPath = if (relativePath.isBlank()) name else "$relativePath/$name"
                out.add(
                    mapOf(
                        "name" to name,
                        "path" to childRelPath,
                        "contentUri" to child.uri.toString(),
                        "documentId" to docId,
                        "treeUri" to treeUriString,
                        "isDirectory" to isDir,
                        "mediaType" to mediaType,
                        "mimeType" to if (isDir) DocumentsContract.Document.MIME_TYPE_DIR else mime.ifBlank { LocalMediaScanner.guessMediaMime(name) },
                        "sizeBytes" to if (isDir) 0L else child.length().coerceAtLeast(0L),
                        "modifiedAtSec" to (child.lastModified() / 1000L).coerceAtLeast(0L),
                        "createdAtSec" to (child.lastModified() / 1000L).coerceAtLeast(0L),
                        "canWrite" to child.canWrite()
                    )
                )
            }
            out.sortWith(compareBy({ it["isDirectory"] != true }, { (it["name"] as String).lowercase(Locale.ROOT) }))
            out
        }.getOrDefault(emptyList())
    }

    private fun querySafChildrenFast(
        treeUri: Uri,
        parentDocId: String,
        includeNonMedia: Boolean
    ): List<Map<String, Any>>? {
        return runCatching {
            val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentDocId)
            val projection = arrayOf(
                DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                DocumentsContract.Document.COLUMN_DISPLAY_NAME,
                DocumentsContract.Document.COLUMN_MIME_TYPE,
                DocumentsContract.Document.COLUMN_SIZE,
                DocumentsContract.Document.COLUMN_LAST_MODIFIED,
                DocumentsContract.Document.COLUMN_FLAGS
            )
            val out = ArrayList<Map<String, Any>>()
            context.contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
                val idCol = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
                val nameCol = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
                val mimeCol = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_MIME_TYPE)
                val sizeCol = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_SIZE)
                val modCol = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_LAST_MODIFIED)
                val flagsCol = cursor.getColumnIndex(DocumentsContract.Document.COLUMN_FLAGS)
                if (idCol < 0 || nameCol < 0) return@runCatching null

                while (cursor.moveToNext()) {
                    val docId = cursor.getString(idCol) ?: continue
                    val name = cursor.getString(nameCol) ?: continue
                    if (name.startsWith(".")) continue
                    val mime = if (mimeCol >= 0) cursor.getString(mimeCol).orEmpty() else ""
                    val isDir = mime == DocumentsContract.Document.MIME_TYPE_DIR
                    val mediaType = classifyEntryMediaType(name, mime, isDir)
                    if (!isDir && !includeNonMedia && mediaType == "other") continue

                    val sizeBytes = if (!isDir && sizeCol >= 0 && !cursor.isNull(sizeCol)) {
                        cursor.getLong(sizeCol).coerceAtLeast(0L)
                    } else 0L
                    val modMs = if (modCol >= 0 && !cursor.isNull(modCol)) {
                        cursor.getLong(modCol).coerceAtLeast(0L)
                    } else 0L
                    val flags = if (flagsCol >= 0 && !cursor.isNull(flagsCol)) {
                        cursor.getInt(flagsCol)
                    } else 0
                    val canWrite = (flags and (
                        DocumentsContract.Document.FLAG_SUPPORTS_WRITE or
                            DocumentsContract.Document.FLAG_DIR_SUPPORTS_CREATE or
                            DocumentsContract.Document.FLAG_SUPPORTS_DELETE
                        )) != 0

                    val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                    out.add(
                        mapOf(
                            "name" to name,
                            "path" to docId,
                            "contentUri" to docUri.toString(),
                            "documentId" to docId,
                            "treeUri" to treeUri.toString(),
                            "isDirectory" to isDir,
                            "mediaType" to mediaType,
                            "mimeType" to if (isDir) DocumentsContract.Document.MIME_TYPE_DIR else mime.ifBlank { LocalMediaScanner.guessMediaMime(name) },
                            "sizeBytes" to sizeBytes,
                            "modifiedAtSec" to (modMs / 1000L),
                            "createdAtSec" to (modMs / 1000L),
                            "canWrite" to canWrite
                        )
                    )
                }
            } ?: return@runCatching null
            out.sortWith(compareBy({ it["isDirectory"] != true }, { (it["name"] as String).lowercase(Locale.ROOT) }))
            out
        }.getOrNull()
    }

    private fun browseDirectDirectory(dirPath: String, includeNonMedia: Boolean): List<Map<String, Any>> {
        if (!UriSafetyGuard.isSafeExternalFilePath(context, dirPath)) {
            return emptyList()
        }
        val dir = File(dirPath)
        if (!dir.exists() || !dir.isDirectory) return emptyList()
        val entries = runCatching { dir.listFiles() }.getOrNull() ?: return emptyList()
        val out = ArrayList<Map<String, Any>>(entries.size)
        for (f in entries) {
            if (f.name.startsWith(".")) continue
            val isDir = f.isDirectory
            val mediaType = classifyEntryMediaType(f.name, "", isDir)
            if (!isDir && !includeNonMedia && mediaType == "other") continue
            val modSec = (f.lastModified() / 1000L).coerceAtLeast(0L)
            out.add(
                mapOf(
                    "name" to f.name,
                    "path" to f.absolutePath,
                    "contentUri" to Uri.fromFile(f).toString(),
                    "documentId" to "",
                    "treeUri" to "",
                    "isDirectory" to isDir,
                    "mediaType" to mediaType,
                    "mimeType" to if (isDir) DocumentsContract.Document.MIME_TYPE_DIR else LocalMediaScanner.guessMediaMime(f.name),
                    "sizeBytes" to if (isDir) 0L else f.length().coerceAtLeast(0L),
                    "modifiedAtSec" to modSec,
                    "createdAtSec" to modSec,
                    "canWrite" to f.canWrite()
                )
            )
        }
        out.sortWith(compareBy({ it["isDirectory"] != true }, { (it["name"] as String).lowercase(Locale.ROOT) }))
        return out
    }

    /**
     * Zero-copy URI streamability probe: verifies the URI can be opened for streaming
     * via ParcelFileDescriptor without copying any bytes to RAM or cache.
     */
    fun inspectStreamableUri(rawUri: String): Map<String, Any>? {
        if (!UriSafetyGuard.isPlayableOrReadableUri(context, rawUri)) return null
        return runCatching {
            val uri = if (rawUri.startsWith("/")) Uri.fromFile(File(rawUri)) else Uri.parse(rawUri)
            var sizeBytes = -1L
            var readable = false
            var displayName = ""
            var mimeType = ""

            if (uri.scheme.equals("content", ignoreCase = true)) {
                mimeType = context.contentResolver.getType(uri).orEmpty()
                context.contentResolver.query(
                    uri,
                    arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE),
                    null,
                    null,
                    null
                )?.use { c ->
                    if (c.moveToFirst()) {
                        val nCol = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        val sCol = c.getColumnIndex(OpenableColumns.SIZE)
                        if (nCol >= 0) displayName = c.getString(nCol).orEmpty()
                        if (sCol >= 0 && !c.isNull(sCol)) sizeBytes = c.getLong(sCol)
                    }
                }
                context.contentResolver.openFileDescriptor(uri, "r")?.use { pfd ->
                    readable = true
                    if (sizeBytes < 0L && pfd.statSize >= 0L) {
                        sizeBytes = pfd.statSize
                    }
                }
            } else if (uri.scheme.equals("file", ignoreCase = true) && !uri.path.isNullOrBlank()) {
                val f = File(uri.path!!)
                readable = f.exists() && f.isFile && f.canRead()
                if (readable) {
                    sizeBytes = f.length()
                    displayName = f.name
                    mimeType = LocalMediaScanner.guessMediaMime(f.name)
                }
            }

            if (!readable) return@runCatching null
            if (displayName.isBlank()) {
                displayName = uri.lastPathSegment?.substringAfterLast('/')?.ifBlank { "media" } ?: "media"
            }
            if (mimeType.isBlank()) {
                mimeType = LocalMediaScanner.guessMediaMime(displayName)
            }
            mapOf(
                "uri" to rawUri,
                "displayName" to displayName,
                "mimeType" to mimeType,
                "mediaType" to classifyEntryMediaType(displayName, mimeType, false),
                "sizeBytes" to sizeBytes.coerceAtLeast(0L),
                "readable" to true,
                "zeroCopyStreamable" to true
            )
        }.getOrNull()
    }

    fun openReadOnlyFd(rawUri: String): ParcelFileDescriptor? {
        if (!UriSafetyGuard.isPlayableOrReadableUri(context, rawUri)) return null
        return runCatching {
            val uri = if (rawUri.startsWith("/")) Uri.fromFile(File(rawUri)) else Uri.parse(rawUri)
            if (uri.scheme.equals("content", ignoreCase = true)) {
                context.contentResolver.openFileDescriptor(uri, "r")
            } else if (uri.scheme.equals("file", ignoreCase = true) && !uri.path.isNullOrBlank()) {
                ParcelFileDescriptor.open(File(uri.path!!), ParcelFileDescriptor.MODE_READ_ONLY)
            } else {
                null
            }
        }.getOrNull()
    }

    private fun describeTreeUri(
        uri: Uri,
        canReadFlag: Boolean = true,
        canWriteFlag: Boolean = true
    ): Map<String, Any>? {
        return runCatching {
            val doc = DocumentFile.fromTreeUri(context, uri)
            val accessible = doc != null && doc.exists() && doc.canRead()
            val treeDocId = runCatching { DocumentsContract.getTreeDocumentId(uri) }.getOrDefault("")
            val uuid = treeDocId.substringBefore(':').ifBlank { uri.authority.orEmpty() }
            val displayName = doc?.name?.takeIf { it.isNotBlank() }
                ?: uuid.ifBlank { "External Storage" }
            val storageType = when {
                uri.authority?.lowercase(Locale.ROOT)?.contains("mtp") == true -> "mtp_device"
                uuid.equals("primary", ignoreCase = true) -> "internal"
                else -> "usb_flash"
            }
            val matchedPath = resolvePathForUuid(uuid)
            val (totalBytes, availableBytes) = readStatFs(matchedPath)
            mapOf(
                "treeUri" to uri.toString(),
                "uuid" to uuid,
                "displayName" to displayName,
                "canRead" to (canReadFlag && accessible),
                "canWrite" to (canWriteFlag && accessible && doc.canWrite()),
                "isAccessible" to accessible,
                "storageType" to storageType,
                "totalBytes" to totalBytes,
                "availableBytes" to availableBytes
            )
        }.getOrNull()
    }

    private fun resolvePathForUuid(uuid: String): String {
        if (uuid.isBlank()) return ""
        if (uuid.equals("primary", ignoreCase = true)) {
            return Environment.getExternalStorageDirectory().absolutePath
        }
        val sm = context.getSystemService(Context.STORAGE_SERVICE) as? StorageManager ?: return ""
        val match = sm.storageVolumes.firstOrNull { vol ->
            val vUuid = vol.uuid ?: deriveUuidFromPath(resolveVolumePath(vol).orEmpty())
            vUuid.equals(uuid, ignoreCase = true)
        }
        return match?.let { resolveVolumePath(it) }.orEmpty()
    }

    private fun resolveVolumePath(vol: StorageVolume): String? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            vol.directory?.absolutePath
        } else {
            runCatching {
                val m = vol.javaClass.getMethod("getPath")
                m.invoke(vol) as? String
            }.getOrNull()
        }
    }

    private fun readStatFs(path: String): Pair<Long, Long> {
        if (path.isBlank()) return 0L to 0L
        return runCatching {
            val f = File(path)
            if (!f.exists()) return@runCatching 0L to 0L
            val stat = StatFs(path)
            stat.totalBytes.coerceAtLeast(0L) to stat.availableBytes.coerceAtLeast(0L)
        }.getOrDefault(0L to 0L)
    }

    private fun classifyStorageType(
        vol: StorageVolume,
        description: String,
        path: String,
        totalBytes: Long,
        hasUsbMassStorage: Boolean
    ): String {
        if (vol.isPrimary) return "internal"
        val lower = description.lowercase(Locale.ROOT)
        if (lower.contains("sd") || lower.contains("card") || lower.contains("microsd")) {
            return "sd_card"
        }
        if (lower.contains("ssd") || lower.contains("hdd") || lower.contains("hard") ||
            totalBytes >= 500L * 1024L * 1024L * 1024L
        ) {
            return "external_drive"
        }
        if (lower.contains("usb") || lower.contains("otg") || lower.contains("flash") ||
            lower.contains("mass") || hasUsbMassStorage
        ) {
            return "usb_flash"
        }
        if (path.startsWith("/storage/")) return "sd_card"
        return "usb_flash"
    }

    private fun readAttachedUsbDevices(): List<UsbDevice> {
        val um = context.getSystemService(Context.USB_SERVICE) as? UsbManager ?: return emptyList()
        return runCatching { um.deviceList.values.toList() }.getOrDefault(emptyList())
    }

    private fun isMassStorageDevice(device: UsbDevice): Boolean {
        if (device.deviceClass == UsbConstants.USB_CLASS_MASS_STORAGE) return true
        for (i in 0 until device.interfaceCount) {
            if (device.getInterface(i).interfaceClass == UsbConstants.USB_CLASS_MASS_STORAGE) {
                return true
            }
        }
        return false
    }

    private fun isMtpOrImageDevice(device: UsbDevice): Boolean {
        if (device.deviceClass == UsbConstants.USB_CLASS_STILL_IMAGE) return true
        for (i in 0 until device.interfaceCount) {
            val iface = device.getInterface(i)
            if (iface.interfaceClass == UsbConstants.USB_CLASS_STILL_IMAGE) return true
            val name = iface.name.orEmpty().lowercase(Locale.ROOT)
            if (name.contains("mtp") || name.contains("ptp")) return true
        }
        val prod = device.productName.orEmpty().lowercase(Locale.ROOT)
        return prod.contains("mtp") || prod.contains("phone") || prod.contains("pixel") || prod.contains("galaxy")
    }

    private fun deriveUuidFromPath(path: String): String {
        val norm = path.replace('\\', '/').trimEnd('/')
        if (norm.startsWith("/storage/emulated/")) return "primary"
        if (norm.startsWith("/storage/")) {
            return norm.removePrefix("/storage/").substringBefore('/')
        }
        return File(norm).name
    }

    private fun classifyEntryMediaType(name: String, mime: String, isDir: Boolean): String {
        if (isDir) return "folder"
        val ext = name.substringAfterLast('.', "").lowercase(Locale.ROOT)
        val mimeLower = mime.lowercase(Locale.ROOT)
        return when {
            ext in LocalMediaScanner.ALL_VIDEO_EXTENSIONS || mimeLower.startsWith("video/") -> "video"
            ext in LocalMediaScanner.ALL_AUDIO_EXTENSIONS || mimeLower.startsWith("audio/") -> "audio"
            else -> "other"
        }
    }
}

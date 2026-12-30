package com.ohplayer.app

import android.content.ContentUris
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.util.LruCache
import android.util.Size
import androidx.documentfile.provider.DocumentFile
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.Locale

class LocalMediaScanner(private val context: Context) {

    // 12 MB native thumbnail cache (including zero-byte negative miss sentinels)
    // prevents repeated disk/MediaMetadataRetriever parses when scrolling large
    // (2,000+ track) audio libraries.
    private val audioArtworkCache = object : LruCache<String, ByteArray>(12 * 1024 * 1024) {
        override fun sizeOf(key: String, value: ByteArray): Int = value.size.coerceAtLeast(1)
    }

    fun clearAudioArtworkCache() {
        audioArtworkCache.evictAll()
    }

    fun scanLocalVideos(): List<Map<String, Any>> {
        val items = mutableListOf<Map<String, Any>>()
        val seenPaths = mutableSetOf<String>()
        val seenUris = mutableSetOf<String>()
        val seenFallbackKeys = mutableSetOf<String>()
        val recycleRoot = UriSafetyGuard.canonicalOrNull(
            UriSafetyGuard.getRecycleBinRootDir(context).absolutePath
        )?.lowercase(Locale.ROOT)

        fun isTrashedPath(path: String): Boolean {
            if (path.isBlank() || recycleRoot == null) return false
            val norm = path.replace('\\', '/').lowercase(Locale.ROOT)
            return norm.startsWith("$recycleRoot/") || norm.contains("/.recycle_bin/")
        }

        fun registerUnique(contentUri: String, filePath: String, folderId: String, displayName: String, sizeBytes: Long): Boolean {
            val uriKey = contentUri.lowercase(Locale.ROOT)
            if (!seenUris.add(uriKey)) return false
            val normPath = filePath.trim().replace('\\', '/').lowercase(Locale.ROOT)
            if (normPath.isNotEmpty()) {
                if (!seenPaths.add(normPath)) return false
            } else {
                val fallback = "${folderId.lowercase(Locale.ROOT)}|${displayName.lowercase(Locale.ROOT)}|$sizeBytes"
                if (!seenFallbackKeys.add(fallback)) return false
            }
            return true
        }

        // 1. Primary scan via MediaStore.Video.Media
        val collection = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
        } else {
            MediaStore.Video.Media.EXTERNAL_CONTENT_URI
        }
        val projection = buildList {
            add(MediaStore.Video.Media._ID)
            add(MediaStore.Video.Media.DISPLAY_NAME)
            add(MediaStore.Video.Media.DURATION)
            add(MediaStore.Video.Media.SIZE)
            add(MediaStore.Video.Media.WIDTH)
            add(MediaStore.Video.Media.HEIGHT)
            add(MediaStore.Video.Media.MIME_TYPE)
            add(MediaStore.Video.Media.DATE_ADDED)
            add(MediaStore.Video.Media.DATE_MODIFIED)
            add(MediaStore.Video.Media.DATE_TAKEN)
            add(MediaStore.Video.Media.BUCKET_ID)
            add(MediaStore.Video.Media.BUCKET_DISPLAY_NAME)
            @Suppress("DEPRECATION")
            add(MediaStore.MediaColumns.DATA)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                add(MediaStore.MediaColumns.VOLUME_NAME)
                add(MediaStore.MediaColumns.RELATIVE_PATH)
            }
        }.toTypedArray()

        val primarySelection = buildPendingAndTrashSelection()
        runCatching {
            context.contentResolver.query(
                collection,
                projection,
                primarySelection,
                null,
                "${MediaStore.Video.Media.DATE_ADDED} DESC"
            )?.use { cursor ->
                val idCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media._ID)
                val nameCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media.DISPLAY_NAME)
                val durCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media.DURATION)
                val sizeCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media.SIZE)
                val widthCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media.WIDTH)
                val heightCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media.HEIGHT)
                val mimeCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media.MIME_TYPE)
                val dateAddedCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media.DATE_ADDED)
                val dateModCol = cursor.getColumnIndex(MediaStore.Video.Media.DATE_MODIFIED)
                val dateTakenCol = cursor.getColumnIndex(MediaStore.Video.Media.DATE_TAKEN)
                val bucketIdCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media.BUCKET_ID)
                val bucketNameCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media.BUCKET_DISPLAY_NAME)
                @Suppress("DEPRECATION")
                val dataCol = cursor.getColumnIndex(MediaStore.MediaColumns.DATA)
                val volumeCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    cursor.getColumnIndex(MediaStore.MediaColumns.VOLUME_NAME)
                } else -1
                val relPathCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    cursor.getColumnIndex(MediaStore.MediaColumns.RELATIVE_PATH)
                } else -1

                while (cursor.moveToNext()) {
                    val id = cursor.getLong(idCol)
                    val displayName = cursor.getString(nameCol) ?: "video_$id.mp4"
                    val sizeBytes = cursor.getLong(sizeCol).coerceAtLeast(0L)
                    val filePath = if (dataCol >= 0) cursor.getString(dataCol).orEmpty() else ""
                    if (isTrashedPath(filePath)) continue

                    val volumeName = if (volumeCol >= 0) cursor.getString(volumeCol).orEmpty() else ""
                    val relativePath = if (relPathCol >= 0) cursor.getString(relPathCol).orEmpty() else ""
                    val contentUri = buildVolumeAwareVideoUri(id, volumeName)
                    val folderId = cursor.getString(bucketIdCol) ?: deriveFolderIdFromPath(filePath, "default")
                    val folderName = cursor.getString(bucketNameCol)?.takeIf { it.isNotBlank() }
                        ?: deriveFolderNameFromPath(filePath, "Videos")

                    if (!registerUnique(contentUri.toString(), filePath, folderId, displayName, sizeBytes)) {
                        continue
                    }

                    val dateAddedSec = cursor.getLong(dateAddedCol).coerceAtLeast(0L)
                    val dateModifiedSec = if (dateModCol >= 0) {
                        cursor.getLong(dateModCol).coerceAtLeast(0L)
                    } else 0L
                    val dateTakenMs = if (dateTakenCol >= 0) cursor.getLong(dateTakenCol).coerceAtLeast(0L) else 0L
                    val dateCreatedSec = resolveCreatedSec(dateTakenMs, dateAddedSec, dateModifiedSec)
                    val storageVolumeId = resolveVolumeId(volumeName, filePath)

                    items += mapOf(
                        "id" to id,
                        "contentUri" to contentUri.toString(),
                        "filePath" to filePath,
                        "displayName" to displayName,
                        "title" to cleanDisplayTitle(displayName),
                        "folderId" to folderId,
                        "folderName" to folderName,
                        "durationMs" to cursor.getLong(durCol).coerceAtLeast(0L),
                        "sizeBytes" to sizeBytes,
                        "width" to cursor.getInt(widthCol).coerceAtLeast(0),
                        "height" to cursor.getInt(heightCol).coerceAtLeast(0),
                        "mimeType" to (cursor.getString(mimeCol) ?: guessVideoMime(displayName)),
                        "dateAddedSec" to dateAddedSec,
                        "dateModifiedSec" to if (dateModifiedSec > 0L) dateModifiedSec else dateAddedSec,
                        "dateCreatedSec" to dateCreatedSec,
                        "storageVolumeId" to storageVolumeId,
                        "relativePath" to relativePath
                    )
                }
            }
        }

        // 2. Supplementary scan via MediaStore.Files for exotic formats (.mkv, .flv, .ts, .m2ts, .vob, .rmvb, .wmv, .avi)
        runCatching {
            val filesUri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                MediaStore.Files.getContentUri(MediaStore.VOLUME_EXTERNAL)
            } else {
                MediaStore.Files.getContentUri("external")
            }
            val fileProjection = buildList {
                add(MediaStore.Files.FileColumns._ID)
                add(MediaStore.Files.FileColumns.DISPLAY_NAME)
                add(MediaStore.Files.FileColumns.SIZE)
                add(MediaStore.Files.FileColumns.MIME_TYPE)
                add(MediaStore.Files.FileColumns.DATE_ADDED)
                add(MediaStore.Files.FileColumns.DATE_MODIFIED)
                add(MediaStore.Files.FileColumns.BUCKET_ID)
                add(MediaStore.Files.FileColumns.BUCKET_DISPLAY_NAME)
                add(MediaStore.Video.Media.DURATION)
                add(MediaStore.Video.Media.WIDTH)
                add(MediaStore.Video.Media.HEIGHT)
                add(MediaStore.Video.Media.DATE_TAKEN)
                @Suppress("DEPRECATION")
                add(MediaStore.MediaColumns.DATA)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    add(MediaStore.MediaColumns.VOLUME_NAME)
                    add(MediaStore.MediaColumns.RELATIVE_PATH)
                }
            }.toTypedArray()

            val extFilterSql = ALL_VIDEO_EXTENSIONS.joinToString(" OR ") {
                "LOWER(${MediaStore.Files.FileColumns.DISPLAY_NAME}) LIKE ?"
            }
            val pendingTrashClause = buildPendingAndTrashSelection()
            val selection = buildString {
                append("${MediaStore.Files.FileColumns.SIZE} > 0 AND ($extFilterSql)")
                if (!pendingTrashClause.isNullOrBlank()) {
                    append(" AND ($pendingTrashClause)")
                }
            }
            val selectionArgs = ALL_VIDEO_EXTENSIONS.map { "%.$it" }.toTypedArray()

            context.contentResolver.query(
                filesUri,
                fileProjection,
                selection,
                selectionArgs,
                "${MediaStore.Files.FileColumns.DATE_ADDED} DESC"
            )?.use { cursor ->
                val idCol = cursor.getColumnIndex(MediaStore.Files.FileColumns._ID)
                val nameCol = cursor.getColumnIndex(MediaStore.Files.FileColumns.DISPLAY_NAME)
                val sizeCol = cursor.getColumnIndex(MediaStore.Files.FileColumns.SIZE)
                val mimeCol = cursor.getColumnIndex(MediaStore.Files.FileColumns.MIME_TYPE)
                val dateAddedCol = cursor.getColumnIndex(MediaStore.Files.FileColumns.DATE_ADDED)
                val dateModCol = cursor.getColumnIndex(MediaStore.Files.FileColumns.DATE_MODIFIED)
                val dateTakenCol = cursor.getColumnIndex(MediaStore.Video.Media.DATE_TAKEN)
                val bucketIdCol = cursor.getColumnIndex(MediaStore.Files.FileColumns.BUCKET_ID)
                val bucketNameCol = cursor.getColumnIndex(MediaStore.Files.FileColumns.BUCKET_DISPLAY_NAME)
                val durCol = cursor.getColumnIndex(MediaStore.Video.Media.DURATION)
                val widthCol = cursor.getColumnIndex(MediaStore.Video.Media.WIDTH)
                val heightCol = cursor.getColumnIndex(MediaStore.Video.Media.HEIGHT)
                @Suppress("DEPRECATION")
                val dataCol = cursor.getColumnIndex(MediaStore.MediaColumns.DATA)
                val volumeCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    cursor.getColumnIndex(MediaStore.MediaColumns.VOLUME_NAME)
                } else -1
                val relPathCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    cursor.getColumnIndex(MediaStore.MediaColumns.RELATIVE_PATH)
                } else -1

                while (cursor.moveToNext()) {
                    if (nameCol < 0 || idCol < 0) continue
                    val displayName = cursor.getString(nameCol) ?: continue
                    val ext = displayName.substringAfterLast('.', "").lowercase(Locale.ROOT)
                    if (ext !in ALL_VIDEO_EXTENSIONS) continue

                    val filePath = if (dataCol >= 0) cursor.getString(dataCol).orEmpty() else ""
                    if (isTrashedPath(filePath)) continue

                    val id = cursor.getLong(idCol)
                    val volumeName = if (volumeCol >= 0) cursor.getString(volumeCol).orEmpty() else ""
                    val relativePath = if (relPathCol >= 0) cursor.getString(relPathCol).orEmpty() else ""
                    val contentUri = buildVolumeAwareFilesUri(id, volumeName)
                    val sizeBytes = if (sizeCol >= 0) cursor.getLong(sizeCol).coerceAtLeast(0L) else 0L
                    val folderId = (if (bucketIdCol >= 0) cursor.getString(bucketIdCol) else null)
                        ?: deriveFolderIdFromPath(filePath, "files")
                    val folderName = (if (bucketNameCol >= 0) cursor.getString(bucketNameCol)?.takeIf { it.isNotBlank() } else null)
                        ?: deriveFolderNameFromPath(filePath, "Videos")

                    if (!registerUnique(contentUri.toString(), filePath, folderId, displayName, sizeBytes)) {
                        continue
                    }

                    val durationMs = if (durCol >= 0) cursor.getLong(durCol).coerceAtLeast(0L) else 0L
                    val width = if (widthCol >= 0) cursor.getInt(widthCol).coerceAtLeast(0) else 0
                    val height = if (heightCol >= 0) cursor.getInt(heightCol).coerceAtLeast(0) else 0
                    val dateAddedSec = if (dateAddedCol >= 0) cursor.getLong(dateAddedCol).coerceAtLeast(0L) else 0L
                    val dateModifiedSec = if (dateModCol >= 0) cursor.getLong(dateModCol).coerceAtLeast(0L) else 0L
                    val dateTakenMs = if (dateTakenCol >= 0) cursor.getLong(dateTakenCol).coerceAtLeast(0L) else 0L
                    val dateCreatedSec = resolveCreatedSec(dateTakenMs, dateAddedSec, dateModifiedSec)

                    items += mapOf(
                        "id" to id,
                        "contentUri" to contentUri.toString(),
                        "filePath" to filePath,
                        "displayName" to displayName,
                        "title" to cleanDisplayTitle(displayName),
                        "folderId" to folderId,
                        "folderName" to folderName,
                        "durationMs" to durationMs,
                        "sizeBytes" to sizeBytes,
                        "width" to width,
                        "height" to height,
                        "mimeType" to ((if (mimeCol >= 0) cursor.getString(mimeCol)?.takeIf { it.isNotBlank() } else null) ?: guessVideoMime(displayName)),
                        "dateAddedSec" to dateAddedSec,
                        "dateModifiedSec" to if (dateModifiedSec > 0L) dateModifiedSec else dateAddedSec,
                        "dateCreatedSec" to dateCreatedSec,
                        "storageVolumeId" to resolveVolumeId(volumeName, filePath),
                        "relativePath" to relativePath
                    )
                }
            }
        }

        return items
    }

    fun scanLocalAudio(): List<Map<String, Any>> {
        val items = mutableListOf<Map<String, Any>>()
        val seenPaths = mutableSetOf<String>()
        val seenUris = mutableSetOf<String>()
        val seenFallbackKeys = mutableSetOf<String>()
        val recycleRoot = UriSafetyGuard.canonicalOrNull(
            UriSafetyGuard.getRecycleBinRootDir(context).absolutePath
        )?.lowercase(Locale.ROOT)

        fun isTrashedPath(path: String): Boolean {
            if (path.isBlank() || recycleRoot == null) return false
            val norm = path.replace('\\', '/').lowercase(Locale.ROOT)
            return norm.startsWith("$recycleRoot/") || norm.contains("/.recycle_bin/")
        }

        fun registerUnique(contentUri: String, filePath: String, folderId: String, displayName: String, sizeBytes: Long): Boolean {
            val uriKey = contentUri.lowercase(Locale.ROOT)
            if (!seenUris.add(uriKey)) return false
            val normPath = filePath.trim().replace('\\', '/').lowercase(Locale.ROOT)
            if (normPath.isNotEmpty()) {
                if (!seenPaths.add(normPath)) return false
            } else {
                val fallback = "${folderId.lowercase(Locale.ROOT)}|${displayName.lowercase(Locale.ROOT)}|$sizeBytes"
                if (!seenFallbackKeys.add(fallback)) return false
            }
            return true
        }

        // 1. Primary scan via MediaStore.Audio.Media
        val collection = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
        } else {
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        }
        val projection = buildList {
            add(MediaStore.Audio.Media._ID)
            add(MediaStore.Audio.Media.TITLE)
            add(MediaStore.Audio.Media.DISPLAY_NAME)
            add(MediaStore.Audio.Media.ARTIST)
            add(MediaStore.Audio.Media.ALBUM)
            add(MediaStore.Audio.Media.ALBUM_ID)
            add(MediaStore.Audio.Media.YEAR)
            add(MediaStore.Audio.Media.TRACK)
            add(MediaStore.Audio.Media.DURATION)
            add(MediaStore.Audio.Media.SIZE)
            add(MediaStore.Audio.Media.MIME_TYPE)
            add(MediaStore.Audio.Media.DATE_ADDED)
            add(MediaStore.Audio.Media.DATE_MODIFIED)
            @Suppress("DEPRECATION")
            add(MediaStore.MediaColumns.DATA)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                add(MediaStore.MediaColumns.BUCKET_ID)
                add(MediaStore.MediaColumns.BUCKET_DISPLAY_NAME)
                add(MediaStore.MediaColumns.RELATIVE_PATH)
                add(MediaStore.MediaColumns.VOLUME_NAME)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                add(MediaStore.Audio.Media.GENRE)
                add(MediaStore.Audio.Media.ALBUM_ARTIST)
            }
        }.toTypedArray()

        val pendingTrashClause = buildPendingAndTrashSelection()
        val primarySelection = buildString {
            append("(${MediaStore.Audio.Media.DURATION} > 0 OR ${MediaStore.Audio.Media.SIZE} > 0)")
            if (!pendingTrashClause.isNullOrBlank()) {
                append(" AND ($pendingTrashClause)")
            }
        }

        runCatching {
            context.contentResolver.query(
                collection,
                projection,
                primarySelection,
                null,
                "${MediaStore.Audio.Media.DATE_ADDED} DESC"
            )?.use { cursor ->
                val idCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
                val titleCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
                val nameCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DISPLAY_NAME)
                val artistCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
                val albumCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
                val albumIdCol = cursor.getColumnIndex(MediaStore.Audio.Media.ALBUM_ID)
                val yearCol = cursor.getColumnIndex(MediaStore.Audio.Media.YEAR)
                val trackCol = cursor.getColumnIndex(MediaStore.Audio.Media.TRACK)
                val genreCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    cursor.getColumnIndex(MediaStore.Audio.Media.GENRE)
                } else -1
                val albumArtistCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    cursor.getColumnIndex(MediaStore.Audio.Media.ALBUM_ARTIST)
                } else -1
                val durCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
                val sizeCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.SIZE)
                val mimeCol = cursor.getColumnIndex(MediaStore.Audio.Media.MIME_TYPE)
                val dateAddedCol = cursor.getColumnIndex(MediaStore.Audio.Media.DATE_ADDED)
                val dateModCol = cursor.getColumnIndex(MediaStore.Audio.Media.DATE_MODIFIED)
                @Suppress("DEPRECATION")
                val dataCol = cursor.getColumnIndex(MediaStore.MediaColumns.DATA)
                val bucketIdCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    cursor.getColumnIndex(MediaStore.MediaColumns.BUCKET_ID)
                } else -1
                val bucketNameCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    cursor.getColumnIndex(MediaStore.MediaColumns.BUCKET_DISPLAY_NAME)
                } else -1
                val relPathCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    cursor.getColumnIndex(MediaStore.MediaColumns.RELATIVE_PATH)
                } else -1
                val volumeCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    cursor.getColumnIndex(MediaStore.MediaColumns.VOLUME_NAME)
                } else -1

                while (cursor.moveToNext()) {
                    val id = cursor.getLong(idCol)
                    val displayName = cursor.getString(nameCol) ?: "audio_$id.mp3"
                    val filePath = if (dataCol >= 0) cursor.getString(dataCol).orEmpty() else ""
                    if (isTrashedPath(filePath)) continue

                    val sizeBytes = cursor.getLong(sizeCol).coerceAtLeast(0L)
                    val durationMs = cursor.getLong(durCol).coerceAtLeast(0L)
                    if (durationMs <= 0L && sizeBytes <= 0L) continue

                    val volumeName = if (volumeCol >= 0) cursor.getString(volumeCol).orEmpty() else ""
                    val relativePath = if (relPathCol >= 0) cursor.getString(relPathCol).orEmpty() else ""
                    val contentUri = buildVolumeAwareAudioUri(id, volumeName)
                    val folderId = (if (bucketIdCol >= 0) cursor.getString(bucketIdCol) else null)
                        ?.takeIf { it.isNotBlank() }
                        ?: deriveFolderIdFromPath(filePath, "audio_default")
                    val folderName = (if (bucketNameCol >= 0) cursor.getString(bucketNameCol) else null)
                        ?.takeIf { it.isNotBlank() }
                        ?: deriveFolderNameFromPath(filePath, "Music")

                    if (!registerUnique(contentUri.toString(), filePath, folderId, displayName, sizeBytes)) {
                        continue
                    }

                    val title = cursor.getString(titleCol)?.takeIf { it.isNotBlank() }
                        ?: displayName.substringBeforeLast('.')
                    val artist = cursor.getString(artistCol)
                        ?.takeIf { it != "<unknown>" && it.isNotBlank() }
                        ?: "Unknown Artist"
                    val album = cursor.getString(albumCol)
                        ?.takeIf { it != "<unknown>" && it.isNotBlank() }
                        ?: "Local Audio"
                    val albumId = if (albumIdCol >= 0) cursor.getLong(albumIdCol).coerceAtLeast(0L) else 0L
                    val year = if (yearCol >= 0) cursor.getInt(yearCol).coerceAtLeast(0) else 0
                    val trackNumber = if (trackCol >= 0) (cursor.getInt(trackCol).coerceAtLeast(0) % 1000) else 0
                    val genre = if (genreCol >= 0) {
                        cursor.getString(genreCol)?.takeIf { it != "<unknown>" && it.isNotBlank() } ?: ""
                    } else ""
                    val albumArtist = if (albumArtistCol >= 0) {
                        cursor.getString(albumArtistCol)?.takeIf { it != "<unknown>" && it.isNotBlank() } ?: ""
                    } else ""
                    val dateAddedSec = if (dateAddedCol >= 0) cursor.getLong(dateAddedCol).coerceAtLeast(0L) else 0L
                    val dateModifiedSec = if (dateModCol >= 0) cursor.getLong(dateModCol).coerceAtLeast(0L) else 0L
                    val mimeType = (if (mimeCol >= 0) cursor.getString(mimeCol) else null)
                        ?.takeIf { it.isNotBlank() }
                        ?: guessAudioMime(displayName)
                    val ext = displayName.substringAfterLast('.', "MP3").uppercase(Locale.US).take(5)

                    items += mapOf(
                        "id" to id,
                        "contentUri" to contentUri.toString(),
                        "displayName" to displayName,
                        "filePath" to filePath,
                        "relativePath" to relativePath,
                        "folderId" to folderId,
                        "folderName" to folderName,
                        "title" to title,
                        "artist" to artist,
                        "album" to album,
                        "albumArtist" to albumArtist,
                        "genre" to genre,
                        "year" to year,
                        "trackNumber" to trackNumber,
                        "albumId" to albumId,
                        "durationMs" to durationMs,
                        "sizeBytes" to sizeBytes,
                        "dateAddedSec" to dateAddedSec,
                        "dateModifiedSec" to if (dateModifiedSec > 0L) dateModifiedSec else dateAddedSec,
                        "mimeType" to mimeType,
                        "storageVolumeId" to resolveVolumeId(volumeName, filePath),
                        "formatBadge" to ext
                    )
                }
            }
        }

        // 2. Supplementary scan via MediaStore.Files for exotic/unindexed audio (.opus, .mka, .wma, .ac3, .dts, .aiff, .flac, .ogg, etc.)
        runCatching {
            val filesUri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                MediaStore.Files.getContentUri(MediaStore.VOLUME_EXTERNAL)
            } else {
                MediaStore.Files.getContentUri("external")
            }
            val fileProjection = buildList {
                add(MediaStore.Files.FileColumns._ID)
                add(MediaStore.Files.FileColumns.DISPLAY_NAME)
                add(MediaStore.Files.FileColumns.SIZE)
                add(MediaStore.Files.FileColumns.MIME_TYPE)
                add(MediaStore.Files.FileColumns.DATE_ADDED)
                add(MediaStore.Files.FileColumns.DATE_MODIFIED)
                add(MediaStore.Files.FileColumns.BUCKET_ID)
                add(MediaStore.Files.FileColumns.BUCKET_DISPLAY_NAME)
                add(MediaStore.Audio.Media.DURATION)
                @Suppress("DEPRECATION")
                add(MediaStore.MediaColumns.DATA)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    add(MediaStore.MediaColumns.RELATIVE_PATH)
                    add(MediaStore.MediaColumns.VOLUME_NAME)
                }
            }.toTypedArray()

            val extFilterSql = ALL_AUDIO_EXTENSIONS.joinToString(" OR ") {
                "LOWER(${MediaStore.Files.FileColumns.DISPLAY_NAME}) LIKE ?"
            }
            val selection = buildString {
                append("${MediaStore.Files.FileColumns.SIZE} > 0 AND ($extFilterSql)")
                if (!pendingTrashClause.isNullOrBlank()) {
                    append(" AND ($pendingTrashClause)")
                }
            }
            val selectionArgs = ALL_AUDIO_EXTENSIONS.map { "%.$it" }.toTypedArray()

            context.contentResolver.query(
                filesUri,
                fileProjection,
                selection,
                selectionArgs,
                "${MediaStore.Files.FileColumns.DATE_ADDED} DESC"
            )?.use { cursor ->
                val idCol = cursor.getColumnIndex(MediaStore.Files.FileColumns._ID)
                val nameCol = cursor.getColumnIndex(MediaStore.Files.FileColumns.DISPLAY_NAME)
                val sizeCol = cursor.getColumnIndex(MediaStore.Files.FileColumns.SIZE)
                val mimeCol = cursor.getColumnIndex(MediaStore.Files.FileColumns.MIME_TYPE)
                val dateAddedCol = cursor.getColumnIndex(MediaStore.Files.FileColumns.DATE_ADDED)
                val dateModCol = cursor.getColumnIndex(MediaStore.Files.FileColumns.DATE_MODIFIED)
                val bucketIdCol = cursor.getColumnIndex(MediaStore.Files.FileColumns.BUCKET_ID)
                val bucketNameCol = cursor.getColumnIndex(MediaStore.Files.FileColumns.BUCKET_DISPLAY_NAME)
                val durCol = cursor.getColumnIndex(MediaStore.Audio.Media.DURATION)
                @Suppress("DEPRECATION")
                val dataCol = cursor.getColumnIndex(MediaStore.MediaColumns.DATA)
                val relPathCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    cursor.getColumnIndex(MediaStore.MediaColumns.RELATIVE_PATH)
                } else -1
                val volumeCol = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    cursor.getColumnIndex(MediaStore.MediaColumns.VOLUME_NAME)
                } else -1

                while (cursor.moveToNext()) {
                    if (nameCol < 0 || idCol < 0) continue
                    val displayName = cursor.getString(nameCol) ?: continue
                    val ext = displayName.substringAfterLast('.', "").lowercase(Locale.ROOT)
                    if (ext !in ALL_AUDIO_EXTENSIONS) continue

                    val filePath = if (dataCol >= 0) cursor.getString(dataCol).orEmpty() else ""
                    if (isTrashedPath(filePath)) continue

                    val id = cursor.getLong(idCol)
                    val volumeName = if (volumeCol >= 0) cursor.getString(volumeCol).orEmpty() else ""
                    val relativePath = if (relPathCol >= 0) cursor.getString(relPathCol).orEmpty() else ""
                    val contentUri = buildVolumeAwareFilesUri(id, volumeName)
                    val sizeBytes = if (sizeCol >= 0) cursor.getLong(sizeCol).coerceAtLeast(0L) else 0L
                    val folderId = (if (bucketIdCol >= 0) cursor.getString(bucketIdCol) else null)
                        ?.takeIf { it.isNotBlank() }
                        ?: deriveFolderIdFromPath(filePath, "audio_files")
                    val folderName = (if (bucketNameCol >= 0) cursor.getString(bucketNameCol) else null)
                        ?.takeIf { it.isNotBlank() }
                        ?: deriveFolderNameFromPath(filePath, "Audio")

                    if (!registerUnique(contentUri.toString(), filePath, folderId, displayName, sizeBytes)) {
                        continue
                    }

                    val durationMs = if (durCol >= 0) cursor.getLong(durCol).coerceAtLeast(0L) else 0L
                    val dateAddedSec = if (dateAddedCol >= 0) cursor.getLong(dateAddedCol).coerceAtLeast(0L) else 0L
                    val dateModifiedSec = if (dateModCol >= 0) cursor.getLong(dateModCol).coerceAtLeast(0L) else 0L
                    val mimeType = (if (mimeCol >= 0) cursor.getString(mimeCol) else null)
                        ?.takeIf { it.isNotBlank() }
                        ?: guessAudioMime(displayName)

                    items += mapOf(
                        "id" to id,
                        "contentUri" to contentUri.toString(),
                        "displayName" to displayName,
                        "filePath" to filePath,
                        "relativePath" to relativePath,
                        "folderId" to folderId,
                        "folderName" to folderName,
                        "title" to displayName.substringBeforeLast('.'),
                        "artist" to "Unknown Artist",
                        "album" to folderName,
                        "albumArtist" to "",
                        "genre" to "",
                        "year" to 0,
                        "trackNumber" to 0,
                        "albumId" to 0L,
                        "durationMs" to durationMs,
                        "sizeBytes" to sizeBytes,
                        "dateAddedSec" to dateAddedSec,
                        "dateModifiedSec" to if (dateModifiedSec > 0L) dateModifiedSec else dateAddedSec,
                        "mimeType" to mimeType,
                        "storageVolumeId" to resolveVolumeId(volumeName, filePath),
                        "formatBadge" to ext.uppercase(Locale.US).take(5)
                    )
                }
            }
        }

        return items
    }

    /**
     * Locates a sidecar subtitle (.srt/.vtt/.ass/.ssa) for a video.
     * Prioritizes same-folder siblings (via SAF tree, direct filesystem, or MediaStore parent path)
     * before falling back to an exact stem match across storage.
     */
    fun findSidecarSubtitle(
        videoTitleOrFileName: String,
        videoFilePath: String? = null,
        videoParentTreeUri: String? = null
    ): Map<String, String>? {
        val rawBase = stripKnownVideoExtension(videoTitleOrFileName).lowercase(Locale.ROOT).trim()
        val normBase = normalizeSubtitleStem(rawBase)
        if (rawBase.length < 2 && normBase.length < 2) return null

        // 1. SAF sibling lookup when browsing external storage / USB / SD
        if (!videoParentTreeUri.isNullOrBlank()) {
            findSafSidecarSubtitle(videoParentTreeUri, videoTitleOrFileName)?.let { return it }
        }

        val targetParentDir = videoFilePath
            ?.trim()
            ?.takeIf { it.isNotEmpty() && !UriSafetyGuard.hasTraversalSegment(it) }
            ?.let { File(it).parentFile }

        // 2. Direct filesystem same-folder check (fast & exact when accessible)
        if (targetParentDir != null &&
            !UriSafetyGuard.isInsideAppPrivateDir(context, targetParentDir.absolutePath) &&
            targetParentDir.exists() &&
            targetParentDir.isDirectory
        ) {
            val siblings = runCatching { targetParentDir.listFiles() }.getOrNull().orEmpty()
            var bestSibling: File? = null
            var bestScore = -1
            for (f in siblings) {
                if (!f.isFile) continue
                val ext = f.extension.lowercase(Locale.ROOT)
                if (ext !in SUBTITLE_EXTENSIONS) continue
                val score = subtitleMatchScore(f.name, rawBase, normBase)
                if (score > bestScore) {
                    bestScore = score
                    bestSibling = f
                }
            }
            if (bestSibling != null && bestScore > 0) {
                return mapOf("name" to bestSibling.name, "uri" to Uri.fromFile(bestSibling).toString())
            }
        }

        // 3. MediaStore.Files search — strongly prioritizes matching parent directory
        val targetParentNorm = targetParentDir?.absolutePath
            ?.replace('\\', '/')
            ?.trimEnd('/')
            ?.lowercase(Locale.ROOT)

        val extSql = SUBTITLE_EXTENSIONS.joinToString(" OR ") {
            "LOWER(${MediaStore.Files.FileColumns.DISPLAY_NAME}) LIKE ?"
        }
        val selection = "($extSql)"
        val selectionArgs = SUBTITLE_EXTENSIONS.map { "%.$it" }.toTypedArray()

        return runCatching {
            val filesUri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                MediaStore.Files.getContentUri(MediaStore.VOLUME_EXTERNAL)
            } else {
                MediaStore.Files.getContentUri("external")
            }
            @Suppress("DEPRECATION")
            val projection = arrayOf(
                MediaStore.Files.FileColumns._ID,
                MediaStore.Files.FileColumns.DISPLAY_NAME,
                MediaStore.MediaColumns.DATA
            )
            var bestMatch: Map<String, String>? = null
            var bestPriority = -1

            context.contentResolver.query(filesUri, projection, selection, selectionArgs, null)?.use { cursor ->
                val idCol = cursor.getColumnIndex(MediaStore.Files.FileColumns._ID)
                val nameCol = cursor.getColumnIndex(MediaStore.Files.FileColumns.DISPLAY_NAME)
                @Suppress("DEPRECATION")
                val dataCol = cursor.getColumnIndex(MediaStore.MediaColumns.DATA)
                if (idCol < 0 || nameCol < 0) return@use

                while (cursor.moveToNext()) {
                    val name = cursor.getString(nameCol) ?: continue
                    val ext = name.substringAfterLast('.', "").lowercase(Locale.ROOT)
                    if (ext !in SUBTITLE_EXTENSIONS) continue

                    val matchScore = subtitleMatchScore(name, rawBase, normBase)
                    if (matchScore <= 0) continue

                    val subPath = if (dataCol >= 0) cursor.getString(dataCol).orEmpty() else ""
                    val subParentNorm = if (subPath.isNotEmpty()) {
                        File(subPath).parent?.replace('\\', '/')?.trimEnd('/')?.lowercase(Locale.ROOT)
                    } else null

                    val sameFolder = targetParentNorm != null && subParentNorm == targetParentNorm
                    // If video parent folder is known, only allow cross-folder fallback on exact stem match
                    if (targetParentNorm != null && !sameFolder && matchScore < 3) {
                        continue
                    }

                    val priority = (if (sameFolder) 100 else 0) + matchScore
                    if (priority > bestPriority) {
                        bestPriority = priority
                        val id = cursor.getLong(idCol)
                        val uri = ContentUris.withAppendedId(MediaStore.Files.getContentUri("external"), id)
                        bestMatch = mapOf("name" to name, "uri" to uri.toString())
                        if (sameFolder && matchScore >= 3) break
                    }
                }
            }
            bestMatch
        }.getOrNull()
    }

    /**
     * Looks up a matching sidecar subtitle inside a SAF DocumentFile directory tree.
     */
    fun findSafSidecarSubtitle(
        parentDirectoryUri: String,
        videoTitleOrFileName: String
    ): Map<String, String>? {
        val rawBase = stripKnownVideoExtension(videoTitleOrFileName).lowercase(Locale.ROOT).trim()
        val normBase = normalizeSubtitleStem(rawBase)
        if (rawBase.length < 2 && normBase.length < 2) return null

        return runCatching {
            val uri = Uri.parse(parentDirectoryUri)
            val dir = DocumentFile.fromTreeUri(context, uri) ?: return@runCatching null
            var bestDoc: DocumentFile? = null
            var bestScore = -1
            for (child in dir.listFiles()) {
                if (!child.isFile) continue
                val name = child.name ?: continue
                val ext = name.substringAfterLast('.', "").lowercase(Locale.ROOT)
                if (ext !in SUBTITLE_EXTENSIONS) continue
                val score = subtitleMatchScore(name, rawBase, normBase)
                if (score > bestScore) {
                    bestScore = score
                    bestDoc = child
                }
            }
            if (bestDoc != null && bestScore > 0) {
                mapOf("name" to (bestDoc.name ?: "subtitle.srt"), "uri" to bestDoc.uri.toString())
            } else {
                null
            }
        }.getOrNull()
    }

    /**
     * Extracts embedded album artwork via [MediaMetadataRetriever] using 2-pass
     * `inSampleSize` decoding (never allocating huge multi-megabyte bitmaps for
     * list thumbnails) and falls back on API 29+ to [ContentResolver.loadThumbnail].
     * Results are cached in a 12 MB native [LruCache] keyed by `(uri, maxDim)`.
     */
    fun getAudioArtwork(uriString: String, albumId: Long = 0L, maxDim: Int = 512): ByteArray? {
        val safeMaxDim = maxDim.coerceIn(96, 1024)
        val isListThumb = safeMaxDim <= 256
        val albumThumbKey = if (albumId > 0L) "album::$albumId::$safeMaxDim" else null
        val cacheKey = if (uriString.isNotBlank()) "$uriString::$safeMaxDim" else (albumThumbKey ?: "album::0::$safeMaxDim")
        audioArtworkCache.get(cacheKey)?.let { cached ->
            return if (cached.isEmpty()) null else cached
        }
        // For compact list thumbnails (<=256px), reuse shared album thumbnail
        // from RAM or Android's pre-indexed MediaStore thumbnail cache first so
        // scrolling large multi-track albums on budget phones avoids spawning
        // slow per-file MediaMetadataRetriever Binder IPC calls.
        if (isListThumb && albumThumbKey != null) {
            audioArtworkCache.get(albumThumbKey)?.let { cachedAlbum ->
                if (cachedAlbum.isNotEmpty()) {
                    audioArtworkCache.put(cacheKey, cachedAlbum)
                    return cachedAlbum
                }
            }
        }

        var bitmap: Bitmap? = null
        var loadedFromAlbumMediaStore = false

        if (isListThumb && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && albumId > 0L) {
            runCatching {
                val albumArtUri = ContentUris.withAppendedId(
                    MediaStore.Audio.Albums.EXTERNAL_CONTENT_URI,
                    albumId
                )
                bitmap = context.contentResolver.loadThumbnail(
                    albumArtUri,
                    Size(safeMaxDim, safeMaxDim),
                    null
                )
                if (bitmap != null) {
                    loadedFromAlbumMediaStore = true
                }
            }
        }

        if (bitmap == null && uriString.isNotBlank()) {
            val retriever = MediaMetadataRetriever()
            try {
                val uri = Uri.parse(uriString)
                if (uri.scheme == "file" && !uri.path.isNullOrBlank()) {
                    retriever.setDataSource(uri.path)
                } else {
                    retriever.setDataSource(context, uri)
                }
                val embedded = retriever.embeddedPicture
                if (embedded != null && embedded.isNotEmpty()) {
                    // Fast-path: if embedded bytes are already a compact JPEG
                    // within safeMaxDim, return directly without Bitmap decode
                    // + JPEG re-encode overhead.
                    if (isCompactJpegWithin(embedded, safeMaxDim)) {
                        audioArtworkCache.put(cacheKey, embedded)
                        return embedded
                    }
                    bitmap = decodeSampledBitmap(embedded, safeMaxDim)
                }
            } catch (_: Throwable) {
                // Fall back to loadThumbnail below
            } finally {
                runCatching { retriever.release() }
            }
        }
        if (bitmap == null && !isListThumb && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && albumId > 0L) {
            runCatching {
                val albumArtUri = ContentUris.withAppendedId(
                    MediaStore.Audio.Albums.EXTERNAL_CONTENT_URI,
                    albumId
                )
                bitmap = context.contentResolver.loadThumbnail(
                    albumArtUri,
                    Size(safeMaxDim, safeMaxDim),
                    null
                )
            }
        }
        val bmp = bitmap
        if (bmp == null) {
            audioArtworkCache.put(cacheKey, NO_ARTWORK_SENTINEL)
            return null
        }
        val scaled = if (bmp.width > safeMaxDim || bmp.height > safeMaxDim) {
            val ratio = minOf(safeMaxDim.toFloat() / bmp.width, safeMaxDim.toFloat() / bmp.height)
            val targetW = (bmp.width * ratio).toInt().coerceAtLeast(1)
            val targetH = (bmp.height * ratio).toInt().coerceAtLeast(1)
            Bitmap.createScaledBitmap(bmp, targetW, targetH, true).also {
                if (it !== bmp) bmp.recycle()
            }
        } else {
            bmp
        }
        val jpegQuality = if (safeMaxDim <= 256) 78 else 85
        val encoded = try {
            ByteArrayOutputStream().use { out ->
                scaled.compress(Bitmap.CompressFormat.JPEG, jpegQuality, out)
                out.toByteArray()
            }
        } catch (_: Throwable) {
            null
        } finally {
            scaled.recycle()
        }
        if (encoded != null && encoded.isNotEmpty()) {
            audioArtworkCache.put(cacheKey, encoded)
            if (loadedFromAlbumMediaStore && albumThumbKey != null) {
                audioArtworkCache.put(albumThumbKey, encoded)
            }
            return encoded
        }
        audioArtworkCache.put(cacheKey, NO_ARTWORK_SENTINEL)
        return null
    }

    private fun isCompactJpegWithin(bytes: ByteArray, maxDim: Int): Boolean {
        if (bytes.size > 64 * 1024 || bytes.size < 4) return false
        // JPEG SOI marker (0xFF 0xD8)
        if ((bytes[0].toInt() and 0xFF) != 0xFF || (bytes[1].toInt() and 0xFF) != 0xD8) {
            return false
        }
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        return bounds.outWidth > 0 &&
            bounds.outHeight > 0 &&
            bounds.outWidth <= maxDim &&
            bounds.outHeight <= maxDim
    }

    private fun decodeSampledBitmap(bytes: ByteArray, maxDim: Int): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        val rawW = bounds.outWidth
        val rawH = bounds.outHeight
        if (rawW <= 0 || rawH <= 0) {
            return BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
        }
        var sampleSize = 1
        while (rawW / (sampleSize * 2) >= maxDim && rawH / (sampleSize * 2) >= maxDim) {
            sampleSize *= 2
        }
        val decodeOpts = BitmapFactory.Options().apply {
            inSampleSize = sampleSize
            inPreferredConfig = Bitmap.Config.RGB_565
        }
        return BitmapFactory.decodeByteArray(bytes, 0, bytes.size, decodeOpts)
    }

    private fun subtitleMatchScore(subFileName: String, rawBase: String, normBase: String): Int {
        val subBase = subFileName.substringBeforeLast('.').lowercase(Locale.ROOT)
        val normSub = normalizeSubtitleStem(subBase)
        return when {
            subBase == rawBase -> 4
            normBase.isNotEmpty() && normSub == normBase -> 3
            subBase.startsWith("$rawBase.") || subBase.startsWith("${rawBase}_") || subBase.startsWith("$rawBase ") -> 2
            normBase.isNotEmpty() && normSub.startsWith("$normBase ") -> 1
            else -> 0
        }
    }

    private fun buildPendingAndTrashSelection(): String? {
        return when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.R ->
                "${MediaStore.MediaColumns.IS_TRASHED} = 0 AND ${MediaStore.MediaColumns.IS_PENDING} = 0"
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q ->
                "${MediaStore.MediaColumns.IS_PENDING} = 0"
            else -> null
        }
    }

    private fun buildVolumeAwareVideoUri(id: Long, volumeName: String): Uri {
        val base = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            volumeName.isNotBlank() &&
            !volumeName.equals(MediaStore.VOLUME_EXTERNAL_PRIMARY, ignoreCase = true) &&
            !volumeName.equals("external", ignoreCase = true)
        ) {
            MediaStore.Video.Media.getContentUri(volumeName)
        } else {
            MediaStore.Video.Media.EXTERNAL_CONTENT_URI
        }
        return ContentUris.withAppendedId(base, id)
    }

    private fun buildVolumeAwareAudioUri(id: Long, volumeName: String): Uri {
        val base = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            volumeName.isNotBlank() &&
            !volumeName.equals(MediaStore.VOLUME_EXTERNAL_PRIMARY, ignoreCase = true) &&
            !volumeName.equals("external", ignoreCase = true)
        ) {
            MediaStore.Audio.Media.getContentUri(volumeName)
        } else {
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        }
        return ContentUris.withAppendedId(base, id)
    }

    private fun buildVolumeAwareFilesUri(id: Long, volumeName: String): Uri {
        val base = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            volumeName.isNotBlank() &&
            !volumeName.equals(MediaStore.VOLUME_EXTERNAL_PRIMARY, ignoreCase = true) &&
            !volumeName.equals("external", ignoreCase = true)
        ) {
            MediaStore.Files.getContentUri(volumeName)
        } else {
            MediaStore.Files.getContentUri("external")
        }
        return ContentUris.withAppendedId(base, id)
    }

    private fun resolveCreatedSec(dateTakenMs: Long, dateAddedSec: Long, dateModifiedSec: Long): Long {
        if (dateTakenMs > 0L) {
            return if (dateTakenMs > 10_000_000_000L) dateTakenMs / 1000L else dateTakenMs
        }
        if (dateAddedSec > 0L) return dateAddedSec
        return dateModifiedSec
    }

    private fun resolveVolumeId(volumeName: String, filePath: String): String {
        if (volumeName.isNotBlank()) return volumeName
        val norm = filePath.replace('\\', '/')
        if (norm.startsWith("/storage/emulated/")) return "external_primary"
        if (norm.startsWith("/storage/")) {
            val seg = norm.removePrefix("/storage/").substringBefore('/')
            if (seg.isNotBlank()) return seg
        }
        return "external_primary"
    }

    private fun deriveFolderIdFromPath(filePath: String, fallback: String): String {
        val parent = File(filePath).parent?.trimEnd('/') ?: return fallback
        return if (parent.isNotEmpty()) parent.lowercase(Locale.ROOT).hashCode().toString() else fallback
    }

    private fun deriveFolderNameFromPath(filePath: String, fallback: String): String {
        return File(filePath).parentFile?.name?.takeIf { it.isNotBlank() } ?: fallback
    }

    private fun stripKnownVideoExtension(raw: String): String {
        val trimmed = raw.trim()
        val lastDot = trimmed.lastIndexOf('.')
        if (lastDot > 0 && lastDot < trimmed.length - 1) {
            val ext = trimmed.substring(lastDot + 1).lowercase(Locale.ROOT)
            if (ext in ALL_VIDEO_EXTENSIONS) {
                return trimmed.substring(0, lastDot)
            }
        }
        return trimmed
    }

    private fun normalizeSubtitleStem(raw: String): String {
        return raw.lowercase(Locale.ROOT)
            .replace(Regex("[._-]+"), " ")
            .replace(Regex("\\s+"), " ")
            .trim()
    }

    private fun cleanDisplayTitle(displayName: String): String {
        val trimmed = displayName.trim()
        val lastDot = trimmed.lastIndexOf('.')
        return if (lastDot > 0 && trimmed.length - lastDot <= 6) {
            trimmed.substring(0, lastDot)
                .replace('.', ' ')
                .replace('_', ' ')
                .replace(Regex("\\s+"), " ")
                .trim()
        } else {
            trimmed.replace('_', ' ').trim()
        }
    }

    companion object {
        private val NO_ARTWORK_SENTINEL = ByteArray(0)
        val ALL_VIDEO_EXTENSIONS = setOf(
            "mp4", "mkv", "avi", "mov", "webm", "flv", "ts", "m2ts",
            "mts", "wmv", "3gp", "3g2", "m4v", "vob", "rmvb", "rm",
            "mpg", "mpeg", "ogv", "asf", "divx", "f4v", "hevc"
        )
        val ALL_AUDIO_EXTENSIONS = setOf(
            "mp3", "m4a", "flac", "wav", "ogg", "aac", "opus",
            "mka", "wma", "ac3", "dts", "aiff", "aif", "alac",
            "ape", "amr", "m4b", "oga", "wv"
        )
        val ALL_MEDIA_EXTENSIONS = ALL_VIDEO_EXTENSIONS + ALL_AUDIO_EXTENSIONS
        val SUBTITLE_EXTENSIONS = setOf("srt", "vtt", "ass", "ssa")

        fun isVideoExtension(ext: String): Boolean = ext.lowercase(Locale.ROOT) in ALL_VIDEO_EXTENSIONS
        fun isAudioExtension(ext: String): Boolean = ext.lowercase(Locale.ROOT) in ALL_AUDIO_EXTENSIONS
        fun isMediaExtension(ext: String): Boolean = ext.lowercase(Locale.ROOT) in ALL_MEDIA_EXTENSIONS

        fun guessVideoMime(displayName: String): String = when (displayName.substringAfterLast('.', "").lowercase(Locale.ROOT)) {
            "mkv" -> "video/x-matroska"
            "webm" -> "video/webm"
            "mov" -> "video/quicktime"
            "avi" -> "video/x-msvideo"
            "flv", "f4v" -> "video/x-flv"
            "ts", "m2ts", "mts" -> "video/mp2t"
            "wmv", "asf" -> "video/x-ms-wmv"
            "3gp" -> "video/3gpp"
            "3g2" -> "video/3gpp2"
            "m4v" -> "video/x-m4v"
            "mpg", "mpeg", "vob" -> "video/mpeg"
            "ogv" -> "video/ogg"
            else -> "video/mp4"
        }

        fun guessAudioMime(displayName: String): String = when (displayName.substringAfterLast('.', "").lowercase(Locale.ROOT)) {
            "mp3" -> "audio/mpeg"
            "m4a", "m4b", "aac" -> "audio/mp4"
            "flac" -> "audio/flac"
            "wav" -> "audio/wav"
            "ogg", "oga", "opus" -> "audio/ogg"
            "mka" -> "audio/x-matroska"
            "wma" -> "audio/x-ms-wma"
            "ac3" -> "audio/ac3"
            "aiff", "aif" -> "audio/aiff"
            "amr" -> "audio/amr"
            else -> "audio/*"
        }

        fun guessMediaMime(displayName: String): String {
            val ext = displayName.substringAfterLast('.', "").lowercase(Locale.ROOT)
            return when {
                ext in ALL_VIDEO_EXTENSIONS -> guessVideoMime(displayName)
                ext in ALL_AUDIO_EXTENSIONS -> guessAudioMime(displayName)
                else -> "application/octet-stream"
            }
        }
    }
}

package com.ohplayer.app

import android.content.ContentUris
import android.content.Context
import android.os.Build
import android.provider.MediaStore
import java.util.Locale

class LocalMediaScanner(private val context: Context) {

    fun scanLocalVideos(): List<Map<String, Any>> {
        val items = mutableListOf<Map<String, Any>>()
        val seenKeys = mutableSetOf<String>()

        // 1. Primary scan via MediaStore.Video.Media
        val collection = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
        } else {
            MediaStore.Video.Media.EXTERNAL_CONTENT_URI
        }
        val projection = arrayOf(
            MediaStore.Video.Media._ID,
            MediaStore.Video.Media.DISPLAY_NAME,
            MediaStore.Video.Media.DURATION,
            MediaStore.Video.Media.SIZE,
            MediaStore.Video.Media.WIDTH,
            MediaStore.Video.Media.HEIGHT,
            MediaStore.Video.Media.MIME_TYPE,
            MediaStore.Video.Media.DATE_ADDED,
            MediaStore.Video.Media.BUCKET_ID,
            MediaStore.Video.Media.BUCKET_DISPLAY_NAME,
            @Suppress("DEPRECATION")
            MediaStore.MediaColumns.DATA
        )
        runCatching {
            context.contentResolver.query(
                collection,
                projection,
                null,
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
                val dateCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media.DATE_ADDED)
                val bucketIdCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media.BUCKET_ID)
                val bucketNameCol = cursor.getColumnIndexOrThrow(MediaStore.Video.Media.BUCKET_DISPLAY_NAME)
                @Suppress("DEPRECATION")
                val dataCol = cursor.getColumnIndex(MediaStore.MediaColumns.DATA)

                while (cursor.moveToNext()) {
                    val id = cursor.getLong(idCol)
                    val displayName = cursor.getString(nameCol) ?: "video_$id.mp4"
                    val sizeBytes = cursor.getLong(sizeCol).coerceAtLeast(0L)
                    val filePath = if (dataCol >= 0) cursor.getString(dataCol).orEmpty() else ""
                    val contentUri = ContentUris.withAppendedId(
                        MediaStore.Video.Media.EXTERNAL_CONTENT_URI,
                        id
                    )
                    seenKeys += "${displayName.lowercase(Locale.ROOT)}_$sizeBytes"
                    items += mapOf(
                        "id" to id,
                        "contentUri" to contentUri.toString(),
                        "filePath" to filePath,
                        "displayName" to displayName,
                        "title" to cleanDisplayTitle(displayName),
                        "folderId" to (cursor.getString(bucketIdCol) ?: "default"),
                        "folderName" to (cursor.getString(bucketNameCol)?.takeIf { it.isNotBlank() } ?: "Videos"),
                        "durationMs" to cursor.getLong(durCol).coerceAtLeast(0L),
                        "sizeBytes" to sizeBytes,
                        "width" to cursor.getInt(widthCol).coerceAtLeast(0),
                        "height" to cursor.getInt(heightCol).coerceAtLeast(0),
                        "mimeType" to (cursor.getString(mimeCol) ?: "video/mp4"),
                        "dateAddedSec" to cursor.getLong(dateCol).coerceAtLeast(0L)
                    )
                }
            }
        }

        // 2. Supplementary scan via MediaStore.Files for exotic formats (.mkv, .flv, .ts, .m2ts, .vob, .rmvb, .wmv, .avi)
        runCatching {
            val filesUri = MediaStore.Files.getContentUri("external")
            val fileProjection = arrayOf(
                MediaStore.Files.FileColumns._ID,
                MediaStore.Files.FileColumns.DISPLAY_NAME,
                MediaStore.Files.FileColumns.SIZE,
                MediaStore.Files.FileColumns.MIME_TYPE,
                MediaStore.Files.FileColumns.DATE_ADDED,
                MediaStore.Files.FileColumns.BUCKET_ID,
                MediaStore.Files.FileColumns.BUCKET_DISPLAY_NAME,
                MediaStore.Video.Media.DURATION,
                MediaStore.Video.Media.WIDTH,
                MediaStore.Video.Media.HEIGHT,
                @Suppress("DEPRECATION")
                MediaStore.MediaColumns.DATA
            )
            val extFilterSql = ALL_VIDEO_EXTENSIONS.joinToString(" OR ") {
                "LOWER(${MediaStore.Files.FileColumns.DISPLAY_NAME}) LIKE ?"
            }
            val selection = "${MediaStore.Files.FileColumns.SIZE} > 0 AND ($extFilterSql)"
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
                val dateCol = cursor.getColumnIndex(MediaStore.Files.FileColumns.DATE_ADDED)
                val bucketIdCol = cursor.getColumnIndex(MediaStore.Files.FileColumns.BUCKET_ID)
                val bucketNameCol = cursor.getColumnIndex(MediaStore.Files.FileColumns.BUCKET_DISPLAY_NAME)
                val durCol = cursor.getColumnIndex(MediaStore.Video.Media.DURATION)
                val widthCol = cursor.getColumnIndex(MediaStore.Video.Media.WIDTH)
                val heightCol = cursor.getColumnIndex(MediaStore.Video.Media.HEIGHT)
                @Suppress("DEPRECATION")
                val dataCol = cursor.getColumnIndex(MediaStore.MediaColumns.DATA)

                while (cursor.moveToNext()) {
                    if (nameCol < 0 || idCol < 0) continue
                    val displayName = cursor.getString(nameCol) ?: continue
                    val ext = displayName.substringAfterLast('.', "").lowercase(Locale.ROOT)
                    if (ext !in ALL_VIDEO_EXTENSIONS) continue
                    val sizeBytes = if (sizeCol >= 0) cursor.getLong(sizeCol).coerceAtLeast(0L) else 0L
                    val dedupeKey = "${displayName.lowercase(Locale.ROOT)}_$sizeBytes"
                    if (!seenKeys.add(dedupeKey)) continue

                    val id = cursor.getLong(idCol)
                    val contentUri = ContentUris.withAppendedId(filesUri, id)
                    val filePath = if (dataCol >= 0) cursor.getString(dataCol).orEmpty() else ""
                    val durationMs = if (durCol >= 0) cursor.getLong(durCol).coerceAtLeast(0L) else 0L
                    val width = if (widthCol >= 0) cursor.getInt(widthCol).coerceAtLeast(0) else 0
                    val height = if (heightCol >= 0) cursor.getInt(heightCol).coerceAtLeast(0) else 0
                    items += mapOf(
                        "id" to id,
                        "contentUri" to contentUri.toString(),
                        "filePath" to filePath,
                        "displayName" to displayName,
                        "title" to cleanDisplayTitle(displayName),
                        "folderId" to (if (bucketIdCol >= 0) cursor.getString(bucketIdCol) ?: "files" else "files"),
                        "folderName" to (if (bucketNameCol >= 0) cursor.getString(bucketNameCol)?.takeIf { it.isNotBlank() } ?: "Videos" else "Videos"),
                        "durationMs" to durationMs,
                        "sizeBytes" to sizeBytes,
                        "width" to width,
                        "height" to height,
                        "mimeType" to (if (mimeCol >= 0) cursor.getString(mimeCol) ?: "video/*" else "video/*"),
                        "dateAddedSec" to (if (dateCol >= 0) cursor.getLong(dateCol).coerceAtLeast(0L) else 0L)
                    )
                }
            }
        }

        return items
    }

    fun scanLocalAudio(): List<Map<String, Any>> {
        val collection = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
        } else {
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        }
        val projection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.DISPLAY_NAME,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.SIZE
        )
        val items = mutableListOf<Map<String, Any>>()
        runCatching {
            context.contentResolver.query(
                collection,
                projection,
                "${MediaStore.Audio.Media.DURATION} > 0",
                null,
                "${MediaStore.Audio.Media.DATE_ADDED} DESC"
            )?.use { cursor ->
                val idCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
                val titleCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
                val nameCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DISPLAY_NAME)
                val artistCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
                val albumCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
                val durCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
                val sizeCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.SIZE)

                while (cursor.moveToNext()) {
                    val id = cursor.getLong(idCol)
                    val displayName = cursor.getString(nameCol) ?: "audio_$id.mp3"
                    val title = cursor.getString(titleCol)?.takeIf { it.isNotBlank() }
                        ?: displayName.substringBeforeLast('.')
                    val artist = cursor.getString(artistCol)
                        ?.takeIf { it != "<unknown>" && it.isNotBlank() }
                        ?: "Unknown Artist"
                    val album = cursor.getString(albumCol)
                        ?.takeIf { it != "<unknown>" && it.isNotBlank() }
                        ?: "Local Audio"
                    val ext = displayName.substringAfterLast('.', "MP3").uppercase(Locale.US).take(5)
                    val contentUri = ContentUris.withAppendedId(
                        MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                        id
                    )
                    items += mapOf(
                        "id" to id,
                        "contentUri" to contentUri.toString(),
                        "title" to title,
                        "artist" to artist,
                        "album" to album,
                        "durationMs" to cursor.getLong(durCol).coerceAtLeast(0L),
                        "sizeBytes" to cursor.getLong(sizeCol).coerceAtLeast(0L),
                        "formatBadge" to ext
                    )
                }
            }
        }
        return items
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

    fun findSidecarSubtitle(videoTitleOrFileName: String): Map<String, String>? {
        val rawBase = stripKnownVideoExtension(videoTitleOrFileName).lowercase(Locale.ROOT).trim()
        val normBase = normalizeSubtitleStem(rawBase)
        if (rawBase.length < 2 && normBase.length < 2) return null
        val extSql = SUBTITLE_EXTENSIONS.joinToString(" OR ") {
            "LOWER(${MediaStore.Files.FileColumns.DISPLAY_NAME}) LIKE ?"
        }
        val selection = "($extSql)"
        val selectionArgs = SUBTITLE_EXTENSIONS.map { "%.$it" }.toTypedArray()
        return runCatching {
            val filesUri = MediaStore.Files.getContentUri("external")
            val projection = arrayOf(
                MediaStore.Files.FileColumns._ID,
                MediaStore.Files.FileColumns.DISPLAY_NAME
            )
            context.contentResolver.query(filesUri, projection, selection, selectionArgs, null)?.use { cursor ->
                val idCol = cursor.getColumnIndex(MediaStore.Files.FileColumns._ID)
                val nameCol = cursor.getColumnIndex(MediaStore.Files.FileColumns.DISPLAY_NAME)
                if (idCol < 0 || nameCol < 0) return@use
                while (cursor.moveToNext()) {
                    val name = cursor.getString(nameCol) ?: continue
                    val ext = name.substringAfterLast('.', "").lowercase(Locale.ROOT)
                    if (ext !in SUBTITLE_EXTENSIONS) continue
                    val subBase = name.substringBeforeLast('.').lowercase(Locale.ROOT)
                    val normSub = normalizeSubtitleStem(subBase)
                    if (subBase == rawBase ||
                        subBase.startsWith("$rawBase.") ||
                        subBase.startsWith("${rawBase}_") ||
                        subBase.startsWith("$rawBase ") ||
                        (normBase.isNotEmpty() && (normSub == normBase || normSub.startsWith("$normBase ")))
                    ) {
                        val id = cursor.getLong(idCol)
                        val uri = ContentUris.withAppendedId(filesUri, id)
                        return@runCatching mapOf("name" to name, "uri" to uri.toString())
                    }
                }
            }
            null
        }.getOrNull()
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
        val ALL_VIDEO_EXTENSIONS = setOf(
            "mp4", "mkv", "avi", "mov", "webm", "flv", "ts", "m2ts",
            "mts", "wmv", "3gp", "3g2", "m4v", "vob", "rmvb", "rm",
            "mpg", "mpeg", "ogv", "asf", "divx", "f4v", "hevc"
        )
        val SUBTITLE_EXTENSIONS = setOf("srt", "vtt", "ass", "ssa")
    }
}

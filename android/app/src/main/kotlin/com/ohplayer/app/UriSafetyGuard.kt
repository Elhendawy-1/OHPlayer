package com.ohplayer.app

import android.content.Context
import android.net.Uri
import java.io.File

/**
 * Shared local-only URI & canonical path safety guard for all Android native
 * media handlers. Enforces OH Player's 100% offline contract and prevents
 * path traversal or access to app-private storage.
 */
object UriSafetyGuard {
    private val ALLOWED_SCHEMES = setOf("content", "file")

    fun isPlayableOrReadableUri(context: Context, rawUri: String?): Boolean {
        val trimmed = rawUri?.trim().orEmpty()
        if (trimmed.isEmpty() || trimmed.any { it.code <= 0x1F || it.code == 0x7F }) {
            return false
        }
        val uri = runCatching { Uri.parse(trimmed) }.getOrNull() ?: return false
        val scheme = uri.scheme?.lowercase() ?: return false
        if (scheme !in ALLOWED_SCHEMES) return false

        if (scheme == "file") {
            val path = uri.path ?: return false
            if (path.isEmpty() || hasTraversalSegment(path)) return false
            return !isInsideAppPrivateDir(context, path)
        }
        return true
    }

    fun isInsideAppPrivateDir(context: Context, rawPath: String): Boolean {
        val targetCanonical = canonicalOrNull(rawPath) ?: return true
        val privateRoots = buildList {
            canonicalOrNull(context.applicationInfo.dataDir)?.let { add(it) }
            runCatching { context.createDeviceProtectedStorageContext().dataDir.absolutePath }
                .getOrNull()
                ?.let { canonicalOrNull(it) }
                ?.let { add(it) }
        }
        return privateRoots.any { root ->
            targetCanonical == root || targetCanonical.startsWith("$root/")
        }
    }

    fun isInsideCacheDir(context: Context, rawPath: String): Boolean {
        val targetCanonical = canonicalOrNull(rawPath) ?: return false
        val cacheRoots = buildList {
            canonicalOrNull(context.cacheDir.absolutePath)?.let { add(it) }
            context.externalCacheDir?.absolutePath?.let { canonicalOrNull(it) }?.let { add(it) }
        }
        return cacheRoots.any { root ->
            targetCanonical.startsWith("$root/")
        }
    }

    fun sanitizeFileName(rawName: String): String {
        val stripped = rawName
            .replace('\\', '/')
            .substringAfterLast('/')
            .replace(Regex("[\\u0000-\\u001F\\u007F]"), "")
            .replace("..", "")
            .trim()
        return stripped
    }

    fun hasTraversalSegment(path: String): Boolean =
        path.replace('\\', '/').split('/').any { it == ".." }

    fun canonicalOrNull(path: String): String? =
        runCatching { File(path).canonicalPath.trimEnd('/') }.getOrNull()
}

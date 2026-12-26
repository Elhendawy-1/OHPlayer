package com.ohplayer.app

import android.content.Context
import android.net.Uri
import android.os.Environment
import java.io.File
import java.util.Locale

/**
 * Shared local-only URI & canonical path safety guard for all Android native
 * media, storage, Recycle Bin, and share handlers. Enforces OH Player's 100%
 * offline media contract, prevents FileProvider loopback / confused-deputy
 * access, and blocks path traversal or access to sensitive app-private storage.
 */
object UriSafetyGuard {
    private val ALLOWED_SCHEMES = setOf("content", "file")
    private val SENSITIVE_PRIVATE_SEGMENTS = setOf(
        "databases",
        "shared_prefs",
        "vault",
        "code_cache",
        "no_backup",
    )

    fun isPlayableOrReadableUri(context: Context, rawUri: String?): Boolean {
        val trimmed = rawUri?.trim().orEmpty()
        if (trimmed.isEmpty() || hasControlChars(trimmed)) {
            return false
        }

        // Bare absolute filesystem path (e.g., /storage/emulated/0/Movies/a.mp4)
        if (trimmed.startsWith("/")) {
            return isSafeExternalFilePath(context, trimmed)
        }

        val uri = runCatching { Uri.parse(trimmed) }.getOrNull() ?: return false
        val scheme = uri.scheme?.lowercase(Locale.ROOT) ?: return false
        if (scheme !in ALLOWED_SCHEMES) return false

        if (scheme == "file") {
            if (hasTraversalSegment(trimmed)) return false
            val path = uri.path ?: return false
            return isSafeExternalFilePath(context, path)
        }

        // content:// — block self-owned FileProvider / package authorities to
        // prevent confused-deputy loopback from untrusted external intents.
        val authority = uri.authority?.lowercase(Locale.ROOT)?.trim().orEmpty()
        if (authority.isEmpty()) return false
        if (isSelfOwnedAuthority(context, authority)) return false
        return true
    }

    fun isSelfOwnedAuthority(context: Context, authority: String?): Boolean {
        val norm = authority?.lowercase(Locale.ROOT)?.trim().orEmpty()
        if (norm.isEmpty()) return false
        val pkg = context.packageName.lowercase(Locale.ROOT)
        return norm == pkg ||
            norm == "$pkg.fileprovider" ||
            norm.startsWith("$pkg.")
    }

    fun isSafeExternalFilePath(context: Context, rawPath: String?): Boolean {
        val trimmed = rawPath?.trim().orEmpty()
        if (trimmed.isEmpty() || hasControlChars(trimmed) || hasTraversalSegment(trimmed)) {
            return false
        }
        return !isInsideAppPrivateDir(context, trimmed)
    }

    fun isInsideAppPrivateDir(context: Context, rawPath: String): Boolean {
        if (rawPath.isBlank() || hasControlChars(rawPath)) return true
        val normalized = rawPath.replace('\\', '/').lowercase(Locale.ROOT)
        if (normalized.startsWith("/data/data/") ||
            normalized.startsWith("/data/user/") ||
            normalized.startsWith("/data/user_de/")
        ) {
            return true
        }
        val targetCanonical = canonicalOrNull(rawPath) ?: return true
        val targetLower = targetCanonical.lowercase(Locale.ROOT)
        if (targetLower.startsWith("/data/data/") ||
            targetLower.startsWith("/data/user/") ||
            targetLower.startsWith("/data/user_de/")
        ) {
            return true
        }
        val privateRoots = buildList {
            canonicalOrNull(context.applicationInfo.dataDir)?.let { add(it) }
            canonicalOrNull(context.filesDir.absolutePath)?.let { add(it) }
            runCatching { context.createDeviceProtectedStorageContext().dataDir.absolutePath }
                .getOrNull()
                ?.let { canonicalOrNull(it) }
                ?.let { add(it) }
        }
        if (privateRoots.any { root ->
                targetCanonical == root || targetCanonical.startsWith("$root/")
            }
        ) {
            return true
        }
        // Reject explicit sensitive subtrees even if referenced under an app dir
        val segments = targetLower.split('/').filter { it.isNotEmpty() }
        val appExternalRoot = context.getExternalFilesDir(null)?.absolutePath?.let { canonicalOrNull(it) }
        if (appExternalRoot != null &&
            (targetCanonical == appExternalRoot || targetCanonical.startsWith("$appExternalRoot/"))
        ) {
            val relSegments = targetCanonical.removePrefix(appExternalRoot)
                .trim('/')
                .lowercase(Locale.ROOT)
                .split('/')
                .filter { it.isNotEmpty() }
            if (relSegments.any { it in SENSITIVE_PRIVATE_SEGMENTS }) {
                return true
            }
        }
        if (segments.size >= 2 && segments.any { it in setOf("databases", "shared_prefs") }) {
            val pkg = context.packageName.lowercase(Locale.ROOT)
            if (segments.contains(pkg)) return true
        }
        return false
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

    fun getRecycleBinRootDir(context: Context): File {
        val base = context.getExternalFilesDir(null) ?: context.filesDir
        return File(base, ".recycle_bin")
    }

    fun isInsideRecycleBinDir(context: Context, rawPath: String): Boolean {
        if (rawPath.isBlank() || hasControlChars(rawPath) || hasTraversalSegment(rawPath)) {
            return false
        }
        val rootCanonical = canonicalOrNull(getRecycleBinRootDir(context).absolutePath) ?: return false
        val targetCanonical = canonicalOrNull(rawPath) ?: return false
        return targetCanonical.startsWith("$rootCanonical/")
    }

    fun getSharedArchivesDir(context: Context): File {
        return File(context.cacheDir, "shared_archives")
    }

    fun isInsideSharedArchivesDir(context: Context, rawPath: String): Boolean {
        if (rawPath.isBlank() || hasControlChars(rawPath) || hasTraversalSegment(rawPath)) {
            return false
        }
        val rootCanonical = canonicalOrNull(getSharedArchivesDir(context).absolutePath) ?: return false
        val targetCanonical = canonicalOrNull(rawPath) ?: return false
        return targetCanonical.startsWith("$rootCanonical/")
    }

    fun isProtectedStorageRoot(path: String): Boolean {
        val canonical = canonicalOrNull(path) ?: return true
        val primary = canonicalOrNull(Environment.getExternalStorageDirectory().absolutePath)
        if (canonical == "/" || canonical == "/storage" || canonical == "/storage/emulated" || canonical == primary) {
            return true
        }
        if (primary != null) {
            val protectedSystem = listOf("Android", "Android/data", "Android/obb", "Movies", "DCIM", "Download", "Music")
            if (protectedSystem.any { canonical.equals("$primary/$it", ignoreCase = true) }) {
                return true
            }
        }
        return false
    }

    fun sanitizeFileName(rawName: String): String {
        val stripped = rawName
            .replace('\\', '/')
            .substringAfterLast('/')
            .replace(Regex("[\\u0000-\\u001F\\u007F]"), "")
            .replace(Regex("[/:*?\"<>|]"), "_")
            .replace("..", "")
            .trim()
        return stripped
    }

    fun sanitizeFolderName(raw: String): String {
        var cleaned = raw
            .replace(Regex("[\\u0000-\\u001F\\u007F]"), "")
            .trim()
            .replace(Regex("[\\\\/:*?\"<>|]"), "_")
            .replace(Regex("\\s+"), " ")
            .trim()
        while (cleaned.startsWith('.')) cleaned = cleaned.drop(1).trim()
        while (cleaned.endsWith('.')) cleaned = cleaned.dropLast(1).trim()
        if (cleaned.length > 64) cleaned = cleaned.take(64).trim()
        while (cleaned.endsWith('.')) cleaned = cleaned.dropLast(1).trim()
        return cleaned
    }

    fun hasControlChars(raw: String): Boolean =
        raw.any { it.code <= 0x1F || it.code == 0x7F }

    fun hasTraversalSegment(path: String): Boolean {
        val normalized = path.replace('\\', '/').lowercase(Locale.ROOT)
        return normalized.split('/').any { it == ".." || it == "%2e%2e" }
    }

    fun canonicalOrNull(path: String): String? =
        runCatching { File(path).canonicalPath.trimEnd('/') }.getOrNull()
}

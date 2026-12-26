package com.ohplayer.app

/**
 * Safe JNI wrapper around `libwhisper_jni.so` (whisper.cpp).
 *
 * Uses a guarded `System.loadLibrary` check so the app never crashes when the
 * native library is absent (e.g., debug builds without NDK/whisper.cpp).
 */
object WhisperLib {
    @Volatile
    private var loaded: Boolean = false

    @Volatile
    var loadError: String? = null
        private set

    init {
        loaded = try {
            System.loadLibrary("whisper_jni")
            true
        } catch (t: UnsatisfiedLinkError) {
            loadError = t.message
            false
        } catch (t: Throwable) {
            loadError = t.message
            false
        }
    }

    /** Returns `true` if `libwhisper_jni.so` loaded successfully. */
    fun isLibraryLoaded(): Boolean = loaded

    /**
     * Loads a GGML Whisper model from [modelPath] and returns a native context
     * pointer (`0L` on failure).
     */
    external fun initContext(modelPath: String): Long

    /** Frees a previously initialized native `whisper_context`. */
    external fun freeContext(contextPtr: Long)

    /**
     * Runs offline transcription on 16kHz mono float32 [audioSamples].
     *
     * Returns an array of segment strings encoded as:
     * `"<startMs>|<endMs>|<text>"`
     */
    external fun transcribeSamples(
        contextPtr: Long,
        audioSamples: FloatArray,
        language: String,
        initialPrompt: String,
        numThreads: Int,
        translate: Boolean = false,
    ): Array<String>

    /** Requests abort of the currently running native transcription call. */
    external fun abortTranscription(contextPtr: Long)
}

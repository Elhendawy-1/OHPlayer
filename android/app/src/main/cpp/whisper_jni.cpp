#include <jni.h>
#include <android/log.h>

#include <atomic>
#include <string>
#include <vector>

#if defined(OH_HAS_WHISPER) && OH_HAS_WHISPER
#include "whisper.h"
#endif

#define LOG_TAG "OHWhisperJNI"
#define LOGI(...) __android_log_print(ANDROID_LOG_INFO, LOG_TAG, __VA_ARGS__)
#define LOGE(...) __android_log_print(ANDROID_LOG_ERROR, LOG_TAG, __VA_ARGS__)

namespace {
std::atomic<bool> g_abort_requested{false};

#if defined(OH_HAS_WHISPER) && OH_HAS_WHISPER
bool abort_callback(void* /*user_data*/) {
    return g_abort_requested.load();
}
#endif
} // namespace

extern "C" {

JNIEXPORT jlong JNICALL
Java_com_ohplayer_app_WhisperLib_initContext(
    JNIEnv* env,
    jobject /*thiz*/,
    jstring modelPath
) {
#if defined(OH_HAS_WHISPER) && OH_HAS_WHISPER
    const char* path = env->GetStringUTFChars(modelPath, nullptr);
    if (!path) return 0;
    struct whisper_context_params cparams = whisper_context_default_params();
    cparams.flash_attn = true;
    struct whisper_context* ctx = whisper_init_from_file_with_params(path, cparams);
    env->ReleaseStringUTFChars(modelPath, path);
    if (!ctx) {
        LOGE("Failed to initialize whisper_context");
        return 0;
    }
    return reinterpret_cast<jlong>(ctx);
#else
    (void)env;
    (void)modelPath;
    LOGI("whisper.cpp not bundled in this build; initContext returning 0");
    return 0;
#endif
}

JNIEXPORT void JNICALL
Java_com_ohplayer_app_WhisperLib_freeContext(
    JNIEnv* /*env*/,
    jobject /*thiz*/,
    jlong contextPtr
) {
#if defined(OH_HAS_WHISPER) && OH_HAS_WHISPER
    auto* ctx = reinterpret_cast<struct whisper_context*>(contextPtr);
    if (ctx) {
        whisper_free(ctx);
    }
#else
    (void)contextPtr;
#endif
}

JNIEXPORT jobjectArray JNICALL
Java_com_ohplayer_app_WhisperLib_transcribeSamples(
    JNIEnv* env,
    jobject /*thiz*/,
    jlong contextPtr,
    jfloatArray audioSamples,
    jstring language,
    jstring initialPrompt,
    jint numThreads,
    jboolean translate
) {
    jclass stringClass = env->FindClass("java/lang/String");
#if defined(OH_HAS_WHISPER) && OH_HAS_WHISPER
    auto* ctx = reinterpret_cast<struct whisper_context*>(contextPtr);
    if (!ctx || !audioSamples) {
        return env->NewObjectArray(0, stringClass, nullptr);
    }

    g_abort_requested.store(false);

    const jsize nSamples = env->GetArrayLength(audioSamples);
    jfloat* samples = env->GetFloatArrayElements(audioSamples, nullptr);
    const char* lang = language ? env->GetStringUTFChars(language, nullptr) : "en";
    const char* prompt = initialPrompt ? env->GetStringUTFChars(initialPrompt, nullptr) : "";

    struct whisper_full_params params = whisper_full_default_params(WHISPER_SAMPLING_GREEDY);
    params.n_threads = numThreads > 0 ? numThreads : 4;
    params.language = lang;
    params.initial_prompt = prompt;
    params.translate = (translate == JNI_TRUE);
    params.greedy.best_of = 1;
    params.temperature = 0.0f;
    params.temperature_inc = 0.4f;
    params.suppress_blank = true;
    params.suppress_nst = true;
    params.no_context = false;
    params.print_progress = false;
    params.print_timestamps = false;
    // Ask Whisper for word boundaries. Kotlin regroups the words into
    // readable cues while retaining offsets for spoken search.
    params.token_timestamps = true;
    params.split_on_word = true;
    params.max_len = 1;
    params.abort_callback = abort_callback;

    // Shrink audio_ctx dynamically for shorter chunks (< 28s) to skip wasted
    // encoder compute on zero-padded tail frames.
    const int modelCtx = whisper_n_audio_ctx(ctx);
    if (nSamples < 16000 * 28 && modelCtx > 128) {
        const int dynamicCtx = static_cast<int>((nSamples / 16000.0) * 50.0) + 64;
        if (dynamicCtx > 64 && dynamicCtx < modelCtx) {
            params.audio_ctx = dynamicCtx;
        }
    }

    const int rc = whisper_full(ctx, params, samples, nSamples);

    env->ReleaseFloatArrayElements(audioSamples, samples, JNI_ABORT);
    if (language) env->ReleaseStringUTFChars(language, lang);
    if (initialPrompt) env->ReleaseStringUTFChars(initialPrompt, prompt);

    if (rc != 0) {
        LOGE("whisper_full returned error %d", rc);
        jclass exClass = env->FindClass("java/lang/IllegalStateException");
        if (exClass) {
            const std::string msg = "Whisper inference failed (code " + std::to_string(rc) + ")";
            env->ThrowNew(exClass, msg.c_str());
        }
        return env->NewObjectArray(0, stringClass, nullptr);
    }

    const int nSegments = whisper_full_n_segments(ctx);
    std::vector<std::string> results;
    results.reserve(nSegments > 0 ? nSegments : 0);

    for (int i = 0; i < nSegments; ++i) {
        const int64_t t0Ms = whisper_full_get_segment_t0(ctx, i) * 10;
        const int64_t t1Ms = whisper_full_get_segment_t1(ctx, i) * 10;
        const char* text = whisper_full_get_segment_text(ctx, i);
        if (text && text[0] != '\0') {
            results.push_back(
                std::to_string(t0Ms) + "|" + std::to_string(t1Ms) + "|" + std::string(text)
            );
        }
    }

    jobjectArray out = env->NewObjectArray(static_cast<jsize>(results.size()), stringClass, nullptr);
    for (size_t i = 0; i < results.size(); ++i) {
        jstring s = env->NewStringUTF(results[i].c_str());
        env->SetObjectArrayElement(out, static_cast<jsize>(i), s);
        env->DeleteLocalRef(s);
    }
    return out;
#else
    (void)contextPtr;
    (void)audioSamples;
    (void)language;
    (void)initialPrompt;
    (void)numThreads;
    return env->NewObjectArray(0, stringClass, nullptr);
#endif
}

JNIEXPORT void JNICALL
Java_com_ohplayer_app_WhisperLib_abortTranscription(
    JNIEnv* /*env*/,
    jobject /*thiz*/,
    jlong /*contextPtr*/
) {
    g_abort_requested.store(true);
}

} // extern "C"

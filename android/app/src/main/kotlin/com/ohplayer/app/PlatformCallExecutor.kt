package com.ohplayer.app

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Manages separate background executors for general I/O vs thumbnail decoding
 * and guarantees every MethodChannel.Result is resolved at most once on the UI
 * thread even when a background task throws or finishes after Activity destroy.
 */
class PlatformCallExecutor(
    private val mainHandler: Handler = Handler(Looper.getMainLooper()),
) {
    val ioExecutor: ExecutorService = Executors.newFixedThreadPool(3)
    val thumbnailExecutor: ExecutorService = Executors.newFixedThreadPool(2)

    fun runAsync(
        result: MethodChannel.Result,
        executor: ExecutorService = ioExecutor,
        block: () -> Any?,
    ) {
        val replied = AtomicBoolean(false)
        fun replySuccess(value: Any?) {
            if (replied.compareAndSet(false, true)) {
                mainHandler.post { runCatching { result.success(value) } }
            }
        }
        fun replyError(code: String, message: String?) {
            if (replied.compareAndSet(false, true)) {
                mainHandler.post { runCatching { result.error(code, message, null) } }
            }
        }

        try {
            executor.execute {
                try {
                    val value = block()
                    replySuccess(value)
                } catch (t: Throwable) {
                    replyError("NATIVE_ERROR", t.message ?: t.javaClass.simpleName)
                }
            }
        } catch (rejected: RejectedExecutionException) {
            replyError("EXECUTOR_SHUTDOWN", rejected.message ?: "Activity destroyed")
        }
    }

    fun shutdown() {
        runCatching { ioExecutor.shutdown() }
        runCatching { thumbnailExecutor.shutdown() }
    }
}

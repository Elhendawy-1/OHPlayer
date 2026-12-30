package com.ohplayer.app

import android.os.Handler
import android.os.Looper
import android.os.Process
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.ThreadFactory
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger

/**
 * Manages separate background-priority executors for general I/O vs thumbnail
 * decoding so native disk and bitmap work never competes with Flutter's 120Hz
 * UI/Raster threads, while guaranteeing every MethodChannel.Result is resolved
 * at most once on the UI thread even when a task throws or finishes after
 * Activity destroy.
 */
class PlatformCallExecutor(
    private val mainHandler: Handler = Handler(Looper.getMainLooper()),
) {
    private fun backgroundThreadFactory(prefix: String): ThreadFactory {
        val counter = AtomicInteger(1)
        return ThreadFactory { runnable ->
            Thread({
                runCatching { Process.setThreadPriority(Process.THREAD_PRIORITY_BACKGROUND) }
                runnable.run()
            }, "$prefix-${counter.getAndIncrement()}").apply {
                isDaemon = true
            }
        }
    }

    val ioExecutor: ExecutorService =
        Executors.newFixedThreadPool(3, backgroundThreadFactory("oh-io"))
    val thumbnailExecutor: ExecutorService =
        Executors.newFixedThreadPool(3, backgroundThreadFactory("oh-thumb"))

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

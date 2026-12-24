package com.ohplayer.app

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException

/**
 * Manages separate background executors for general I/O vs thumbnail decoding
 * and guarantees every MethodChannel.Result is resolved on the UI thread even
 * when a background task throws an unexpected Throwable.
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
        try {
            executor.execute {
                try {
                    val value = block()
                    mainHandler.post { result.success(value) }
                } catch (t: Throwable) {
                    mainHandler.post {
                        result.error(
                            "NATIVE_ERROR",
                            t.message ?: t.javaClass.simpleName,
                            null,
                        )
                    }
                }
            }
        } catch (rejected: RejectedExecutionException) {
            mainHandler.post {
                result.error("EXECUTOR_SHUTDOWN", rejected.message ?: "Activity destroyed", null)
            }
        }
    }

    fun shutdown() {
        runCatching { ioExecutor.shutdown() }
        runCatching { thumbnailExecutor.shutdown() }
    }
}

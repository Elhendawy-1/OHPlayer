package com.ohplayer.app

import android.util.Log
import com.alexmercerind.media_kit_video.MediaKitVideoPlugin
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * media_kit_video 2.0.1 unregisters its channel on detach. If Android destroys
 * the activity before Dart can dispose the player, an ImageReader can still
 * deliver frames to a detached FlutterJNI. Release outstanding producers while
 * the engine is attached, using the same method as a normal Dart disposal.
 */
internal class SessionVideoPlugin : MediaKitVideoPlugin() {
    private val liveOutputs = mutableSetOf<String>()

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        super.onMethodCall(call, result)
        when (call.method) {
            "VideoOutputManager.Create" -> call.argument<String>("handle")?.let(liveOutputs::add)
            "VideoOutputManager.Dispose" -> call.argument<String>("handle")?.let(liveOutputs::remove)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        try {
            for (handle in liveOutputs.toList()) {
                try {
                    super.onMethodCall(
                        MethodCall("VideoOutputManager.Dispose", mapOf("handle" to handle)),
                        releaseResult
                    )
                } catch (error: RuntimeException) {
                    Log.w("OHPlayer", "Video output release failed", error)
                }
            }
        } finally {
            liveOutputs.clear()
            super.onDetachedFromEngine(binding)
        }
    }

    private val releaseResult = object : MethodChannel.Result {
        override fun success(result: Any?) = Unit
        override fun error(code: String, message: String?, details: Any?) {
            Log.w("OHPlayer", "Video output release failed ($code)")
        }
        override fun notImplemented() {
            Log.w("OHPlayer", "Unsupported video output release")
        }
    }
}

package com.aianalyzer.behavioral_tmp

import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.nio.ByteBuffer
import kotlin.math.max
import kotlin.math.roundToInt

class MainActivity : FlutterActivity() {
    private val channelName = "com.aianalyzer.behavioral_tmp/device"
    private var cachedRetrieverPath: String? = null
    private var cachedRetriever: MediaMetadataRetriever? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    override fun onResume() {
        super.onResume()
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setKeepScreenOn" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        runOnUiThread {
                            if (enabled) {
                                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            } else {
                                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            }
                        }
                        result.success(true)
                    }

                    "getVideoFrameRgba" -> {
                        val path = call.argument<String>("path")
                        val timeMs = (call.argument<Number>("timeMs") ?: 0).toLong()
                        val maxDim = (call.argument<Number>("maxDim") ?: 384).toInt()
                        if (path.isNullOrEmpty()) {
                            result.error("INVALID_ARGS", "Missing video path", null)
                            return@setMethodCallHandler
                        }
                        Thread {
                            try {
                                val data = extractVideoFrameRgba(path, timeMs, maxDim)
                                runOnUiThread { result.success(data) }
                            } catch (e: Exception) {
                                runOnUiThread {
                                    result.error("FRAME_ERROR", e.message ?: "Failed to extract frame", null)
                                }
                            }
                        }.start()
                    }

                    "releaseVideoRetriever" -> {
                        releaseRetriever()
                        result.success(true)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    @Synchronized
    private fun getRetriever(path: String): MediaMetadataRetriever {
        if (cachedRetriever != null && cachedRetrieverPath == path) {
            return cachedRetriever!!
        }
        releaseRetriever()
        val r = MediaMetadataRetriever()
        r.setDataSource(path)
        cachedRetriever = r
        cachedRetrieverPath = path
        return r
    }

    @Synchronized
    private fun releaseRetriever() {
        try {
            cachedRetriever?.release()
        } catch (_: Exception) {
        }
        cachedRetriever = null
        cachedRetrieverPath = null
    }

    private fun extractVideoFrameRgba(path: String, timeMs: Long, maxDim: Int): Map<String, Any>? {
        val retriever = getRetriever(path)
        val rawBmp = retriever.getFrameAtTime(timeMs * 1000L, MediaMetadataRetriever.OPTION_CLOSEST)
            ?: retriever.getFrameAtTime(timeMs * 1000L, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
            ?: return null

        val w = rawBmp.width
        val h = rawBmp.height
        val scale = if (max(w, h) > maxDim) maxDim.toFloat() / max(w, h).toFloat() else 1.0f
        val targetW = max(2, ((w * scale).roundToInt() / 2) * 2)
        val targetH = max(2, ((h * scale).roundToInt() / 2) * 2)

        val scaledBmp = if (targetW != w || targetH != h) {
            val s = Bitmap.createScaledBitmap(rawBmp, targetW, targetH, true)
            rawBmp.recycle()
            s
        } else {
            rawBmp
        }

        val argbBmp = if (scaledBmp.config == Bitmap.Config.ARGB_8888) {
            scaledBmp
        } else {
            val c = scaledBmp.copy(Bitmap.Config.ARGB_8888, false)
            scaledBmp.recycle()
            c
        }

        val byteCount = argbBmp.byteCount
        val buffer = ByteBuffer.allocate(byteCount)
        argbBmp.copyPixelsToBuffer(buffer)
        val bytes = buffer.array()
        val outW = argbBmp.width
        val outH = argbBmp.height
        argbBmp.recycle()

        return mapOf(
            "width" to outW,
            "height" to outH,
            "rgba" to bytes
        )
    }

    override fun onDestroy() {
        releaseRetriever()
        super.onDestroy()
    }
}

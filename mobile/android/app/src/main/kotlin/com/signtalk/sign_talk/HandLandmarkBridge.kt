package com.signtalk.sign_talk

import android.content.Context
import android.graphics.Bitmap
import android.os.Handler
import android.os.Looper
import com.google.mediapipe.framework.AndroidAssetUtil
import com.google.mediapipe.framework.AndroidPacketCreator
import com.google.mediapipe.framework.Graph
import com.google.mediapipe.framework.PacketGetter
import com.google.mediapipe.formats.proto.LandmarkProto.NormalizedLandmarkList
import java.util.concurrent.atomic.AtomicReference
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors
import kotlin.math.min
import kotlin.math.round

/** MediaPipe extracts points only. The user's separate FNN classifies them. */
class HandLandmarkBridge(context: Context, messenger: BinaryMessenger) {
    private val appContext = context.applicationContext
    private val channel = MethodChannel(messenger, "sign_talk/landmarks")
    private val executor = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var graph: Graph? = null // Access only on executor.
    private var creator: AndroidPacketCreator? = null
    private val latest = AtomicReference<List<Double>?>(null)
    private var timestamp = 0L

    companion object {
        init { System.loadLibrary("mediapipe_jni") }
    }

    init {
        channel.setMethodCallHandler { call, reply ->
            if (call.method !in setOf("initialize", "extract", "close")) {
                reply.notImplemented()
            } else {
                executor.execute {
                    try {
                        val value: Any? = when (call.method) {
                            "initialize" -> {
                                if (graph == null) initializeGraph()
                                null
                            }
                            "close" -> { closeGraph(); null }
                            else -> extract(call.arguments as Map<*, *>)
                        }
                        main.post { reply.success(value) }
                    } catch (error: Exception) {
                        main.post { reply.error("LANDMARK_ERROR", error.message, null) }
                    }
                }
            }
        }
    }

    private fun initializeGraph() {
        AndroidAssetUtil.initializeNativeAssetManager(appContext)
        val next = Graph()
        try {
            next.loadBinaryGraph(appContext.assets.open("legacy_hands.binarypb").use { it.readBytes() })
            next.addPacketCallback("multi_hand_landmarks") { packet ->
                if (!packet.isEmpty) {
                    val hand = PacketGetter.getProtoVector(packet, NormalizedLandmarkList.parser()).firstOrNull()
                    latest.set(hand?.landmarkList?.flatMap { point ->
                        listOf(round(point.x.toDouble() * 1e6) / 1e6,
                               round(point.y.toDouble() * 1e6) / 1e6)
                    })
                }
            }
            val packets = AndroidPacketCreator(next)
            val side = mapOf(
                "num_hands" to packets.createInt32(1),
                "model_complexity" to packets.createInt32(1),
                "use_prev_landmarks" to packets.createBool(false),
            )
            try {
                next.setInputSidePackets(side)
                next.startRunningGraph()
                next.waitUntilGraphIdle()
            } finally { side.values.forEach { it.release() } }
            creator = packets
            graph = next
        } catch (error: Exception) {
            next.tearDown()
            throw error
        }
    }

    private fun extract(frame: Map<*, *>): List<Double>? {
        val active = checkNotNull(graph) { "Hand detector has not been initialized." }
        val bitmap = squareBitmap(frame)
        try {
            latest.set(null)
            val packet = checkNotNull(creator).createRgbImageFrame(bitmap)
            try { active.addPacketToInputStream("image", packet, ++timestamp) }
            finally { packet.release() }
            // Includes output callbacks; a missing landmark packet means no hand.
            active.waitUntilGraphIdle()
            return latest.get()?.also { values ->
                require(values.size == 42 && values.all { it.isFinite() })
            }
        } finally { bitmap.recycle() }
    }

    private fun closeGraph() {
        val previous = graph
        graph = null
        creator = null
        if (previous != null) {
            try {
                previous.closeAllPacketSources()
                previous.waitUntilGraphDone()
            } finally { previous.tearDown() }
        }
    }

    /** Same upright central square as the visible guide; no hand-relative scaling. */
    private fun squareBitmap(frame: Map<*, *>): Bitmap {
        val width = (frame["width"] as Number).toInt()
        val height = (frame["height"] as Number).toInt()
        val rotation = (frame["rotation"] as Number).toInt()
        val mirror = frame["mirror"] as Boolean
        val format = frame["format"] as String
        val planes = (frame["planes"] as List<*>).map { it as Map<*, *> }
        require(width > 0 && height > 0 && width <= 4096 && height <= 4096)
        require(rotation in setOf(0, 90, 180, 270))
        require((format == "yuv420" && planes.size == 3) ||
            (format in setOf("nv21", "bgra8888") && planes.size == 1))
        val bytes = planes.map { it["bytes"] as ByteArray }
        val rows = planes.map { (it["rowStride"] as Number).toInt() }
        val pixels = planes.map { (it["pixelStride"] as Number).toInt() }
        require(rows.all { it > 0 } && pixels.all { it > 0 })
        fun at(p: Int, offset: Int): Int = bytes[p][offset].toInt() and 255
        val rotated = rotation == 90 || rotation == 270
        val uw = if (rotated) height else width
        val uh = if (rotated) width else height
        val side = min(uw, uh)
        val left = (uw - side) / 2
        val top = (uh - side) / 2
        val output = IntArray(side * side)
        for (y in 0 until side) for (x in 0 until side) {
            val ux = if (mirror) uw - 1 - (left + x) else left + x
            val uy = top + y
            val (sx, sy) = when (rotation) {
                90 -> Pair(uy, height - 1 - ux)
                180 -> Pair(width - 1 - ux, height - 1 - uy)
                270 -> Pair(width - 1 - uy, ux)
                else -> Pair(ux, uy)
            }
            val r: Int; val g: Int; val b: Int
            if (format == "bgra8888") {
                val i = sy * rows[0] + sx * pixels[0]
                b = at(0, i); g = at(0, i + 1); r = at(0, i + 2)
            } else {
                val yy: Int; val u: Double; val v: Double
                if (format == "nv21") {
                    yy = at(0, sy * rows[0] + sx)
                    val uv = rows[0] * height + (sy / 2) * rows[0] + (sx / 2) * 2
                    v = at(0, uv) - 128.0; u = at(0, uv + 1) - 128.0
                } else {
                    yy = at(0, sy * rows[0] + sx * pixels[0])
                    u = at(1, (sy / 2) * rows[1] + (sx / 2) * pixels[1]) - 128.0
                    v = at(2, (sy / 2) * rows[2] + (sx / 2) * pixels[2]) - 128.0
                }
                val l = 1.164383 * (yy - 16)
                r = (l + 1.596027 * v).toInt().coerceIn(0, 255)
                g = (l - 0.391762 * u - 0.812968 * v).toInt().coerceIn(0, 255)
                b = (l + 2.017232 * u).toInt().coerceIn(0, 255)
            }
            output[y * side + x] = (255 shl 24) or (r shl 16) or (g shl 8) or b
        }
        return Bitmap.createBitmap(output, side, side, Bitmap.Config.ARGB_8888)
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        executor.execute { closeGraph() }
        executor.shutdown()
    }
}

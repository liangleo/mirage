package app.mirage.ui

import app.mirage.net.StatsSnapshot
import java.util.Locale

data class StatsValues(
    val transport: String,
    val resolution: String,
    val fps: String,
    val e2e: String,
    val p95: String,
    val bitrate: String,
    val decode: String,
    val rtt: String,
    val dropped: String,
    val codec: String
)

object StatsFormatter {
    fun format(snapshot: StatsSnapshot, transportName: String, width: Int, height: Int): StatsValues {
        val ready = snapshot.hasVideoSample
        return StatsValues(
            transport = transportName.ifBlank { "连接中" },
            resolution = if (width > 0 && height > 0) "$width×$height" else "--",
            fps = if (ready) snapshot.fps.toString() else "--",
            e2e = if (snapshot.e2eMs >= 0) snapshot.e2eMs.toString() else "--",
            p95 = if (snapshot.e2eP95Ms >= 0) snapshot.e2eP95Ms.toString() else "--",
            bitrate = if (ready) String.format(Locale.US, "%.1f", snapshot.bitrateMbps) else "--",
            decode = if (snapshot.hasDecodeSample) String.format(Locale.US, "%.1f", snapshot.decodeMs.toDouble()) else "--",
            rtt = if (snapshot.rttMs >= 0) snapshot.rttMs.toString() else "--",
            dropped = if (ready) snapshot.dropped.toString() else "--",
            codec = when (snapshot.codec) {
                "HW" -> "硬件解码 · HW"
                "SW" -> "软件解码 · SW"
                else -> snapshot.codec.ifBlank { "等待有效样本" }
            }
        )
    }
}

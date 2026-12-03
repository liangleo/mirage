package app.mirage.ui

import app.mirage.net.StatsSnapshot
import app.mirage.net.StreamStats
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class StatsFormatterTest {
    private fun snapshot(
        e2e: Long = 11,
        p95: Long = -1,
        rtt: Long = 20,
        decode: Long = 11,
        codec: String = "HW"
    ) = StatsSnapshot(
        fps = 59,
        decodeMs = decode,
        bitrateMbps = 6.7,
        dropped = 0,
        e2eMs = e2e,
        rttMs = rtt,
        codec = codec,
        e2eP95Ms = p95,
        hasVideoSample = true,
        hasDecodeSample = true
    )

    @Test
    fun formatsSampleValuesWithoutEmbeddingLabelsOrUnits() {
        val values = StatsFormatter.format(snapshot(p95 = 248), "Wi-Fi UDP", 2880, 1920)
        assertEquals("59", values.fps)
        assertEquals("6.7", values.bitrate)
        assertEquals("11.0", values.decode)
        assertEquals("11", values.e2e)
        assertEquals("20", values.rtt)
        assertEquals("248", values.p95)
        assertEquals("0", values.dropped)
        assertEquals("硬件解码 · HW", values.codec)
    }

    @Test
    fun showsDashesWithoutLatencySamples() {
        val values = StatsFormatter.format(snapshot(e2e = -1, rtt = -1), "Wi-Fi", 0, 0)
        assertEquals("--", values.e2e)
        assertEquals("--", values.rtt)
        assertEquals("--", values.p95)
        assertEquals("--", values.resolution)
    }

    @Test
    fun keepsTransportSeparateFromNegotiatedResolution() {
        val values = StatsFormatter.format(snapshot(), "Wi-Fi UDP", 2880, 1920)
        assertEquals("Wi-Fi UDP", values.transport)
        assertEquals("2880×1920", values.resolution)
    }

    @Test
    fun doesNotShowZeroMetricsBeforeVideoIsAvailable() {
        val values = StatsFormatter.format(StatsSnapshot(), "", 0, 0)
        assertEquals("连接中", values.transport)
        assertEquals("--", values.fps)
        assertEquals("--", values.bitrate)
        assertEquals("--", values.decode)
        assertEquals("--", values.dropped)
        assertEquals("等待有效样本", values.codec)
    }

    @Test
    fun preservesMeasuredZerosAfterAnIntervalWithoutVideo() {
        val stats = StreamStats()
        stats.setCodecLabel("SW")
        stats.onVideo(1000, 1000)
        stats.setDecodeMs(0)
        stats.setE2eMs(0)
        stats.setRttMs(0)
        stats.snapshot(1500)
        val values = StatsFormatter.format(stats.snapshot(2000), "USB", 1280, 800)
        assertEquals("0", values.fps)
        assertEquals("0.0", values.bitrate)
        assertEquals("0.0", values.decode)
        assertEquals("0", values.dropped)
        assertEquals("0", values.e2e)
        assertEquals("0", values.p95)
        assertEquals("0", values.rtt)
        assertEquals("软件解码 · SW", values.codec)
    }

    @Test
    fun decoderConfigurationDoesNotCountAsVideoSamples() {
        val stats = StreamStats()
        stats.setCodecLabel("HW")
        val values = StatsFormatter.format(stats.snapshot(1000), "TCP", 1280, 800)
        assertEquals("--", values.fps)
        assertEquals("--", values.bitrate)
        assertEquals("--", values.decode)
    }

    @Test
    fun receivingVideoDoesNotCountAsADecodeMeasurement() {
        val stats = StreamStats()
        stats.setCodecLabel("HW")
        stats.onVideo(1000, 1000)
        val values = StatsFormatter.format(stats.snapshot(1500), "TCP", 1280, 800)
        assertEquals("2", values.fps)
        assertEquals("--", values.decode)
    }

    @Test
    fun volumeAndBackAreNotConsumed() {
        assertFalse(KeyFilter.shouldHandle(android.view.KeyEvent.KEYCODE_BACK))
        assertFalse(KeyFilter.shouldHandle(android.view.KeyEvent.KEYCODE_VOLUME_UP))
        assertFalse(KeyFilter.shouldHandle(android.view.KeyEvent.KEYCODE_VOLUME_DOWN))
        assertFalse(KeyFilter.shouldHandle(android.view.KeyEvent.KEYCODE_VOLUME_MUTE))
    }

    @Test
    fun navigationKeysAreConsumedWhenKeyboardEnabled() {
        assertTrue(KeyFilter.shouldHandle(android.view.KeyEvent.KEYCODE_DPAD_UP))
        assertTrue(KeyFilter.shouldHandle(android.view.KeyEvent.KEYCODE_MOVE_HOME))
        assertTrue(KeyFilter.shouldHandle(android.view.KeyEvent.KEYCODE_A))
    }
}
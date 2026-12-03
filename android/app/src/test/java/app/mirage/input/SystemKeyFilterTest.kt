package app.mirage.input

import android.view.KeyEvent
import app.mirage.ui.KeyFilter
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SystemKeyFilterTest {
    @Test
    fun systemNavigationStaysOnTheDevice() {
        listOf(KeyEvent.KEYCODE_BACK, KeyEvent.KEYCODE_HOME, KeyEvent.KEYCODE_APP_SWITCH).forEach {
            assertFalse("System key $it must not be forwarded", KeyFilter.shouldHandle(it))
        }
    }

    @Test
    fun keyboardNavigationAndTypingRemainAvailable() {
        listOf(KeyEvent.KEYCODE_MOVE_HOME, KeyEvent.KEYCODE_MOVE_END, KeyEvent.KEYCODE_DPAD_LEFT,
            KeyEvent.KEYCODE_A, KeyEvent.KEYCODE_ENTER).forEach {
            assertTrue("Keyboard key $it must remain available", KeyFilter.shouldHandle(it))
        }
    }
}

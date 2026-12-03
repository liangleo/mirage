package app.mirage.ui

import android.view.Surface
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Refresh
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import app.mirage.input.TouchFrame
import app.mirage.net.StreamStats
import app.mirage.session.DockIntent
import app.mirage.session.DockState
import app.mirage.session.SessionUiState

@Composable
fun StreamScreen(
    ui: SessionUiState,
    stats: StreamStats,
    dock: DockState,
    onDockIntent: (DockIntent) -> Unit,
    onRetryNow: () -> Unit,
    onEndStream: () -> Unit,
    onInputFrame: (TouchFrame) -> Unit,
    onSurfaceReady: (AspectSurfaceView, Surface) -> Unit,
    onSurfaceDestroyed: () -> Unit
) {
    val context = LocalContext.current
    LaunchedEffect(ui.inputReason) {
        ui.inputReason?.let { Toasts.show(context, it) }
    }

    Box(modifier = Modifier.fillMaxSize().background(MirageColors.Black)) {
        VideoView(
            onSurfaceReady = onSurfaceReady,
            onSurfaceDestroyed = onSurfaceDestroyed,
            inputEnabled = ui.connected && ui.inputAllowed && ui.inputOn && ui.overlay == null,
            onInputFrame = onInputFrame
        )

        if (ui.debugOn && ui.overlay == null) {
            Box(
                modifier = Modifier
                    .align(Alignment.TopStart)
                    .windowInsetsPadding(WindowInsets.safeDrawing)
                    .padding(MirageDimens.medium)
            ) {
                StatsOverlay(
                    stats = stats,
                    transportName = ui.transportName.ifBlank { ui.transportInfo }.ifBlank { MirageStrings.DISCONNECTED },
                    videoWidth = ui.videoWidth,
                    videoHeight = ui.videoHeight
                )
            }
        }

        if (ui.overlay == null) {
            ControlDock(
                dock = dock,
                debugOn = ui.debugOn,
                inputOn = ui.inputOn,
                keyboardOn = ui.keyboardVisible,
                modifier = Modifier.align(Alignment.BottomEnd),
                onIntent = onDockIntent
            )
        }

        ui.overlay?.let { overlay ->
            Box(
                modifier = Modifier.fillMaxSize().background(Color(0xC9F1F1F1))
                    .windowInsetsPadding(WindowInsets.safeDrawing).padding(24.dp),
                contentAlignment = Alignment.Center
            ) {
                Column(
                    modifier = Modifier.widthIn(max = 360.dp).fillMaxWidth()
                        .verticalScroll(rememberScrollState()),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(12.dp)
                ) {
                    Icon(Icons.Outlined.Refresh, null, Modifier.size(28.dp), tint = MirageColors.LightText)
                    Text("连接已中断", color = MirageColors.LightText,
                        fontSize = 22.sp, lineHeight = 28.sp, fontWeight = FontWeight.SemiBold)
                    Text(overlay.message, color = MirageColors.LightText,
                        fontSize = 13.sp, lineHeight = 20.sp, textAlign = TextAlign.Center)
                    Text("剩余重连时间 ${overlay.remainSec}s", color = MirageColors.Status,
                        fontSize = 11.sp, lineHeight = 16.sp, textAlign = TextAlign.Center)
                    OutlinedButton(
                        onClick = onRetryNow,
                        enabled = overlay.canRetry,
                        modifier = Modifier.widthIn(min = 120.dp).heightIn(min = 48.dp),
                        shape = RoundedCornerShape(10.dp),
                        border = BorderStroke(1.dp, MirageColors.FieldBorder),
                        colors = ButtonDefaults.outlinedButtonColors(
                            containerColor = MirageColors.White, contentColor = MirageColors.LightText,
                            disabledContainerColor = MirageColors.Paper, disabledContentColor = MirageColors.Caption)
                    ) {
                        Text(if (overlay.canRetry) "立即重连" else "重连中…", fontSize = 14.sp,
                            fontWeight = FontWeight.SemiBold)
                    }
                    TextButton(onClick = onEndStream, modifier = Modifier.heightIn(min = 48.dp),
                        colors = ButtonDefaults.textButtonColors(contentColor = MirageColors.LightText)) {
                        Text("结束投屏", fontSize = 14.sp, fontWeight = FontWeight.Medium)
                    }
                }
            }
        }
    }
}

package app.mirage.ui

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import app.mirage.session.DockIntent
import app.mirage.session.DockState
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay

@Composable
fun ControlDock(
    dock: DockState,
    debugOn: Boolean,
    inputOn: Boolean,
    keyboardOn: Boolean,
    modifier: Modifier = Modifier,
    onIntent: (DockIntent) -> Unit
) {
    var quiet by remember { mutableStateOf(false) }
    LaunchedEffect(dock.open) {
        quiet = false
        if (!dock.open) {
            delay(3_000)
            quiet = true
        }
    }
    Row(
        modifier = modifier.windowInsetsPadding(WindowInsets.navigationBars)
            .padding(end = MirageDimens.dockEnd, bottom = MirageDimens.dockBottom),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(MirageDimens.toolSpacing)
    ) {
        if (dock.open) {
            ToolButton(DockAction.INPUT, inputOn, "触控输入") { onIntent(DockIntent.ToggleInput) }
            ToolButton(DockAction.KEYBOARD, keyboardOn, "键盘") { onIntent(DockIntent.ToggleKeyboard) }
            ToolButton(DockAction.DEBUG, debugOn, "调试信息") { onIntent(DockIntent.ToggleDebug) }
            ToolButton(DockAction.DISCONNECT, dock.disconnectArmed, "断开连接", toggle = false) {
                onIntent(DockIntent.RequestDisconnect(System.currentTimeMillis()))
            }
        }
        ToolButton(if (dock.open) DockAction.CLOSE else DockAction.SETTINGS, dock.open,
            if (dock.open) "收起工具" else "展开工具", toggle = false,
            quiet = quiet && !dock.open) { onIntent(DockIntent.ToggleOpen) }
    }
}

@Composable
private fun ToolButton(
    action: DockAction,
    active: Boolean,
    description: String,
    toggle: Boolean = true,
    quiet: Boolean = false,
    onClick: () -> Unit
) {
    val plateOpacity by animateFloatAsState(if (quiet) 0f else 1f, tween(200), label = "toolPlate")
    val iconOpacity by animateFloatAsState(if (quiet) 0.55f else 1f, tween(200), label = "toolIcon")
    IconButton(
        onClick = onClick,
        modifier = Modifier.size(MirageDimens.toolTarget).semantics {
            if (toggle) {
                role = Role.Switch
                stateDescription = if (active) "已开启" else "已关闭"
            }
        }
    ) {
        Box(
            modifier = Modifier.size(MirageDimens.toolButton),
            contentAlignment = Alignment.Center
        ) {
            if (plateOpacity > 0f) {
                Box(Modifier.matchParentSize().graphicsLayer { alpha = plateOpacity }
                    .silverGlass(active, MirageDimens.toolRadius, translucent = true))
            }
            if (quiet) {
                Icon(
                    painter = painterResource(iconRes(action, DockVisualState.NORMAL)),
                    contentDescription = null,
                    tint = Color.Black.copy(alpha = 0.8f),
                    modifier = Modifier.size(22.dp).graphicsLayer { alpha = iconOpacity }
                )
            }
            Icon(
                painter = painterResource(iconRes(action, DockVisualState.NORMAL)),
                contentDescription = description,
                tint = if (quiet) MirageColors.White else if (!active) MirageColors.LightText else when (action) {
                    DockAction.INPUT, DockAction.KEYBOARD -> MirageColors.ToolActive
                    DockAction.DEBUG -> MirageColors.ToolDebug
                    DockAction.DISCONNECT -> MirageColors.ToolDanger
                    else -> MirageColors.White
                },
                modifier = Modifier.size(MirageDimens.iconSize).graphicsLayer { alpha = iconOpacity }
            )
        }
    }
}

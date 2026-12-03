package app.mirage.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

object MirageColors {
    val Blue = Color(0xFF37373B)
    val Gray = Color(0xFF37373B)
    val Dark = Color(0xFF343438)
    val Status = Color(0xFF5B5B60)
    val Caption = Color(0xFF606066)
    val FieldBorder = Color(0xFFCACACF)
    val OverlayLabel = Color(0xFF49494F)
    val OverlayValue = Color(0xFF333339)
    val OverlayBackground = Color(0xE6F6F6F8)
    val WaitingBackground = Color(0xE8F3F3F5)
    val White = Color.White
    val Black = Color.Black
    val LightText = Color(0xFF232327)
    val LightBorder = Color(0xFFCCCCD1)
    val LightPlaceholder = Color(0xFF68686E)
    val LightStatus = Status
    val Silver = Color(0xFFE4E4E8)
    val Paper = Color(0xFFF7F7F7)
    val Divider = Color(0x14000000)
    val Glass = Color(0xD9FFFFFF)
    val GlassEdge = Color(0xEEFFFFFF)
    val SelectedEdge = Color(0xFF77777D)
    val MutedFill = Color(0xFFE6E6E9)
    val GlassStops = listOf(Color(0xF5FFFFFF), Color(0xE6F5F5F5))
    val ActiveStops = listOf(Color(0xE6242E3D), Color(0xE6141A24))
    val ToolActive = Color(0xFF38BDF8)
    val ToolDebug = Color(0xFFFBBF24)
    val ToolDanger = Color(0xFFF87171)
    val PrimaryStops = listOf(Color(0xFF666666), Color(0xFF474747))
    val InputOutline = Color(0xFF909090)
    const val dialogDim = 0.28f
}

object MirageDimens {
    val toolButton = 36.dp
    val toolTarget = 48.dp
    val iconSize = 20.dp
    val toolSpacing = 0.dp
    val toolRadius = 10.dp
    val hairline = 1.dp
    val shadow = 3.dp
    val dockBottom = 12.dp
    val dockEnd = 8.dp
    val overlayWidth = 420.dp
    val overlayRadius = 12.dp
    val overlayPaddingH = 12.dp
    val overlayPaddingV = 9.dp
    val screenPadding = 20.dp
    val compactPadding = 20.dp
    val rowSpacing = 16.dp
    val tight = 4.dp
    val small = 8.dp
    val medium = 12.dp
    val section = 20.dp
    val paneGap = 32.dp
    val sheetRadius = 24.dp
    val cardRadius = 16.dp
    val actionHeight = 52.dp
    val progressSize = 48.dp
    val hostHeight = 72.dp
    val logo = 32.dp
    val headerLogo = 25.dp
    val modeRadius = 4.dp
    val modeGap = 2.dp
    val hostIcon = 34.dp
    val glassInset = 9.dp
    val titleBottom = 6.dp
    val paragraphBottom = 17.dp
    val labelBottom = 7.dp
    val headerHeight = 42.dp
    val pageWidth = 820.dp
    val dialogWidth = 440.dp
    val wideDialogWidth = 640.dp
    val portFieldWidth = 88.dp
    val compactHeight = 500.dp
    val twoPaneWidth = 600.dp
    val zero = 0.dp
}

object MirageText {
    val title = 31.sp
    val titleLine = 39.sp
    val titleTracking = (-1).sp
    val brand = 18.sp
    val dialogTitle = 22.sp
    val dialogTitleLine = 28.sp
    val body = 13.sp
    val bodyLine = 20.sp
    val labelLine = 17.sp
    val deviceLine = 19.sp
    val detailLine = 15.sp
    val device = 14.sp
    val detail = 11.sp
    val status = 16.sp
    val mode = 13.sp
    val caption = 12.sp
    val overlayLine = 12.sp
    val overlayCaption = 11.sp
    val waiting = 18.sp
    val waitingCountdown = 14.sp
}

fun Modifier.silverGlass(
    active: Boolean = false,
    radius: androidx.compose.ui.unit.Dp = MirageDimens.cardRadius,
    translucent: Boolean = false
): Modifier {
    val shape = RoundedCornerShape(radius)
    val fill = if (active) Modifier.background(Brush.linearGradient(MirageColors.ActiveStops), shape)
    else Modifier.background(if (translucent) MirageColors.Glass else MirageColors.White, shape)
    return shadow(MirageDimens.shadow, shape, clip = false)
        .then(fill)
        .border(MirageDimens.hairline, if (active) MirageColors.SelectedEdge else MirageColors.GlassEdge, shape)
}

@Composable
fun MirageTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = lightColorScheme(
            primary = MirageColors.Dark,
            onPrimary = MirageColors.White,
            primaryContainer = MirageColors.MutedFill,
            onPrimaryContainer = MirageColors.LightText,
            secondary = MirageColors.Status,
            background = MirageColors.Paper,
            onBackground = MirageColors.LightText,
            surface = MirageColors.Paper,
            surfaceTint = Color.Transparent,
            surfaceContainerLowest = MirageColors.White,
            surfaceContainerLow = MirageColors.Paper,
            surfaceContainer = Color(0xFFF0F0F0),
            surfaceContainerHigh = Color(0xFFEDEDED),
            surfaceContainerHighest = Color(0xFFE6E6E6),
            onSurface = MirageColors.LightText,
            onSurfaceVariant = MirageColors.Status,
            outline = MirageColors.FieldBorder,
            outlineVariant = MirageColors.Divider
        ),
        content = content
    )
}

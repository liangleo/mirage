package app.mirage.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.KeyboardArrowDown
import androidx.compose.material.icons.outlined.KeyboardArrowUp
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import app.mirage.net.StatsSnapshot
import app.mirage.net.StreamStats
import kotlinx.coroutines.delay

@Composable
fun StatsOverlay(stats: StreamStats, transportName: String, videoWidth: Int, videoHeight: Int) {
    var snapshot by remember { mutableStateOf(StatsSnapshot()) }
    var expanded by rememberSaveable { mutableStateOf(false) }
    LaunchedEffect(stats) {
        while (true) {
            snapshot = stats.snapshot()
            delay(500)
        }
    }
    val values = StatsFormatter.format(snapshot, transportName, videoWidth, videoHeight)
    val shape = RoundedCornerShape(15.dp)
    Column(
        Modifier.widthIn(max = 264.dp).fillMaxWidth()
            .background(Brush.linearGradient(listOf(Color(0xADFFFFFF), Color(0x99F7F7F7))), shape)
            .border(1.dp, Color(0xDFFFFFFF), shape)
            .padding(start = 12.dp, end = 12.dp, bottom = 10.dp)
    ) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Text(values.transport, Modifier.weight(1f), color = MirageColors.LightText,
                fontSize = 11.sp, lineHeight = 16.sp, fontWeight = FontWeight.SemiBold, maxLines = 1,
                overflow = TextOverflow.Ellipsis)
            Text(values.resolution, fontSize = 10.sp, lineHeight = 14.sp, color = MirageColors.LightText)
            IconButton(onClick = { expanded = !expanded }, modifier = Modifier.size(48.dp)) {
                Icon(if (expanded) Icons.Outlined.KeyboardArrowUp else Icons.Outlined.KeyboardArrowDown,
                    if (expanded) "收起调试详情" else "展开调试详情",
                    Modifier.size(18.dp), tint = MirageColors.LightText)
            }
        }
        Row(Modifier.fillMaxWidth().padding(bottom = 8.dp), horizontalArrangement = Arrangement.spacedBy(16.dp)) {
            Column(Modifier.weight(1f)) { HeadlineStat("帧率", values.fps, "fps") }
            Spacer(Modifier.width(1.dp).height(42.dp).background(MirageColors.Divider))
            Column(Modifier.weight(1f)) { HeadlineStat("端到端延迟", values.e2e, "ms") }
        }
        HorizontalDivider(color = MirageColors.Divider)
        if (expanded) {
            Column(Modifier.padding(top = 9.dp, bottom = 6.dp), verticalArrangement = Arrangement.spacedBy(9.dp)) {
                Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                    DetailStat("码率", values.bitrate, "Mbps", Modifier.weight(1f))
                    DetailStat("解码", values.decode, "ms", Modifier.weight(1f))
                }
                Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                    DetailStat("往返", values.rtt, "ms", Modifier.weight(1f))
                    DetailStat("丢帧", values.dropped, "帧", Modifier.weight(1f))
                }
            }
        }
        Row(Modifier.fillMaxWidth().padding(top = 7.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Text(values.codec, Modifier.weight(1f), fontSize = 10.sp, lineHeight = 14.sp, color = MirageColors.LightText,
                maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text("p95 ${values.p95}${if (values.p95 == "--") "" else " ms"}",
                fontSize = 10.sp, lineHeight = 14.sp, color = MirageColors.LightText)
        }
    }
}

@Composable
private fun HeadlineStat(label: String, value: String, unit: String) {
    Text(label, color = MirageColors.LightText, fontSize = 10.sp, lineHeight = 14.sp)
    Row(verticalAlignment = Alignment.Bottom) {
        Text(value, Modifier.alignByBaseline(), color = MirageColors.LightText,
            fontSize = 26.sp, lineHeight = 30.sp, fontWeight = FontWeight.SemiBold)
        if (value != "--") {
            Text(unit, Modifier.alignByBaseline().padding(start = 4.dp),
                color = MirageColors.LightText, fontSize = 11.sp, lineHeight = 14.sp)
        }
    }
}

@Composable
private fun DetailStat(label: String, value: String, unit: String, modifier: Modifier) {
    Row(modifier, verticalAlignment = Alignment.CenterVertically) {
        Text(label, Modifier.weight(1f), color = MirageColors.LightText, fontSize = 10.sp, lineHeight = 14.sp)
        Text("$value${if (value == "--") "" else " $unit"}", color = MirageColors.LightText,
            fontSize = 12.sp, lineHeight = 16.sp, fontWeight = FontWeight.Medium)
    }
}

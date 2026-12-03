package app.mirage.ui

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.height
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.ArrowForward
import androidx.compose.material.icons.automirrored.outlined.KeyboardArrowRight
import androidx.compose.material.icons.outlined.Check
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material.icons.outlined.Settings
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.compose.ui.window.DialogWindowProvider
import androidx.compose.ui.platform.LocalView
import androidx.compose.runtime.SideEffect
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ListItem
import androidx.compose.material3.ListItemDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import app.mirage.R
import app.mirage.net.MdnsDiscovery
import app.mirage.net.TransportMode
import app.mirage.session.ConnectFields
import app.mirage.session.ConnectForm
import app.mirage.session.ConnectValidation
import app.mirage.session.SessionUiState
import com.journeyapps.barcodescanner.ScanContract
import com.journeyapps.barcodescanner.ScanOptions

@Composable
fun ConnectScreen(
    ui: SessionUiState,
    onMode: (TransportMode) -> Unit,
    onConnect: (ConnectFields) -> Unit,
    onDisconnect: () -> Unit
) {
    val context = LocalContext.current
    var host by rememberSaveable { mutableStateOf(ui.savedHost) }
    var port by rememberSaveable {
        mutableStateOf((ui.savedPort.takeIf { it > 0 } ?: ConnectForm.defaultPort(ui.transportMode)).toString())
    }
    var fingerprint by rememberSaveable { mutableStateOf(ui.savedFingerprint) }
    var hostName by rememberSaveable { mutableStateOf("") }
    var pairLink by rememberSaveable { mutableStateOf("") }
    var message by rememberSaveable { mutableStateOf<String?>(null) }
    var manual by rememberSaveable { mutableStateOf(false) }
    var draftHost by rememberSaveable { mutableStateOf("") }
    var draftPort by rememberSaveable { mutableStateOf("") }
    var draftPairLink by rememberSaveable { mutableStateOf("") }
    LaunchedEffect(manual) {
        if (manual) {
            draftHost = host
            draftPort = port
            draftPairLink = pairLink
        }
    }
    var discovering by remember { mutableStateOf(false) }
    val discovery = remember { MdnsDiscovery(context) }
    DisposableEffect(discovery) { onDispose { discovery.stop() } }

    fun applyPairing(link: String): Boolean {
        val fields = ConnectForm.fromPairing(link)
        if (fields == null) {
            message = "配对链接无效，请从 Mac 复制完整链接"
            return false
        }
        host = fields.host
        port = fields.port.toString()
        fingerprint = fields.fingerprintHex
        hostName = app.mirage.net.PairingPayload.parse(link)?.name.orEmpty()
        message = "已配对 $host"
        return true
    }

    fun discover() {
        if (discovering) return
        discovering = true
        message = "正在发现 Mac…"
        discovery.start(
            onFound = { foundHost, foundPort, attributes ->
                discovering = false
                discovery.stop()
                host = foundHost
                port = foundPort.toString()
                val name = attributes["name"] ?: foundHost
                hostName = name
                if (attributes["fp"] == fingerprint && fingerprint.isNotBlank()) {
                    message = "已选择 $name"
                } else {
                    message = "已发现 $name，请扫码确认指纹"
                }
            },
            onError = { reason -> discovering = false; message = reason }
        )
    }

    val scanner = rememberLauncherForActivityResult(ScanContract()) { result ->
        result.contents?.let { applyPairing(it) }
    }
    fun connect() {
        when (val result = ConnectForm.validate(host, port, fingerprint, ui.transportMode)) {
            is ConnectValidation.Invalid -> { message = result.message; manual = true }
            is ConnectValidation.Valid -> { message = null; onConnect(result.fields) }
        }
    }
    fun pickMode(mode: TransportMode) {
        onMode(mode)
        if (mode == TransportMode.TCP) {
            host = "127.0.0.1"
            port = "7777"
        } else if (mode == TransportMode.WIFI || mode == TransportMode.AUTO) {
            if (host == "127.0.0.1") host = ui.savedHost.takeUnless { it == "127.0.0.1" }.orEmpty()
            if (port.toIntOrNull() == null || port == "7777") port = "7778"
        }
    }

    BoxWithConstraints(
        modifier = Modifier.fillMaxSize()
            .background(MirageColors.Paper)
            .windowInsetsPadding(WindowInsets.safeDrawing)
    ) {
        val compact = maxHeight < MirageDimens.compactHeight
        val twoPane = maxWidth >= MirageDimens.twoPaneWidth || maxWidth > maxHeight
        val padding = if (compact) MirageDimens.compactPadding else MirageDimens.screenPadding
        Column(
            modifier = Modifier.align(Alignment.TopCenter).widthIn(max = MirageDimens.pageWidth)
                .fillMaxSize().padding(horizontal = padding,
                    vertical = if (compact) MirageDimens.medium else padding),
            verticalArrangement = Arrangement.spacedBy(if (compact) MirageDimens.small else MirageDimens.section)
        ) {
            Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.fillMaxWidth()) {
                Image(painterResource(R.drawable.mirage_mark), null, Modifier.size(MirageDimens.headerLogo))
                Text("Mirage", Modifier.padding(start = MirageDimens.small),
                    fontSize = MirageText.brand, fontWeight = FontWeight.SemiBold)
                Spacer(Modifier.weight(1f))
                IconButton(onClick = { manual = true }) {
                    Icon(Icons.Outlined.Settings, contentDescription = "连接设置")
                }
            }
            if (twoPane) {
                Row(modifier = Modifier.weight(1f), horizontalArrangement = Arrangement.spacedBy(MirageDimens.paneGap)) {
                    Column(
                        Modifier.weight(1f).verticalScroll(rememberScrollState())
                            .padding(bottom = MirageDimens.medium),
                        verticalArrangement = Arrangement.spacedBy(MirageDimens.small)
                    ) {
                        ConnectDevice(ui, host, port, hostName, fingerprint, message, compact, ::discover, { manual = true })
                    }
                    Column(
                        Modifier.weight(1f).fillMaxHeight(),
                        verticalArrangement = Arrangement.spacedBy(MirageDimens.section)
                    ) {
                        Column(
                            Modifier.weight(1f).verticalScroll(rememberScrollState())
                            .padding(bottom = MirageDimens.medium),
                            verticalArrangement = Arrangement.spacedBy(MirageDimens.small)
                        ) {
                            ConnectOptions(ui, ::pickMode, { scanner.launch(
                                ScanOptions().setDesiredBarcodeFormats(ScanOptions.QR_CODE)
                                    .setPrompt("扫描 Mac 上的 Mirage 配对二维码").setBeepEnabled(false)
                                    .setOrientationLocked(false)
                            ) }, { manual = true })
                        }
                        ConnectButton(ui.connecting, ::connect, onDisconnect, compact)
                    }
                }
            } else {
                Column(
                    Modifier.weight(1f).verticalScroll(rememberScrollState())
                            .padding(bottom = MirageDimens.medium),
                    verticalArrangement = Arrangement.spacedBy(MirageDimens.section)
                ) {
                    ConnectDevice(ui, host, port, hostName, fingerprint, message, false, ::discover, { manual = true })
                    ConnectOptions(ui, ::pickMode, { scanner.launch(
                        ScanOptions().setDesiredBarcodeFormats(ScanOptions.QR_CODE)
                            .setPrompt("扫描 Mac 上的 Mirage 配对二维码").setBeepEnabled(false)
                            .setOrientationLocked(false)
                    ) }, { manual = true })
                }
                ConnectButton(ui.connecting, ::connect, onDisconnect)
            }
        }
    }

    if (manual) {
        ManualConnectDialog(
            host = draftHost,
            port = draftPort,
            pairLink = draftPairLink,
            message = message,
            discovering = discovering,
            onHostChange = { draftHost = it },
            onPortChange = { draftPort = it },
            onPairLinkChange = { draftPairLink = it },
            onImport = { if (applyPairing(draftPairLink)) manual = false },
            onDiscover = { discover(); manual = false },
            onDismiss = { manual = false },
            onSave = {
                if (host != draftHost.trim()) hostName = ""
                host = draftHost.trim()
                port = draftPort.trim()
                pairLink = draftPairLink
                manual = false
            }
        )
    }
}

@Composable
private fun ManualConnectDialog(
    host: String,
    port: String,
    pairLink: String,
    message: String?,
    discovering: Boolean,
    onHostChange: (String) -> Unit,
    onPortChange: (String) -> Unit,
    onPairLinkChange: (String) -> Unit,
    onImport: () -> Unit,
    onDiscover: () -> Unit,
    onDismiss: () -> Unit,
    onSave: () -> Unit
) {
    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false)
    ) {
        val view = LocalView.current
        SideEffect { (view.parent as? DialogWindowProvider)?.window?.setDimAmount(MirageColors.dialogDim) }
        BoxWithConstraints(
            Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing)
        ) {
            val compact = maxWidth >= MirageDimens.twoPaneWidth && maxHeight < MirageDimens.compactHeight
            val padding = if (compact) MirageDimens.medium else MirageDimens.screenPadding
            Box(Modifier.matchParentSize().clickable(
                interactionSource = remember { MutableInteractionSource() },
                indication = null,
                onClickLabel = "关闭手动连接",
                onClick = onDismiss
            ))
            Column(
                Modifier.align(Alignment.Center).padding(padding)
                    .widthIn(max = if (compact) MirageDimens.wideDialogWidth else MirageDimens.dialogWidth)
                    .fillMaxWidth().heightIn(max = maxHeight)
                    .silverGlass(radius = MirageDimens.sheetRadius)
                    .clip(RoundedCornerShape(MirageDimens.sheetRadius))
                    .pointerInput(Unit) {}
            ) {
                Row(
                    Modifier.fillMaxWidth().padding(
                        start = MirageDimens.screenPadding, end = MirageDimens.small, top = MirageDimens.small),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(MirageDimens.medium)
                ) {
                    Box(
                        Modifier.size(MirageDimens.hostIcon)
                            .background(MirageColors.Paper, RoundedCornerShape(MirageDimens.toolRadius)),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(painterResource(R.drawable.ic_mac_display), null, Modifier.size(MirageDimens.iconSize))
                    }
                    Text("手动连接", Modifier.weight(1f), fontSize = MirageText.dialogTitle,
                        lineHeight = MirageText.dialogTitleLine, fontWeight = FontWeight.SemiBold)
                    IconButton(onClick = onDismiss) {
                        Icon(Icons.Outlined.Close, contentDescription = "关闭手动连接", Modifier.size(MirageDimens.iconSize))
                    }
                }
                Column(
                    Modifier.weight(1f, fill = false).verticalScroll(rememberScrollState())
                        .padding(horizontal = MirageDimens.screenPadding,
                            vertical = if (compact) MirageDimens.small else MirageDimens.medium),
                    verticalArrangement = Arrangement.spacedBy(if (compact) MirageDimens.small else MirageDimens.rowSpacing)
                ) {
                    Text("手动地址需点保存，配对链接请点导入配对。",
                        fontSize = MirageText.body, lineHeight = MirageText.bodyLine, color = MirageColors.Status)
                    if (compact) {
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(MirageDimens.section)) {
                            Row(Modifier.weight(1f), horizontalArrangement = Arrangement.spacedBy(MirageDimens.medium)) {
                                ManualField("Mac 地址", host, onHostChange, "192.168.1.10", Modifier.weight(1f))
                                ManualField("端口", port, onPortChange, "7778",
                                    Modifier.width(MirageDimens.portFieldWidth), KeyboardType.Number)
                            }
                            ManualField("配对链接", pairLink, onPairLinkChange, "mirage://pair?…", Modifier.weight(1f))
                        }
                    } else {
                        Row(horizontalArrangement = Arrangement.spacedBy(MirageDimens.medium)) {
                            ManualField("Mac 地址", host, onHostChange, "192.168.1.10", Modifier.weight(1f))
                            ManualField("端口", port, onPortChange, "7778",
                                Modifier.width(MirageDimens.portFieldWidth), KeyboardType.Number)
                        }
                        ManualField("配对链接", pairLink, onPairLinkChange, "mirage://pair?…",
                            Modifier.fillMaxWidth(), multiline = true)
                    }
                    message?.let {
                        Text(it, fontSize = MirageText.caption, lineHeight = MirageText.labelLine,
                            color = MirageColors.Status)
                    }
                }
                HorizontalDivider(color = MirageColors.Divider)
                Row(
                    Modifier.fillMaxWidth().padding(horizontal = MirageDimens.screenPadding, vertical = padding),
                    horizontalArrangement = Arrangement.spacedBy(MirageDimens.small)
                ) {
                    OutlinedButton(
                        onClick = onDiscover, enabled = !discovering,
                        modifier = Modifier.weight(1f).heightIn(min = MirageDimens.toolTarget),
                        shape = RoundedCornerShape(MirageDimens.toolRadius),
                        border = androidx.compose.foundation.BorderStroke(MirageDimens.hairline, MirageColors.FieldBorder),
                        colors = ButtonDefaults.outlinedButtonColors(
                            containerColor = MirageColors.MutedFill, contentColor = MirageColors.LightText,
                            disabledContainerColor = MirageColors.Paper, disabledContentColor = MirageColors.Caption),
                        contentPadding = androidx.compose.foundation.layout.PaddingValues(horizontal = MirageDimens.tight)
                    ) { Text(if (discovering) "搜索中…" else "发现 Mac", fontSize = MirageText.body) }
                    OutlinedButton(
                        onClick = onImport, enabled = pairLink.isNotBlank(),
                        modifier = Modifier.weight(1f).heightIn(min = MirageDimens.toolTarget),
                        shape = RoundedCornerShape(MirageDimens.toolRadius),
                        border = androidx.compose.foundation.BorderStroke(MirageDimens.hairline, MirageColors.FieldBorder),
                        colors = ButtonDefaults.outlinedButtonColors(
                            containerColor = MirageColors.MutedFill, contentColor = MirageColors.LightText,
                            disabledContainerColor = MirageColors.Paper, disabledContentColor = MirageColors.Caption),
                        contentPadding = androidx.compose.foundation.layout.PaddingValues(horizontal = MirageDimens.tight)
                    ) { Text("导入配对", fontSize = MirageText.body) }
                    Button(
                        onClick = onSave,
                        modifier = Modifier.weight(0.8f).heightIn(min = MirageDimens.toolTarget)
                            .shadow(MirageDimens.shadow, RoundedCornerShape(MirageDimens.cardRadius))
                            .background(Brush.verticalGradient(MirageColors.PrimaryStops), RoundedCornerShape(MirageDimens.cardRadius)),
                        shape = RoundedCornerShape(MirageDimens.cardRadius),
                        colors = ButtonDefaults.buttonColors(
                            containerColor = androidx.compose.ui.graphics.Color.Transparent,
                            contentColor = MirageColors.White)
                    ) { Text("保存", fontWeight = FontWeight.SemiBold) }
                }
            }
        }
    }
}

@Composable
private fun ManualField(
    label: String,
    value: String,
    onChange: (String) -> Unit,
    placeholder: String,
    modifier: Modifier = Modifier,
    keyboardType: KeyboardType = KeyboardType.Uri,
    multiline: Boolean = false
) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(MirageDimens.titleBottom)) {
        Text(label, fontSize = MirageText.caption, lineHeight = MirageText.labelLine,
            color = MirageColors.Status, fontWeight = FontWeight.Medium)
        OutlinedTextField(
            value = value,
            onValueChange = onChange,
            modifier = Modifier.fillMaxWidth(),
            singleLine = !multiline,
            minLines = if (multiline) 2 else 1,
            placeholder = { Text(placeholder, fontSize = MirageText.body, lineHeight = MirageText.bodyLine) },
            textStyle = MaterialTheme.typography.bodyMedium.copy(
                fontSize = MirageText.device, lineHeight = MirageText.bodyLine),
            keyboardOptions = KeyboardOptions(keyboardType = keyboardType),
            shape = RoundedCornerShape(MirageDimens.toolRadius),
            colors = OutlinedTextFieldDefaults.colors(
                focusedContainerColor = MirageColors.White,
                unfocusedContainerColor = MirageColors.Paper,
                focusedTextColor = MirageColors.LightText,
                unfocusedTextColor = MirageColors.LightText,
                focusedBorderColor = MirageColors.Dark,
                unfocusedBorderColor = MirageColors.InputOutline,
                focusedPlaceholderColor = MirageColors.LightPlaceholder,
                unfocusedPlaceholderColor = MirageColors.LightPlaceholder,
                cursorColor = MirageColors.Dark
            )
        )
    }
}

@Composable
private fun ConnectDevice(
    ui: SessionUiState, host: String, port: String, hostName: String, fingerprint: String, message: String?, compact: Boolean,
    onDiscover: () -> Unit, onManual: () -> Unit
) {
    Column {
        Text("连接 Mac", fontSize = MirageText.title, lineHeight = MirageText.titleLine,
            letterSpacing = MirageText.titleTracking, fontWeight = FontWeight.Bold,
            modifier = Modifier.padding(bottom = MirageDimens.titleBottom))
        Text("将这台设备用作 Mac 的副屏或镜像屏。", fontSize = MirageText.body, lineHeight = MirageText.bodyLine,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.padding(bottom = if (compact) MirageDimens.small else MirageDimens.paragraphBottom))
        Text(if (fingerprint.isBlank()) "选择 Mac" else "已配对的 Mac", fontSize = MirageText.caption, lineHeight = MirageText.labelLine,
            fontWeight = FontWeight.Medium, color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.padding(bottom = MirageDimens.labelBottom))
        Box(Modifier.fillMaxWidth().silverGlass().clip(RoundedCornerShape(MirageDimens.cardRadius))) {
            ListItem(
                headlineContent = { Text(if (host.isBlank()) "发现附近的 Mac" else hostName.ifBlank { "Mac" },
                    fontSize = MirageText.device, lineHeight = MirageText.deviceLine, fontWeight = FontWeight.SemiBold) },
                supportingContent = { Text(if (host.isBlank()) "也可以扫码或手动连接" else
                    "${if (fingerprint.isNotBlank()) "已配对" else "待配对"} · $host:$port", fontSize = MirageText.detail, lineHeight = MirageText.detailLine) },
                leadingContent = {
                    Box(Modifier.size(MirageDimens.hostIcon)
                        .background(MirageColors.MutedFill, RoundedCornerShape(MirageDimens.toolRadius)),
                        contentAlignment = Alignment.Center) {
                        Icon(painterResource(R.drawable.ic_mac_display), null, Modifier.size(MirageDimens.iconSize))
                    }
                },
                trailingContent = { if (fingerprint.isNotBlank()) Icon(Icons.Outlined.Check, "已配对", Modifier.size(MirageDimens.iconSize)) },
                tonalElevation = MirageDimens.zero,
                shadowElevation = MirageDimens.zero,
                colors = ListItemDefaults.colors(containerColor = androidx.compose.ui.graphics.Color.Transparent),
                modifier = Modifier.fillMaxWidth().clickable(onClick = if (host.isBlank()) onDiscover else onManual)
            )
        }
        val status = message ?: ui.status.takeUnless { it == "未连接" }
        status?.let {
            Text(it, fontSize = MirageText.caption, lineHeight = MirageText.labelLine, color = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.padding(top = MirageDimens.titleBottom))
        }
    }
}

@Composable
private fun ConnectOptions(ui: SessionUiState, onMode: (TransportMode) -> Unit, onScan: () -> Unit, onManual: () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(MirageDimens.small)) {
        Text("连接方式", fontSize = MirageText.caption, lineHeight = MirageText.labelLine, fontWeight = FontWeight.Medium, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(MirageDimens.modeGap)) {
            listOf(TransportMode.AUTO to "AUTO", TransportMode.WIFI to "Wi-Fi", TransportMode.TCP to "TCP", TransportMode.USB to "USB")
                .forEachIndexed { index, (mode, label) ->
                    val selected = ui.transportMode == mode
                    val shape = RoundedCornerShape(
                        topStart = if (index == 0) MirageDimens.cardRadius else MirageDimens.modeRadius,
                        bottomStart = if (index == 0) MirageDimens.cardRadius else MirageDimens.modeRadius,
                        topEnd = if (index == 3) MirageDimens.cardRadius else MirageDimens.modeRadius,
                        bottomEnd = if (index == 3) MirageDimens.cardRadius else MirageDimens.modeRadius
                    )
                    Button(
                        onClick = { onMode(mode) }, enabled = !ui.connecting,
                        modifier = Modifier.weight(1f).heightIn(min = MirageDimens.toolTarget)
                            .shadow(if (selected) MirageDimens.shadow else MirageDimens.zero, shape),
                        shape = shape,
                        contentPadding = androidx.compose.foundation.layout.PaddingValues(MirageDimens.modeGap),
                        colors = ButtonDefaults.buttonColors(
                            containerColor = if (selected) MirageColors.White else MirageColors.MutedFill,
                            contentColor = MirageColors.LightText)
                    ) { Text(label, fontSize = MirageText.mode, fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium) }
                }
        }
        Text(when (ui.transportMode) {
            TransportMode.AUTO -> "优先使用 USB，断开时切回 Wi-Fi"
            TransportMode.WIFI -> "通过局域网连接 Mac"
            TransportMode.TCP -> "TCP 调试通道 · 127.0.0.1:7777"
            TransportMode.USB -> "通过 USB 数据线连接"
        }, fontSize = MirageText.caption, lineHeight = MirageText.labelLine, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
    Column(Modifier.fillMaxWidth().silverGlass(radius = MirageDimens.toolRadius)
        .clip(RoundedCornerShape(MirageDimens.toolRadius))) {
        ConnectAction("扫码配对", R.drawable.ic_scan_pair, onScan)
        HorizontalDivider(color = MirageColors.Divider, modifier = Modifier.padding(horizontal = MirageDimens.medium))
        ConnectAction("手动输入地址", R.drawable.ic_mac_display, onManual)
    }
}

@Composable
private fun ConnectAction(label: String, glyph: Int, action: () -> Unit) {
    ListItem(
        headlineContent = { Text(label, fontSize = MirageText.body, lineHeight = MirageText.bodyLine, fontWeight = FontWeight.Medium) },
        leadingContent = { Icon(painterResource(glyph), null, Modifier.size(MirageDimens.iconSize)) },
        trailingContent = { Icon(Icons.AutoMirrored.Outlined.KeyboardArrowRight, null) },
        tonalElevation = MirageDimens.zero,
        shadowElevation = MirageDimens.zero,
        colors = ListItemDefaults.colors(containerColor = androidx.compose.ui.graphics.Color.Transparent),
        modifier = Modifier.height(MirageDimens.toolTarget * LocalDensity.current.fontScale.coerceAtLeast(1f))
            .clickable(onClick = action)
    )
}

@Composable
private fun ConnectButton(connecting: Boolean, onConnect: () -> Unit, onDisconnect: () -> Unit, compact: Boolean = false) {
    Button(
        onClick = if (connecting) onDisconnect else onConnect,
        modifier = Modifier.fillMaxWidth().heightIn(min = if (compact) MirageDimens.toolTarget else MirageDimens.actionHeight)
            .shadow(MirageDimens.shadow, RoundedCornerShape(MirageDimens.cardRadius))
            .background(Brush.verticalGradient(MirageColors.PrimaryStops), RoundedCornerShape(MirageDimens.cardRadius))
            .border(MirageDimens.hairline, MirageColors.GlassEdge, RoundedCornerShape(MirageDimens.cardRadius)),
        shape = RoundedCornerShape(MirageDimens.cardRadius),
        colors = ButtonDefaults.buttonColors(containerColor = androidx.compose.ui.graphics.Color.Transparent,
            contentColor = MirageColors.White)
    ) {
        Text(if (connecting) "取消连接" else "连接", fontWeight = FontWeight.SemiBold)
        Icon(Icons.AutoMirrored.Outlined.ArrowForward, null, Modifier.padding(start = MirageDimens.small).size(MirageDimens.iconSize))
    }
}

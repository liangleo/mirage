import SwiftUI
import AppKit
import Darwin
import MirageCore
import MirageHelper
import ServiceManagement

private func centerWindowOnPrimaryScreen(title: String) {
    DispatchQueue.main.async {
        guard let window = NSApplication.shared.windows.first(where: { $0.title == title }),
              let screen = NSScreen.screens.first else { return }
        let visible = screen.visibleFrame
        let size = NSSize(width: min(760, visible.width), height: min(640, visible.height))
        window.setContentSize(size)
        window.setFrameOrigin(NSPoint(
            x: visible.midX - size.width / 2,
            y: visible.midY - size.height / 2
        ))
    }
}

@main
struct MirageMenuApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var controller = HelperController.shared

    var body: some Scene {
        Window("Mirage", id: "main") {
            MainView(controller: controller)
        }
        .defaultSize(width: 760, height: 640)
        .windowResizability(.contentMinSize)

        MenuBarExtra("Mirage", systemImage: "display") {
            StatusMenu(controller: controller)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var terminationSources: [DispatchSourceSignal] = []

    func applicationWillTerminate(_ notification: Notification) {
        HelperController.shared.shutdown()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        installTerminationHandlers()
        guard HelperController.shared.acquireInstanceLock() else {
            NSApplication.shared.terminate(nil)
            return
        }

        let arguments = CommandLine.arguments
        if let index = arguments.firstIndex(of: "--autostart"),
           index + 1 < arguments.count,
           let mode = HelperController.Mode(rawValue: arguments[index + 1]) {
            HelperController.shared.setMode(mode)
            HelperController.shared.start()
        } else if HelperController.shared.autoStartOnLaunch {
            HelperController.shared.start()
        }

        if arguments.contains("--usb") {
            HelperController.shared.startUsbBridge()
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            guard !arguments.contains("--show") else { return }
            for window in NSApplication.shared.windows where window.title == "Mirage" {
                window.close()
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func installTerminationHandlers() {
        for sig in [SIGTERM, SIGINT] {
            signal(sig, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: sig, queue: .main)
            source.setEventHandler {
                NSApplication.shared.terminate(nil)
            }
            source.resume()
            terminationSources.append(source)
        }
    }
}

struct StatusMenu: View {
    @ObservedObject var controller: HelperController
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Text(controller.status)
        Button(controller.isRunning ? "关闭服务" : "开启服务") {
            controller.toggle()
        }
        Divider()
        Button {
            controller.setMode(.extend)
            if !controller.isRunning { controller.start() }
        } label: {
            Text((controller.mode == .extend ? "✓ " : "") + "副屏（虚拟显示器）")
        }
        Button {
            controller.setMode(.mirror)
            if !controller.isRunning { controller.start() }
        } label: {
            Text((controller.mode == .mirror ? "✓ " : "") + "镜像主屏")
        }
        Divider()
        Menu("分辨率：\(controller.resolution.label)") {
            ForEach(HelperController.resolutions, id: \.self) { resolution in
                Button((controller.resolution == resolution ? "✓ " : "")
                    + resolution.menuLabel) {
                    controller.setResolution(resolution)
                }
            }
        }
        Menu("帧率：\(controller.fps) fps") {
            ForEach(HelperController.frameRates, id: \.self) { fps in
                Button((controller.fps == fps ? "✓ " : "") + "\(fps) fps") {
                    controller.setFPS(fps)
                }
            }
        }
        Menu("副屏位置：\(controller.position.label)") {
            Button((controller.position == .right ? "✓ " : "") + "主屏右侧") {
                controller.setPosition(.right)
            }
            Button((controller.position == .left ? "✓ " : "") + "主屏左侧") {
                controller.setPosition(.left)
            }
        }
        Divider()
        Button("打开主界面") {
            openWindow(id: "main")
            NSApplication.shared.activate(ignoringOtherApps: true)
        }
        Divider()
        Button("退出 Mirage") {
            NSApplication.shared.terminate(nil)
        }
    }
}

struct MainView: View {
    @ObservedObject var controller: HelperController
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var selectedTab = Tab.display
    @State private var showingQRCode = false

    private enum Tab: String, CaseIterable {
        case display = "显示与连接"
        case input = "输入与权限"
        case logs = "日志"

        var symbol: String {
            switch self {
            case .display: "display.2"
            case .input: "cursorarrow"
            case .logs: "text.alignleft"
            }
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            VStack(alignment: .leading, spacing: 20) {
                header
                if selectedTab == .logs {
                    logPanel
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            if selectedTab == .display {
                                displayDiagram
                                displayOptions
                                pairingStrip
                            } else {
                                inputOptions
                            }
                        }
                        .padding(.bottom, 4)
                    }
                }
            }
            .padding(28)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background {
            if reduceTransparency {
                Color(white: 0.95)
            } else {
                Rectangle().fill(.regularMaterial)
                LinearGradient(colors: [.white.opacity(0.65), Color(white: 0.9).opacity(0.3)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }
        .foregroundStyle(Color(white: 0.17))
        .tint(Color(white: 0.28))
        .frame(minWidth: 680, minHeight: 560)
        .preferredColorScheme(.light)
        .onAppear { centerWindowOnPrimaryScreen(title: "Mirage") }
        .onChange(of: controller.isRunning) { _, running in
            if !running { showingQRCode = false }
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(spacing: 9) {
                BrandMark()
                    .frame(width: 40, height: 40)
                    .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
                Text("Mirage")
                    .font(.system(size: 19, weight: .semibold))
                    .tracking(-0.5)
            }
            .padding(.horizontal, 14)
            .padding(.top, 24)

            VStack(spacing: 5) {
                ForEach(Tab.allCases, id: \.self) { tab in
                    Button {
                        selectedTab = tab
                    } label: {
                        Label(tab.rawValue, systemImage: tab.symbol)
                            .font(.system(size: 12, weight: selectedTab == tab ? .semibold : .regular))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 11)
                            .background {
                                if selectedTab == tab {
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(.regularMaterial)
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 8)
                                                .stroke(.white.opacity(0.8), lineWidth: 1)
                                        }
                                        .shadow(color: .black.opacity(0.05), radius: 3, y: 2)
                                }
                            }
                            .contentShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selectedTab == tab ? .isSelected : [])
                }
            }
            .padding(.horizontal, 9)
            Spacer(minLength: 20)
            VStack(alignment: .leading, spacing: 12) {
                Divider()
                HStack(alignment: .top, spacing: 7) {
                    Circle()
                        .fill(controller.isRunning ? Color.green : Color.gray)
                        .frame(width: 7, height: 7)
                        .padding(.top, 4)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(controller.isRunning ? "服务已开启" : "服务已关闭")
                            .font(.system(size: 12, weight: .medium))
                        Text(controller.status)
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 18)
        }
        .frame(width: 155)
        .background {
            if reduceTransparency {
                Color(white: 0.92)
            } else {
                Rectangle().fill(.thinMaterial)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(selectedTab.rawValue)
                    .font(.system(size: 25, weight: .semibold))
                    .tracking(-0.7)
                Text(selectedTab == .display ? "通过 USB 或 Wi-Fi，连接你的另一块屏幕" :
                     selectedTab == .input ? "管理输入控制与系统权限" : "查看服务运行记录")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if selectedTab == .display {
                Toggle("服务", isOn: Binding(
                    get: { controller.isRunning },
                    set: { $0 ? controller.start() : controller.stop() }
                ))
                .toggleStyle(.switch)
                .fixedSize()
            }
        }
    }

    private var displayDiagram: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("显示器布局")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
            HStack(alignment: .center, spacing: 14) {
                if controller.mode == .extend && controller.position == .left {
                    secondaryDisplay
                    diagramLink
                    macDisplay
                } else {
                    macDisplay
                    diagramLink
                    secondaryDisplay
                }
            }
            .frame(maxWidth: .infinity)
            Text(controller.mode == .mirror ? "镜像主屏 · 两端显示相同内容" : "副屏 · \(controller.position.label)")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(16)
        .background {
            RoundedRectangle(cornerRadius: 14).fill(.regularMaterial)
            RoundedRectangle(cornerRadius: 14)
                .fill(LinearGradient(colors: [.white.opacity(0.7), Color(white: 0.79).opacity(0.4)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.85), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.06), radius: 7, y: 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(controller.mode == .mirror ? "Mac 主屏镜像到连接设备" : "Mac 主屏，副屏位于\(controller.position.label)")
    }

    private var macDisplay: some View {
        VStack(spacing: 9) {
            ZStack {
                RoundedRectangle(cornerRadius: 7)
                    .fill(LinearGradient(colors: [.white, Color(white: 0.82)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                RoundedRectangle(cornerRadius: 4)
                    .stroke(Color(white: 0.55), lineWidth: 1)
                    .padding(5)
                Image(systemName: "macbook")
                    .font(.system(size: 27, weight: .light))
                    .foregroundStyle(Color(white: 0.38))
            }
            .frame(width: 146, height: 91)
            .overlay { RoundedRectangle(cornerRadius: 7).stroke(.white, lineWidth: 1) }
            .shadow(color: .black.opacity(0.1), radius: 6, y: 4)
            Text("Mac 主屏").font(.system(size: 11, weight: .medium))
        }
    }

    private var secondaryDisplay: some View {
        VStack(spacing: 9) {
            DevicePlanes()
                .foregroundStyle(Color(white: 0.4))
                .frame(width: 63, height: 53)
                .frame(width: 130, height: 91)
                .background(.white.opacity(0.35), in: RoundedRectangle(cornerRadius: 7))
                .overlay {
                    RoundedRectangle(cornerRadius: 7)
                        .stroke(Color(white: 0.55), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }
            Text(controller.mode == .mirror ? "镜像屏幕" : "扩展屏幕")
                .font(.system(size: 11, weight: .medium))
        }
    }

    private var diagramLink: some View {
        Image(systemName: controller.mode == .mirror ? "equal" : "arrow.left.and.right")
            .font(.system(size: 12, weight: .light))
            .foregroundStyle(.secondary)
            .padding(.bottom, 24)
    }

    private var displayOptions: some View {
        VStack(spacing: 0) {
            settingRow("模式") {
                Picker("模式", selection: Binding(
                    get: { controller.mode }, set: { controller.setMode($0) }
                )) {
                    Text("副屏").tag(HelperController.Mode.extend)
                    Text("镜像").tag(HelperController.Mode.mirror)
                }
                .pickerStyle(.segmented)
            }
            settingRow("副屏位置") {
                Picker("副屏位置", selection: Binding(
                    get: { controller.position }, set: { controller.setPosition($0) }
                )) {
                    Text("主屏右侧").tag(HelperController.DisplayPosition.right)
                    Text("主屏左侧").tag(HelperController.DisplayPosition.left)
                }
                .disabled(controller.mode != .extend)
            }
            settingRow("分辨率") {
                Picker("分辨率", selection: Binding(
                    get: { controller.resolution }, set: { controller.setResolution($0) }
                )) {
                    ForEach(HelperController.resolutions, id: \.self) { resolution in
                        Text(resolution.label).tag(resolution)
                    }
                }
            }
            settingRow("帧率") {
                Picker("帧率", selection: Binding(
                    get: { controller.fps }, set: { controller.setFPS($0) }
                )) {
                    ForEach(HelperController.frameRates, id: \.self) { fps in
                        Text("\(fps) fps").tag(fps)
                    }
                }
            }
        }
        .pickerStyle(.menu)
        .buttonStyle(.plain)
        .labelsHidden()
    }

    private func settingRow<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text(title).font(.system(size: 12, weight: .medium))
                Spacer(minLength: 12)
                content().frame(width: 182, alignment: .trailing)
            }
            .frame(minHeight: 42)
            Divider().opacity(0.6)
        }
    }

    private var pairingStrip: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Wi-Fi 配对").font(.system(size: 13, weight: .semibold))
                if controller.isRunning, let pairing = controller.pairing {
                    Text(verbatim: "\(pairing.host):\(pairing.port)")
                        .font(.system(size: 11, design: .monospaced))
                        .textSelection(.enabled)
                    Text("指纹 \(pairing.fingerprintHex.prefix(8))")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.secondary)
                } else {
                    Text(controller.isRunning ? "未获取到局域网地址" : "开启服务后，扫码连接同一局域网中的设备")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            if controller.isRunning, let pairing = controller.pairing {
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(pairing.encodeURL()?.absoluteString ?? "", forType: .string)
                } label: {
                    Image(systemName: "doc.on.doc")
                }
                .help("复制配对链接")
                .accessibilityLabel("复制配对链接")
                Button { showingQRCode.toggle() } label: {
                    Label("二维码", systemImage: "qrcode")
                }
                .popover(isPresented: $showingQRCode, arrowEdge: .bottom) {
                    VStack(spacing: 12) {
                        Text("Wi-Fi 配对").font(.headline)
                        if let image = makeQRCode(for: pairing) {
                            Image(nsImage: image)
                                .interpolation(.none)
                                .resizable()
                                .frame(width: 200, height: 200)
                                .padding(10)
                                .background(.white, in: RoundedRectangle(cornerRadius: 8))
                                .accessibilityLabel("Wi-Fi 配对二维码")
                        } else {
                            Text("二维码生成失败，请复制配对链接")
                        }
                        Text(verbatim: "\(pairing.host):\(pairing.port)")
                            .font(.system(.caption, design: .monospaced))
                        Text("在同一局域网的设备上扫码连接")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(24)
                    .preferredColorScheme(.light)
                }
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.regular)
    }

    private var inputOptions: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 6) {
                Text("启动").font(.system(size: 13, weight: .semibold))
                Toggle("启动 App 后自动启动服务", isOn: Binding(
                    get: { controller.autoStartOnLaunch }, set: { controller.setAutoStartOnLaunch($0) }
                ))
                .frame(minHeight: 38)
                Divider()
                Toggle("登录时自动启动 Mirage", isOn: Binding(
                    get: { controller.launchAtLogin }, set: { controller.setLaunchAtLogin($0) }
                ))
                .frame(minHeight: 38)
            }
            VStack(alignment: .leading, spacing: 12) {
                Text("输入控制").font(.system(size: 13, weight: .semibold))
                HStack {
                    Label(controller.accessibilityGranted ? "辅助功能已授权" : "需要辅助功能授权", systemImage: controller.accessibilityGranted ? "checkmark.circle" : "exclamationmark.circle")
                    Spacer()
                    Button(controller.accessibilityGranted ? "打开设置" : "去授权") {
                        controller.requestAccessibility()
                    }
                }
                Text("允许 Mirage 将连接设备的键盘输入传递到 Mac。")
                    .font(.caption).foregroundStyle(.secondary)
                Divider()
                Label(controller.secureInput ? "安全输入已开启，键盘暂停注入" : "未检测到安全输入", systemImage: controller.secureInput ? "lock.fill" : "lock.open")
                    .foregroundStyle(.secondary)
                Toggle("输入暂停", isOn: Binding(
                    get: { controller.inputPaused }, set: { controller.setInputPaused($0) }
                ))
                .frame(minHeight: 34)
            }
            VStack(alignment: .leading, spacing: 12) {
                Divider()
                HStack {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("屏幕录制").font(.system(size: 13, weight: .semibold))
                        Text("共享屏幕需要系统的屏幕录制权限。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("打开设置") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .accessibilityLabel("打开屏幕录制设置")
                }
            }
        }
        .font(.system(size: 12))
        .toggleStyle(.switch)
    }

    private var logPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("自动滚动 · helper.log")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("打开日志文件") { NSWorkspace.shared.open(controller.logURL) }
            }
            LogView(logURL: controller.logURL)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay {
                    RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.8), lineWidth: 1)
                }
        }
    }
}

private struct BrandMark: View {
    var body: some View {
        GeometryReader { proxy in
            let unit = proxy.size.width / 64
            ZStack {
                RoundedRectangle(cornerRadius: unit * 14)
                    .fill(LinearGradient(colors: [Color(white: 0.28), Color(white: 0.15)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                Path { path in
                    path.move(to: CGPoint(x: 23 * unit, y: 42 * unit))
                    path.addLine(to: CGPoint(x: 12 * unit, y: 42 * unit))
                    path.addLine(to: CGPoint(x: 12 * unit, y: 19 * unit))
                    path.addLine(to: CGPoint(x: 46 * unit, y: 19 * unit))
                    path.addLine(to: CGPoint(x: 46 * unit, y: 24 * unit))
                }
                .stroke(Color(white: 0.78), style: StrokeStyle(lineWidth: 5 * unit, lineJoin: .round))
                RoundedRectangle(cornerRadius: unit * 2)
                    .strokeBorder(.white, lineWidth: 5 * unit)
                    .frame(width: 29 * unit, height: 23 * unit)
                    .position(x: 40.5 * unit, y: 38.5 * unit)
            }
        }
        .accessibilityHidden(true)
    }
}

private struct DevicePlanes: View {
    var screenColor = Color(white: 0.94)

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: width * 0.05)
                    .strokeBorder(lineWidth: max(1.5, width * 0.045))
                    .frame(width: width * 0.82, height: height * 0.67)
                RoundedRectangle(cornerRadius: width * 0.045)
                    .fill(screenColor)
                    .frame(width: width * 0.35, height: height * 0.79)
                    .overlay {
                        RoundedRectangle(cornerRadius: width * 0.045)
                            .strokeBorder(lineWidth: max(1.5, width * 0.045))
                    }
                    .offset(x: width * 0.65, y: height * 0.21)
            }
        }
        .accessibilityHidden(true)
    }
}

// Timer fires on the main run loop; all state access stays on main.
final class LogTailer: ObservableObject, @unchecked Sendable {
    @Published private(set) var text = ""

    private let url: URL
    private var tail = LogTail()
    private var timer: Timer?
    private var buffer = ""
    private let maxCharacters = 200_000
    private let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    init(url: URL) {
        self.url = url
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    deinit {
        timer?.invalidate()
    }

    private func refresh() {
        let chunk = tail.readNew(from: url)
        guard !chunk.isEmpty else { return }

        buffer += chunk
        var lines = buffer.components(separatedBy: "\n")
        guard lines.count > 1 else { return }
        buffer = lines.removeLast()

        let stamp = timeFormatter.string(from: Date())
        let body = lines.map { line -> String in
            let clean = line.hasSuffix("\r") ? String(line.dropLast()) : line
            return clean.isEmpty ? "" : "[\(stamp)] \(clean)"
        }.joined(separator: "\n")

        text.append(body + "\n")
        if text.count > maxCharacters {
            text = String(text.suffix(maxCharacters))
        }
    }
}

struct LogView: View {
    @StateObject private var tailer: LogTailer

    init(logURL: URL) {
        _tailer = StateObject(wrappedValue: LogTailer(url: logURL))
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                Text(tailer.text.isEmpty ? "暂无日志" : tailer.text)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(Color(white: 0.23))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .id("bottom")
            }
            .background(.thinMaterial)
            .onChange(of: tailer.text) { _, _ in
                proxy.scrollTo("bottom", anchor: .bottom)
            }
            .onAppear {
                DispatchQueue.main.async {
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }
        }
    }
}

@MainActor
final class HelperController: ObservableObject {
    static let shared = HelperController()

    enum Mode: String {
        case mirror
        case extend

        var title: String {
            self == .mirror ? "镜像" : "副屏"
        }
    }

    struct Resolution: Hashable {
        let width: Int
        let height: Int

        var isAuto: Bool { width == 0 && height == 0 }
        var label: String { isAuto ? "自动（匹配设备）" : "\(width)×\(height)" }
        var menuLabel: String {
            isAuto ? label : "\(label)（编码 \(width * 2)×\(height * 2)）"
        }
    }

    enum DisplayPosition: String {
        case right
        case left

        var label: String { self == .right ? "主屏右侧" : "主屏左侧" }
    }

    static let resolutions: [Resolution] = [
        Resolution(width: 0, height: 0),
        Resolution(width: 960, height: 600),
        Resolution(width: 1280, height: 720),
        Resolution(width: 1280, height: 800),
        Resolution(width: 1600, height: 1000),
        Resolution(width: 1920, height: 1080),
        Resolution(width: 1920, height: 1200),
    ]

    static let frameRates = [30, 60, 90, 120]

    @Published private(set) var mode: Mode
    @Published private(set) var resolution: Resolution
    @Published private(set) var position: DisplayPosition
    @Published private(set) var fps: Int
    @Published private(set) var autoStartOnLaunch: Bool
    @Published private(set) var launchAtLogin: Bool
    @Published private(set) var isRunning = false
    @Published private(set) var usbBridgeRunning = false
    @Published private(set) var status = "未运行"
    @Published private(set) var pairing: PairingPayload?
    @Published private(set) var inputPaused = false
    @Published private(set) var accessibilityGranted = false
    @Published private(set) var secureInput = false

    let logURL: URL

    private var process: Process?
    private var externalHelperPID: pid_t?
    // 刚被 stop() 终止的 helper：端口释放前不能当成外部 helper 接管，否则
    // 既不会拉起新的 helper，也不会启动 AOA 桥（USB 会一直连不上）
    private var stoppingPIDs: Set<pid_t> = []
    private var bridgeProcess: Process?
    private var bridgeStartedAt: Date?
    private var bridgeRestarts = 0
    private var monitorTimer: Timer?
    private var instanceLockFD: Int32 = -1
    private let controlPort: UInt16 = 7779
    private lazy var tlsIdentity = try? TLSIdentity.loadOrCreate()

    private init() {
        let autoDefaultKey = "resolutionDefaultAutoV1"
        if !UserDefaults.standard.bool(forKey: autoDefaultKey) {
            UserDefaults.standard.set(0, forKey: "resolutionWidth")
            UserDefaults.standard.set(0, forKey: "resolutionHeight")
            UserDefaults.standard.set(true, forKey: autoDefaultKey)
        }

        let savedMode = UserDefaults.standard.string(forKey: "mode").flatMap(Mode.init(rawValue:)) ?? .extend
        mode = savedMode

        let savedWidth = UserDefaults.standard.integer(forKey: "resolutionWidth")
        let savedHeight = UserDefaults.standard.integer(forKey: "resolutionHeight")
        let savedResolution = Resolution(width: savedWidth, height: savedHeight)
        resolution = Self.resolutions.contains(savedResolution)
            ? savedResolution
            : Self.resolutions[0]

        position = UserDefaults.standard.string(forKey: "displayPosition")
            .flatMap(DisplayPosition.init(rawValue:)) ?? .right

        let savedFPS = UserDefaults.standard.integer(forKey: "fps")
        fps = Self.frameRates.contains(savedFPS) ? savedFPS : 60
        autoStartOnLaunch = UserDefaults.standard.bool(forKey: "autoStartOnLaunch")
        launchAtLogin = SMAppService.mainApp.status == .enabled

        let logs = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Logs/Mirage", isDirectory: true)
        try? FileManager.default.createDirectory(at: logs, withIntermediateDirectories: true)
        logURL = logs.appendingPathComponent("helper.log")

        startMonitor()
    }

    private func startMonitor() {
        let timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshExternalState()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        monitorTimer = timer
        refreshExternalState()
    }

    private func refreshExternalState() {
        refreshPairing()
        refreshInputState()
        guard process == nil else { return }

        if let pid = listeningHelperPID() {
            if externalHelperPID != pid {
                externalHelperPID = pid
                isRunning = true
                status = "运行中（已有 helper）"
                startUsbBridge()
            }
        } else if externalHelperPID != nil {
            externalHelperPID = nil
            isRunning = false
            stopUsbBridge()
            status = "已停止"
        }
    }

    private func refreshInputState() {
        let paused = InputControl.isPaused
        let granted = InputControl.accessibilityGranted
        let secure = InputControl.secureInput
        if inputPaused != paused { inputPaused = paused }
        if accessibilityGranted != granted { accessibilityGranted = granted }
        if secureInput != secure { secureInput = secure }
    }

    func setInputPaused(_ paused: Bool) {
        InputControl.setPaused(paused)
        inputPaused = paused
    }

    func requestAccessibility() {
        InputInjector.requestAccessibility()
        openAccessibilitySettings()
    }

    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    private func listeningHelperPID() -> pid_t? {
        guard let pid = rawListeningHelperPID(), !stoppingPIDs.contains(pid) else { return nil }
        return pid
    }

    private func rawListeningHelperPID() -> pid_t? {
        let lsof = Process()
        lsof.executableURL = URL(fileURLWithPath: "/usr/sbin/lsof")
        lsof.arguments = ["-ti", "tcp:7777", "-sTCP:LISTEN"]
        let pipe = Pipe()
        lsof.standardOutput = pipe
        lsof.standardError = FileHandle.nullDevice
        do {
            try lsof.run()
        } catch {
            return nil
        }
        lsof.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        guard let text = String(data: data, encoding: .utf8),
              let firstLine = text.split(separator: "\n").first,
              let pid = pid_t(firstLine) else { return nil }
        return pid
    }

    func acquireInstanceLock() -> Bool {
        guard instanceLockFD < 0 else { return true }

        let support = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0].appendingPathComponent("Mirage", isDirectory: true)
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        let path = support.appendingPathComponent("menu.lock").path

        let fd = open(path, O_CREAT | O_RDWR, 0o644)
        if fd < 0 { return true }
        if flock(fd, LOCK_EX | LOCK_NB) != 0 {
            close(fd)
            return false
        }
        instanceLockFD = fd
        return true
    }

    func setMode(_ newMode: Mode) {
        guard newMode != mode else { return }
        mode = newMode
        UserDefaults.standard.set(newMode.rawValue, forKey: "mode")
        if isRunning {
            restart()
        }
    }

    func setResolution(_ newResolution: Resolution) {
        guard newResolution != resolution else { return }
        resolution = newResolution
        UserDefaults.standard.set(newResolution.width, forKey: "resolutionWidth")
        UserDefaults.standard.set(newResolution.height, forKey: "resolutionHeight")
        if isRunning {
            restart()
        }
    }

    func setFPS(_ newFPS: Int) {
        guard newFPS != fps else { return }
        fps = newFPS
        UserDefaults.standard.set(newFPS, forKey: "fps")
        if isRunning {
            restart()
        }
    }

    func setPosition(_ newPosition: DisplayPosition) {
        guard newPosition != position else { return }
        position = newPosition
        UserDefaults.standard.set(newPosition.rawValue, forKey: "displayPosition")
        if isRunning {
            restart()
        }
    }

    func setAutoStartOnLaunch(_ enabled: Bool) {
        guard enabled != autoStartOnLaunch else { return }
        autoStartOnLaunch = enabled
        UserDefaults.standard.set(enabled, forKey: "autoStartOnLaunch")
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLogin = SMAppService.mainApp.status == .enabled
        } catch {
            launchAtLogin = SMAppService.mainApp.status == .enabled
            status = "登录启动设置失败：\(error.localizedDescription)"
        }
    }

    /// 服务开启后总是启用 Wi-Fi（USB 由 AOA 桥负责），控制通道不重启捕获。
    private func applyWifiState(attempts: Int = 25) {
        if let reply = sendControl("wifi on") {
            if reply.hasPrefix("err") {
                status = "Wi-Fi 启用失败：\(reply)"
            } else {
                status = "运行中 · \(mode.title) · \(fps)fps · USB + Wi-Fi"
            }
            return
        }
        guard attempts > 0 else {
            status = "Wi-Fi 启用失败：控制端口未响应"
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            self?.applyWifiState(attempts: attempts - 1)
        }
    }

    private func sendControl(_ command: String) -> String? {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return nil }
        defer { close(fd) }
        var timeout = timeval(tv_sec: 1, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = controlPort.bigEndian
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")
        let connected = withUnsafePointer(to: &addr) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { address in
                connect(fd, address, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard connected == 0 else { return nil }
        let line = command + "\n"
        _ = line.withCString { write(fd, $0, strlen($0)) }
        var buffer = [UInt8](repeating: 0, count: 128)
        let count = read(fd, &buffer, buffer.count)
        guard count > 0 else { return nil }
        return String(bytes: buffer[0..<count], encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func startUsbBridge() {
        guard bridgeProcess == nil else { return }
        if !isRunning {
            start()
        }
        waitForHelperAndStartBridge(attempts: 30)
    }

    private func waitForHelperAndStartBridge(attempts: Int) {
        guard bridgeProcess == nil else { return }
        if listeningHelperPID() != nil {
            launchBridge()
            return
        }
        guard attempts > 0 else {
            status = "USB 连接失败：helper 未就绪"
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            self?.waitForHelperAndStartBridge(attempts: attempts - 1)
        }
    }

    private func launchBridge() {
        guard bridgeProcess == nil else { return }
        guard let bridge = aoaBridgeURL else {
            status = "找不到 mirage-aoa"
            return
        }

        guard let logHandle = openAppendLog() else {
            status = "无法写入日志"
            return
        }

        let child = Process()
        child.executableURL = bridge
        child.arguments = ["--port", "7777"]
        child.standardOutput = logHandle
        child.standardError = logHandle
        child.terminationHandler = { [weak self] ended in
            DispatchQueue.main.async {
                guard let self, self.bridgeProcess === ended else { return }
                self.bridgeProcess = nil
                self.usbBridgeRunning = false
                // A bridge that died right after starting is a failing handshake:
                // restarting it every 0.5s made the tablet pop its USB permission
                // dialog over and over. Back off instead.
                let lived = self.bridgeStartedAt.map { Date().timeIntervalSince($0) } ?? 0
                self.bridgeStartedAt = nil
                self.bridgeRestarts = lived > 20 ? 1 : self.bridgeRestarts + 1
                let delay = min(5.0, 0.5 * Double(self.bridgeRestarts))
                if self.isRunning {
                    self.status = "USB 已启用，等待设备…"
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                        guard let self, self.isRunning,
                              self.bridgeProcess == nil else { return }
                        self.startUsbBridge()
                    }
                } else {
                    self.status = "USB 连接已关闭"
                }
            }
        }

        do {
            try child.run()
        } catch {
            status = "USB 桥接启动失败：\(error.localizedDescription)"
            return
        }
        bridgeProcess = child
        bridgeStartedAt = Date()
        usbBridgeRunning = true
    }

    private func stopUsbBridge(blocking: Bool = false) {
        if let child = bridgeProcess {
            let pid = child.processIdentifier
            kill(pid, SIGTERM)
            if blocking {
                // 退出时异步兜底不会执行（App 已经没了），必须同步等到桥退出，
                // 否则它继续占着设备，下次启动就会出现两个 mirage-aoa。
                let deadline = Date().addingTimeInterval(1.5)
                while child.isRunning && Date() < deadline {
                    usleep(50_000)
                }
                if child.isRunning {
                    kill(pid, SIGKILL)
                }
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    if child.isRunning {
                        kill(pid, SIGKILL)
                    }
                }
            }
        }
        bridgeProcess = nil
        bridgeStartedAt = nil
        bridgeRestarts = 0
        usbBridgeRunning = false
    }

    func toggle() {
        if isRunning {
            stop()
        } else {
            start()
        }
    }

    func start(waitRetries: Int = 10) {
        guard process == nil else { return }
        guard let helper = helperURL else {
            status = "找不到 mirage-helper"
            return
        }

        if let pid = rawListeningHelperPID() {
            if stoppingPIDs.contains(pid) {
                // 旧 helper 还在退出、端口未释放：等它结束再启动，避免 bind 失败
                guard waitRetries > 0 else {
                    status = "等待旧 helper 退出超时，请重试"
                    return
                }
                status = "等待旧 helper 退出…"
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
                    self?.start(waitRetries: waitRetries - 1)
                }
                return
            }
            externalHelperPID = pid
            isRunning = true
            status = "运行中（已有 helper）"
            applyWifiState()
            // 服务 = 双通道：接管已有 helper 时同样要拉起 USB 桥
            startUsbBridge()
            return
        }

        guard let logHandle = openAppendLog() else {
            status = "无法写入日志"
            return
        }

        let child = Process()
        child.executableURL = helper
        var arguments = ["--mode", mode.rawValue, "--port", "7777", "--fps", "\(fps)",
                         "--control-port", "\(controlPort)"]
        if mode == .extend {
            if resolution.isAuto {
                arguments += ["--auto-size"]
            } else {
                arguments += ["--width", "\(resolution.width)", "--height", "\(resolution.height)"]
            }
            arguments += ["--position", position.rawValue]
        } else {
            let maxWidth = resolution.isAuto ? 3840 : resolution.width * 2
            let maxHeight = resolution.isAuto ? 2160 : resolution.height * 2
            arguments += ["--max-width", "\(maxWidth)", "--max-height", "\(maxHeight)"]
        }
        child.arguments = arguments
        child.standardOutput = logHandle
        child.standardError = logHandle
        child.terminationHandler = { [weak self] ended in
            DispatchQueue.main.async {
                guard let self, self.process === ended else { return }
                self.process = nil
                self.isRunning = false
                // helper 已退出（例如系统停止共享）：桥继续重试只会占着设备
                self.stopUsbBridge()
                // 4 = mirage-helper 没有屏幕录制权限（见 HelperAppCLI main.swift）
                if ended.terminationStatus == 4 {
                    self.status = "需要屏幕录制权限：系统设置 → 隐私与安全性 → 屏幕录制，勾选 mirage-helper 后重启服务"
                } else {
                    self.status = ended.terminationStatus == 0
                        ? "已停止"
                        : "已停止（退出码 \(ended.terminationStatus)）· 查看日志"
                }
            }
        }

        process = child
        isRunning = true

        do {
            try child.run()
        } catch {
            process = nil
            isRunning = false
            status = "启动失败：\(error.localizedDescription)"
            return
        }

        status = "运行中 · \(mode.title) · \(fps)fps"

        // 服务开启 = 同时提供 Wi-Fi 与 USB
        applyWifiState()
        if bridgeProcess == nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                self?.startUsbBridge()
            }
        }
    }

    func stop() {
        // 保留 USB/Wi-Fi 的开启意图：再次开启服务时自动恢复，客户端才能自己重连
        stopUsbBridge()
        stopHelperOnly()
        status = "已停止"
    }

    func shutdown() {
        stopUsbBridge(blocking: true)
        stopHelperOnly()
        status = "已停止"
    }

    private func stopHelperOnly() {
        if let child = process {
            terminate(child.processIdentifier)
        }
        if let pid = externalHelperPID {
            terminate(pid)
        }
        process = nil
        externalHelperPID = nil
        isRunning = false
    }

    /// SIGTERM lets the helper stop its capture stream and destroy the virtual
    /// display; SIGKILL would leave the screen-recording indicator lit.
    private func terminate(_ pid: pid_t) {
        stoppingPIDs.insert(pid)
        kill(pid, SIGTERM)
        DispatchQueue.global().asyncAfter(deadline: .now() + 1.5) { [weak self] in
            if kill(pid, 0) == 0 {
                kill(pid, SIGKILL)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                self?.stoppingPIDs.remove(pid)
            }
        }
    }

    private func restart() {
        stopHelperOnly()
        status = "重启服务…"
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            self?.start()
        }
    }

    private func refreshPairing() {
        guard let identity = tlsIdentity, let host = primaryIPv4Address() else {
            pairing = nil
            return
        }
        let payload = PairingPayload(
            host: host,
            port: 7778,
            fingerprint: identity.fingerprint,
            name: Host.current().localizedName ?? "Mac",
            deviceID: pairingDeviceID
        )
        if payload != pairing {
            pairing = payload
        }
    }

    private var pairingDeviceID: UUID {
        if let text = UserDefaults.standard.string(forKey: "pairingDeviceID"),
           let id = UUID(uuidString: text) {
            return id
        }
        let id = UUID()
        UserDefaults.standard.set(id.uuidString, forKey: "pairingDeviceID")
        return id
    }

    private func primaryIPv4Address() -> String? {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }

        for pointer in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let interface = pointer.pointee
            guard let address = interface.ifa_addr,
                  address.pointee.sa_family == UInt8(AF_INET) else { continue }
            let name = String(cString: interface.ifa_name)
            guard name.hasPrefix("en") else { continue }
            let flags = Int32(bitPattern: interface.ifa_flags)
            guard flags & IFF_UP != 0, flags & IFF_LOOPBACK == 0 else { continue }

            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            let result = getnameinfo(
                address,
                socklen_t(address.pointee.sa_len),
                &host,
                socklen_t(host.count),
                nil,
                0,
                NI_NUMERICHOST
            )
            if result == 0 {
                return String(cString: host)
            }
        }
        return nil
    }

    private func openAppendLog() -> FileHandle? {
        let fd = open(logURL.path, O_WRONLY | O_CREAT | O_APPEND, 0o644)
        guard fd >= 0 else { return nil }
        return FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    }

    private var helperURL: URL? {
        let bundled = Bundle.main.bundleURL
            .appendingPathComponent("Contents/MacOS/mirage-helper")
        if FileManager.default.isExecutableFile(atPath: bundled.path) {
            return bundled
        }

        if let executable = Bundle.main.executableURL {
            let sibling = executable.deletingLastPathComponent().appendingPathComponent("mirage-helper")
            if FileManager.default.isExecutableFile(atPath: sibling.path) {
                return sibling
            }
        }

        if let path = ProcessInfo.processInfo.environment["MIRAGE_HELPER"],
           FileManager.default.isExecutableFile(atPath: path) {
            return URL(fileURLWithPath: path)
        }
        return nil
    }

    private var aoaBridgeURL: URL? {
        let bundled = Bundle.main.bundleURL
            .appendingPathComponent("Contents/MacOS/mirage-aoa")
        if FileManager.default.isExecutableFile(atPath: bundled.path) {
            return bundled
        }

        if let executable = Bundle.main.executableURL {
            let sibling = executable.deletingLastPathComponent().appendingPathComponent("mirage-aoa")
            if FileManager.default.isExecutableFile(atPath: sibling.path) {
                return sibling
            }
        }

        if let path = ProcessInfo.processInfo.environment["MIRAGE_AOA"],
           FileManager.default.isExecutableFile(atPath: path) {
            return URL(fileURLWithPath: path)
        }
        return nil
    }
}
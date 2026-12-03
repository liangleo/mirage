import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { parsePairingUrl } from '../net/Pairing';
import { MirageTheme } from './Theme';

@CustomDialog
export struct ManualConnectDialog {
  controller?: CustomDialogController;
  initialHost: string = '';
  initialPort: string = '';
  initialPairingUrl: string = '';
  onSave: (host: string, port: string, pairingUrl: string) => void = () => {};
  onImport: (pairingUrl: string) => void = () => {};
  onDiscover: () => void = () => {};
  @State private host: string = '';
  @State private port: string = '';
  @State private pairingUrl: string = '';
  @State private error: string = '';
  @State private windowWidth: number = 400;
  @State private windowHeight: number = 640;
  private hostWindow: window.Window | null = null;
  private visible: boolean = false;
  private resize: (size: window.Size) => void = (size: window.Size) => {
    this.windowWidth = this.getUIContext().px2vp(size.width);
    this.windowHeight = this.getUIContext().px2vp(size.height);
  };

  aboutToAppear(): void {
    this.host = this.initialHost;
    this.port = this.initialPort;
    this.pairingUrl = this.initialPairingUrl;
    this.visible = true;
    window.getLastWindow(getContext(this)).then((hostWindow: window.Window) => {
      if (!this.visible) {
        return;
      }
      this.hostWindow = hostWindow;
      const rect = hostWindow.getWindowProperties().windowRect;
      this.resize({ width: rect.width, height: rect.height });
      hostWindow.on('windowSizeChange', this.resize);
    }).catch((err: Error) => {
      hilog.warn(0x0200, 'MirageManual', 'window query failed: %{public}s', err.message);
    });
  }

  aboutToDisappear(): void {
    this.visible = false;
    if (this.hostWindow !== null) {
      this.hostWindow.off('windowSizeChange', this.resize);
      this.hostWindow = null;
    }
  }

  private wide(): boolean {
    return this.windowWidth >= 600 && this.windowHeight < 500;
  }

  private importPairing(): void {
    if (parsePairingUrl(this.pairingUrl) === null) {
      this.error = '配对链接无效，请从 Mac 复制完整链接';
      return;
    }
    this.onImport(this.pairingUrl);
    this.controller?.close();
  }

  @Builder
  private addressFields() {
    Row({ space: 12 }) {
      Column({ space: 6 }) {
        Text('Mac 地址').fontSize(12).lineHeight(17).fontColor(MirageTheme.muted)
        TextInput({ text: this.host, placeholder: '192.168.1.10' })
          .width('100%').height(52).fontSize(14).fontColor(MirageTheme.ink)
          .placeholderColor('#68686E').backgroundColor(MirageTheme.background)
          .border({ width: 1, color: MirageTheme.inputOutline }).borderRadius(10)
          .accessibilityText('Mac 地址')
          .onChange((value: string) => {
            this.host = value;
          })
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      Column({ space: 6 }) {
        Text('端口').fontSize(12).lineHeight(17).fontColor(MirageTheme.muted)
        TextInput({ text: this.port, placeholder: '7778' })
          .width('100%').height(52).fontSize(14).fontColor(MirageTheme.ink)
          .placeholderColor('#68686E').backgroundColor(MirageTheme.background)
          .border({ width: 1, color: MirageTheme.inputOutline }).borderRadius(10)
          .type(InputType.Number).accessibilityText('连接端口')
          .onChange((value: string) => {
            this.port = value;
          })
      }.width(88).alignItems(HorizontalAlign.Start)
    }.width('100%')
  }

  @Builder
  private pairingField() {
    Column({ space: 6 }) {
      Text('配对链接').fontSize(12).lineHeight(17).fontColor(MirageTheme.muted)
      if (this.wide()) {
        TextInput({ text: this.pairingUrl, placeholder: 'mirage://pair?…' })
          .width('100%').height(52).fontSize(14).fontColor(MirageTheme.ink)
          .placeholderColor('#68686E').backgroundColor(MirageTheme.background)
          .border({ width: 1, color: MirageTheme.inputOutline }).borderRadius(10)
          .accessibilityText('配对链接')
          .onChange((value: string) => {
            this.pairingUrl = value;
            this.error = '';
          })
      } else {
        TextArea({ text: this.pairingUrl, placeholder: 'mirage://pair?…' })
          .width('100%').height(76).fontSize(14).fontColor(MirageTheme.ink)
          .placeholderColor('#68686E').backgroundColor(MirageTheme.background)
          .border({ width: 1, color: MirageTheme.inputOutline }).borderRadius(10)
          .padding(12).accessibilityText('配对链接')
          .onChange((value: string) => {
            this.pairingUrl = value;
            this.error = '';
          })
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  build() {
    Column() {
      Row({ space: 12 }) {
        Stack() {
          Image($r('app.media.ic_mac_display')).width(20).height(20)
        }.width(34).height(34).backgroundColor(MirageTheme.background).borderRadius(10)
        Text('手动连接').fontSize(22).lineHeight(28).fontWeight(FontWeight.Medium)
          .fontColor(MirageTheme.ink).layoutWeight(1)
        Button({ type: ButtonType.Normal }) {
          Image($r('app.media.ic_close_normal')).width(20).height(20)
        }.width(48).height(48).backgroundColor(Color.Transparent).borderRadius(10)
          .accessibilityText('关闭手动连接').onClick(() => { this.controller?.close(); })
      }.width('100%').padding({ left: 20, right: 8, top: 8 }).flexShrink(0)
      Scroll() {
        Column({ space: this.wide() ? 8 : 16 }) {
          Text('手动地址需点保存，配对链接请点导入。')
            .fontSize(13).lineHeight(20).fontColor(MirageTheme.muted).width('100%')
          if (this.wide()) {
            Row({ space: 20 }) {
              Column() {
                this.addressFields()
              }.layoutWeight(1)
              Column() {
                this.pairingField()
              }.layoutWeight(1)
            }.width('100%').alignItems(VerticalAlign.Top)
          } else {
            this.addressFields()
            this.pairingField()
          }
          if (this.error.length > 0) {
            Text(this.error).fontSize(12).lineHeight(17).fontColor(MirageTheme.muted).width('100%')
          }
        }.width('100%').padding({ left: 20, right: 20, top: this.wide() ? 8 : 12, bottom: 12 })
      }
      .width('100%').constraintSize({ maxHeight: Math.max(0, this.windowHeight - 200) })
      .flexShrink(1).scrollBar(BarState.Auto)
      Divider().color(MirageTheme.line).flexShrink(0)
      Row({ space: 8 }) {
        Button('发现 Mac', { type: ButtonType.Normal })
          .layoutWeight(1).height(48).padding({ left: 4, right: 4 })
          .fontSize(13).fontWeight(FontWeight.Medium).fontColor(MirageTheme.ink)
          .backgroundColor(MirageTheme.mutedFill).border({ width: 1, color: '#CACACF' }).borderRadius(10)
          .onClick(() => {
            this.onDiscover();
            this.controller?.close();
          })
        Button('导入配对', { type: ButtonType.Normal })
          .layoutWeight(1).height(48).padding({ left: 4, right: 4 })
          .fontSize(13).fontWeight(FontWeight.Medium).fontColor(MirageTheme.ink)
          .backgroundColor(MirageTheme.mutedFill).border({ width: 1, color: '#CACACF' }).borderRadius(10)
          .enabled(this.pairingUrl.trim().length > 0)
          .onClick(() => { this.importPairing(); })
        Button('保存', { type: ButtonType.Normal })
          .layoutWeight(0.8).height(48).padding({ left: 4, right: 4 })
          .fontSize(14).fontWeight(FontWeight.Medium).fontColor(Color.White)
          .linearGradient({ angle: 180, colors: [[MirageTheme.primaryTop, 0], [MirageTheme.primaryBottom, 1]] })
          .borderRadius(16).shadow({ radius: 3, color: '#22000000', offsetY: 2 })
          .onClick(() => {
            this.onSave(this.host.trim(), this.port.trim(), this.pairingUrl);
            this.controller?.close();
          })
      }.width('100%').padding({ left: 20, right: 20, top: 20, bottom: 20 }).flexShrink(0)
    }
    .width(Math.max(0, Math.min(this.windowWidth - 40, this.wide() ? 640 : 440)))
    .constraintSize({ maxHeight: Math.max(0, this.windowHeight - 40) })
    .backgroundColor(Color.White).borderRadius(24).clip(true)
    .shadow({ radius: 16, color: '#22000000', offsetY: 6 })
  }
}

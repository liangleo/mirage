import { display, router } from '@kit.ArkUI';
import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { closeDecoder, DecoderEvent, onEvent, openDecoder, submitVideo } from 'libmirage.so';
import { Runtime } from '../core/Runtime';
import { ClientSession } from '../core/ClientSession';
import { KeyAction, KeyInput, TextInput as TextInputMessage } from '../core/InputProtocol';
import { SessionConfig, VideoFrame } from '../core/Protocol';
import { GestureEvent } from '../input/GestureMapper';
import { ContentRect } from '../input/InputGeometry';
import { androidKeycode, ModifierTracker, unicodeFor } from '../input/KeyMapping';
import { InputOverlay } from '../ui/InputOverlay';
import { KeyboardDock } from '../ui/KeyboardDock';
import { VideoSurface } from '../ui/VideoSurface';
import { StatsOverlay } from '../ui/StatsOverlay';
import { MirageTheme } from '../ui/Theme';
import { GlassToolButton } from '../ui/GlassToolButton';

const DOMAIN = 0x0100;
const TAG = 'MirageStream';
const DECODER_OPEN_TIMEOUT_MS = 3000;
const DIAG_TIMEOUT_MS = 3000;

@Entry
@Component
struct StreamPage {
  @State private configWidth: number = Runtime.hasConfig ? Runtime.config.width : 16;
  @State private configHeight: number = Runtime.hasConfig ? Runtime.config.height : 9;
  @State private statusText: string = Runtime.hasConfig ? '' : '等待视频配置';
  @State private contentW: number = 0;
  @State private contentH: number = 0;
  @State private safeTop: number = 0;
  @State private safeBottom: number = 0;
  @State private safeLeft: number = 0;
  @State private safeRight: number = 0;
  @State private keyboardOn: boolean = false;
  @State private confirmDisconnect: boolean = false;
  @State private toolbarOpen: boolean = false;
  @State private gearQuiet: boolean = false;
  private gearTimer: number = -1;
  @State private debugOn: boolean = Runtime.debugOn;
  @State private inputOn: boolean = Runtime.inputOn;
  @State private capsOk: boolean = true;
  @State private gateEnabled: boolean = true;
  @State private gateReason: string = '';
  private surfaceId: string = '';
  private decoderOpen: boolean = false;
  private decoderPending: boolean = false;
  private decoderToken: number = 0;
  private openTimer: number = -1;
  private diagTimer: number = -1;
  private rxFrames: number = 0;
  private decodedFrames: number = 0;
  private tracker: ModifierTracker = new ModifierTracker();
  // 本页开始时的那条会话；退栈时只停它，不能误停 AUTO 降级新建的会话
  private ownedSession: ClientSession | null = null;
  // 降级重连可能在本页退栈前再次失败，防止连续 router.back() 多弹一层
  private closing: boolean = false;
  @State private waiting: boolean = false;
  @State private retryAvailable: boolean = Runtime.retryAvailable;
  @State private waitingText: string = '';
  @State private remainSec: number = 0;
  private waitDeadlineMs: number = 0;
  private waitTimer: number = -1;
  private confirmTimer: number = -1;
  private sizeListener: ((size: window.Size) => void) | null = null;
  private avoidListener: ((options: window.AvoidAreaOptions) => void) | null = null;
  private streamWindow: window.Window | null = null;

  aboutToAppear(): void {
    this.ownedSession = Runtime.session;
    this.retryAvailable = Runtime.retryAvailable;
    Runtime.onRetryAvailability = (available: boolean) => {
      this.retryAvailable = available;
    };
    this.applyWindow(true);
    // 旋转检测：display.on('change') 在真机上不回调，用窗口尺寸变化
    this.sizeListener = (size: window.Size): void => {
      const session = Runtime.session;
      if (session === null) {
        return;
      }
      try {
        const d = display.getDefaultDisplaySync();
        hilog.info(DOMAIN, TAG, 'window size %{public}dx%{public}d display %{public}dx%{public}d rot=%{public}d',
          size.width, size.height, d.width, d.height, d.rotation);
        session.updateScreen(d.width, d.height, d.rotation);
      } catch (err) {
        hilog.warn(DOMAIN, TAG, 'display query failed: %{public}s', (err as Error).message);
      }
    };
    this.avoidListener = (): void => {
      if (this.streamWindow !== null) {
        this.refreshSafeArea(this.streamWindow);
      }
    };
    const host = this.getUIContext().getHostContext();
    if (host !== null) {
      window.getLastWindow(host).then((win: window.Window) => {
        this.streamWindow = win;
        this.refreshSafeArea(win);
        if (this.avoidListener !== null) {
          win.on('avoidAreaChange', this.avoidListener);
        }
        if (this.sizeListener !== null) {
          win.on('windowSizeChange', this.sizeListener);
        }
      }).catch((err: Error) => {
        hilog.warn(DOMAIN, TAG, 'window listener failed: %{public}s', err.message);
      });
    }
    onEvent((event: DecoderEvent) => {
      if (event.kind === 'frame') {
        this.decodedFrames += 1;
        Runtime.stats.setDecodeMs(event.decodeMs);
      } else if (event.kind === 'dropped') {
        Runtime.stats.onDropped();
      } else if (event.kind === 'decoderError') {
        hilog.error(DOMAIN, TAG, 'decoder error: %{public}s', event.reason);
      }
    });
    Runtime.onConfig = (config: SessionConfig) => {
      Runtime.config = config;
      Runtime.hasConfig = true;
      this.ownedSession = Runtime.session;
      this.clearWait();
      // 旋转后服务端按新尺寸重建，解码器必须跟着重开
      const resized = this.decoderOpen &&
        (config.width !== this.configWidth || config.height !== this.configHeight);
      this.configWidth = config.width;
      this.configHeight = config.height;
      this.statusText = '';
      if (resized) {
        this.stopDecoder();
      }
      this.applyInputCaps();
      this.startDecoder();
    };
    Runtime.onVideo = (frame: VideoFrame) => {
      this.submitFrame(frame);
    };
    Runtime.onInputGate = (enabled: boolean, reason: string) => {
      this.gateEnabled = enabled;
      this.gateReason = reason;
      this.syncInput();
    };
    // 短暂断线时留在本页等重连，用遮罩 + 倒计时提示；到期才退回连接页
    Runtime.onWaiting = (message: string, deadlineMs: number) => {
      this.waitingText = message;
      this.waitDeadlineMs = deadlineMs;
      this.waiting = true;
      this.tickWait();
      if (this.waitTimer === -1) {
        this.waitTimer = setInterval(() => {
          this.tickWait();
        }, 500);
      }
    };
    // 会话彻底结束（重试耗尽或 Mac 侧关闭）后不能停在冻结的画面，退回连接页等待
    Runtime.onClosed = (reason: string) => {
      hilog.info(DOMAIN, TAG, 'session closed: %{public}s; back to connect', reason);
      if (this.closing) {
        return;
      }
      this.closing = true;
      router.back();
    };
    if (Runtime.hasConfig) {
      this.configWidth = Runtime.config.width;
      this.configHeight = Runtime.config.height;
      this.applyInputCaps();
      this.startDecoder();
    }
  }

  aboutToDisappear(): void {
    this.clearGearTimer();
    if (this.streamWindow !== null && this.sizeListener !== null) {
      try {
        this.streamWindow.off('windowSizeChange', this.sizeListener);
      } catch (err) {
        hilog.warn(DOMAIN, TAG, 'window off failed: %{public}s', (err as Error).message);
      }
    }
    if (this.streamWindow !== null && this.avoidListener !== null) {
      try {
        this.streamWindow.off('avoidAreaChange', this.avoidListener);
      } catch (err) {
        hilog.warn(DOMAIN, TAG, 'avoid area off failed: %{public}s', (err as Error).message);
      }
    }
    this.avoidListener = null;
    this.sizeListener = null;
    this.streamWindow = null;
    this.applyWindow(false);
    Runtime.onVideo = (frame: VideoFrame) => {
    };
    Runtime.onConfig = (config: SessionConfig) => {
    };
    Runtime.onInputGate = (enabled: boolean, reason: string) => {
    };
    Runtime.onClosed = (reason: string) => {
    };
    Runtime.onWaiting = (message: string, deadlineMs: number) => {
    };
    Runtime.onRetryAvailability = (available: boolean) => {
    };
    this.clearWait();
    if (this.confirmTimer !== -1) {
      clearTimeout(this.confirmTimer);
      this.confirmTimer = -1;
    }
    this.stopDecoder();
    const session = this.ownedSession;
    this.ownedSession = null;
    if (session !== null) {
      session.releaseAll();
      session.stop();
    }
    // 退栈回调可能比降级重连晚几百毫秒；此时 Runtime.session 已是新会话，不能清
    if (Runtime.session === session) {
      Runtime.session = null;
      Runtime.hasConfig = false;
    }
  }

  onPageShow(): void {
    this.setToolbarOpen(this.toolbarOpen);
  }

  onPageHide(): void {
    this.clearGearTimer();
    const session = Runtime.session;
    if (session !== null) {
      session.releaseAll();
    }
    this.tracker.reset();
  }

  private clearGearTimer(): void {
    if (this.gearTimer !== -1) {
      clearTimeout(this.gearTimer);
      this.gearTimer = -1;
    }
  }

  private setToolbarOpen(open: boolean): void {
    this.clearGearTimer();
    this.toolbarOpen = open;
    this.gearQuiet = false;
    if (!open) {
      this.gearTimer = setTimeout(() => {
        this.gearTimer = -1;
        this.gearQuiet = true;
      }, 3000);
    }
  }

  private refreshSafeArea(win: window.Window): void {
    try {
      const system = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const cutout = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_CUTOUT);
      this.safeTop = px2vp(Math.max(system.topRect.height, cutout.topRect.height));
      this.safeBottom = px2vp(Math.max(system.bottomRect.height, cutout.bottomRect.height));
      this.safeLeft = px2vp(Math.max(system.leftRect.width, cutout.leftRect.width));
      this.safeRight = px2vp(Math.max(system.rightRect.width, cutout.rightRect.width));
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'avoid area failed: %{public}s', (err as Error).message);
    }
  }

  private applyWindow(streaming: boolean): void {
    const context = this.getUIContext().getHostContext();
    if (context === null) {
      return;
    }
    window.getLastWindow(context).then(async (win: window.Window) => {
      await win.setWindowSystemBarEnable(streaming ? ['navigation'] : ['status', 'navigation']);
      await win.setWindowLayoutFullScreen(streaming);
      await win.setWindowKeepScreenOn(streaming);
      this.refreshSafeArea(win);
    }).catch((err: Error) => {
      hilog.warn(DOMAIN, TAG, 'window setup failed: %{public}s', err.message);
    });
  }

  private startDecoder(): void {
    if (this.decoderOpen || this.decoderPending || this.surfaceId.length === 0 || !Runtime.hasConfig) {
      return;
    }
    const config = Runtime.config;
    const token = ++this.decoderToken;
    this.decoderPending = true;
    // 打开在 codec 工作线程上执行；一直不回调说明那条线程卡住了，别让用户面对纯黑屏
    this.openTimer = setTimeout(() => {
      this.openTimer = -1;
      if (token === this.decoderToken && this.decoderPending) {
        this.statusText = '解码器启动超时，请断开重连';
      }
    }, DECODER_OPEN_TIMEOUT_MS);
    openDecoder(config.width, config.height, config.fps > 0 ? config.fps : 60, this.surfaceId,
      (opened: boolean) => {
        if (token !== this.decoderToken) {
          return;
        }
        this.clearOpenTimer();
        this.decoderPending = false;
        if (!opened) {
          hilog.error(DOMAIN, TAG, 'decoder open failed');
          return;
        }
        this.decoderOpen = true;
        hilog.info(DOMAIN, TAG, 'decoder opened %{public}dx%{public}d surface=%{public}s',
          config.width, config.height, this.surfaceId);
        this.startDiagWatch();
        const session = Runtime.session;
        if (session !== null) {
          session.requestKeyframe();
        }
      });
  }

  private stopDecoder(): void {
    this.clearOpenTimer();
    this.stopDiagWatch();
    if (!this.decoderOpen && !this.decoderPending) {
      return;
    }
    this.decoderOpen = false;
    this.decoderPending = false;
    this.decoderToken++;
    closeDecoder();
    hilog.info(DOMAIN, TAG, 'decoder closed');
  }

  private clearOpenTimer(): void {
    if (this.openTimer !== -1) {
      clearTimeout(this.openTimer);
      this.openTimer = -1;
    }
  }

  // 黑屏时唯一能自证的信息：帧到底有没有到、解码器有没有出图
  private startDiagWatch(): void {
    if (this.diagTimer !== -1) {
      return;
    }
    this.rxFrames = 0;
    this.decodedFrames = 0;
    this.diagTimer = setInterval(() => {
      if (this.decodedFrames > 0) {
        this.stopDiagWatch();
        this.statusText = '';
        return;
      }
      if (this.rxFrames > 0) {
        // Frames flow but nothing comes out: ask for an IDR instead of sitting
        // on a black screen — a decoder that started mid-stream may have missed
        // the parameter sets.
        this.statusText = `无画面：收到 ${this.rxFrames} 帧，解码 0 帧`;
        const session = Runtime.session;
        if (session !== null) {
          session.requestKeyframe();
        }
      } else {
        this.statusText = '无画面：未收到视频帧';
      }
    }, DIAG_TIMEOUT_MS);
  }

  private stopDiagWatch(): void {
    if (this.diagTimer !== -1) {
      clearInterval(this.diagTimer);
      this.diagTimer = -1;
    }
  }

  private submitFrame(frame: VideoFrame): void {
    this.rxFrames += 1;
    if (!this.decoderOpen) {
      return;
    }
    const data = frame.annexB;
    const buffer = data.buffer.slice(data.byteOffset, data.byteOffset + data.byteLength);
    const rc = submitVideo(buffer, frame.header.flags, frame.header.frameId, frame.header.captureTsMicros);
    if (rc < 0) {
      hilog.warn(DOMAIN, TAG, 'submit rejected %{public}d', rc);
    }
  }

  private inputActive(): boolean {
    return this.inputOn && this.capsOk && this.gateEnabled;
  }

  private applyInputCaps(): void {
    this.capsOk = (Runtime.config.inputCaps & 0x01) !== 0;
    this.syncInput();
  }

  private syncInput(): void {
    const session = Runtime.session;
    if (session !== null) {
      session.setInputEnabled(this.inputActive());
      session.setKeyboardEnabled(this.keyboardReady());
    }
  }

  private saveUi(): void {
    Runtime.debugOn = this.debugOn;
    Runtime.inputOn = this.inputOn;
    const store = Runtime.store;
    if (store !== null) {
      store.saveUi(this.debugOn, this.inputOn).catch((err: Error) => {
        hilog.warn(DOMAIN, TAG, 'save ui settings failed: %{public}s', err.message);
      });
    }
  }

  private keyboardReady(): boolean {
    return (Runtime.config.inputCaps & 0x06) !== 0 && this.gateEnabled;
  }

  private inputReady(): boolean {
    return this.capsOk && this.gateEnabled;
  }

  private toast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message });
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'toast failed: %{public}s', (err as Error).message);
    }
  }

  private toggleInput(): void {
    if (!this.capsOk) {
      this.toast('服务端未开放输入');
      return;
    }
    if (!this.gateEnabled) {
      this.toast(this.gateReason.length > 0 ? this.gateReason : '输入已暂停');
      return;
    }
    this.inputOn = !this.inputOn;
    this.syncInput();
    this.saveUi();
    this.toast(this.inputOn ? '触控已开启' : '触控已关闭');
  }

  private toggleKeyboard(): void {
    const on = !this.keyboardOn;
    this.setKeyboard(on);
    this.toast(on ? '键盘已打开' : '键盘已关闭');
  }

  private toggleDebug(): void {
    this.debugOn = !this.debugOn;
    this.saveUi();
    this.toast(this.debugOn ? '调试信息已开启' : '调试信息已关闭');
  }

  // 断开保留二次确认：第一次高亮，3 秒内再点才真正断开
  private requestDisconnect(): void {
    if (!this.confirmDisconnect) {
      this.confirmDisconnect = true;
      this.confirmTimer = setTimeout(() => {
        this.confirmTimer = -1;
        this.confirmDisconnect = false;
      }, 3000);
      this.toast('再点一次断开连接');
      return;
    }
    if (this.confirmTimer !== -1) {
      clearTimeout(this.confirmTimer);
      this.confirmTimer = -1;
    }
    this.confirmDisconnect = false;
    this.disconnect();
  }

  private disconnect(): void {
    const session = Runtime.session;
    if (session !== null) {
      session.releaseAll();
      session.stop();
    }
    Runtime.session = null;
    router.back();
  }

  private tickWait(): void {
    const left = Math.max(0, Math.ceil((this.waitDeadlineMs - Date.now()) / 1000));
    this.remainSec = left;
    if (left > 0) {
      return;
    }
    this.clearWait();
    if (!this.closing) {
      this.closing = true;
      router.back();
    }
  }

  private clearWait(): void {
    this.waiting = false;
    if (this.waitTimer !== -1) {
      clearInterval(this.waitTimer);
      this.waitTimer = -1;
    }
  }

  private setKeyboard(on: boolean): void {
    this.keyboardOn = on;
    if (on) {
      setTimeout(() => {
        try {
          this.getUIContext().getFocusController().requestFocus('mirageKb');
        } catch (err) {
          hilog.warn(DOMAIN, TAG, 'keyboard focus failed: %{public}s', (err as Error).message);
        }
      }, 100);
      return;
    }
    this.getUIContext().getFocusController().clearFocus();
    this.tracker.reset();
    const session = Runtime.session;
    if (session !== null) {
      session.releaseAll();
    }
  }

  private onHardwareKey(event: KeyEvent): void {
    if (event.type !== KeyType.Down && event.type !== KeyType.Up) {
      return;
    }
    const harmonyCode = event.keyCode;
    if (harmonyCode === 2 || harmonyCode === 16 || harmonyCode === 17 || harmonyCode === 23) {
      return;
    }
    const down = event.type === KeyType.Down;
    const modifiers = this.tracker.update(harmonyCode, down);
    const code = androidKeycode(harmonyCode);
    if (code === 0) {
      return;
    }
    const unicode = event.unicode !== undefined && event.unicode > 0 ? event.unicode :
      unicodeFor(code, modifiers);
    const session = Runtime.session;
    if (session === null) {
      return;
    }
    session.sendKey(new KeyInput(down ? KeyAction.DOWN : KeyAction.UP, modifiers, 0, code, unicode,
      Date.now() * 1000));
  }

  private sendText(text: string): void {
    const session = Runtime.session;
    if (session === null) {
      return;
    }
    session.sendText(new TextInputMessage(text, Date.now() * 1000));
  }

  private sendDelete(count: number): void {
    const session = Runtime.session;
    if (session === null) {
      return;
    }
    for (let i = 0; i < count; i++) {
      const ts = Date.now() * 1000;
      session.sendKey(new KeyInput(KeyAction.DOWN, 0, 0, 67, 0, ts));
      session.sendKey(new KeyInput(KeyAction.UP, 0, 0, 67, 0, ts));
    }
  }

  private dispatchEvents(events: GestureEvent[]): void {
    const session = Runtime.session;
    if (session === null) {
      return;
    }
    for (const event of events) {
      if (event.pointer !== null) {
        session.sendPointer(event.pointer);
      }
      if (event.scroll !== null) {
        session.sendScroll(event.scroll);
      }
    }
  }

  build() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      VideoSurface({
        configWidth: this.configWidth,
        configHeight: this.configHeight,
        onSurfaceReady: (surfaceId: string) => {
          this.surfaceId = surfaceId;
          hilog.info(DOMAIN, TAG, 'surface ready %{public}s', surfaceId);
          this.startDecoder();
        },
        onSurfaceDestroyed: () => {
          hilog.info(DOMAIN, TAG, 'surface destroyed');
          this.stopDecoder();
          this.surfaceId = '';
        },
        onContentRect: (rect: ContentRect) => {
          this.contentW = rect.width;
          this.contentH = rect.height;
        }
      })

      if (this.contentW > 0 && this.inputActive()) {
        Column() {
          InputOverlay({
            contentWidth: this.contentW,
            contentHeight: this.contentH,
            onEvents: (events: GestureEvent[]) => {
              this.dispatchEvents(events);
            }
          })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .hitTestBehavior(HitTestMode.Transparent)
      }

      if (this.keyboardOn) {
        KeyboardDock({
          inputEnabled: this.keyboardOn && this.keyboardReady(),
          onText: (text: string) => {
            this.sendText(text);
          },
          onDelete: (count: number) => {
            this.sendDelete(count);
          },
          onKey: (event: KeyEvent) => {
            this.onHardwareKey(event);
          }
        })
      }

      if (this.statusText.length > 0) {
        Column() {
          Text(this.statusText)
            .fontSize(15)
            .fontColor(MirageTheme.ink)
            .padding({ left: 16, right: 16, top: 12, bottom: 12 })
            .backgroundColor(MirageTheme.glass)
            .backgroundBlurStyle(BlurStyle.Thin, { colorMode: ThemeColorMode.LIGHT })
            .border({ width: 1, color: MirageTheme.edge })
            .borderRadius(12)
        }
        .width('100%')
        .height('100%')
        .padding(24)
        .justifyContent(FlexAlign.Center)
        .hitTestBehavior(HitTestMode.None)
      }

      if (this.debugOn && !this.waiting) {
        Column() {
          StatsOverlay()
        }
        .width(264)
        .constraintSize({ maxWidth: `calc(100% - ${24 + this.safeLeft + this.safeRight}vp)` })
        .alignItems(HorizontalAlign.Start)
        .position({ x: 12 + this.safeLeft, y: 12 + this.safeTop })
      }

      // 独立玻璃底板；横向工具条不遮住更多画面。
      Row({ space: 2 }) {
        if (this.toolbarOpen) {
          GlassToolButton({
            icon: $r('app.media.ic_input_normal'),
            activeIcon: $r('app.media.ic_input_active'),
            active: this.inputOn && this.inputReady(),
            label: this.inputOn ? '关闭触控输入' : '打开触控输入',
            onPress: () => {
              this.toggleInput();
            }
          })
          GlassToolButton({
            icon: $r('app.media.ic_keyboard_normal'),
            activeIcon: $r('app.media.ic_keyboard_active'),
            active: this.keyboardOn && this.keyboardReady(),
            label: this.keyboardOn ? '收起键盘' : '打开键盘',
            onPress: () => {
              this.toggleKeyboard();
            }
          })
          GlassToolButton({
            icon: $r('app.media.ic_debug_normal'),
            activeIcon: $r('app.media.ic_debug_active'),
            active: this.debugOn,
            label: this.debugOn ? '关闭调试信息' : '打开调试信息',
            onPress: () => {
              this.toggleDebug();
            }
          })
          GlassToolButton({
            icon: $r('app.media.ic_disconnect_normal'),
            activeIcon: $r('app.media.ic_disconnect_active'),
            active: this.confirmDisconnect,
            label: this.confirmDisconnect ? '再次点击断开连接' : '断开连接',
            onPress: () => {
              this.requestDisconnect();
            }
          })
          GlassToolButton({
            icon: $r('app.media.ic_close_normal'),
            activeIcon: $r('app.media.ic_close_active'),
            active: this.toolbarOpen,
            label: '收起投屏工具',
            onPress: () => {
              this.setToolbarOpen(false);
            }
          })
        } else {
          GlassToolButton({
            icon: $r('app.media.ic_settings_normal'),
            activeIcon: $r('app.media.ic_settings_active'),
            active: false,
            quiet: this.gearQuiet,
            label: '展开投屏工具',
            onPress: () => {
              this.setToolbarOpen(true);
            }
          })
        }
      }
      .margin({ bottom: 12 + this.safeBottom, right: 12 + this.safeRight })
      if (this.waiting) {
        Column() {
          Scroll() {
            Column() {
              Image($r('app.media.ic_retry'))
                .width(28)
                .height(28)
                .margin({ bottom: 18 })
              Text('连接已中断')
                .fontSize(22)
                .lineHeight(28)
                .fontWeight(FontWeight.Medium)
                .fontColor(MirageTheme.ink)
                .margin({ bottom: 8 })
              Text(this.waitingText)
                .fontSize(13)
                .lineHeight(20)
                .fontColor(MirageTheme.muted)
                .textAlign(TextAlign.Center)
                .margin({ bottom: 6 })
              Text(`等待重连 ${this.remainSec}s`)
                .fontSize(11)
                .lineHeight(16)
                .fontColor(MirageTheme.muted)
                .margin({ bottom: 24 })
              Button(this.retryAvailable ? '立即重连' : '重连中…', { type: ButtonType.Normal })
                .width(120)
                .height(48)
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(MirageTheme.ink)
                .backgroundColor('#CCFFFFFF')
                .border({ width: 1, color: '#33000000' })
                .borderRadius(10)
                .enabled(this.retryAvailable)
                .onClick(() => {
                  Runtime.retryNow();
                })
              Button('结束投屏', { type: ButtonType.Normal })
                .width(120)
                .height(48)
                .fontSize(14)
                .fontColor(MirageTheme.ink)
                .backgroundColor(Color.Transparent)
                .borderRadius(12)
                .margin({ top: 8 })
                .onClick(() => {
                  this.disconnect();
                })
            }
            .width('100%')
            .constraintSize({ maxWidth: 320 })
            .padding({ top: 24, bottom: 24 })
          }
          .width('100%')
          .height('100%')
          .align(Alignment.Center)
          .scrollBar(BarState.Auto)
        }
        .width('100%')
        .height('100%')
        .padding({
          left: 24 + this.safeLeft,
          right: 24 + this.safeRight,
          top: this.safeTop,
          bottom: this.safeBottom
        })
        .backgroundColor('#C9F1F1F1')
        .backgroundBlurStyle(BlurStyle.Thick, { colorMode: ThemeColorMode.LIGHT })
        .hitTestBehavior(HitTestMode.Default)
        .onTouch((event: TouchEvent) => {
          event.stopPropagation();
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Black)
    .focusable(true)
    .defaultFocus(true)
    .onKeyEvent((event: KeyEvent) => {
      if (!this.keyboardOn) {
        this.onHardwareKey(event);
      }
    })
  }
}
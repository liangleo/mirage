import { StatsSnapshot } from '../core/Stats';
import { Runtime } from '../core/Runtime';
import { MirageTheme } from './Theme';

@Component
export struct StatsOverlay {
  @State private snapshot: StatsSnapshot = new StatsSnapshot();
  @State private transport: string = '';
  @State private resolution: string = '--';
  @State private expanded: boolean = false;
  private timer: number = -1;

  aboutToAppear(): void {
    this.refresh();
    this.timer = setInterval(() => {
      this.refresh();
    }, 500);
  }

  aboutToDisappear(): void {
    if (this.timer !== -1) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  private refresh(): void {
    this.snapshot = Runtime.stats.snapshot();
    this.transport = Runtime.transportName.length > 0 ? Runtime.transportName : '连接中';
    this.resolution = Runtime.hasConfig ? `${Runtime.config.width}×${Runtime.config.height}` : '--';
  }

  private ready(): boolean {
    return this.snapshot.hasVideoSample;
  }

  private codecLabel(): string {
    if (this.snapshot.codec === 'HW') {
      return '硬件解码 · HW';
    }
    if (this.snapshot.codec === 'SW') {
      return '软件解码 · SW';
    }
    return this.snapshot.codec.length > 0 ? this.snapshot.codec : '等待有效样本';
  }

  build() {
    Column() {
      Row({ space: 6 }) {
        Text(this.transport).fontSize(11).fontWeight(FontWeight.Medium).fontColor(MirageTheme.ink)
          .layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.resolution).fontSize(10).fontColor(MirageTheme.ink)
        Button({ type: ButtonType.Normal }) {
          Image($r('app.media.ic_chevron')).width(14).height(14)
            .rotate({ angle: this.expanded ? -90 : 90 })
        }.width(48).height(48).backgroundColor(Color.Transparent).borderRadius(8)
          .accessibilityText(this.expanded ? '收起调试详情' : '展开调试详情')
          .onClick(() => {
            this.expanded = !this.expanded;
          })
      }.width('100%')
      Row({ space: 16 }) {
        HeadlineStat({ label: '帧率', value: this.ready() ? `${this.snapshot.fps}` : '--', unit: 'fps' })
          .layoutWeight(1)
        Divider().vertical(true).height(42).color(MirageTheme.line)
        HeadlineStat({ label: '端到端延迟', value: this.snapshot.e2eMs >= 0 ? `${this.snapshot.e2eMs}` : '--', unit: 'ms' })
          .layoutWeight(1)
      }.width('100%').padding({ bottom: 8 })
      Divider().color(MirageTheme.line)
      if (this.expanded) {
        Column({ space: 9 }) {
          Row({ space: 16 }) {
            DetailStat({ label: '码率', value: this.ready() ? this.snapshot.bitrateMbps.toFixed(1) : '--', unit: 'Mbps' })
              .layoutWeight(1)
            DetailStat({ label: '解码', value: this.snapshot.hasDecodeSample ? this.snapshot.decodeMs.toFixed(1) : '--', unit: 'ms' })
              .layoutWeight(1)
          }.width('100%')
          Row({ space: 16 }) {
            DetailStat({ label: '往返', value: this.snapshot.rttMs >= 0 ? `${this.snapshot.rttMs}` : '--', unit: 'ms' })
              .layoutWeight(1)
            DetailStat({ label: '丢帧', value: this.ready() ? `${this.snapshot.dropped}` : '--', unit: '帧' })
              .layoutWeight(1)
          }.width('100%')
        }.width('100%').padding({ top: 9, bottom: 6 })
      }
      Row({ space: 8 }) {
        Text(this.codecLabel()).fontSize(10).fontColor(MirageTheme.ink).layoutWeight(1)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.snapshot.e2eP95Ms >= 0 ? `p95 ${this.snapshot.e2eP95Ms} ms` : 'p95 --')
          .fontSize(10).fontColor(MirageTheme.ink)
      }.width('100%').padding({ top: 7 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ left: 12, right: 12, bottom: 10 })
    .linearGradient({ angle: 135, colors: [['#ADFFFFFF', 0], ['#99F7F7F7', 1]] })
    .backdropBlur(14)
    .border({ width: 1, color: '#DFFFFFFF' })
    .borderRadius(15)
    .shadow({ radius: 7, color: '#26000000', offsetY: 4 })
  }
}

@Component
struct HeadlineStat {
  label: string = '';
  unit: string = '';
  @Prop value: string = '--';

  build() {
    Column({ space: 3 }) {
      Text(this.label).fontSize(10).lineHeight(14).fontColor(MirageTheme.ink)
      Row({ space: 4 }) {
        Text(this.value).fontSize(26).lineHeight(30).fontWeight(FontWeight.Medium).fontColor(MirageTheme.ink)
        if (this.value !== '--') {
          Text(this.unit).fontSize(11).fontColor(MirageTheme.ink).padding({ bottom: 3 })
        }
      }.alignItems(VerticalAlign.Bottom)
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}

@Component
struct DetailStat {
  label: string = '';
  unit: string = '';
  @Prop value: string = '--';

  build() {
    Row({ space: 4 }) {
      Text(this.label).fontSize(10).fontColor(MirageTheme.ink).layoutWeight(1)
      Text(this.value === '--' ? this.value : `${this.value} ${this.unit}`)
        .fontSize(12).fontWeight(FontWeight.Medium).fontColor(MirageTheme.ink)
    }.width('100%').alignItems(VerticalAlign.Center)
  }
}

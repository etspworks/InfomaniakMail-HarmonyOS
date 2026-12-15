import { Pad } from '../../common/Styles';

const LOREM = 'Lorem ipsum dolor sit amet, consectetur adipiscing elit. Cras elementum justo quis neque iaculis, ' +
  'eget vehicula metus vulputate. Duis sit amet tempor nisl. Nulla ac semper risus, nec rutrum elit. Maecenas sed ' +
  'volutpat urna. Vestibulum varius ac orci eu eleifend. Sed at ullamcorper odio. Donec sodales, nisl vel ' +
  'pellentesque scelerisque, ligula justo efficitur ex, non vestibulum nisi purus sit amet dui. Praesent ultricies ' +
  'orci et enim hendrerit posuere eget quis leo. Mauris sit amet sollicitudin mi. Suspendisse volutpat odio ante, ' +
  'quis elementum massa congue sed. Sed varius varius tempus.';

const FONT_SIZE = 17; // .body
const LINE_HEIGHT = 22;
const BAR_HEIGHT = 12;
const DURATION = 1500; // Shimmer: 1.5 s
const BAND = 0.3; // Shimmer: bandSize 0.3
const FRAME = 33;

/**
 * MailCoreUI ShimmerView: the placeholder paragraph drawn as rounded bars, one per line
 * (SwiftUI .redacted(reason: .placeholder)), with a bright band sweeping across it
 * (.shimmering(): mask black 0.3 / black / black 0.3 moving from -band to 1 + band in 1.5 s).
 */
@ComponentV2
export struct ShimmerView {
  @Local lineWidths: number[] = [];
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private areaWidth: number = 0;
  private timer: number = -1;
  private start: number = 0;
  private ready: boolean = false;
  private rgb: string = '0,0,0';
  private alpha: number = 0.18;

  aboutToAppear(): void {
    try {
      const c = this.getUIContext().getHostContext()!.resourceManager.getColorSync($r('app.color.shimmerColor').id);
      this.alpha = ((c >>> 24) & 0xFF) / 255;
      this.rgb = `${(c >>> 16) & 0xFF},${(c >>> 8) & 0xFF},${c & 0xFF}`;
    } catch (e) {
      // the defaults above
    }
  }

  aboutToDisappear(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  /** Greedy word wrap of the placeholder text at the font size, as the Text would lay it out. */
  wrap(width: number): number[] {
    const ui = this.getUIContext();
    const measure = (s: string): number =>
      ui.px2vp(ui.getMeasureUtils().measureText({ textContent: s, fontSize: FONT_SIZE }) as number);
    const out: number[] = [];
    let line = '';
    LOREM.split(' ').forEach((word) => {
      const next = line.length === 0 ? word : `${line} ${word}`;
      if (line.length > 0 && measure(next) > width) {
        out.push(measure(line));
        line = word;
      } else {
        line = next;
      }
    });
    if (line.length > 0) {
      out.push(measure(line));
    }
    return out;
  }

  color(a: number): string {
    return `rgba(${this.rgb},${(this.alpha * a).toFixed(3)})`;
  }

  draw(): void {
    if (!this.ready || this.areaWidth <= 0 || this.lineWidths.length === 0) {
      return;
    }
    const t = ((Date.now() - this.start) % DURATION) / DURATION;
    const phase = -BAND + t * (1 + 2 * BAND);
    const w = this.areaWidth;
    const h = this.lineWidths.length * LINE_HEIGHT;
    // Each frame is drawn off screen and handed over whole, so a busy frame never shows a half-drawn canvas.
    const off = new OffscreenCanvas(w, h);
    const o = off.getContext('2d');
    const g = o.createLinearGradient((phase - BAND) * w, 0, (phase + BAND) * w, 0);
    g.addColorStop(0, this.color(0.3));
    g.addColorStop(0.5, this.color(1));
    g.addColorStop(1, this.color(0.3));
    o.fillStyle = g;
    this.lineWidths.forEach((lw, i) => {
      const y = i * LINE_HEIGHT + (LINE_HEIGHT - BAR_HEIGHT) / 2;
      o.beginPath();
      o.roundRect(0, y, Math.min(lw, w), BAR_HEIGHT, 4);
      o.fill();
    });
    this.ctx.transferFromImageBitmap(off.transferToImageBitmap());
  }

  build() {
    Column() {
      Canvas(this.ctx)
        .width('100%')
        .height(Math.max(1, this.lineWidths.length) * LINE_HEIGHT)
        .onReady(() => {
          this.ready = true;
          this.start = Date.now();
          if (this.timer < 0) {
            this.timer = setInterval(() => this.draw(), FRAME);
          }
          this.draw();
        })
        .onAreaChange((_o, n) => {
          const w = Number(n.width);
          if (w > 0 && Math.abs(w - this.areaWidth) > 1) {
            this.areaWidth = w;
            this.lineWidths = this.wrap(w);
          }
        })
    }
    .width('100%')
    .padding({ left: Pad.medium, right: Pad.medium })
  }
}

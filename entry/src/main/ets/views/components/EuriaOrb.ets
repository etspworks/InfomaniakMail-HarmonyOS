import { image } from '@kit.ImageKit';
import { Res } from '../../common/Res';

interface Bez {
  x: number | number[];
  y: number | number[];
}

interface Key {
  s: number[];
  t: number;
  o?: Bez;
  i?: Bez;
}

interface Prop {
  a: number;
  k: number[] | Key[];
}

interface Ks {
  p: Prop;
  a: Prop;
  s: Prop;
  o: Prop;
}

interface ImgLayer {
  refId: string;
  ks: Ks;
}

interface Asset {
  id: string;
  w?: number;
  h?: number;
  layers?: ImgLayer[];
}

interface Anim {
  op: number;
  fr: number;
  assets: Asset[];
}

function first(v: number | number[]): number {
  return typeof v === 'number' ? v : v[0];
}

/** Cubic bezier easing used by Lottie keyframes. */
function ease(x1: number, y1: number, x2: number, y2: number, t: number): number {
  let lo = 0;
  let hi = 1;
  let u = t;
  for (let i = 0; i < 20; i++) {
    u = (lo + hi) / 2;
    const x = 3 * (1 - u) * (1 - u) * u * x1 + 3 * (1 - u) * u * u * x2 + u * u * u;
    if (x < t) {
      lo = u;
    } else {
      hi = u;
    }
  }
  return 3 * (1 - u) * (1 - u) * u * y1 + 3 * (1 - u) * u * u * y2 + u * u * u;
}

function value(p: Prop, f: number): number[] {
  if (p.a === 0) {
    const k = p.k as number[];
    return typeof k[0] === 'number' ? k : [100];
  }
  const keys = p.k as Key[];
  if (f <= keys[0].t) {
    return keys[0].s;
  }
  for (let i = 0; i < keys.length - 1; i++) {
    const a = keys[i];
    const b = keys[i + 1];
    if (f < b.t) {
      const lin = (f - a.t) / (b.t - a.t);
      const e = a.o && a.i ? ease(first(a.o.x), first(a.o.y), first(a.i.x), first(a.i.y), lin) : lin;
      return a.s.map((v, j) => v + ((b.s[j] ?? v) - v) * e);
    }
  }
  return keys[keys.length - 1].s;
}

class OrbLayer {
  layer: ImgLayer;
  w: number;
  h: number;
  map: PixelMap | undefined = undefined;

  constructor(layer: ImgLayer, w: number, h: number) {
    this.layer = layer;
    this.w = w;
    this.h = h;
  }
}

let cachedLayers: OrbLayer[] | undefined = undefined;
let cachedAnim: Anim | undefined = undefined;

async function loadLayers(): Promise<OrbLayer[]> {
  if (cachedLayers) {
    return cachedLayers;
  }
  const anim = JSON.parse(Res.raw('euria/euria.json')) as Anim;
  cachedAnim = anim;
  const comp = anim.assets.find((a) => a.id === '1');
  const out: OrbLayer[] = [];
  for (const l of (comp?.layers ?? [])) {
    const asset = anim.assets.find((a) => a.id === l.refId);
    const w = asset?.w ?? 1000;
    const h = asset?.h ?? 1000;
    const o = new OrbLayer(l, w, h);
    try {
      const data = Res.mgr()?.getRawFileContentSync(`euria/${l.refId}.webp`);
      if (data) {
        const src = image.createImageSource(data.buffer.slice(data.byteOffset, data.byteOffset + data.byteLength));
        o.map = await src.createPixelMap({ desiredSize: { width: Math.ceil(w / 10), height: Math.ceil(h / 10) } });
        src.release();
      }
    } catch (e) {
    }
    out.push(o);
  }
  cachedLayers = out;
  return out;
}

/** EuriaAnimationView of the iOS app: the euria.lottie orb (image layers, circle mask), played with auto-reverse. */
@ComponentV2
export struct EuriaOrb {
  @Param dim: number = 24;
  @Param playing: boolean = true;
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private layers: OrbLayer[] = [];
  private timer: number = -1;
  private frame: number = 0;
  private dir: number = 1;

  aboutToAppear(): void {
    loadLayers().then((l) => {
      this.layers = l;
      this.draw();
      this.start();
    });
  }

  aboutToDisappear(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  private start(): void {
    if (!this.playing || this.timer >= 0) {
      return;
    }
    const op = cachedAnim?.op ?? 144;
    this.timer = setInterval(() => {
      this.frame += this.dir;
      if (this.frame >= op || this.frame <= 0) {
        this.dir = -this.dir;
      }
      this.draw();
    }, 1000 / (cachedAnim?.fr ?? 30));
  }

  private draw(): void {
    const c = this.ctx;
    const k = this.dim / 1000;
    c.clearRect(0, 0, this.dim, this.dim);
    c.save();
    // Main layer: anchor 500, scale 125 %, position 500.
    c.scale(k, k);
    c.translate(500, 500);
    c.scale(1.25, 1.25);
    c.translate(-500, -500);
    c.beginPath();
    c.arc(500, 500, 400, 0, Math.PI * 2);
    c.clip();
    const f = this.frame / 0.6; // precomp time stretch (sr 0.6)
    for (let i = this.layers.length - 1; i >= 0; i--) {
      const l = this.layers[i];
      if (!l.map) {
        continue;
      }
      const p = value(l.layer.ks.p, f);
      const a = value(l.layer.ks.a, f);
      const s = value(l.layer.ks.s, f);
      const o = value(l.layer.ks.o, f);
      c.save();
      c.globalAlpha = o[0] / 100;
      c.translate(p[0], p[1]);
      c.scale(s[0] / 100, (s[1] ?? s[0]) / 100);
      c.translate(-a[0], -a[1]);
      c.drawImage(l.map, 0, 0, l.w, l.h);
      c.restore();
    }
    c.restore();
  }

  build() {
    Canvas(this.ctx)
      .width(this.dim)
      .height(this.dim)
      .onReady(() => this.draw())
  }
}

import { util } from '@kit.ArkTS';
import { image } from '@kit.ImageKit';
import { Res } from '../../common/Res';
import { settings } from '../../common/Settings';
import { appState } from '../../state/AppState';

interface LEase {
  x: number | number[];
  y: number | number[];
}

interface LKf {
  t: number;
  s?: Object;
  e?: Object;
  to?: number[];
  ti?: number[];
  i?: LEase;
  o?: LEase;
  h?: number;
}

interface LProp {
  a?: number;
  k: Object;
}

interface LPath {
  i: number[][];
  o: number[][];
  v: number[][];
  c: boolean;
}

interface LShape {
  ty: string;
  nm?: string;
  it?: LShape[];
  ks?: LProp;
  c?: LProp;
  o?: LProp;
  w?: LProp;
  s?: LProp;
  p?: LProp;
  r?: LProp;
  a?: LProp;
  hd?: boolean;
  // polystar
  sy?: number;
  pt?: LProp;
  or?: LProp;
  ir?: LProp;
  // repeater
  tr?: LShape;
  so?: LProp;
  eo?: LProp;
}

interface LTransform {
  a?: LProp;
  p?: LProp;
  s?: LProp;
  r?: LProp;
  o?: LProp;
}

interface LLayer {
  ty: number;
  nm: string;
  ind?: number;
  parent?: number;
  ip: number;
  op: number;
  ks: LTransform;
  shapes?: LShape[];
  tt?: number;
  td?: number;
  hd?: boolean;
  refId?: string;
  st?: number;
}

interface LAsset {
  id: string;
  p?: string;
  w?: number;
  h?: number;
  layers?: LLayer[];
}

interface LAnim {
  w: number;
  h: number;
  fr: number;
  ip: number;
  op: number;
  layers: LLayer[];
  assets?: LAsset[];
}

type ColorOverride = string[];

class M {
  a: number = 1;
  b: number = 0;
  c: number = 0;
  d: number = 1;
  e: number = 0;
  f: number = 0;

  static of(a: number, b: number, c: number, d: number, e: number, f: number): M {
    const m = new M();
    m.a = a;
    m.b = b;
    m.c = c;
    m.d = d;
    m.e = e;
    m.f = f;
    return m;
  }

  mul(o: M): M {
    return M.of(this.a * o.a + this.c * o.b, this.b * o.a + this.d * o.b, this.a * o.c + this.c * o.d,
      this.b * o.c + this.d * o.d, this.a * o.e + this.c * o.f + this.e, this.b * o.e + this.d * o.f + this.f);
  }

  x(px: number, py: number): number {
    return this.a * px + this.c * py + this.e;
  }

  y(px: number, py: number): number {
    return this.b * px + this.d * py + this.f;
  }
}

function bezierEase(x1: number, y1: number, x2: number, y2: number, t: number): number {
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

function first(v: number | number[]): number {
  return Array.isArray(v) ? (v as number[])[0] : v as number;
}

function lerpVal(a: Object, b: Object, p: number): Object {
  if (typeof a === 'number') {
    return (a as number) + ((b as number) - (a as number)) * p;
  }
  if (Array.isArray(a)) {
    const arr = a as Object[];
    if (arr.length > 0 && typeof arr[0] === 'object' && !Array.isArray(arr[0])) {
      // path
      const pa = arr[0] as LPath;
      const pb = (b as Object[])[0] as LPath;
      const r: LPath = {
        i: pa.i.map((pt, k) => [pt[0] + (pb.i[k][0] - pt[0]) * p, pt[1] + (pb.i[k][1] - pt[1]) * p]),
        o: pa.o.map((pt, k) => [pt[0] + (pb.o[k][0] - pt[0]) * p, pt[1] + (pb.o[k][1] - pt[1]) * p]),
        v: pa.v.map((pt, k) => [pt[0] + (pb.v[k][0] - pt[0]) * p, pt[1] + (pb.v[k][1] - pt[1]) * p]),
        c: pa.c
      };
      return [r];
    }
    const na = a as number[];
    const nb = b as number[];
    return na.map((v, k) => v + ((nb[k] ?? v) - v) * p);
  }
  return a;
}

function val(prop: LProp | undefined, t: number, def: Object): Object {
  if (!prop) {
    return def;
  }
  const k = prop.k;
  if (prop.a !== 1 || !Array.isArray(k)) {
    return k;
  }
  const kfs = k as LKf[];
  if (kfs.length === 0 || kfs[0].t === undefined) {
    return k;
  }
  if (t <= kfs[0].t) {
    return kfs[0].s ?? def;
  }
  for (let n = 0; n < kfs.length - 1; n++) {
    const a = kfs[n];
    const b = kfs[n + 1];
    if (t >= a.t && t < b.t) {
      const s = a.s ?? def;
      const e = a.e ?? b.s ?? s;
      if (a.h === 1) {
        return s;
      }
      let p = (t - a.t) / (b.t - a.t);
      if (a.o && a.i) {
        p = bezierEase(first(a.o.x), first(a.o.y), first(a.i.x), first(a.i.y), p);
      }
      if (a.to && a.ti && Array.isArray(s) && Array.isArray(e) && typeof (s as number[])[0] === 'number') {
        // Spatial curve (motion path): cubic through s, s + to, e + ti, e.
        const sa = s as number[];
        const ea = e as number[];
        const to = a.to;
        const ti = a.ti;
        const u = 1 - p;
        return sa.map((v0, k) => {
          const v3 = ea[k] ?? v0;
          const v1 = v0 + (to[k] ?? 0);
          const v2 = v3 + (ti[k] ?? 0);
          return u * u * u * v0 + 3 * u * u * p * v1 + 3 * u * p * p * v2 + p * p * p * v3;
        });
      }
      return lerpVal(s, e, p);
    }
  }
  const last = kfs[kfs.length - 1];
  if (last.s !== undefined) {
    return last.s;
  }
  const prev = kfs.length > 1 ? kfs[kfs.length - 2] : last;
  return prev.e ?? prev.s ?? def;
}

function num(prop: LProp | undefined, t: number, def: number): number {
  const v = val(prop, t, def);
  return Array.isArray(v) ? (v as number[])[0] : v as number;
}

function vec(prop: LProp | undefined, t: number, def: number[]): number[] {
  const v = val(prop, t, def);
  return Array.isArray(v) ? v as number[] : [v as number, v as number];
}

function transformMatrix(tr: LTransform | LShape, t: number): M {
  const p = vec(tr.p, t, [0, 0]);
  const a = vec(tr.a, t, [0, 0]);
  const s = vec(tr.s, t, [100, 100]);
  const r = num(tr.r, t, 0) * Math.PI / 180;
  const cos = Math.cos(r);
  const sin = Math.sin(r);
  const sx = s[0] / 100;
  const sy = s[1] / 100;
  // T(p) * R * S * T(-a)
  return M.of(1, 0, 0, 1, p[0], p[1]).mul(M.of(cos * sx, sin * sx, -sin * sy, cos * sy, 0, 0))
    .mul(M.of(1, 0, 0, 1, -a[0], -a[1]));
}

/** Copy n of a repeater: T(p*n) T(a) R(r*n) S(s^n) T(-a). */
function repeaterMatrix(tr: LShape, t: number, n: number): M {
  const p = vec(tr.p, t, [0, 0]);
  const a = vec(tr.a, t, [0, 0]);
  const s = vec(tr.s, t, [100, 100]);
  const r = num(tr.r, t, 0) * n * Math.PI / 180;
  const sx = Math.pow(s[0] / 100, n);
  const sy = Math.pow(s[1] / 100, n);
  const cos = Math.cos(r);
  const sin = Math.sin(r);
  return M.of(1, 0, 0, 1, p[0] * n + a[0], p[1] * n + a[1]).mul(M.of(cos * sx, sin * sx, -sin * sy, cos * sy, 0, 0))
    .mul(M.of(1, 0, 0, 1, -a[0], -a[1]));
}

/** Small Lottie player on a Canvas (shape layers, groups, paths, rects, polystars, repeaters, fills, strokes,
 * alpha matte, precomps, embedded images). */
@ComponentV2
export struct LottieView {
  @Param file: string = '';
  @Param loopStart: number = 0;
  @Param loopEnd: number = 0;
  @Param playing: boolean = false;
  @Param colorKey: string = '';
  private settingsR: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settingsR);
  private anim: LAnim | undefined = undefined;
  private overrides: ColorOverride[] = [];
  private frame: number = 0;
  private timer: number = -1;
  private introDone: boolean = false;
  private cw: number = 0;
  private ch: number = 0;
  private images: Map<string, PixelMap> = new Map();
  /** Play once from the start, then call onFinished (iOS .playing(loopMode: .playOnce) + animationDidFinish). */
  @Param once: boolean = false;
  @Event onFinished: () => void = () => {
  };

  aboutToAppear(): void {
    try {
      const data = Res.mgr()?.getRawFileContentSync(`${this.file}.json`);
      if (data) {
        this.anim = JSON.parse(util.TextDecoder.create('utf-8').decodeToString(data)) as LAnim;
      }
    } catch (e) {
      this.anim = undefined;
    }
    this.loadImages();
    this.loadOverrides();
    this.frame = 0;
    if (this.playing) {
      this.start();
    }
  }

  aboutToDisappear(): void {
    this.stop();
    this.images.forEach((pm) => pm.release());
    this.images.clear();
  }

  /** Embedded images (assets with a data: URI) become pixel maps. */
  private loadImages(): void {
    (this.anim?.assets ?? []).forEach((a) => {
      if (!a.p || !a.p.startsWith('data:image') || (a.w ?? 0) <= 1) {
        return;
      }
      try {
        const b64 = a.p.substring(a.p.indexOf(',') + 1);
        const bytes = new util.Base64Helper().decodeSync(b64);
        const src = image.createImageSource(bytes.buffer as ArrayBuffer);
        this.images.set(a.id, src.createPixelMapSync());
        src.release();
      } catch (e) {
        // the layer is just not drawn
      }
    });
  }

  @Monitor('playing')
  onPlaying(): void {
    if (this.playing) {
      this.start();
    } else {
      this.stop();
    }
  }

  @Monitor('colorKey')
  onColors(): void {
    this.loadOverrides();
    this.draw();
  }

  private loadOverrides(): void {
    this.overrides = [];
    const m = /illu_onboarding_(\d)/.exec(this.file);
    if (!m) {
      return;
    }
    try {
      const data = Res.mgr()?.getRawFileContentSync('illu_colors.json');
      if (data) {
        const all = JSON.parse(
          util.TextDecoder.create('utf-8').decodeToString(data)
        ) as Record<string, ColorOverride[]>;
        this.overrides = all[`${m[1]}_${settings.accentColor === 'blue' ? 'blue' : 'pink'}`] ?? [];
      }
    } catch (e) {
      this.overrides = [];
    }
  }

  private start(): void {
    if (this.timer >= 0 || !this.anim) {
      return;
    }
    const fr = this.anim.fr;
    this.timer = setInterval(() => {
      this.frame += 1;
      const end = this.loopEnd > 0 ? this.loopEnd : (this.anim?.op ?? 0);
      if (this.once && this.frame >= end) {
        this.stop();
        this.onFinished();
        return;
      }
      if (this.frame >= end) {
        this.frame = this.loopStart;
        this.introDone = true;
      }
      this.draw();
    }, 1000 / fr);
  }

  private stop(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  private colorFor(layer: string, group: string, item: string, def: number[]): string {
    for (let i = this.overrides.length - 1; i >= 0; i--) {
      const o = this.overrides[i];
      if (o[0] === layer && o[1] === group && o[2] === item) {
        return appState.darkMode ? o[4] : o[3];
      }
    }
    const r = Math.round((def[0] ?? 0) * 255);
    const g = Math.round((def[1] ?? 0) * 255);
    const b = Math.round((def[2] ?? 0) * 255);
    return `rgb(${r},${g},${b})`;
  }

  private layerMatrix(l: LLayer, t: number, layers: LLayer[]): M {
    let m = transformMatrix(l.ks, t);
    let parentId = l.parent;
    let guard = 0;
    while (parentId !== undefined && guard < 10) {
      const p = layers.find((x) => x.ind === parentId);
      if (!p) {
        break;
      }
      m = transformMatrix(p.ks, t).mul(m);
      parentId = p.parent;
      guard++;
    }
    return m;
  }

  private buildPath(path: Path2D, shape: LShape, m: M, t: number): void {
    if (shape.ty === 'sh') {
      const v = val(shape.ks, t, []);
      const pd = (Array.isArray(v) ? (v as Object[])[0] : v) as LPath;
      if (!pd || !pd.v || pd.v.length === 0) {
        return;
      }
      const n = pd.v.length;
      path.moveTo(m.x(pd.v[0][0], pd.v[0][1]), m.y(pd.v[0][0], pd.v[0][1]));
      const segs = pd.c ? n : n - 1;
      for (let k = 0; k < segs; k++) {
        const a = pd.v[k];
        const b = pd.v[(k + 1) % n];
        const c1x = a[0] + pd.o[k][0];
        const c1y = a[1] + pd.o[k][1];
        const c2x = b[0] + pd.i[(k + 1) % n][0];
        const c2y = b[1] + pd.i[(k + 1) % n][1];
        path.bezierCurveTo(
          m.x(c1x, c1y),
          m.y(c1x, c1y),
          m.x(c2x, c2y),
          m.y(c2x, c2y),
          m.x(b[0], b[1]),
          m.y(b[0], b[1])
        );
      }
      if (pd.c) {
        path.closePath();
      }
    } else if (shape.ty === 'rc') {
      const s = vec(shape.s, t, [0, 0]);
      const p = vec(shape.p, t, [0, 0]);
      const x0 = p[0] - s[0] / 2;
      const y0 = p[1] - s[1] / 2;
      const pts = [[x0, y0], [x0 + s[0], y0], [x0 + s[0], y0 + s[1]], [x0, y0 + s[1]]];
      path.moveTo(m.x(pts[0][0], pts[0][1]), m.y(pts[0][0], pts[0][1]));
      for (let k = 1; k < 4; k++) {
        path.lineTo(m.x(pts[k][0], pts[k][1]), m.y(pts[k][0], pts[k][1]));
      }
      path.closePath();
    } else if (shape.ty === 'sr') {
      const pts = Math.max(3, Math.round(num(shape.pt, t, 5)));
      const p = vec(shape.p, t, [0, 0]);
      const outer = num(shape.or, t, 0);
      const inner = num(shape.ir, t, 0);
      const star = shape.sy === 1;
      const count = star ? pts * 2 : pts;
      const rot = num(shape.r, t, 0) * Math.PI / 180 - Math.PI / 2;
      for (let k = 0; k < count; k++) {
        const rad = star && k % 2 === 1 ? inner : outer;
        const ang = rot + k * 2 * Math.PI / count;
        const x = p[0] + rad * Math.cos(ang);
        const y = p[1] + rad * Math.sin(ang);
        if (k === 0) {
          path.moveTo(m.x(x, y), m.y(x, y));
        } else {
          path.lineTo(m.x(x, y), m.y(x, y));
        }
      }
      path.closePath();
    }
  }

  private drawGroup(
    items: LShape[],
    m: M,
    t: number,
    opacity: number,
    layerName: string,
    topGroup: string,
    inheritedFill: LShape | undefined,
    inheritedStroke: LShape | undefined,
    clip: boolean,
    clipPath: Path2D | undefined
  ): void {
    const tr = items.find((s) => s.ty === 'tr');
    const gm = tr ? m.mul(transformMatrix(tr, t)) : m;
    const gop = tr ? opacity * num(tr.o, t, 100) / 100 : opacity;
    const fill = items.find((s) => s.ty === 'fl' && !s.hd) ?? inheritedFill;
    const stroke = items.find((s) => s.ty === 'st' && !s.hd) ?? inheritedStroke;
    const path = new Path2D();
    let any = false;
    items.forEach((s) => {
      if ((s.ty === 'sh' || s.ty === 'rc' || s.ty === 'sr') && !s.hd) {
        this.buildPath(path, s, gm, t);
        any = true;
      }
    });
    if (any && clip && clipPath) {
      clipPath.addPath(path);
    } else if (any) {
      this.paint(path, items, fill, stroke, gm, t, gop, layerName, topGroup);
    }
    this.drawSubGroups(items, gm, t, gop, layerName, topGroup, fill, stroke, clip, clipPath);
  }

  /** The groups of a list, bottom first; a repeater repeats the groups listed before it. */
  private drawSubGroups(items: LShape[], m: M, t: number, op: number, layerName: string, topGroup: string,
    fill: LShape | undefined, stroke: LShape | undefined, clip: boolean, clipPath: Path2D | undefined): void {
    const rpIndex = items.findIndex((s) => s.ty === 'rp' && !s.hd);
    if (rpIndex >= 0) {
      const rp = items[rpIndex];
      const copies = Math.max(0, Math.round(num(rp.c, t, 1)));
      const offset = num(rp.o, t, 0);
      const before = items.slice(0, rpIndex);
      for (let n = copies - 1; n >= 0; n--) {
        const so = rp.tr ? num(rp.tr.so, t, 100) / 100 : 1;
        const eo = rp.tr ? num(rp.tr.eo, t, 100) / 100 : 1;
        const f = copies > 1 ? n / (copies - 1) : 0;
        const cm = rp.tr ? m.mul(repeaterMatrix(rp.tr, t, n + offset)) : m;
        this.drawSubGroups(before, cm, t, op * (so + (eo - so) * f), layerName, topGroup, fill, stroke, clip, clipPath);
      }
      this.drawSubGroups(items.slice(rpIndex + 1), m, t, op, layerName, topGroup, fill, stroke, clip, clipPath);
      return;
    }
    for (let i = items.length - 1; i >= 0; i--) {
      const s = items[i];
      if (!s.hd && s.ty === 'gr' && s.it) {
        this.drawGroup(s.it, m, t, op, layerName, topGroup.length > 0 ? topGroup : (s.nm ?? ''), fill, stroke, clip,
          clipPath);
      }
    }
  }

  private paint(path: Path2D, items: LShape[], fill: LShape | undefined, stroke: LShape | undefined, gm: M, t: number,
    gop: number, layerName: string, topGroup: string): void {
    if (fill) {
      const c = vec(fill.c, t, [0, 0, 0, 1]);
      this.ctx.globalAlpha = gop * num(fill.o, t, 100) / 100;
      this.ctx.fillStyle = this.colorFor(layerName, topGroup, fill.nm ?? '', c);
      this.ctx.fill(path);
    }
    if (stroke) {
      const w = num(stroke.w, t, 0);
      if (w > 0) {
        const c = vec(stroke.c, t, [0, 0, 0, 1]);
        this.ctx.globalAlpha = gop * num(stroke.o, t, 100) / 100;
        this.ctx.strokeStyle = this.colorFor(layerName, topGroup, stroke.nm ?? '', c);
        const scale = Math.sqrt(Math.abs(gm.a * gm.d - gm.b * gm.c));
        this.ctx.lineWidth = w * scale;
        this.ctx.lineCap = 'round';
        this.ctx.lineJoin = 'round';
        this.ctx.stroke(path);
      }
    }
  }

  draw(): void {
    const a = this.anim;
    if (!a || this.cw <= 0) {
      return;
    }
    this.ctx.clearRect(0, 0, this.cw, this.ch);
    const scale = Math.min(this.cw / a.w, this.ch / a.h);
    const base = M.of(scale, 0, 0, scale, (this.cw - a.w * scale) / 2, (this.ch - a.h * scale) / 2);
    this.drawLayers(a.layers, this.frame, base, 1, 0);
    this.ctx.globalAlpha = 1;
  }

  private drawLayers(layers: LLayer[], t: number, base: M, parentOpacity: number, depth: number): void {
    let matte: Path2D | undefined = undefined;
    for (let i = layers.length - 1; i >= 0; i--) {
      const l = layers[i];
      if (l.hd || t < l.ip || t >= l.op) {
        continue;
      }
      const m = base.mul(this.layerMatrix(l, t, layers));
      const op = parentOpacity * num(l.ks.o, t, 100) / 100;
      if (l.ty === 0) {
        // Precomp: its own layers on the layer's time (starting at st).
        const asset = (this.anim?.assets ?? []).find((x) => x.id === l.refId);
        if (asset?.layers && depth < 5) {
          this.drawLayers(asset.layers, t - (l.st ?? 0), m, op, depth + 1);
        }
        continue;
      }
      if (l.ty === 2) {
        const pm = l.refId ? this.images.get(l.refId) : undefined;
        if (pm) {
          this.ctx.save();
          this.ctx.globalAlpha = op;
          this.ctx.setTransform(m.a, m.b, m.c, m.d, m.e, m.f);
          const info = pm.getImageInfoSync();
          this.ctx.drawImage(pm, 0, 0, info.size.width, info.size.height);
          this.ctx.restore();
        }
        continue;
      }
      if (l.ty !== 4 || !l.shapes) {
        continue;
      }
      if (l.td === 1) {
        const mp = new Path2D();
        l.shapes.forEach((s) => {
          if (s.ty === 'gr' && s.it) {
            this.drawGroup(s.it, m, t, op, l.nm, '', undefined, undefined, true, mp);
          }
        });
        matte = mp;
        continue;
      }
      this.ctx.save();
      if (l.tt && matte) {
        this.ctx.clip(matte);
      }
      if (l.shapes.some((s) => s.ty === 'rp')) {
        this.drawSubGroups(l.shapes, m, t, op, l.nm, '', undefined, undefined, false, undefined);
      } else {
        for (let k = l.shapes.length - 1; k >= 0; k--) {
          const s = l.shapes[k];
          if (s.ty === 'gr' && s.it && !s.hd) {
            this.drawGroup(s.it, m, t, op, l.nm, s.nm ?? '', undefined, undefined, false, undefined);
          }
        }
      }
      this.ctx.restore();
      if (l.tt) {
        matte = undefined;
      }
    }
  }

  build() {
    Canvas(this.ctx)
      .width('100%')
      .height('100%')
      .onAreaChange((_o: Area, n: Area) => {
        this.cw = Number(n.width);
        this.ch = Number(n.height);
        this.draw();
      })
      .onReady(() => this.draw())
  }
}

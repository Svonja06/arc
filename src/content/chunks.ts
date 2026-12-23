import type { ChunkBuild, ChunkDef, Crystal, Hazard, Mover, Polyline, TrackPoint } from "../core/types";

let seq = 0;
function nid(prefix: string): string {
  seq += 1;
  return `${prefix}-${seq}`;
}

export function resetChunkIds(): void {
  seq = 0;
}

function line(x0: number, y0: number, x1: number, y1: number, step = 18): TrackPoint[] {
  const dx = x1 - x0;
  const dy = y1 - y0;
  const len = Math.hypot(dx, dy);
  const n = Math.max(1, Math.round(len / step));
  const pts: TrackPoint[] = [];
  for (let i = 0; i <= n; i++) {
    const t = i / n;
    pts.push({ x: x0 + dx * t, y: y0 + dy * t });
  }
  return pts;
}

function concat(...parts: TrackPoint[][]): TrackPoint[] {
  const out: TrackPoint[] = [];
  for (const part of parts) {
    for (const p of part) {
      const last = out[out.length - 1];
      if (last && Math.hypot(last.x - p.x, last.y - p.y) < 0.4) continue;
      out.push({ x: p.x, y: p.y });
    }
  }
  return out;
}

function wave(x0: number, y0: number, length: number, amp: number, cycles: number): TrackPoint[] {
  const n = Math.max(8, Math.round(length / 16));
  const pts: TrackPoint[] = [];
  for (let i = 0; i <= n; i++) {
    const t = i / n;
    pts.push({
      x: x0 + length * t,
      y: y0 + Math.sin(t * Math.PI * 2 * cycles) * amp,
    });
  }
  return pts;
}

function ramp(x0: number, y0: number, length: number, rise: number): TrackPoint[] {
  const n = Math.max(6, Math.round(length / 14));
  const pts: TrackPoint[] = [];
  for (let i = 0; i <= n; i++) {
    const t = i / n;
    const s = t * t * (3 - 2 * t);
    pts.push({ x: x0 + length * t, y: y0 - rise * s });
  }
  return pts;
}

function slope(x0: number, y0: number, length: number, drop: number): TrackPoint[] {
  return line(x0, y0, x0 + length, y0 + drop, 16);
}

function loopPoints(cx: number, cy: number, r: number, steps = 48): TrackPoint[] {
  const pts: TrackPoint[] = [];
  for (let i = 0; i <= steps; i++) {
    const t = i / steps;
    const ang = Math.PI / 2 - t * Math.PI * 2;
    pts.push({ x: cx + Math.cos(ang) * r, y: cy + Math.sin(ang) * r });
  }
  return pts;
}

function crystalsAlong(points: TrackPoint[], every: number, lift: number, prefix: string): Crystal[] {
  const out: Crystal[] = [];
  let dist = 0;
  let next = every * 0.5;
  for (let i = 1; i < points.length; i++) {
    const a = points[i - 1]!;
    const b = points[i]!;
    dist += Math.hypot(b.x - a.x, b.y - a.y);
    if (dist >= next) {
      out.push({ id: nid(prefix), x: b.x, y: b.y - lift, taken: false });
      next += every;
    }
  }
  return out;
}

function poly(id: string, points: TrackPoint[], extra: Partial<Polyline> = {}): Polyline {
  return { id, points, ...extra };
}

function empty(): ChunkBuild {
  return { polylines: [], hazards: [], crystals: [], movers: [] };
}

function shift(build: ChunkBuild, ox: number, oy: number): ChunkBuild {
  const mapP = (p: TrackPoint) => ({ x: p.x + ox, y: p.y + oy });
  return {
    polylines: build.polylines.map((pl) => ({ ...pl, points: pl.points.map(mapP) })),
    hazards: build.hazards.map((h) => ({ ...h, x: h.x + ox, y: h.y + oy })),
    crystals: build.crystals.map((c) => ({ ...c, x: c.x + ox, y: c.y + oy })),
    movers: build.movers.map((m) => ({ ...m, x: m.x + ox, y: m.y + oy })),
  };
}

function starterRunway(): ChunkBuild {
  const pts = concat(line(0, 0, 80, 0), wave(80, 0, 520, 18, 2), line(600, 0, 720, 0));
  return {
    polylines: [poly("runway", pts)],
    hazards: [],
    crystals: crystalsAlong(pts, 90, 46, "arc"),
    movers: [],
  };
}

function boosterCliff(): ChunkBuild {
  const approach = line(0, 0, 180, 0);
  const boost = line(180, 0, 300, 0);
  const launch = ramp(300, 0, 170, 78);
  const land = concat(slope(860, 48, 100, -48), line(960, 0, 1120, 0));
  const crystals: Crystal[] = [];
  for (let i = 0; i < 6; i++) {
    const t = i / 5;
    crystals.push({
      id: nid("arc"),
      x: 470 + t * 360,
      y: -150 - Math.sin(t * Math.PI) * 70,
      taken: false,
    });
  }
  return {
    polylines: [
      poly("cliff-in", concat(approach, boost, launch), { booster: false }),
      poly("cliff-boost", boost, { booster: true }),
      poly("cliff-out", land),
    ],
    hazards: [],
    crystals,
    movers: [],
  };
}

function neonLoop(): ChunkBuild {
  const r = 128;
  const cx = 430;
  const cy = -r;
  const lead = line(0, 0, 250, 0);
  const boost = line(250, 0, 360, 0);
  const loop = loopPoints(cx, cy, r, 56);
  const exit = line(cx + 8, 0, 860, 0);
  const crystals: Crystal[] = [];
  for (let i = 0; i < 7; i++) {
    const t = 0.18 + (i / 6) * 0.64;
    const ang = Math.PI / 2 - t * Math.PI * 2;
    crystals.push({
      id: nid("arc"),
      x: cx + Math.cos(ang) * (r - 36),
      y: cy + Math.sin(ang) * (r - 36),
      taken: false,
    });
  }
  return {
    polylines: [
      poly("loop-lead", concat(lead, boost, [{ x: cx, y: 0 }])),
      poly("loop-boost", boost, { booster: true }),
      poly("loop-ring", loop, { loop: true }),
      poly("loop-exit", exit),
    ],
    hazards: [],
    crystals,
    movers: [],
  };
}

function riskSplit(): ChunkBuild {
  const low = concat(line(0, 0, 220, 0), line(220, 0, 780, 0), line(780, 0, 980, 0));
  const high = concat(ramp(220, 0, 140, 90), line(360, -90, 640, -90), slope(640, -90, 140, 90));
  const boost = line(220, 0, 300, -40);
  return {
    polylines: [poly("split-low", low), poly("split-high", high), poly("split-boost", boost, { booster: true })],
    hazards: [],
    crystals: crystalsAlong(high, 70, 40, "arc"),
    movers: [],
  };
}

function collapsingBridge(): ChunkBuild {
  const start = line(0, 0, 200, 0);
  const tiles: Polyline[] = [];
  const movers: Mover[] = [];
  for (let i = 0; i < 8; i++) {
    const x = 210 + i * 52;
    const id = `tile-${i}`;
    tiles.push(poly(id, line(x, 0, x + 46, 0, 12)));
    movers.push({
      id: nid("collapse"),
      kind: "collapse",
      polylineId: id,
      x,
      y: 0,
      w: 46,
      h: 10,
      delay: 0.35,
    });
  }
  const end = line(640, 0, 860, 0);
  return {
    polylines: [poly("bridge-in", start), ...tiles, poly("bridge-out", end)],
    hazards: [],
    crystals: crystalsAlong(end, 80, 44, "arc"),
    movers,
  };
}

function sawGauntlet(): ChunkBuild {
  const pts = concat(
    line(0, 0, 140, 0),
    ramp(140, 0, 56, 16),
    slope(196, -16, 56, 16),
    line(252, 0, 300, 0),
    ramp(300, 0, 56, 16),
    slope(356, -16, 56, 16),
    line(412, 0, 460, 0),
    ramp(460, 0, 56, 16),
    slope(516, -16, 56, 16),
    line(572, 0, 820, 0),
  );
  const hazards: Hazard[] = [
    { id: nid("saw"), kind: "saw", x: 278, y: -96, r: 18, motion: "oscillate", amp: 18, speed: 2.1, phase: 0.4, axis: "y" },
    { id: nid("saw"), kind: "saw", x: 438, y: -96, r: 18, motion: "oscillate", amp: 18, speed: 2.4, phase: 1.6, axis: "y" },
    { id: nid("saw"), kind: "saw", x: 598, y: -96, r: 18, motion: "oscillate", amp: 18, speed: 1.8, phase: 2.4, axis: "y" },
  ];
  return { polylines: [poly("saws", pts)], hazards, crystals: crystalsAlong(pts, 110, 70, "arc"), movers: [] };
}

function elevatorWindow(): ChunkBuild {
  const left = line(0, 0, 268, 0);
  const plat = line(276, -8, 512, -8);
  const right = concat(line(520, 0, 560, 0), line(560, 0, 820, 0));
  return {
    polylines: [poly("elev-in", left), poly("elev-plat", plat), poly("elev-out", right)],
    hazards: [],
    crystals: [{ id: nid("arc"), x: 385, y: -90, taken: false }],
    movers: [
      {
        id: nid("elev"),
        kind: "elevator",
        polylineId: "elev-plat",
        x: 276,
        y: -8,
        w: 236,
        h: 12,
        amp: 28,
        speed: 1.7,
        phase: 0,
      },
    ],
  };
}

function tippingBlocks(): ChunkBuild {
  const start = line(0, 0, 180, 0);
  const blocks: Polyline[] = [];
  const movers: Mover[] = [];
  for (let i = 0; i < 5; i++) {
    const x = 200 + i * 78;
    const id = `tip-${i}`;
    blocks.push(poly(id, line(x, 0, x + 70, 0, 12)));
    movers.push({
      id: nid("tip"),
      kind: "tipper",
      polylineId: id,
      x,
      y: 0,
      w: 70,
      h: 46,
      delay: 0.42,
      angle: 0,
    });
  }
  const end = line(600, 0, 840, 0);
  return {
    polylines: [poly("tip-in", start), ...blocks, poly("tip-out", end)],
    hazards: [],
    crystals: crystalsAlong(end, 90, 44, "arc"),
    movers,
  };
}

function zigzagChicane(): ChunkBuild {
  const pts: TrackPoint[] = [{ x: 0, y: 0 }];
  let x = 0;
  const crests = [0, -14, 2, -16, 2, -12, 0];
  for (let i = 0; i < crests.length; i++) {
    x += 90;
    pts.push({ x, y: crests[i]! });
  }
  pts.push({ x: x + 140, y: 0 });
  return {
    polylines: [poly("zigzag", pts)],
    hazards: [],
    crystals: crystalsAlong(pts, 100, 50, "arc"),
    movers: [],
  };
}

function spinningGear(): ChunkBuild {
  const lead = concat(line(0, 0, 180, 0), ramp(180, 0, 70, 36), line(250, -36, 290, -36));
  const gear = line(292, -36, 500, -36);
  const exit = concat(slope(504, -36, 70, 36), line(574, 0, 820, 0));
  return {
    polylines: [poly("gear-in", lead), poly("gear-plat", gear), poly("gear-out", exit)],
    hazards: [
      { id: nid("saw"), kind: "saw", x: 396, y: -118, r: 36, motion: "oscillate", amp: 28, speed: 1.8, phase: 0.2, axis: "y" },
    ],
    crystals: [{ id: nid("arc"), x: 385, y: -130, taken: false }],
    movers: [
      {
        id: nid("gear"),
        kind: "gear",
        polylineId: "gear-plat",
        x: 385,
        y: -36,
        w: 170,
        h: 16,
        speed: 1.6,
        phase: 0,
        amp: 18,
      },
    ],
  };
}

function switchLaunch(): ChunkBuild {
  const lead = concat(line(0, 0, 180, 0), line(180, 0, 240, 0));
  const hinge = line(250, 0, 390, 0);
  const land = concat(slope(620, 36, 80, -36), line(700, 0, 1040, 0));
  return {
    polylines: [poly("sw-in", lead), poly("sw-boost", line(180, 0, 240, 0), { booster: true }), poly("sw-hinge", hinge), poly("sw-out", land)],
    hazards: [],
    crystals: [
      { id: nid("arc"), x: 500, y: -140, taken: false },
      { id: nid("arc"), x: 580, y: -170, taken: false },
      { id: nid("arc"), x: 660, y: -140, taken: false },
    ],
    movers: [
      {
        id: nid("switch"),
        kind: "switch",
        polylineId: "sw-hinge",
        x: 250,
        y: 0,
        w: 140,
        h: 12,
        delay: 0.08,
        angle: 0,
      },
    ],
  };
}

function sawPitJump(): ChunkBuild {
  const launch = concat(line(0, 0, 120, 0), line(120, 0, 200, 0), ramp(200, 0, 140, 92));
  const land = concat(slope(620, 44, 90, -44), line(710, 0, 980, 0));
  const hazards: Hazard[] = [
    { id: nid("saw"), kind: "saw", x: 400, y: 36, r: 20, motion: "spin", speed: 4, phase: 0 },
    { id: nid("saw"), kind: "saw", x: 490, y: 42, r: 22, motion: "spin", speed: 3.4, phase: 1 },
    { id: nid("saw"), kind: "saw", x: 580, y: 36, r: 20, motion: "spin", speed: 4.2, phase: 2 },
  ];
  const crystals: Crystal[] = [];
  for (let i = 0; i < 5; i++) {
    const t = i / 4;
    crystals.push({ id: nid("arc"), x: 360 + t * 280, y: -120 - Math.sin(t * Math.PI) * 50, taken: false });
  }
  return {
    polylines: [poly("pit-in", launch), poly("pit-boost", line(120, 0, 200, 0), { booster: true }), poly("pit-out", land)],
    hazards,
    crystals,
    movers: [],
  };
}

function doubleLoop(): ChunkBuild {
  const r = 112;
  const c1 = 400;
  const c2 = 760;
  const cy = -r;
  const lead = line(0, 0, 230, 0);
  const b1 = line(230, 0, 330, 0);
  const mid = concat(line(c1 + 6, 0, 560, 0), ramp(560, 0, 70, 36), slope(630, -36, 70, 36), line(700, 0, c2, 0));
  const b2 = line(620, 0, 710, 0);
  const loop1 = loopPoints(c1, cy, r, 48);
  const loop2 = loopPoints(c2, cy, r, 48);
  const exit = line(c2 + 8, 0, 1040, 0);
  return {
    polylines: [
      poly("dl-lead", concat(lead, b1, [{ x: c1, y: 0 }])),
      poly("dl-b1", b1, { booster: true }),
      poly("dl-loop1", loop1, { loop: true }),
      poly("dl-mid", mid),
      poly("dl-b2", b2, { booster: true }),
      poly("dl-loop2", loop2, { loop: true }),
      poly("dl-exit", exit),
    ],
    hazards: [],
    crystals: [
      { id: nid("arc"), x: c1, y: cy - r + 34, taken: false },
      { id: nid("arc"), x: 595, y: -80, taken: false },
      { id: nid("arc"), x: c2, y: cy - r + 34, taken: false },
    ],
    movers: [],
  };
}

function halfpipeDrop(): ChunkBuild {
  const lead = line(0, 0, 160, 0);
  const drop = slope(160, 0, 180, 120);
  const valley = line(340, 120, 500, 120);
  const boost = line(400, 120, 500, 120);
  const launch = ramp(500, 120, 150, 150);
  const land = concat(slope(760, 50, 100, -50), line(860, 0, 1120, 0));
  return {
    polylines: [poly("hp-in", concat(lead, drop, valley, launch)), poly("hp-boost", boost, { booster: true }), poly("hp-out", land)],
    hazards: [],
    crystals: [
      { id: nid("arc"), x: 350, y: 100, taken: false },
      { id: nid("arc"), x: 640, y: -90, taken: false },
      { id: nid("arc"), x: 720, y: -130, taken: false },
    ],
    movers: [],
  };
}

function ceilingTunnel(): ChunkBuild {
  const pts = concat(line(0, 0, 180, 0), line(180, 0, 720, 0), line(720, 0, 900, 0));
  return {
    polylines: [poly("ceil", pts)],
    hazards: [
      { id: nid("laser"), kind: "ceiling", x: 450, y: -78, r: 0, w: 420, h: 18, motion: "static" },
      { id: nid("laser"), kind: "laser", x: 450, y: -70, r: 0, w: 420, h: 6, motion: "static" },
    ],
    crystals: crystalsAlong(pts, 100, 36, "arc"),
    movers: [],
  };
}

function megaFinale(): ChunkBuild {
  const a = collapsingBridge();
  const shiftX = 860;
  const b = boosterCliff();
  const loop = neonLoop();
  const merge = empty();
  const add = (src: ChunkBuild, ox: number) => {
    const s = shift(src, ox, 0);
    merge.polylines.push(...s.polylines.map((p) => ({ ...p, id: `${p.id}-${ox}` })));
    merge.hazards.push(...s.hazards);
    merge.crystals.push(...s.crystals);
    merge.movers.push(
      ...s.movers.map((m) => ({ ...m, polylineId: `${m.polylineId}-${ox}` })),
    );
  };
  add(a, 0);
  add(b, shiftX);
  add(loop, shiftX + 1120);
  merge.crystals.push({ id: nid("arc"), x: shiftX + 1120 + 430, y: -280, taken: false });
  return merge;
}

function def(
  partial: Omit<ChunkDef, "build" | "entryY" | "entryAngle" | "exitY" | "exitAngle"> & {
    buildLocal: () => ChunkBuild;
    exitY?: number;
  },
): ChunkDef {
  const { buildLocal, exitY = 0, ...rest } = partial;
  return {
    ...rest,
    entryY: 0,
    entryAngle: 0,
    exitY,
    exitAngle: 0,
    build: (ox, oy) => shift(buildLocal(), ox, oy),
  };
}

export const CHUNKS: ChunkDef[] = [
  def({ id: "starter-runway", name: "Starter Runway", tier: 1, weight: 1.4, isBreather: true, length: 720, buildLocal: starterRunway }),
  def({ id: "booster-cliff", name: "Booster Cliff", tier: 1, weight: 1.2, isBreather: false, length: 1120, buildLocal: boosterCliff }),
  def({ id: "neon-loop", name: "360° Neon Loop", tier: 1, weight: 1.1, isBreather: false, length: 860, buildLocal: neonLoop }),
  def({ id: "risk-split", name: "High/Low Risk Split", tier: 1, weight: 1.0, isBreather: false, length: 980, buildLocal: riskSplit }),
  def({ id: "collapsing-bridge", name: "Collapsing Bridge", tier: 2, weight: 1.0, isBreather: false, length: 860, buildLocal: collapsingBridge }),
  def({ id: "saw-gauntlet", name: "Sawblade Gauntlet", tier: 2, weight: 1.0, isBreather: false, length: 820, buildLocal: sawGauntlet }),
  def({ id: "elevator-window", name: "Bouncing Elevator", tier: 2, weight: 0.95, isBreather: false, length: 820, buildLocal: elevatorWindow }),
  def({ id: "tipping-blocks", name: "Tipping Falling Blocks", tier: 2, weight: 0.95, isBreather: false, length: 840, buildLocal: tippingBlocks }),
  def({ id: "zigzag-chicane", name: "Tight Zigzag Chicane", tier: 2, weight: 0.9, isBreather: false, length: 770, buildLocal: zigzagChicane }),
  def({ id: "spinning-gear", name: "Spinning Gear", tier: 3, weight: 0.9, isBreather: false, length: 820, buildLocal: spinningGear }),
  def({ id: "switch-launch", name: "Switch Launch Road", tier: 3, weight: 0.9, isBreather: false, length: 1040, buildLocal: switchLaunch }),
  def({ id: "saw-pit-jump", name: "Sawblade Pit Jump", tier: 3, weight: 0.9, isBreather: false, length: 980, buildLocal: sawPitJump }),
  def({ id: "double-loop", name: "Double Loop Combo", tier: 3, weight: 0.85, isBreather: false, length: 1040, buildLocal: doubleLoop }),
  def({ id: "halfpipe-drop", name: "Steep Half-Pipe Drop-In", tier: 3, weight: 0.85, isBreather: false, length: 1120, buildLocal: halfpipeDrop }),
  def({ id: "ceiling-tunnel", name: "Ceiling Clearance Tunnel", tier: 4, weight: 0.8, isBreather: false, length: 900, buildLocal: ceilingTunnel }),
  def({ id: "mega-finale", name: "Mega Stunt Finale", tier: 4, weight: 0.7, isBreather: false, length: 860 + 1120 + 860, buildLocal: megaFinale }),
];

export function chunkById(id: string): ChunkDef {
  const found = CHUNKS.find((c) => c.id === id);
  if (!found) throw new Error(`Unknown chunk ${id}`);
  return found;
}

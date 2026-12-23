import { CHUNKS, chunkById } from "../content/chunks";
import type { BuiltTrack, ChunkDef, PlacedChunk } from "../core/types";
import { mulberry32 } from "../core/math";

export interface StitchOptions {
  seed?: number;
  score?: number;
  sequence?: string[];
  count?: number;
  finish?: boolean;
}

function tierForScore(score: number): number {
  if (score >= 22) return 4;
  if (score >= 12) return 3;
  if (score >= 5) return 2;
  return 1;
}

function pickChunk(rng: () => number, score: number, recent: string[], forceBreather: boolean): ChunkDef {
  const maxTier = tierForScore(score);
  let pool = CHUNKS.filter((c) => c.tier <= maxTier && !recent.includes(c.id));
  if (forceBreather) {
    const breathers = pool.filter((c) => c.isBreather);
    if (breathers.length) pool = breathers;
  } else {
    const spicy = pool.filter((c) => !c.isBreather || c.tier === 1);
    if (spicy.length) pool = spicy;
  }
  if (pool.length === 0) pool = CHUNKS.filter((c) => c.tier <= maxTier);
  const total = pool.reduce((s, c) => s + c.weight, 0);
  let roll = rng() * total;
  for (const c of pool) {
    roll -= c.weight;
    if (roll <= 0) return c;
  }
  return pool[pool.length - 1]!;
}

export function stitchTrack(opts: StitchOptions = {}): BuiltTrack {
  const rng = mulberry32(opts.seed ?? 1);
  const sequence = opts.sequence ? [...opts.sequence] : [];
  const count = opts.count ?? (sequence.length || 24);
  const chunks: PlacedChunk[] = [];
  const recent: string[] = [];
  let ox = 0;
  let oy = 0;
  let needBreather = false;
  let scoreHint = opts.score ?? 0;

  if (sequence.length === 0) {
    sequence.push("starter-runway");
  }

  for (let i = 0; i < count; i++) {
    let def: ChunkDef;
    if (i < sequence.length && opts.sequence) {
      def = chunkById(sequence[i]!);
    } else if (i === 0 && !opts.sequence) {
      def = chunkById("starter-runway");
    } else {
      def = pickChunk(rng, scoreHint, recent, needBreather);
    }
    chunks.push({ def, ox, oy: oy + def.entryY, index: i });
    recent.push(def.id);
    if (recent.length > 3) recent.shift();
    needBreather = def.tier >= 3 && !def.isBreather;
    ox += def.length;
    oy += def.exitY - def.entryY;
    scoreHint += 1;
  }

  const polylines = [];
  const hazards = [];
  const crystals = [];
  const movers = [];
  for (const placed of chunks) {
    const built = placed.def.build(placed.ox, placed.oy);
    polylines.push(...built.polylines.map((p) => ({ ...p, id: `${placed.index}-${p.id}` })));
    hazards.push(...built.hazards.map((h) => ({ ...h, id: `${placed.index}-${h.id}` })));
    crystals.push(...built.crystals.map((c) => ({ ...c, id: `${placed.index}-${c.id}` })));
    movers.push(
      ...built.movers.map((m) => ({
        ...m,
        id: `${placed.index}-${m.id}`,
        polylineId: `${placed.index}-${m.polylineId}`,
      })),
    );
  }

  const last = chunks[chunks.length - 1]!;
  const finishX = opts.finish ? last.ox + last.def.length - 40 : null;
  if (finishX !== null) {
    const fy = last.oy + last.def.exitY;
    polylines.push({
      id: "finish-gate",
      points: [
        { x: finishX - 80, y: fy },
        { x: finishX + 80, y: fy },
      ],
      finish: true,
    });
  }

  return {
    chunks,
    polylines,
    hazards,
    crystals,
    movers,
    finishX,
    length: ox,
  };
}

export function extendTrack(track: BuiltTrack, extra: number, seed: number, score: number): BuiltTrack {
  const more = stitchTrack({
    seed: seed + track.chunks.length * 17,
    score,
    count: extra,
  });
  const ox = track.length;
  const oy = 0;
  const chunks = more.chunks.map((c, i) => ({
    ...c,
    ox: c.ox + ox,
    oy: c.oy + oy,
    index: track.chunks.length + i,
  }));
  return {
    chunks: [...track.chunks, ...chunks],
    polylines: [
      ...track.polylines,
      ...more.polylines.map((p) => ({
        ...p,
        id: `x-${p.id}-${ox}`,
        points: p.points.map((pt) => ({ x: pt.x + ox, y: pt.y + oy })),
      })),
    ],
    hazards: [...track.hazards, ...more.hazards.map((h) => ({ ...h, id: `x-${h.id}`, x: h.x + ox, y: h.y + oy }))],
    crystals: [...track.crystals, ...more.crystals.map((c) => ({ ...c, id: `x-${c.id}`, x: c.x + ox }))],
    movers: [
      ...track.movers,
      ...more.movers.map((m) => ({
        ...m,
        id: `x-${m.id}`,
        polylineId: `x-${m.polylineId}-${ox}`,
        x: m.x + ox,
      })),
    ],
    finishX: track.finishX,
    length: track.length + more.length,
  };
}

export function anchorsAlign(track: BuiltTrack, epsilon = 1.5): boolean {
  for (let i = 1; i < track.chunks.length; i++) {
    const prev = track.chunks[i - 1]!;
    const cur = track.chunks[i]!;
    const prevExitX = prev.ox + prev.def.length;
    const prevExitY = prev.oy + (prev.def.exitY - prev.def.entryY);
    if (Math.abs(cur.ox - prevExitX) > epsilon) return false;
    if (Math.abs(cur.oy - prevExitY) > epsilon) return false;
  }
  return true;
}

import { UPGRADES, vehicleById } from "../content";
import { angleDelta, clamp, polylineLength, samplePolyline, wrapAngle } from "../core/math";
import type { BuiltTrack, Polyline, SaveData } from "../core/types";
import { hazardPose } from "./movers";

export const FIXED_DT = 1 / 120;
export const GRAVITY = 980;
export const AIR_SPIN_RAMP = 0.09;
export const AIR_SPIN_BRAKE = 0.12;
export const LAND_SAFE_DEG = 38;
export const LAND_PERFECT_DEG = 14;
export const BOOST_TIME = 0.7;

export interface TunedStats {
  cruise: number;
  accel: number;
  grip: number;
  airSpin: number;
  boost: number;
  wheelbase: number;
  wheelRadius: number;
  mass: number;
}

export interface BikeState {
  x: number;
  y: number;
  vx: number;
  vy: number;
  angle: number;
  omega: number;
  speed: number;
  grounded: boolean;
  holding: boolean;
  pathId: string | null;
  pathS: number;
  boostTimer: number;
  airTime: number;
  flipAccum: number;
  flipsThisJump: number;
  totalFlips: number;
  alive: boolean;
  crashReason: string;
  wheelSpin: number;
  compress: number;
  coyote: number;
  lastLandPerfect: boolean;
  loopsCleared: number;
  onLoop: boolean;
  loopS: number;
}

export interface StepEvents {
  launched: boolean;
  landed: boolean;
  perfect: boolean;
  crashed: boolean;
  flipped: number;
  boosted: boolean;
  crystal: number;
  chunk: number;
  finished: boolean;
  looped: boolean;
}

function emptyEvents(): StepEvents {
  return {
    launched: false,
    landed: false,
    perfect: false,
    crashed: false,
    flipped: 0,
    boosted: false,
    crystal: 0,
    chunk: 0,
    finished: false,
    looped: false,
  };
}

export function tuneVehicle(id: string, save: SaveData): TunedStats {
  const def = vehicleById(id);
  const prog = save.vehicles[id] ?? save.vehicles[vehicleById(id).id]!;
  const mul = (cat: "engine" | "grip" | "airSpin" | "boost") => {
    const level = prog.upgrades[cat] ?? 1;
    const found = UPGRADES.find((c) => c.id === cat);
    return found?.levels.find((l) => l.level === level)?.multiplier ?? 1;
  };
  return {
    cruise: clamp(def.stats.cruise * mul("engine"), 540, 660 * 1.08),
    accel: def.stats.accel * mul("engine"),
    grip: def.stats.grip * mul("grip"),
    airSpin: clamp(def.stats.airSpin * mul("airSpin"), 400, 460),
    boost: def.stats.boost * mul("boost"),
    wheelbase: def.stats.wheelbase,
    wheelRadius: def.stats.wheelRadius,
    mass: def.stats.mass,
  };
}

export function stockStats(): TunedStats {
  return tuneVehicle("pulse", {
    schema_version: 1,
    arc: 0,
    selectedVehicle: "pulse",
    vehicles: {
      pulse: {
        unlocked: true,
        upgrades: { engine: 1, grip: 1, airSpin: 1, boost: 1 },
        paint: "#3cf0ff",
        trail: "#3cf0ff",
      },
    },
    highscores: { bestScore: 0, bestDistance: 0, bestJumpFlips: 0, bestCombo: 0 },
    challenges: {},
    muted: true,
    flags: {},
  });
}

export function createBike(stats: TunedStats, x = 48, y = 0): BikeState {
  return {
    x,
    y: y - stats.wheelRadius,
    vx: 0,
    vy: 0,
    angle: 0,
    omega: 0,
    speed: 0,
    grounded: true,
    holding: false,
    pathId: null,
    pathS: 0,
    boostTimer: 0,
    airTime: 0,
    flipAccum: 0,
    flipsThisJump: 0,
    totalFlips: 0,
    alive: true,
    crashReason: "",
    wheelSpin: 0,
    compress: 0,
    coyote: 0,
    lastLandPerfect: false,
    loopsCleared: 0,
    onLoop: false,
    loopS: 0,
  };
}

interface Hit {
  poly: Polyline;
  s: number;
  x: number;
  y: number;
  angle: number;
  dist: number;
  nx: number;
  ny: number;
}

function closestOnPoly(px: number, py: number, poly: Polyline): Hit | null {
  if (poly.points.length < 2) return null;
  let best: Hit | null = null;
  let sAcc = 0;
  for (let i = 1; i < poly.points.length; i++) {
    const a = poly.points[i - 1]!;
    const b = poly.points[i]!;
    const dx = b.x - a.x;
    const dy = b.y - a.y;
    const len = Math.hypot(dx, dy) || 1e-6;
    const t = clamp(((px - a.x) * dx + (py - a.y) * dy) / (len * len), 0, 1);
    const x = a.x + dx * t;
    const y = a.y + dy * t;
    const dist = Math.hypot(px - x, py - y);
    if (!best || dist < best.dist) {
      const tx = dx / len;
      const ty = dy / len;
      best = { poly, s: sAcc + len * t, x, y, angle: Math.atan2(ty, tx), dist, nx: ty, ny: -tx };
    }
    sAcc += len;
  }
  return best;
}

function nearestTrack(track: BuiltTrack, px: number, py: number, maxDist: number, preferId?: string | null): Hit | null {
  let best: Hit | null = null;
  for (const poly of track.polylines) {
    if (poly.points.length < 2) continue;
    if (poly.points.every((p) => p.y > 900)) continue;
    const hit = closestOnPoly(px, py, poly);
    if (!hit || hit.dist > maxDist) continue;
    if (preferId && poly.id === preferId && hit.dist < maxDist) return hit;
    if (!best || hit.dist < best.dist) best = hit;
  }
  return best;
}

function placeOnHit(bike: BikeState, stats: TunedStats, hit: Hit): void {
  bike.x = hit.x + hit.nx * stats.wheelRadius;
  bike.y = hit.y + hit.ny * stats.wheelRadius;
  bike.angle = hit.angle;
  bike.pathId = hit.poly.id;
  bike.pathS = hit.s;
  bike.onLoop = Boolean(hit.poly.loop);
}

function crash(bike: BikeState, reason: string, ev: StepEvents): void {
  if (!bike.alive) return;
  bike.alive = false;
  bike.crashReason = reason;
  ev.crashed = true;
}

function headPos(bike: BikeState, stats: TunedStats): { x: number; y: number } {
  const hx = stats.wheelbase * 0.18;
  const hy = -stats.wheelRadius - 22;
  const c = Math.cos(bike.angle);
  const s = Math.sin(bike.angle);
  return { x: bike.x + hx * c - hy * s, y: bike.y + hx * s + hy * c };
}

export function stepBike(
  bike: BikeState,
  stats: TunedStats,
  track: BuiltTrack,
  holding: boolean,
  dt: number,
  time: number,
): StepEvents {
  const ev = emptyEvents();
  if (!bike.alive) return ev;
  bike.holding = holding;
  bike.compress = Math.max(0, bike.compress - dt * 8);

  const boostSpeed = 980 * stats.boost;
  if (bike.boostTimer > 0) bike.boostTimer = Math.max(0, bike.boostTimer - dt);

  if (bike.grounded) {
    stepGround(bike, stats, track, holding, dt, ev, boostSpeed);
  } else {
    stepAir(bike, stats, track, holding, dt, ev);
  }

  checkHazards(bike, stats, track, time, ev);
  collectCrystals(bike, track, ev);
  if (bike.y > 720) crash(bike, "abyss", ev);
  if (track.finishX !== null && bike.x >= track.finishX && bike.alive) ev.finished = true;
  return ev;
}

function stepGround(
  bike: BikeState,
  stats: TunedStats,
  track: BuiltTrack,
  holding: boolean,
  dt: number,
  ev: StepEvents,
  boostSpeed: number,
): void {
  const poly = track.polylines.find((p) => p.id === bike.pathId) ?? null;
  const target = bike.boostTimer > 0 ? Math.max(stats.cruise, boostSpeed) : stats.cruise;
  if (bike.boostTimer > 0) {
    bike.speed = Math.min(boostSpeed, bike.speed + stats.accel * 1.8 * dt);
  } else if (holding) {
    bike.speed = Math.min(target, bike.speed + stats.accel * dt);
  } else {
    bike.speed = Math.max(0, bike.speed - 420 * dt);
    bike.speed *= Math.pow(0.42, dt);
  }

  const hitBoost = track.polylines.some((p) => {
    if (!p.booster) return false;
    const h = closestOnPoly(bike.x, bike.y, p);
    return h !== null && h.dist < stats.wheelRadius + 18;
  });
  if (hitBoost) {
    bike.boostTimer = BOOST_TIME;
    bike.speed = Math.max(bike.speed, boostSpeed * 0.92);
    ev.boosted = true;
  }

  bike.wheelSpin += (bike.speed / Math.max(8, stats.wheelRadius)) * dt;

  if (!poly) {
    const snap = nearestTrack(track, bike.x, bike.y + stats.wheelRadius, stats.wheelRadius + 16);
    if (snap) {
      placeOnHit(bike, stats, snap);
    } else {
      launch(bike, ev);
    }
    return;
  }

  const len = polylineLength(poly.points);
  bike.pathS += bike.speed * dt;
  if (bike.onLoop) bike.loopS += bike.speed * dt;

  if (bike.pathS >= len - 0.5) {
    const end = samplePolyline(poly.points, len);
    bike.x = end.x + end.ty * stats.wheelRadius * -1;
    const nx = end.ty;
    const ny = -end.tx;
    bike.x = end.x + nx * stats.wheelRadius;
    bike.y = end.y + ny * stats.wheelRadius;
    const next = findContinuation(track, poly, end.x, end.y, stats);
    if (next) {
      placeOnHit(bike, stats, next);
      if (poly.loop && !next.poly.loop) {
        bike.loopsCleared += 1;
        ev.looped = true;
        bike.onLoop = false;
        bike.loopS = 0;
      }
    } else {
      bike.vx = Math.cos(end.angle) * bike.speed;
      bike.vy = Math.sin(end.angle) * bike.speed;
      launch(bike, ev);
    }
    return;
  }

  const sample = samplePolyline(poly.points, bike.pathS);
  const nx = sample.ty;
  const ny = -sample.tx;
  bike.x = sample.x + nx * stats.wheelRadius;
  bike.y = sample.y + ny * stats.wheelRadius;
  const prevAngle = bike.angle;
  bike.angle = sample.angle;
  bike.vx = sample.tx * bike.speed;
  bike.vy = sample.ty * bike.speed;
  bike.omega = 0;

  if (poly.loop) {
    const minLoop = 520 / Math.max(0.85, stats.grip);
    if (bike.speed < minLoop && Math.abs(Math.sin(bike.angle)) > 0.35) {
      launch(bike, ev);
      return;
    }
  } else {
    const kink = Math.abs(angleDelta(prevAngle, bike.angle));
    if (kink > 0.82 && bike.speed > 540) {
      bike.vx = Math.cos(prevAngle) * bike.speed;
      bike.vy = Math.sin(prevAngle) * bike.speed;
      launch(bike, ev);
    }
  }
}

function findContinuation(track: BuiltTrack, current: Polyline, x: number, y: number, stats: TunedStats): Hit | null {
  let best: Hit | null = null;
  let bestScore = Infinity;
  for (const poly of track.polylines) {
    if (poly.id === current.id || poly.points.length < 2) continue;
    if (poly.points[0]!.y > 800) continue;
    if (current.loop && poly.loop) continue;
    const start = poly.points[0]!;
    const dStart = Math.hypot(start.x - x, start.y - y);
    if (dStart > 42 + stats.wheelRadius * 0.2) continue;
    const hit = closestOnPoly(start.x, start.y, poly);
    if (!hit) continue;
    const forward = (poly.points[1]!.x - start.x) >= -4 ? 0 : 20;
    const score = dStart + forward + (poly.booster ? 8 : 0);
    if (score < bestScore) {
      best = hit;
      bestScore = score;
    }
  }
  return best;
}

function launch(bike: BikeState, ev: StepEvents): void {
  bike.grounded = false;
  bike.pathId = null;
  bike.airTime = 0;
  bike.flipAccum = 0;
  bike.flipsThisJump = 0;
  bike.coyote = 0.05;
  ev.launched = true;
}

function stepAir(
  bike: BikeState,
  stats: TunedStats,
  track: BuiltTrack,
  holding: boolean,
  dt: number,
  ev: StepEvents,
): void {
  bike.airTime += dt;
  const targetOmega = holding ? -(stats.airSpin * Math.PI) / 180 : 0;
  const capSpin = (460 * Math.PI) / 180;
  if (holding) {
    const rate = Math.abs(targetOmega) / AIR_SPIN_RAMP;
    if (bike.omega > targetOmega) bike.omega = Math.max(targetOmega, bike.omega - rate * dt);
    else bike.omega = Math.min(targetOmega, bike.omega + rate * dt);
  } else {
    const rate = capSpin / AIR_SPIN_BRAKE;
    if (bike.omega > 0) bike.omega = Math.max(0, bike.omega - rate * dt);
    else bike.omega = Math.min(0, bike.omega + rate * dt);
  }
  const cap = (460 * Math.PI) / 180;
  bike.omega = clamp(bike.omega, -cap, cap);

  bike.vy += GRAVITY * dt;
  bike.x += bike.vx * dt;
  bike.y += bike.vy * dt;
  bike.angle = wrapAngle(bike.angle + bike.omega * dt);
  bike.flipAccum += bike.omega * dt;
  const flips = Math.floor(Math.abs(bike.flipAccum) / (Math.PI * 2));
  if (flips > bike.flipsThisJump) {
    ev.flipped = flips - bike.flipsThisJump;
    bike.flipsThisJump = flips;
  }
  bike.wheelSpin += 8 * dt;
  bike.speed = Math.hypot(bike.vx, bike.vy);

  const rear = wheelPos(bike, stats, -1);
  const front = wheelPos(bike, stats, 1);
  const hitR = nearestTrack(track, rear.x, rear.y, stats.wheelRadius + 7);
  const hitF = nearestTrack(track, front.x, front.y, stats.wheelRadius + 7);
  const hit = pickLand(hitR, hitF);
  if (hit && bike.airTime > 0.06) {
    const side = (bike.x - hit.x) * hit.nx + (bike.y - hit.y) * hit.ny;
    if (side > -2) tryLand(bike, stats, hit, ev);
  }
}

function wheelPos(bike: BikeState, stats: TunedStats, side: number): { x: number; y: number } {
  const lx = side * stats.wheelbase * 0.5;
  const ly = stats.wheelRadius * 0.15;
  const c = Math.cos(bike.angle);
  const s = Math.sin(bike.angle);
  return { x: bike.x + lx * c - ly * s, y: bike.y + lx * s + ly * c };
}

function pickLand(a: Hit | null, b: Hit | null): Hit | null {
  if (a && b) return a.dist < b.dist ? a : b;
  return a ?? b;
}

function tryLand(bike: BikeState, stats: TunedStats, hit: Hit, ev: StepEvents): void {
  const delta = Math.abs(angleDelta(bike.angle, hit.angle)) * (180 / Math.PI);
  const head = { x: bike.x, y: bike.y };
  const headHit = hit.dist < stats.wheelRadius * 0.35 && delta > 70;
  if (delta > LAND_SAFE_DEG || headHit) {
    crash(bike, "landing", ev);
    return;
  }
  const perfect = bike.flipsThisJump >= 1 && delta <= LAND_PERFECT_DEG;
  bike.grounded = true;
  bike.omega = 0;
  bike.totalFlips += bike.flipsThisJump;
  bike.lastLandPerfect = perfect;
  bike.compress = 1;
  placeOnHit(bike, stats, hit);
  const tangentSpeed = bike.vx * Math.cos(hit.angle) + bike.vy * Math.sin(hit.angle);
  bike.speed = Math.max(80, tangentSpeed);
  if (perfect) {
    bike.speed += 140 * stats.boost;
    bike.boostTimer = Math.max(bike.boostTimer, 0.35);
  }
  bike.vx = Math.cos(hit.angle) * bike.speed;
  bike.vy = Math.sin(hit.angle) * bike.speed;
  ev.landed = true;
  ev.perfect = perfect;
  void head;
}

function checkHazards(bike: BikeState, stats: TunedStats, track: BuiltTrack, time: number, ev: StepEvents): void {
  const head = headPos(bike, stats);
  for (const h of track.hazards) {
    const pose = hazardPose(h, time);
    if (h.kind === "saw") {
      const d1 = Math.hypot(bike.x - pose.x, bike.y - pose.y);
      const d2 = Math.hypot(head.x - pose.x, head.y - pose.y);
      if (d1 < h.r + 10 || d2 < h.r + 8) crash(bike, "saw", ev);
    } else if (h.kind === "laser" || h.kind === "ceiling") {
      const hw = (h.w ?? 40) * 0.5;
      const hh = (h.h ?? 8) * 0.5;
      if (Math.abs(bike.x - pose.x) < hw && Math.abs(bike.y - pose.y) < hh + 16) crash(bike, "laser", ev);
      if (Math.abs(head.x - pose.x) < hw && Math.abs(head.y - pose.y) < hh + 10) crash(bike, "laser", ev);
    }
  }
  const headTrack = nearestTrack(track, head.x, head.y, 8);
  if (headTrack && !bike.grounded && bike.airTime > 0.08) {
    const delta = Math.abs(angleDelta(bike.angle, headTrack.angle));
    if (delta > 1.1) crash(bike, "head", ev);
  }
}

function collectCrystals(bike: BikeState, track: BuiltTrack, ev: StepEvents): void {
  for (const c of track.crystals) {
    if (c.taken) continue;
    if (Math.hypot(bike.x - c.x, bike.y - c.y) < 28) {
      c.taken = true;
      ev.crystal += 1;
    }
  }
}

export function simulateHold(
  stats: TunedStats,
  track: BuiltTrack,
  seconds: number,
  holding = true,
): { bike: BikeState; events: StepEvents[] } {
  const bike = createBike(stats, 40, 0);
  const first = nearestTrack(track, 40, 0, 40);
  if (first) placeOnHit(bike, stats, first);
  const events: StepEvents[] = [];
  const steps = Math.round(seconds / FIXED_DT);
  let time = 0;
  for (let i = 0; i < steps; i++) {
    events.push(stepBike(bike, stats, track, holding, FIXED_DT, time));
    time += FIXED_DT;
    if (!bike.alive) break;
  }
  return { bike, events };
}


import type { BuiltTrack, Mover, Polyline } from "../core/types";
import { clamp } from "../core/math";

function polyById(track: BuiltTrack, id: string): Polyline | undefined {
  return track.polylines.find((p) => p.id === id);
}

export function updateMovers(track: BuiltTrack, time: number, dt: number, bikeX: number, bikeY: number, grounded: boolean): void {
  for (const m of track.movers) {
    const pl = polyById(track, m.polylineId);
    if (!pl) continue;
    if (m.kind === "collapse") updateCollapse(m, pl, time, dt, bikeX, bikeY, grounded);
    else if (m.kind === "elevator") updateElevator(m, pl, time);
    else if (m.kind === "tipper") updateTipper(m, pl, time, dt, bikeX, grounded);
    else if (m.kind === "gear") updateGear(m, pl, time);
    else if (m.kind === "switch") updateSwitch(m, pl, time, dt, bikeX, grounded);
  }
}

function updateCollapse(m: Mover, pl: Polyline, time: number, dt: number, bikeX: number, bikeY: number, grounded: boolean): void {
  const over = grounded && bikeX >= m.x - 6 && bikeX <= m.x + m.w + 6 && Math.abs(bikeY - m.y) < 40;
  if (over && m.triggeredAt === undefined) m.triggeredAt = time;
  if (m.triggeredAt !== undefined && time - m.triggeredAt >= (m.delay ?? 0.35)) {
    const drop = (time - m.triggeredAt - (m.delay ?? 0.35)) * 520;
    for (const p of pl.points) p.y = m.y + drop;
    m.y += 0; // keep origin
    void dt;
  }
}

function updateElevator(m: Mover, pl: Polyline, time: number): void {
  const y = m.y + Math.sin(time * (m.speed ?? 1.7) + (m.phase ?? 0)) * (m.amp ?? 50);
  const dy = y - (pl.points[0]?.y ?? y);
  for (const p of pl.points) p.y += dy;
}

function updateTipper(m: Mover, pl: Polyline, time: number, dt: number, bikeX: number, grounded: boolean): void {
  const over = grounded && bikeX >= m.x - 4 && bikeX <= m.x + m.w + 8;
  if (over && m.triggeredAt === undefined) m.triggeredAt = time;
  if (m.triggeredAt === undefined) return;
  const t = clamp((time - m.triggeredAt) / (m.delay ?? 0.42), 0, 1);
  const ang = t * 1.15;
  m.angle = ang;
  const x0 = m.x;
  const y0 = m.y;
  for (let i = 0; i < pl.points.length; i++) {
    const lx = (i / Math.max(1, pl.points.length - 1)) * m.w;
    pl.points[i] = { x: x0 + Math.cos(ang) * lx, y: y0 + Math.sin(ang) * lx };
  }
  void dt;
}

function updateGear(m: Mover, pl: Polyline, time: number): void {
  const y = m.y + Math.sin(time * (m.speed ?? 1.6) + (m.phase ?? 0)) * (m.amp ?? 16);
  for (const p of pl.points) p.y = y;
}

function updateSwitch(m: Mover, pl: Polyline, time: number, dt: number, bikeX: number, grounded: boolean): void {
  const over = grounded && bikeX >= m.x - 4 && bikeX <= m.x + m.w + 10;
  if (over && m.triggeredAt === undefined) m.triggeredAt = time;
  if (m.triggeredAt === undefined) return;
  const t = clamp((time - m.triggeredAt) / 0.18, 0, 1);
  const ang = -t * 0.72;
  m.angle = ang;
  for (let i = 0; i < pl.points.length; i++) {
    const lx = (i / Math.max(1, pl.points.length - 1)) * m.w;
    pl.points[i] = { x: m.x + Math.cos(ang) * lx, y: m.y + Math.sin(ang) * lx };
  }
  void dt;
}

export function hazardPose(h: { x: number; y: number; motion?: string; amp?: number; speed?: number; phase?: number; axis?: string }, time: number): { x: number; y: number; rot: number } {
  let x = h.x;
  let y = h.y;
  if (h.motion === "oscillate") {
    const a = Math.sin(time * (h.speed ?? 2) + (h.phase ?? 0)) * (h.amp ?? 20);
    if (h.axis === "x") x += a;
    else y += a;
  }
  const rot = time * (h.speed ?? 3) * (h.motion === "spin" || h.motion === "oscillate" ? 4 : 0);
  return { x, y, rot };
}

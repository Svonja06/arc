import { themeBlend, vehicleById } from "../content";
import { mixHex, rgba } from "../core/math";
import type { BuiltTrack, ThemeDef, VehicleDef } from "../core/types";
import type { BikeState } from "../engine/physics";
import { worldToScreen, type Camera } from "../engine/camera";
import { hazardPose } from "../engine/movers";
import type { Callouts, Particles } from "../engine/particles";
import { drawVehicle } from "./vehicleDraw";

export interface TrailPoint {
  x: number;
  y: number;
}

export function drawFrame(opts: {
  ctx: CanvasRenderingContext2D;
  cam: Camera;
  track: BuiltTrack;
  bike: BikeState;
  vehicle: VehicleDef;
  paint: string;
  trailColor: string;
  trail: TrailPoint[];
  particles: Particles;
  callouts: Callouts;
  score: number;
  time: number;
  dpr: number;
}): void {
  const { ctx, cam, track, bike, vehicle, paint, trailColor, trail, particles, callouts, score, time } = opts;
  const blend = themeBlend(score);
  const bgTop = mixHex(blend.a.bgTop, blend.b.bgTop, blend.t);
  const bgBot = mixHex(blend.a.bgBottom, blend.b.bgBottom, blend.t);
  const theme: ThemeDef = {
    ...blend.a,
    track: mixHex(blend.a.track, blend.b.track, blend.t),
    glow: mixHex(blend.a.glow, blend.b.glow, blend.t),
    fill: mixHex(blend.a.fill, blend.b.fill, blend.t),
    accent: mixHex(blend.a.accent, blend.b.accent, blend.t),
    crystal: mixHex(blend.a.crystal, blend.b.crystal, blend.t),
    hazard: blend.a.hazard,
  };

  const g = ctx.createLinearGradient(0, 0, 0, cam.viewH);
  g.addColorStop(0, bgTop);
  g.addColorStop(1, bgBot);
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, cam.viewW, cam.viewH);

  drawBackdrop(ctx, cam, theme, time);
  drawTrack(ctx, cam, track, theme);
  drawHazards(ctx, cam, track, theme, time);
  drawCrystals(ctx, cam, track, theme, time);
  drawTrail(ctx, cam, trail, trailColor);
  const p = worldToScreen(cam, bike.x, bike.y);
  if (bike.alive) {
    drawVehicle(ctx, vehicle, p.x, p.y, bike.angle, bike.wheelSpin, bike.compress, paint, trailColor, Math.max(cam.zoom, 0.92));
  }
  drawParticles(ctx, cam, particles);
  drawCallouts(ctx, cam, callouts);
}

function drawBackdrop(ctx: CanvasRenderingContext2D, cam: Camera, theme: ThemeDef, time: number): void {
  ctx.save();
  ctx.globalAlpha = 0.35;
  ctx.strokeStyle = rgba(theme.accent, 0.18);
  ctx.lineWidth = 1;
  const spacing = 48;
  const ox = -((cam.x * 0.25) % spacing);
  const oy = -((cam.y * 0.18) % spacing);
  for (let x = ox; x < cam.viewW; x += spacing) {
    ctx.beginPath();
    ctx.moveTo(x, 0);
    ctx.lineTo(x, cam.viewH);
    ctx.stroke();
  }
  for (let y = oy; y < cam.viewH; y += spacing) {
    ctx.beginPath();
    ctx.moveTo(0, y);
    ctx.lineTo(cam.viewW, y);
    ctx.stroke();
  }
  ctx.globalAlpha = 0.8;
  for (let i = 0; i < 40; i++) {
    const sx = ((i * 97 - cam.x * 0.12) % (cam.viewW + 40) + cam.viewW + 40) % (cam.viewW + 40);
    const sy = ((i * 53 - cam.y * 0.08 + Math.sin(time + i) * 4) % (cam.viewH + 20) + cam.viewH) % cam.viewH;
    ctx.fillStyle = i % 3 === 0 ? theme.glow : "#d7e7ff";
    ctx.globalAlpha = 0.25 + (i % 5) * 0.08;
    ctx.fillRect(sx, sy, 2, 2);
  }
  ctx.restore();
}

function drawTrack(ctx: CanvasRenderingContext2D, cam: Camera, track: BuiltTrack, theme: ThemeDef): void {
  for (const pl of track.polylines) {
    if (pl.points.length < 2) continue;
    if (pl.points[0]!.y > 860) continue;
    ctx.beginPath();
    const first = worldToScreen(cam, pl.points[0]!.x, pl.points[0]!.y);
    ctx.moveTo(first.x, first.y);
    for (let i = 1; i < pl.points.length; i++) {
      const p = worldToScreen(cam, pl.points[i]!.x, pl.points[i]!.y);
      ctx.lineTo(p.x, p.y);
    }
    ctx.strokeStyle = rgba(theme.fill, 0.55);
    ctx.lineWidth = 22 * cam.zoom;
    ctx.lineJoin = "round";
    ctx.lineCap = "round";
    ctx.stroke();

    ctx.beginPath();
    ctx.moveTo(first.x, first.y);
    for (let i = 1; i < pl.points.length; i++) {
      const p = worldToScreen(cam, pl.points[i]!.x, pl.points[i]!.y);
      ctx.lineTo(p.x, p.y);
    }
    ctx.strokeStyle = pl.booster ? "#fff4b0" : theme.glow;
    ctx.shadowColor = pl.booster ? "#ffe066" : theme.track;
    ctx.shadowBlur = 18;
    ctx.lineWidth = 8 * cam.zoom;
    ctx.stroke();
    ctx.shadowBlur = 0;
    ctx.strokeStyle = "#f7fdff";
    ctx.lineWidth = 2.2 * cam.zoom;
    ctx.stroke();

    if (pl.booster) {
      const mid = pl.points[Math.floor(pl.points.length / 2)]!;
      const s = worldToScreen(cam, mid.x, mid.y - 18);
      ctx.fillStyle = "#fff4b0";
      ctx.font = `${Math.round(16 * cam.zoom)}px Trebuchet MS, sans-serif`;
      ctx.fillText(">>", s.x - 10, s.y);
    }
  }
}

function drawHazards(ctx: CanvasRenderingContext2D, cam: Camera, track: BuiltTrack, theme: ThemeDef, time: number): void {
  for (const h of track.hazards) {
    const pose = hazardPose(h, time);
    const p = worldToScreen(cam, pose.x, pose.y);
    if (h.kind === "saw") {
      ctx.save();
      ctx.translate(p.x, p.y);
      ctx.rotate(pose.rot);
      ctx.shadowColor = theme.hazard;
      ctx.shadowBlur = 16;
      ctx.fillStyle = theme.hazard;
      ctx.beginPath();
      const r = h.r * cam.zoom;
      for (let i = 0; i < 10; i++) {
        const a = (i / 10) * Math.PI * 2;
        const rr = i % 2 === 0 ? r : r * 0.62;
        const x = Math.cos(a) * rr;
        const y = Math.sin(a) * rr;
        if (i === 0) ctx.moveTo(x, y);
        else ctx.lineTo(x, y);
      }
      ctx.closePath();
      ctx.fill();
      ctx.restore();
    } else {
      const w = (h.w ?? 40) * cam.zoom;
      const hh = (h.h ?? 8) * cam.zoom;
      ctx.fillStyle = h.kind === "laser" ? "#ff3355" : rgba("#ff3355", 0.35);
      ctx.shadowColor = "#ff3355";
      ctx.shadowBlur = 14;
      ctx.fillRect(p.x - w / 2, p.y - hh / 2, w, hh);
      ctx.shadowBlur = 0;
    }
  }
}

function drawCrystals(ctx: CanvasRenderingContext2D, cam: Camera, track: BuiltTrack, theme: ThemeDef, time: number): void {
  for (const c of track.crystals) {
    if (c.taken) continue;
    const p = worldToScreen(cam, c.x, c.y + Math.sin(time * 4 + c.x) * 3);
    ctx.save();
    ctx.translate(p.x, p.y);
    ctx.rotate(time * 1.4);
    ctx.shadowColor = theme.crystal;
    ctx.shadowBlur = 14;
    ctx.fillStyle = theme.crystal;
    ctx.beginPath();
    ctx.moveTo(0, -8 * cam.zoom);
    ctx.lineTo(6 * cam.zoom, 0);
    ctx.lineTo(0, 8 * cam.zoom);
    ctx.lineTo(-6 * cam.zoom, 0);
    ctx.closePath();
    ctx.fill();
    ctx.restore();
  }
}

function drawTrail(ctx: CanvasRenderingContext2D, cam: Camera, trail: TrailPoint[], color: string): void {
  if (trail.length < 2) return;
  ctx.beginPath();
  const a = worldToScreen(cam, trail[0]!.x, trail[0]!.y);
  ctx.moveTo(a.x, a.y);
  for (let i = 1; i < trail.length; i++) {
    const p = worldToScreen(cam, trail[i]!.x, trail[i]!.y);
    ctx.lineTo(p.x, p.y);
  }
  ctx.strokeStyle = rgba(color, 0.55);
  ctx.shadowColor = color;
  ctx.shadowBlur = 12;
  ctx.lineWidth = 3;
  ctx.stroke();
  ctx.shadowBlur = 0;
}

function drawParticles(ctx: CanvasRenderingContext2D, cam: Camera, particles: Particles): void {
  for (const p of particles.items) {
    const s = worldToScreen(cam, p.x, p.y);
    const a = Math.max(0, p.life / p.max);
    ctx.globalAlpha = a;
    ctx.fillStyle = p.color;
    ctx.strokeStyle = p.color;
    if (p.kind === "ring") {
      ctx.beginPath();
      ctx.arc(s.x, s.y, (1 - a) * 46 + 8, 0, Math.PI * 2);
      ctx.lineWidth = 3;
      ctx.stroke();
    } else {
      ctx.fillRect(s.x, s.y, p.size, p.size);
    }
    ctx.globalAlpha = 1;
  }
}

function drawCallouts(ctx: CanvasRenderingContext2D, cam: Camera, callouts: Callouts): void {
  ctx.textAlign = "center";
  ctx.font = "bold 22px Trebuchet MS, sans-serif";
  for (const c of callouts.items) {
    const p = worldToScreen(cam, c.x, c.y);
    ctx.globalAlpha = Math.max(0, c.life);
    ctx.fillStyle = c.color;
    ctx.shadowColor = c.color;
    ctx.shadowBlur = 12;
    ctx.fillText(c.text, p.x, p.y);
    ctx.shadowBlur = 0;
    ctx.globalAlpha = 1;
  }
}

export function previewVehicle(): VehicleDef {
  return vehicleById("pulse");
}

import type { Silhouette, VehicleDef } from "../core/types";
import { rgba } from "../core/math";

export function drawVehicle(
  ctx: CanvasRenderingContext2D,
  def: VehicleDef,
  x: number,
  y: number,
  angle: number,
  wheelSpin: number,
  compress: number,
  paint: string,
  trail: string,
  scale = 1,
): void {
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(angle);
  ctx.scale(scale, scale);
  const wb = def.stats.wheelbase;
  const wr = def.stats.wheelRadius - compress * 3;
  drawWheel(ctx, -wb * 0.5, wr * 0.15, wr, wheelSpin, paint);
  drawWheel(ctx, wb * 0.5, wr * 0.15, wr, wheelSpin, paint);
  drawBody(ctx, def.silhouette, wb, paint, def.palette.accent, trail);
  ctx.restore();
}

function drawWheel(ctx: CanvasRenderingContext2D, x: number, y: number, r: number, spin: number, paint: string): void {
  ctx.save();
  ctx.translate(x, y);
  ctx.beginPath();
  ctx.arc(0, 0, r, 0, Math.PI * 2);
  ctx.fillStyle = "#070b14";
  ctx.fill();
  ctx.lineWidth = 2.4;
  ctx.strokeStyle = paint;
  ctx.shadowColor = paint;
  ctx.shadowBlur = 12;
  ctx.stroke();
  ctx.shadowBlur = 0;
  ctx.rotate(spin);
  ctx.strokeStyle = rgba(paint, 0.85);
  ctx.lineWidth = 1.4;
  for (let i = 0; i < 5; i++) {
    ctx.rotate((Math.PI * 2) / 5);
    ctx.beginPath();
    ctx.moveTo(0, 0);
    ctx.lineTo(r - 2, 0);
    ctx.stroke();
  }
  ctx.beginPath();
  ctx.arc(0, 0, 2.4, 0, Math.PI * 2);
  ctx.fillStyle = "#fff";
  ctx.fill();
  ctx.restore();
}

function drawBody(
  ctx: CanvasRenderingContext2D,
  silhouette: Silhouette,
  wb: number,
  paint: string,
  accent: string,
  trail: string,
): void {
  ctx.shadowColor = paint;
  ctx.shadowBlur = 16;
  ctx.fillStyle = paint;
  ctx.strokeStyle = "#f4fbff";
  ctx.lineWidth = 1.4;
  ctx.beginPath();
  if (silhouette === "sportbike") {
    ctx.moveTo(-wb * 0.42, 2);
    ctx.lineTo(-wb * 0.18, -10);
    ctx.lineTo(wb * 0.08, -16);
    ctx.lineTo(wb * 0.38, -8);
    ctx.lineTo(wb * 0.46, 0);
    ctx.lineTo(wb * 0.2, 4);
    ctx.closePath();
  } else if (silhouette === "streetbike") {
    ctx.moveTo(-wb * 0.46, 1);
    ctx.lineTo(-wb * 0.3, -8);
    ctx.lineTo(wb * 0.22, -12);
    ctx.lineTo(wb * 0.48, -2);
    ctx.lineTo(wb * 0.3, 5);
    ctx.lineTo(-wb * 0.2, 5);
    ctx.closePath();
  } else if (silhouette === "dirtbike") {
    ctx.moveTo(-wb * 0.4, 3);
    ctx.lineTo(-wb * 0.22, -14);
    ctx.lineTo(wb * 0.05, -18);
    ctx.lineTo(wb * 0.28, -10);
    ctx.lineTo(wb * 0.44, 1);
    ctx.lineTo(wb * 0.1, 6);
    ctx.closePath();
  } else if (silhouette === "muscle") {
    ctx.moveTo(-wb * 0.5, 4);
    ctx.lineTo(-wb * 0.46, -10);
    ctx.lineTo(-wb * 0.1, -16);
    ctx.lineTo(wb * 0.28, -14);
    ctx.lineTo(wb * 0.5, -4);
    ctx.lineTo(wb * 0.48, 6);
    ctx.closePath();
  } else if (silhouette === "buggy") {
    ctx.moveTo(-wb * 0.48, 5);
    ctx.lineTo(-wb * 0.4, -8);
    ctx.lineTo(-wb * 0.1, -18);
    ctx.lineTo(wb * 0.18, -16);
    ctx.lineTo(wb * 0.46, -4);
    ctx.lineTo(wb * 0.5, 6);
    ctx.closePath();
  } else {
    ctx.moveTo(-wb * 0.48, 0);
    ctx.lineTo(-wb * 0.2, -12);
    ctx.lineTo(wb * 0.3, -14);
    ctx.lineTo(wb * 0.5, -4);
    ctx.lineTo(wb * 0.22, 4);
    ctx.closePath();
  }
  ctx.fill();
  ctx.shadowBlur = 0;
  ctx.stroke();

  ctx.fillStyle = accent;
  ctx.beginPath();
  ctx.ellipse(wb * 0.12, -20, 7, 6, 0, 0, Math.PI * 2);
  ctx.fill();
  ctx.fillStyle = "#eaffff";
  ctx.beginPath();
  ctx.ellipse(wb * 0.16, -20, 3.2, 2.2, 0, 0, Math.PI * 2);
  ctx.fill();

  ctx.strokeStyle = rgba(trail, 0.0);
  ctx.fillStyle = "#0b1220";
  ctx.fillRect(-wb * 0.12, -12, 10, 5);
}

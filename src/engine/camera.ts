import { clamp, damp } from "../core/math";

export interface Camera {
  x: number;
  y: number;
  zoom: number;
  shake: number;
  viewW: number;
  viewH: number;
}

export function createCamera(viewW: number, viewH: number): Camera {
  return { x: 0, y: 0, zoom: 1, shake: 0, viewW, viewH };
}

export function resizeCamera(cam: Camera, viewW: number, viewH: number): void {
  cam.viewW = viewW;
  cam.viewH = viewH;
}

export function updateCamera(
  cam: Camera,
  targetX: number,
  targetY: number,
  vx: number,
  vy: number,
  airborne: boolean,
  speed: number,
  dt: number,
): void {
  const portrait = cam.viewH > cam.viewW;
  const lookX = clamp(vx * (portrait ? 0.42 : 0.32), portrait ? 120 : 90, portrait ? 340 : 280);
  const lookY = clamp(vy * 0.28, -220, 200);
  const desiredX = targetX + lookX - (cam.viewW * (portrait ? 0.36 : 0.34)) / cam.zoom;
  const desiredY = targetY + lookY - (cam.viewH * (portrait ? 0.52 : 0.58)) / cam.zoom;
  cam.x = damp(cam.x, desiredX, 6.5, dt);
  cam.y = damp(cam.y, desiredY, 5.2, dt);
  const speedZoom = clamp(1.08 - speed / 2800, 0.7, 1.08);
  const airZoom = airborne ? (portrait ? 0.78 : 0.86) : 1;
  const base = portrait ? 0.7 : 1;
  cam.zoom = damp(cam.zoom, base * speedZoom * airZoom, 3.4, dt);
  cam.shake = Math.max(0, cam.shake - dt * 8);
}

export function worldToScreen(cam: Camera, x: number, y: number): { x: number; y: number } {
  const shakeX = cam.shake ? (Math.random() - 0.5) * cam.shake * 10 : 0;
  const shakeY = cam.shake ? (Math.random() - 0.5) * cam.shake * 10 : 0;
  return {
    x: (x - cam.x) * cam.zoom + shakeX,
    y: (y - cam.y) * cam.zoom + shakeY,
  };
}

export function addShake(cam: Camera, amount: number): void {
  cam.shake = Math.min(1.8, cam.shake + amount);
}

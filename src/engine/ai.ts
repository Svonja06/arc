import type { BikeState } from "./physics";

export function autopilotHold(bike: BikeState): boolean {
  if (!bike.alive) return false;
  if (bike.grounded) return true;
  return false;
}

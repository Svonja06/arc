import { describe, expect, it } from "vitest";
import { chunkById } from "../content/chunks";
import { stitchTrack } from "../engine/trackBuilder";
import { cloneTrack, stepWorld } from "../engine/world";
import { autopilotHold } from "../engine/ai";
import {
  createBike,
  FIXED_DT,
  simulateHold,
  stockStats,
  type BikeState,
  type TunedStats,
} from "../engine/physics";
import { hazardPose, updateMovers } from "../engine/movers";
import type { BuiltTrack } from "../core/types";

function simulateAuto(stats: TunedStats, track: BuiltTrack, seconds: number): BikeState {
  const bike = createBike(stats, 40, 0);
  bike.pathId = track.polylines[0]?.id ?? null;
  bike.pathS = 40;
  const steps = Math.round(seconds / FIXED_DT);
  for (let i = 0; i < steps; i++) {
    stepWorld(bike, stats, track, autopilotHold(bike), i * FIXED_DT);
    if (!bike.alive) break;
  }
  return bike;
}

function airBike(): BikeState {
  const stats = stockStats();
  const bike = createBike(stats, 0, -1400);
  bike.grounded = false;
  bike.vx = 420;
  bike.vy = -40;
  bike.y = -1400;
  return bike;
}

describe("arcade physics", () => {
  it("caps air spin and brakes cleanly on release", () => {
    const stats = stockStats();
    const track = stitchTrack({ sequence: ["starter-runway"], finish: false });
    const bike = airBike();
    let maxOmega = 0;
    for (let i = 0; i < 80; i++) {
      stepWorld(bike, stats, track, true, i * FIXED_DT);
      maxOmega = Math.max(maxOmega, Math.abs(bike.omega));
    }
    const cap = (460 * Math.PI) / 180;
    expect(maxOmega).toBeLessThanOrEqual(cap + 1e-6);
    expect(Math.abs(bike.omega)).toBeGreaterThan((400 * Math.PI) / 180);
    for (let i = 0; i < 20; i++) {
      stepWorld(bike, stats, track, false, 1 + i * FIXED_DT);
    }
    expect(Math.abs(bike.omega)).toBeLessThan(0.08);
  });

  it("keeps cruise in band and lets boosters surge", () => {
    const stats = stockStats();
    const track = cloneTrack(stitchTrack({ sequence: ["starter-runway", "booster-cliff"], finish: false }));
    const { bike } = simulateHold(stats, track, 0.7, true);
    expect(bike.speed).toBeGreaterThanOrEqual(500);
    expect(bike.speed).toBeLessThanOrEqual(700);
    const boosted = cloneTrack(stitchTrack({ sequence: ["booster-cliff"], finish: false }));
    const run = simulateHold(stats, boosted, 0.85, true);
    const peak = Math.max(run.bike.speed, ...run.events.map(() => run.bike.speed));
    expect(run.bike.boostTimer >= 0).toBe(true);
    const surged = run.events.some((e) => e.boosted) || run.bike.speed > 800 || peak > 800;
    expect(surged).toBe(true);
  });

  it("lets the stock starter bike clear Booster Cliff and 360 Loop", () => {
    const stats = stockStats();
    const cliff = cloneTrack(stitchTrack({ sequence: ["starter-runway", "booster-cliff", "starter-runway"], finish: false }));
    const cliffRun = simulateAuto(stats, cliff, 6.5);
    expect(cliffRun.alive).toBe(true);
    expect(cliffRun.x).toBeGreaterThan(900);

    const loop = cloneTrack(stitchTrack({ sequence: ["starter-runway", "neon-loop", "starter-runway"], finish: false }));
    const loopRun = simulateAuto(stats, loop, 6.5);
    expect(loopRun.alive).toBe(true);
    expect(loopRun.loopsCleared).toBeGreaterThanOrEqual(1);
    expect(loopRun.x).toBeGreaterThan(900);
  });

  it("updates collapsing roads, saws, and platforms deterministically", () => {
    const stats = stockStats();
    const a = cloneTrack(stitchTrack({ sequence: ["collapsing-bridge"], seed: 1 }));
    const b = cloneTrack(stitchTrack({ sequence: ["collapsing-bridge"], seed: 1 }));
    const bikeA = createBike(stats, 220, 0);
    const bikeB = createBike(stats, 220, 0);
    bikeA.grounded = true;
    bikeB.grounded = true;
    for (let i = 0; i < 90; i++) {
      const t = i * FIXED_DT;
      updateMovers(a, t, FIXED_DT, 230, -10, true);
      updateMovers(b, t, FIXED_DT, 230, -10, true);
    }
    expect(a.polylines.map((p) => p.points[0]?.y)).toEqual(b.polylines.map((p) => p.points[0]?.y));
    const collapsed = a.movers.some((m) => m.kind === "collapse" && m.triggeredAt !== undefined);
    expect(collapsed).toBe(true);
    const tile = a.polylines.find((p) => p.id.includes("tile-0"));
    expect((tile?.points[0]?.y ?? 0) > 4).toBe(true);

    const sawTrack = stitchTrack({ sequence: ["saw-gauntlet"] });
    const saw = sawTrack.hazards[0]!;
    const p1 = hazardPose(saw, 0.4);
    const p2 = hazardPose(saw, 0.4);
    const p3 = hazardPose(saw, 1.1);
    expect(p1).toEqual(p2);
    expect(p1.y).not.toBeCloseTo(p3.y, 3);

    const elev = cloneTrack(stitchTrack({ sequence: ["elevator-window"] }));
    updateMovers(elev, 0.2, FIXED_DT, 0, 0, false);
    const y1 = elev.polylines.find((p) => p.id.includes("elev-plat"))!.points[0]!.y;
    updateMovers(elev, 0.8, FIXED_DT, 0, 0, false);
    const y2 = elev.polylines.find((p) => p.id.includes("elev-plat"))!.points[0]!.y;
    expect(y1).not.toBeCloseTo(y2, 2);
    void chunkById;
  });
});

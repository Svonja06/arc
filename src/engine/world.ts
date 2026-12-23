import type { BuiltTrack } from "../core/types";
import { updateMovers } from "./movers";
import { FIXED_DT, stepBike, type BikeState, type StepEvents, type TunedStats } from "./physics";

export function stepWorld(
  bike: BikeState,
  stats: TunedStats,
  track: BuiltTrack,
  holding: boolean,
  time: number,
  dt = FIXED_DT,
): StepEvents {
  updateMovers(track, time, dt, bike.x, bike.y, bike.grounded);
  return stepBike(bike, stats, track, holding, dt, time);
}

export function cloneTrack(track: BuiltTrack): BuiltTrack {
  return {
    chunks: track.chunks.map((c) => ({ ...c })),
    polylines: track.polylines.map((p) => ({ ...p, points: p.points.map((pt) => ({ ...pt })) })),
    hazards: track.hazards.map((h) => ({ ...h })),
    crystals: track.crystals.map((c) => ({ ...c })),
    movers: track.movers.map((m) => ({ ...m })),
    finishX: track.finishX,
    length: track.length,
  };
}

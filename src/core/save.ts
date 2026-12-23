import { UPGRADES, VEHICLES, vehicleById } from "../content";
import { DEFAULT_FLAGS, resolveFlags } from "./featureFlags";
import type { SaveData, VehicleProgress } from "./types";

export const SAVE_KEY = "arc.save.v1";
export const SCHEMA_VERSION = 1;

export interface StorageLike {
  getItem(key: string): string | null;
  setItem(key: string, value: string): void;
}

function defaultProgress(id: string): VehicleProgress {
  const v = vehicleById(id);
  return {
    unlocked: v.unlockCost === 0,
    upgrades: { engine: 1, grip: 1, airSpin: 1, boost: 1 },
    paint: v.palette.body,
    trail: v.palette.trail,
  };
}

export function defaultSave(): SaveData {
  const vehicles: Record<string, VehicleProgress> = {};
  for (const v of VEHICLES) vehicles[v.id] = defaultProgress(v.id);
  return {
    schema_version: SCHEMA_VERSION,
    arc: 0,
    selectedVehicle: VEHICLES[0]!.id,
    vehicles,
    highscores: { bestScore: 0, bestDistance: 0, bestJumpFlips: 0, bestCombo: 0 },
    challenges: {},
    muted: false,
    flags: { ...DEFAULT_FLAGS },
  };
}

function migrate(raw: unknown): SaveData {
  const base = defaultSave();
  if (!raw || typeof raw !== "object") return base;
  const data = raw as Partial<SaveData> & { schema_version?: number };
  const version = typeof data.schema_version === "number" ? data.schema_version : 0;
  if (version > SCHEMA_VERSION) return base;
  const merged: SaveData = {
    ...base,
    ...data,
    schema_version: SCHEMA_VERSION,
    highscores: { ...base.highscores, ...(data.highscores ?? {}) },
    challenges: { ...(data.challenges ?? {}) },
    flags: resolveFlags(data.flags),
    vehicles: { ...base.vehicles },
  };
  if (data.vehicles) {
    for (const v of VEHICLES) {
      merged.vehicles[v.id] = {
        ...defaultProgress(v.id),
        ...(data.vehicles[v.id] ?? {}),
        upgrades: {
          ...defaultProgress(v.id).upgrades,
          ...(data.vehicles[v.id]?.upgrades ?? {}),
        },
      };
    }
  }
  if (!merged.vehicles[merged.selectedVehicle]?.unlocked) {
    merged.selectedVehicle = VEHICLES[0]!.id;
  }
  for (const cat of UPGRADES) {
    for (const v of VEHICLES) {
      const lvl = merged.vehicles[v.id]!.upgrades[cat.id];
      merged.vehicles[v.id]!.upgrades[cat.id] = Math.max(1, Math.min(5, lvl || 1));
    }
  }
  return merged;
}

export function loadSave(storage: StorageLike): SaveData {
  try {
    const raw = storage.getItem(SAVE_KEY);
    if (!raw) return defaultSave();
    return migrate(JSON.parse(raw));
  } catch {
    return defaultSave();
  }
}

export function writeSave(storage: StorageLike, data: SaveData): void {
  const next = { ...data, schema_version: SCHEMA_VERSION };
  storage.setItem(SAVE_KEY, JSON.stringify(next));
}

export function browserStorage(): StorageLike {
  return {
    getItem: (k) => {
      try {
        return localStorage.getItem(k);
      } catch {
        return null;
      }
    },
    setItem: (k, v) => {
      try {
        localStorage.setItem(k, v);
      } catch {
        /* offline quota */
      }
    },
  };
}

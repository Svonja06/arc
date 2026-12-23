import vehiclesJson from "./vehicles.json";
import upgradesJson from "./upgrades.json";
import themesJson from "./themes.json";
import challengesJson from "./challenges.json";
import type { ChallengeDef, ThemeDef, UpgradeCategory, VehicleDef } from "../core/types";
import { CHUNKS, chunkById } from "./chunks";

export const VEHICLES = vehiclesJson.vehicles as VehicleDef[];
export const UPGRADES = upgradesJson.categories as UpgradeCategory[];
export const UPGRADE_MAX = upgradesJson.max_level;
export const THEMES = themesJson.themes as ThemeDef[];
export const THEME_CYCLE = themesJson.cycleEvery;
export const CHALLENGES = challengesJson.challenges as ChallengeDef[];
export { CHUNKS, chunkById };

export function vehicleById(id: string): VehicleDef {
  return VEHICLES.find((v) => v.id === id) ?? VEHICLES[0]!;
}

export function themeForScore(score: number): ThemeDef {
  const idx = Math.floor(Math.max(0, score) / THEME_CYCLE) % THEMES.length;
  return THEMES[idx]!;
}

export function themeBlend(score: number): { a: ThemeDef; b: ThemeDef; t: number } {
  const cycle = THEME_CYCLE;
  const pos = Math.max(0, score) / cycle;
  const i = Math.floor(pos) % THEMES.length;
  const tRaw = pos - Math.floor(pos);
  const t = tRaw > 0.82 ? (tRaw - 0.82) / 0.18 : 0;
  return { a: THEMES[i]!, b: THEMES[(i + 1) % THEMES.length]!, t };
}

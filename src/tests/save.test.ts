import { describe, expect, it } from "vitest";
import { defaultSave, loadSave, SAVE_KEY, SCHEMA_VERSION, writeSave, type StorageLike } from "../core/save";
import { resolveFlags } from "../core/featureFlags";

function mem(): StorageLike & { data: Record<string, string> } {
  const data: Record<string, string> = {};
  return {
    data,
    getItem: (k) => data[k] ?? null,
    setItem: (k, v) => {
      data[k] = v;
    },
  };
}

describe("save schema", () => {
  it("writes schema_version 1 and roundtrips progression", () => {
    const storage = mem();
    const save = defaultSave();
    save.arc = 42;
    save.highscores.bestScore = 17;
    save.vehicles.viper!.unlocked = true;
    save.vehicles.pulse!.upgrades.engine = 3;
    save.challenges["first-ride"] = true;
    writeSave(storage, save);
    const loaded = loadSave(storage);
    expect(loaded.schema_version).toBe(SCHEMA_VERSION);
    expect(loaded.arc).toBe(42);
    expect(loaded.highscores.bestScore).toBe(17);
    expect(loaded.vehicles.viper!.unlocked).toBe(true);
    expect(loaded.vehicles.pulse!.upgrades.engine).toBe(3);
    expect(loaded.challenges["first-ride"]).toBe(true);
  });

  it("migrates missing or legacy payloads deterministically", () => {
    const storage = mem();
    storage.setItem(SAVE_KEY, JSON.stringify({ arc: 9, selectedVehicle: "pulse" }));
    const loaded = loadSave(storage);
    expect(loaded.schema_version).toBe(1);
    expect(loaded.arc).toBe(9);
    expect(loaded.vehicles.pulse!.unlocked).toBe(true);
    expect(loaded.highscores.bestDistance).toBe(0);
    expect(resolveFlags(loaded.flags).garage).toBe(true);
  });
});

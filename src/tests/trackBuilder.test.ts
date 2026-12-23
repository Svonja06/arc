import { describe, expect, it } from "vitest";
import { CHUNKS } from "../content/chunks";
import { anchorsAlign, stitchTrack } from "../engine/trackBuilder";

describe("chunk library", () => {
  it("contains 16 handcrafted chunks with anchors and tiers", () => {
    expect(CHUNKS.length).toBeGreaterThanOrEqual(16);
    for (const c of CHUNKS) {
      expect(c.length).toBeGreaterThan(100);
      expect(c.tier).toBeGreaterThanOrEqual(1);
      expect(c.tier).toBeLessThanOrEqual(4);
      expect(typeof c.isBreather).toBe("boolean");
    }
    expect(CHUNKS.some((c) => c.isBreather)).toBe(true);
  });
});

describe("track stitcher", () => {
  it("keeps zero anchor discontinuities across 100 chunks", () => {
    const track = stitchTrack({ seed: 99, count: 100, score: 30 });
    expect(track.chunks.length).toBe(100);
    expect(anchorsAlign(track)).toBe(true);
    for (let i = 1; i < track.chunks.length; i++) {
      const prev = track.chunks[i - 1]!;
      const cur = track.chunks[i]!;
      expect(cur.ox).toBeCloseTo(prev.ox + prev.def.length, 5);
    }
  });

  it("never repeats any of the last 3 chunks", () => {
    const track = stitchTrack({ seed: 1234, count: 80, score: 40 });
    for (let i = 0; i < track.chunks.length; i++) {
      const window = track.chunks.slice(Math.max(0, i - 3), i).map((c) => c.def.id);
      expect(window.includes(track.chunks[i]!.def.id)).toBe(false);
    }
  });

  it("is deterministic for a given challenge seed and sequence", () => {
    const seq = ["starter-runway", "neon-loop", "starter-runway"];
    const a = stitchTrack({ seed: 33, sequence: seq, finish: true });
    const b = stitchTrack({ seed: 33, sequence: seq, finish: true });
    expect(a.chunks.map((c) => c.def.id)).toEqual(b.chunks.map((c) => c.def.id));
    expect(a.length).toBe(b.length);
    expect(a.finishX).not.toBeNull();
  });
});

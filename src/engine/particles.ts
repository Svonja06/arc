export interface Particle {
  x: number;
  y: number;
  vx: number;
  vy: number;
  life: number;
  max: number;
  size: number;
  color: string;
  kind: "spark" | "shard" | "line" | "ring";
}

export class Particles {
  items: Particle[] = [];

  burst(x: number, y: number, color: string, n: number, speed: number, kind: Particle["kind"] = "spark"): void {
    for (let i = 0; i < n; i++) {
      const a = Math.random() * Math.PI * 2;
      const s = speed * (0.4 + Math.random());
      this.items.push({
        x,
        y,
        vx: Math.cos(a) * s,
        vy: Math.sin(a) * s,
        life: 0.35 + Math.random() * 0.35,
        max: 0.7,
        size: kind === "shard" ? 5 + Math.random() * 7 : 2 + Math.random() * 3,
        color,
        kind,
      });
    }
  }

  ring(x: number, y: number, color: string): void {
    this.items.push({ x, y, vx: 0, vy: 0, life: 0.45, max: 0.45, size: 8, color, kind: "ring" });
  }

  update(dt: number): void {
    for (const p of this.items) {
      p.life -= dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vy += 420 * dt;
    }
    this.items = this.items.filter((p) => p.life > 0);
  }
}

export interface Callout {
  x: number;
  y: number;
  text: string;
  life: number;
  color: string;
}

export class Callouts {
  items: Callout[] = [];
  push(x: number, y: number, text: string, color: string): void {
    this.items.push({ x, y, text, life: 1.05, color });
  }
  update(dt: number): void {
    for (const c of this.items) {
      c.life -= dt;
      c.y -= 28 * dt;
    }
    this.items = this.items.filter((c) => c.life > 0);
  }
}

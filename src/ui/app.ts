import { CHALLENGES, THEMES, UPGRADES, VEHICLES, vehicleById } from "../content";
import { ArcadeSynth } from "../audio/synth";
import { browserStorage, loadSave, writeSave } from "../core/save";
import { isEnabled, resolveFlags } from "../core/featureFlags";
import type { ChallengeDef, SaveData } from "../core/types";
import { addShake, createCamera, resizeCamera, updateCamera } from "../engine/camera";
import { Callouts, Particles } from "../engine/particles";
import { autopilotHold } from "../engine/ai";
import { createBike, FIXED_DT, tuneVehicle, type BikeState, type TunedStats } from "../engine/physics";
import { stitchTrack } from "../engine/trackBuilder";
import { cloneTrack, stepWorld } from "../engine/world";
import { drawFrame, type TrailPoint } from "../render/renderer";
import { drawVehicle } from "../render/vehicleDraw";
import type { BuiltTrack } from "../core/types";

type Screen = "menu" | "play" | "challenges" | "garage" | "highscores" | "pause" | "wipeout" | "clear";

interface RunState {
  mode: "infinite" | "challenge" | "demo";
  challenge: ChallengeDef | null;
  track: BuiltTrack;
  bike: BikeState;
  stats: TunedStats;
  score: number;
  arcRun: number;
  distance: number;
  combo: number;
  time: number;
  acc: number;
  holding: boolean;
  slowmo: number;
  chunkCursor: number;
  loops: number;
  finished: boolean;
}

export class ArcApp {
  private canvas: HTMLCanvasElement;
  private ctx: CanvasRenderingContext2D;
  private ui: HTMLDivElement;
  private save: SaveData;
  private flags: Record<string, boolean>;
  private screen: Screen = "menu";
  private cam = createCamera(1280, 720);
  private run: RunState | null = null;
  private demo: RunState | null = null;
  private particles = new Particles();
  private callouts = new Callouts();
  private trail: TrailPoint[] = [];
  private synth = new ArcadeSynth();
  private last = 0;
  private dpr = 1;
  private garageId = "pulse";
  private shot = new URLSearchParams(location.search).get("shot");

  constructor(canvas: HTMLCanvasElement, ui: HTMLDivElement) {
    this.canvas = canvas;
    const ctx = canvas.getContext("2d");
    if (!ctx) throw new Error("Canvas unsupported");
    this.ctx = ctx;
    this.ui = ui;
    this.save = loadSave(browserStorage());
    this.flags = resolveFlags(this.save.flags);
    this.garageId = this.save.selectedVehicle;
    this.bind();
    this.resize();
    this.demo = this.makeRun("demo", null);
    this.renderUi();
    if (this.shot === "play") this.beginInfinite(true);
    if (this.shot === "garage") this.screen = "garage";
    if (this.shot === "wipeout") {
      this.beginInfinite(true);
      this.forceWipeout();
    }
    if (this.shot === "menu") this.screen = "menu";
    this.renderUi();
  }

  start(): void {
    this.last = performance.now();
    const loop = (now: number) => {
      const dt = Math.min(0.05, (now - this.last) / 1000);
      this.last = now;
      this.tick(dt);
      this.draw();
      requestAnimationFrame(loop);
    };
    requestAnimationFrame(loop);
  }

  getState() {
    return {
      screen: this.screen,
      score: this.run?.score ?? 0,
      alive: this.run?.bike.alive ?? true,
      x: this.run?.bike.x ?? 0,
      y: this.run?.bike.y ?? 0,
      grounded: this.run?.bike.grounded ?? true,
    };
  }

  beginInfinite(autoHold = false): void {
    this.run = this.makeRun("infinite", null);
    if (autoHold) this.run.holding = true;
    this.screen = "play";
    this.trail = [];
    this.renderUi();
  }

  beginChallenge(id: string, autoHold = false): void {
    const ch = CHALLENGES.find((c) => c.id === id) ?? CHALLENGES[0]!;
    this.run = this.makeRun("challenge", ch);
    if (autoHold) this.run.holding = true;
    this.screen = "play";
    this.trail = [];
    this.renderUi();
  }

  forceWipeout(): void {
    if (!this.run) this.beginInfinite(true);
    if (!this.run) return;
    this.run.bike.alive = false;
    this.run.bike.crashReason = "wipeout";
    this.onCrash();
  }

  private makeRun(mode: RunState["mode"], challenge: ChallengeDef | null): RunState {
    const stats = tuneVehicle(this.save.selectedVehicle, this.save);
    const track = cloneTrack(
      stitchTrack(
        challenge
          ? { seed: challenge.seed, sequence: challenge.chunks, finish: true }
          : { seed: mode === "demo" ? 7 : (Date.now() % 100000), count: mode === "demo" ? 10 : 36 },
      ),
    );
    const bike = createBike(stats, 48, 0);
    bike.grounded = true;
    bike.pathId = track.polylines[0]?.id ?? null;
    bike.pathS = 48;
    bike.y = -stats.wheelRadius;
    return {
      mode,
      challenge,
      track,
      bike,
      stats,
      score: 0,
      arcRun: 0,
      distance: 0,
      combo: 0,
      time: 0,
      acc: 0,
      holding: mode === "demo",
      slowmo: 1,
      chunkCursor: 0,
      loops: 0,
      finished: false,
    };
  }

  private bind(): void {
    window.addEventListener("resize", () => this.resize());
    const down = (e: Event) => {
      this.synth.unlock();
      if (this.screen === "wipeout") {
        this.retry();
        return;
      }
      if (this.screen === "play" && this.run) this.run.holding = true;
      if (this.screen === "menu" && this.demo) this.demo.holding = true;
      if (e instanceof KeyboardEvent && e.code === "KeyR" && (this.screen === "play" || this.screen === "pause")) this.retry();
      if (e instanceof KeyboardEvent && e.code === "Escape" && this.screen === "play") {
        this.screen = "pause";
        this.renderUi();
      }
    };
    const up = () => {
      if (this.run && this.screen === "play") this.run.holding = false;
    };
    window.addEventListener("pointerdown", down);
    window.addEventListener("pointerup", up);
    window.addEventListener("keydown", (e) => {
      if (["Space", "ArrowUp", "KeyW", "ArrowRight", "KeyD"].includes(e.code)) {
        e.preventDefault();
        down(e);
      }
    });
    window.addEventListener("keyup", (e) => {
      if (["Space", "ArrowUp", "KeyW", "ArrowRight", "KeyD"].includes(e.code)) up();
    });
  }

  private resize(): void {
    this.dpr = Math.min(2.5, window.devicePixelRatio || 1);
    const w = window.innerWidth;
    const h = window.innerHeight;
    this.canvas.width = Math.floor(w * this.dpr);
    this.canvas.height = Math.floor(h * this.dpr);
    this.canvas.style.width = `${w}px`;
    this.canvas.style.height = `${h}px`;
    this.ctx.setTransform(this.dpr, 0, 0, this.dpr, 0, 0);
    resizeCamera(this.cam, w, h);
  }

  private tick(dt: number): void {
    const active = this.screen === "play" || this.screen === "wipeout" ? this.run : this.demo;
    if (!active) return;
    if (this.screen === "pause") return;
    const scaled = dt * (active.slowmo < 1 ? 0.28 : 1);
    if (active.slowmo < 1) active.slowmo = Math.min(1, active.slowmo + dt * 2.4);
    active.acc += scaled;
    while (active.acc >= FIXED_DT) {
      this.stepRun(active, FIXED_DT);
      active.acc -= FIXED_DT;
    }
    this.particles.update(scaled);
    this.callouts.update(scaled);
    updateCamera(
      this.cam,
      active.bike.x,
      active.bike.y,
      active.bike.vx,
      active.bike.vy,
      !active.bike.grounded,
      active.bike.speed,
      dt,
    );
    this.synth.setEngine(active.bike.speed, active.bike.grounded, active.bike.alive);
    if (this.screen === "play" && this.run) {
      const scoreEl = this.ui.querySelector(".score");
      const arcEl = this.ui.querySelector(".arc");
      if (scoreEl) scoreEl.textContent = String(this.run.score);
      if (arcEl) arcEl.textContent = `ARC ${this.save.arc}`;
    }
    if (this.screen === "menu" && this.demo && !this.demo.bike.alive) {
      this.demo = this.makeRun("demo", null);
    }
  }

  private stepRun(run: RunState, dt: number): void {
    if (!run.bike.alive) return;
    const hold =
      run.mode === "demo" || this.shot === "play"
        ? autopilotHold(run.bike)
        : run.holding || this.shot === "wipeout";
    const ev = stepWorld(run.bike, run.stats, run.track, hold, run.time, dt);
    run.time += dt;
    run.distance = Math.max(run.distance, run.bike.x);
    this.trail.push({ x: run.bike.x - 18, y: run.bike.y + 6 });
    if (this.trail.length > 22) this.trail.shift();

    while (run.chunkCursor < run.track.chunks.length) {
      const ch = run.track.chunks[run.chunkCursor]!;
      if (run.bike.x >= ch.ox + ch.def.length) {
        run.score += 1;
        run.chunkCursor += 1;
      } else break;
    }
    if (ev.crystal) {
      run.arcRun += ev.crystal;
      this.save.arc += ev.crystal;
      this.synth.crystal();
      this.particles.burst(run.bike.x, run.bike.y, "#ffe066", 10, 160);
    }
    if (ev.boosted) {
      this.synth.boost();
      this.particles.burst(run.bike.x, run.bike.y, "#ffe066", 8, 220, "line");
    }
    if (ev.flipped) {
      this.synth.flip();
      const n = run.bike.flipsThisJump;
      const label = n >= 3 ? `+${n} MANIAC!` : n === 2 ? "+2 DOUBLE" : "+1 FLIP";
      this.callouts.push(run.bike.x, run.bike.y - 40, label, "#3cf0ff");
    }
    if (ev.landed) {
      this.synth.land();
      this.particles.burst(run.bike.x, run.bike.y + 10, "#ffffff", 12, 180);
      if (ev.perfect) {
        const add = run.bike.flipsThisJump * 2;
        run.score += add;
        run.combo += 1;
        this.synth.perfect();
        this.callouts.push(run.bike.x, run.bike.y - 56, "×2 PERFECT!", "#ffe066");
        this.particles.ring(run.bike.x, run.bike.y, "#3cf0ff");
        addShake(this.cam, 0.35);
      } else if (run.bike.flipsThisJump > 0) {
        run.score += run.bike.flipsThisJump;
        run.combo += 1;
      } else {
        run.combo = 0;
      }
      this.save.highscores.bestJumpFlips = Math.max(this.save.highscores.bestJumpFlips, run.bike.flipsThisJump);
    }
    if (ev.looped) run.loops += 1;
    if (ev.finished) {
      run.finished = true;
      this.onChallengeMaybeClear(run);
    }
    if (ev.crashed) this.onCrash();
    if (run.mode === "challenge") this.onChallengeMaybeClear(run);
    this.persistBests(run);
  }

  private onChallengeMaybeClear(run: RunState): void {
    if (run.mode !== "challenge" || !run.challenge || this.screen !== "play") return;
    const g = run.challenge.goal;
    let ok = false;
    if (g.type === "finish" || g.type === "survive") ok = run.finished;
    if (g.type === "flips") ok = run.bike.totalFlips >= g.value || (run.finished && run.bike.totalFlips >= g.value);
    if (g.type === "loops") ok = run.loops >= g.value;
    if (g.type === "score") ok = run.score >= g.value;
    if (g.type === "arc") ok = run.arcRun >= g.value;
    if (g.type === "flips" && run.finished && run.bike.totalFlips < g.value) ok = false;
    if (!ok) return;
    if (!this.save.challenges[run.challenge.id]) {
      this.save.arc += run.challenge.rewardArc;
      this.save.challenges[run.challenge.id] = true;
      writeSave(browserStorage(), this.save);
    }
    this.screen = "clear";
    this.renderUi();
  }

  private onCrash(): void {
    if (!this.run || this.screen === "wipeout") return;
    this.run.slowmo = 0.25;
    this.synth.crash();
    this.particles.burst(this.run.bike.x, this.run.bike.y, this.save.vehicles[this.save.selectedVehicle]?.paint ?? "#3cf0ff", 28, 280, "shard");
    addShake(this.cam, 1.2);
    this.persistBests(this.run);
    writeSave(browserStorage(), this.save);
    this.screen = "wipeout";
    this.renderUi();
  }

  private persistBests(run: RunState): void {
    if (run.mode !== "infinite") return;
    this.save.highscores.bestScore = Math.max(this.save.highscores.bestScore, run.score);
    this.save.highscores.bestDistance = Math.max(this.save.highscores.bestDistance, Math.floor(run.distance));
    this.save.highscores.bestCombo = Math.max(this.save.highscores.bestCombo, run.combo);
  }

  private retry(): void {
    if (!this.run) return;
    const mode = this.run.mode;
    const ch = this.run.challenge;
    this.run = this.makeRun(mode === "demo" ? "infinite" : mode, ch);
    this.screen = "play";
    this.trail = [];
    this.renderUi();
  }

  private draw(): void {
    const active = this.screen === "play" || this.screen === "wipeout" || this.screen === "pause" || this.screen === "clear" ? this.run : this.demo;
    if (!active) return;
    const veh = vehicleById(this.save.selectedVehicle);
    const prog = this.save.vehicles[veh.id]!;
    drawFrame({
      ctx: this.ctx,
      cam: this.cam,
      track: active.track,
      bike: active.bike,
      vehicle: veh,
      paint: prog.paint,
      trailColor: prog.trail,
      trail: this.trail,
      particles: this.particles,
      callouts: this.callouts,
      score: active.score,
      time: active.time,
      dpr: this.dpr,
    });
    if (this.screen === "garage") this.drawGaragePreview();
  }

  private drawGaragePreview(): void {
    const def = vehicleById(this.garageId);
    const prog = this.save.vehicles[def.id]!;
    const x = this.cam.viewW * 0.5;
    const y = 168;
    this.ctx.save();
    this.ctx.translate(x, y);
    drawVehicle(this.ctx, def, 0, 0, Math.sin(performance.now() / 700) * 0.08, performance.now() / 180, 0, prog.paint, prog.trail, 1.8);
    this.ctx.restore();
  }

  private renderUi(): void {
    const s = this.screen;
    if (s === "menu") {
      this.ui.innerHTML = `
        <div class="menu" data-testid="menu">
          <h1 class="logo">ARC</h1>
          <p class="tag">NEON STUNT RIDE</p>
          ${isEnabled(this.flags, "infiniteRide") ? `<button class="btn primary" data-act="play" data-testid="play">PLAY</button>` : ""}
          ${isEnabled(this.flags, "challenges") ? `<button class="btn" data-act="challenges">CHALLENGES</button>` : ""}
          ${isEnabled(this.flags, "garage") ? `<button class="btn" data-act="garage" data-testid="garage">GARAGE</button>` : ""}
          ${isEnabled(this.flags, "highscores") ? `<button class="btn" data-act="highscores">HIGHSCORES</button>` : ""}
        </div>`;
    } else if (s === "play" || s === "pause") {
      const run = this.run;
      this.ui.innerHTML = `
        <div class="hud" data-testid="hud">
          <div class="score">${run?.score ?? 0}</div>
          <div class="arc">ARC ${this.save.arc}</div>
          <div class="tools">
            <button class="icon-btn" data-act="mute">${this.save.muted ? "🔇" : "🔊"}</button>
            <button class="icon-btn" data-act="pause">${s === "pause" ? "▶" : "❚❚"}</button>
          </div>
        </div>
        ${s === "pause" ? `<div class="overlay"><h2>PAUSED</h2><button class="btn primary" data-act="resume">RESUME</button><button class="btn" data-act="menu">MENU</button></div>` : ""}`;
    } else if (s === "wipeout") {
      this.ui.innerHTML = `
        <div class="hud"><div class="score">${this.run?.score ?? 0}</div><div class="arc">ARC ${this.save.arc}</div></div>
        <div class="overlay" data-testid="wipeout">
          <h2>WIPEOUT</h2>
          <button class="btn primary" data-act="retry" data-testid="retry">RETRY</button>
          <button class="btn" data-act="menu">MENU</button>
        </div>`;
    } else if (s === "clear") {
      this.ui.innerHTML = `
        <div class="overlay" data-testid="clear">
          <h2>CLEAR</h2>
          <p>${this.run?.challenge?.goal.label ?? ""}</p>
          <button class="btn primary" data-act="menu">MENU</button>
        </div>`;
    } else if (s === "challenges") {
      this.ui.innerHTML = `<div class="sheet" data-testid="challenges"><h2>CHALLENGES</h2>${CHALLENGES.map((c) => `
        <div class="card">
          <div class="row"><strong>${c.name}</strong><span class="${this.save.challenges[c.id] ? "ok" : "warn"}">${this.save.challenges[c.id] ? "CLEARED" : `+${c.rewardArc} ARC`}</span></div>
          <p class="muted">${c.blurb} · ${c.goal.label}</p>
          <button class="btn" data-challenge="${c.id}">RIDE</button>
        </div>`).join("")}<button class="btn" data-act="menu">BACK</button></div>`;
    } else if (s === "garage") {
      const def = vehicleById(this.garageId);
      const prog = this.save.vehicles[def.id]!;
      this.ui.innerHTML = `<div class="sheet" data-testid="garage-screen"><h2>GARAGE</h2>
        <div class="garage-preview"></div>
        <div class="card"><div class="row"><strong>${def.name}</strong><span>${prog.unlocked ? "OWNED" : `${def.unlockCost} ARC`}</span></div>
        <p class="muted">${def.blurb}</p>
        <div class="row">${VEHICLES.map((v) => `<button class="icon-btn" data-garage="${v.id}" title="${v.name}">${v.name.slice(0, 2)}</button>`).join("")}</div>
        ${prog.unlocked ? `<button class="btn primary" data-act="select-vehicle">RIDE ${def.name}</button>` : `<button class="btn" data-act="unlock">UNLOCK ${def.unlockCost}</button>`}
        </div>
        ${UPGRADES.map((u) => {
          const lvl = prog.upgrades[u.id];
          const next = u.levels.find((l) => l.level === lvl + 1);
          return `<div class="card"><div class="row"><strong>${u.name} ${lvl}/5</strong><span>${next ? `${next.cost} ARC` : "MAX"}</span></div><p class="muted">${u.blurb}</p>${next && prog.unlocked ? `<button class="btn" data-upgrade="${u.id}">UPGRADE</button>` : ""}</div>`;
        }).join("")}
        <div class="card"><strong>NEON PAINT</strong><div>${THEMES.map((t) => `<span class="swatch" data-paint="${t.track}" style="background:${t.track}"></span>`).join("")}</div></div>
        <div class="card"><strong>TRAIL</strong><div>${THEMES.map((t) => `<span class="swatch" data-trail="${t.glow}" style="background:${t.glow}"></span>`).join("")}</div></div>
        <button class="btn" data-act="menu">BACK</button></div>`;
    } else if (s === "highscores") {
      const h = this.save.highscores;
      this.ui.innerHTML = `<div class="sheet"><h2>HIGHSCORES</h2>
        <div class="card">Best score<br><strong>${h.bestScore}</strong></div>
        <div class="card">Best distance<br><strong>${Math.floor(h.bestDistance)}</strong></div>
        <div class="card">Best single-jump flips<br><strong>${h.bestJumpFlips}</strong></div>
        <div class="card">Best combo<br><strong>${h.bestCombo}</strong></div>
        <button class="btn" data-act="menu">BACK</button></div>`;
    }

    this.ui.querySelectorAll<HTMLElement>("[data-act]").forEach((el) => {
      el.addEventListener("click", (e) => {
        e.stopPropagation();
        this.synth.unlock();
        this.onAct(el.dataset.act ?? "");
      });
    });
    this.ui.querySelectorAll<HTMLElement>("[data-challenge]").forEach((el) => {
      el.addEventListener("click", (e) => {
        e.stopPropagation();
        this.beginChallenge(el.dataset.challenge ?? "");
      });
    });
    this.ui.querySelectorAll<HTMLElement>("[data-garage]").forEach((el) => {
      el.addEventListener("click", (e) => {
        e.stopPropagation();
        this.garageId = el.dataset.garage ?? "pulse";
        this.renderUi();
      });
    });
    this.ui.querySelectorAll<HTMLElement>("[data-upgrade]").forEach((el) => {
      el.addEventListener("click", (e) => {
        e.stopPropagation();
        this.buyUpgrade(el.dataset.upgrade as "engine" | "grip" | "airSpin" | "boost");
      });
    });
    this.ui.querySelectorAll<HTMLElement>("[data-paint]").forEach((el) => {
      el.addEventListener("click", (e) => {
        e.stopPropagation();
        const prog = this.save.vehicles[this.garageId];
        if (prog) prog.paint = el.dataset.paint ?? prog.paint;
        writeSave(browserStorage(), this.save);
        this.renderUi();
      });
    });
    this.ui.querySelectorAll<HTMLElement>("[data-trail]").forEach((el) => {
      el.addEventListener("click", (e) => {
        e.stopPropagation();
        const prog = this.save.vehicles[this.garageId];
        if (prog) prog.trail = el.dataset.trail ?? prog.trail;
        writeSave(browserStorage(), this.save);
        this.renderUi();
      });
    });
  }

  private onAct(act: string): void {
    if (act === "play") this.beginInfinite();
    else if (act === "challenges") { this.screen = "challenges"; this.renderUi(); }
    else if (act === "garage") { this.screen = "garage"; this.renderUi(); }
    else if (act === "highscores") { this.screen = "highscores"; this.renderUi(); }
    else if (act === "menu") { this.screen = "menu"; this.run = null; this.demo = this.makeRun("demo", null); this.renderUi(); }
    else if (act === "retry") this.retry();
    else if (act === "pause") { this.screen = this.screen === "pause" ? "play" : "pause"; this.renderUi(); }
    else if (act === "resume") { this.screen = "play"; this.renderUi(); }
    else if (act === "mute") {
      this.save.muted = !this.save.muted;
      this.synth.setMuted(this.save.muted);
      writeSave(browserStorage(), this.save);
      this.renderUi();
    } else if (act === "select-vehicle") {
      if (this.save.vehicles[this.garageId]?.unlocked) {
        this.save.selectedVehicle = this.garageId;
        writeSave(browserStorage(), this.save);
      }
    } else if (act === "unlock") {
      const def = vehicleById(this.garageId);
      const prog = this.save.vehicles[def.id]!;
      if (!prog.unlocked && this.save.arc >= def.unlockCost) {
        this.save.arc -= def.unlockCost;
        prog.unlocked = true;
        this.save.selectedVehicle = def.id;
        writeSave(browserStorage(), this.save);
        this.renderUi();
      }
    }
  }

  private buyUpgrade(cat: "engine" | "grip" | "airSpin" | "boost"): void {
    const prog = this.save.vehicles[this.garageId];
    if (!prog?.unlocked) return;
    const nextLvl = prog.upgrades[cat] + 1;
    const catDef = UPGRADES.find((c) => c.id === cat);
    const next = catDef?.levels.find((l) => l.level === nextLvl);
    if (!next || this.save.arc < next.cost) return;
    this.save.arc -= next.cost;
    prog.upgrades[cat] = nextLvl;
    writeSave(browserStorage(), this.save);
    this.renderUi();
  }
}

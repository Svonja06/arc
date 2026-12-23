export class ArcadeSynth {
  private ctx: AudioContext | null = null;
  private master: GainNode | null = null;
  private engine: OscillatorNode | null = null;
  private engineGain: GainNode | null = null;
  muted = false;
  private unlocked = false;

  unlock(): void {
    if (this.unlocked) return;
    const Ctx = window.AudioContext || (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
    this.ctx = new Ctx();
    this.master = this.ctx.createGain();
    this.master.gain.value = this.muted ? 0 : 0.18;
    this.master.connect(this.ctx.destination);
    this.engine = this.ctx.createOscillator();
    this.engine.type = "sawtooth";
    this.engine.frequency.value = 70;
    this.engineGain = this.ctx.createGain();
    this.engineGain.gain.value = 0;
    this.engine.connect(this.engineGain);
    this.engineGain.connect(this.master);
    this.engine.start();
    this.unlocked = true;
    void this.ctx.resume();
  }

  setMuted(muted: boolean): void {
    this.muted = muted;
    if (this.master) this.master.gain.value = muted ? 0 : 0.18;
  }

  setEngine(speed: number, grounded: boolean, alive: boolean): void {
    if (!this.engine || !this.engineGain || !this.ctx) return;
    const t = this.ctx.currentTime;
    this.engine.frequency.setTargetAtTime(62 + speed * 0.08, t, 0.08);
    const g = alive && grounded ? 0.035 : alive ? 0.012 : 0;
    this.engineGain.gain.setTargetAtTime(g, t, 0.08);
  }

  private blip(freq: number, dur: number, type: OscillatorType, gain = 0.12, slide = 0): void {
    if (!this.ctx || !this.master || this.muted) return;
    const o = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    o.type = type;
    o.frequency.value = freq;
    if (slide) o.frequency.exponentialRampToValueAtTime(Math.max(40, freq + slide), this.ctx.currentTime + dur);
    g.gain.value = gain;
    g.gain.exponentialRampToValueAtTime(0.0001, this.ctx.currentTime + dur);
    o.connect(g);
    g.connect(this.master);
    o.start();
    o.stop(this.ctx.currentTime + dur + 0.02);
  }

  boost(): void {
    this.blip(180, 0.28, "sawtooth", 0.1, 420);
  }
  flip(): void {
    this.blip(640, 0.08, "square", 0.06);
  }
  perfect(): void {
    this.blip(523, 0.12, "triangle", 0.1);
    this.blip(659, 0.16, "triangle", 0.08);
    this.blip(784, 0.22, "triangle", 0.08);
  }
  crystal(): void {
    this.blip(980, 0.12, "sine", 0.09, 240);
  }
  crash(): void {
    this.blip(140, 0.4, "sawtooth", 0.16, -90);
  }
  land(): void {
    this.blip(220, 0.08, "triangle", 0.05);
  }
}

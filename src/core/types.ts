export type VehicleKind = "bike" | "car";

export type Silhouette =
  | "sportbike"
  | "streetbike"
  | "dirtbike"
  | "muscle"
  | "buggy"
  | "hyperbike";

export interface VehicleDef {
  id: string;
  name: string;
  kind: VehicleKind;
  silhouette: Silhouette;
  unlockCost: number;
  blurb: string;
  stats: {
    cruise: number;
    accel: number;
    grip: number;
    airSpin: number;
    boost: number;
    wheelbase: number;
    wheelRadius: number;
    mass: number;
  };
  palette: {
    body: string;
    accent: string;
    glow: string;
    trail: string;
  };
}

export interface UpgradeLevel {
  level: number;
  cost: number;
  multiplier: number;
}

export interface UpgradeCategory {
  id: "engine" | "grip" | "airSpin" | "boost";
  name: string;
  blurb: string;
  levels: UpgradeLevel[];
}

export interface ThemeDef {
  id: string;
  name: string;
  bgTop: string;
  bgBottom: string;
  track: string;
  glow: string;
  fill: string;
  accent: string;
  crystal: string;
  hazard: string;
}

export type GoalType =
  | "finish"
  | "flips"
  | "survive"
  | "loops"
  | "score"
  | "arc"
  | "perfect";

export interface ChallengeDef {
  id: string;
  name: string;
  blurb: string;
  seed: number;
  chunks: string[];
  goal: { type: GoalType; value: number; label: string };
  rewardArc: number;
}

export interface Highscores {
  bestScore: number;
  bestDistance: number;
  bestJumpFlips: number;
  bestCombo: number;
}

export interface VehicleProgress {
  unlocked: boolean;
  upgrades: Record<UpgradeCategory["id"], number>;
  paint: string;
  trail: string;
}

export interface SaveData {
  schema_version: number;
  arc: number;
  selectedVehicle: string;
  vehicles: Record<string, VehicleProgress>;
  highscores: Highscores;
  challenges: Record<string, boolean>;
  muted: boolean;
  flags: Record<string, boolean>;
}

export interface Vec2 {
  x: number;
  y: number;
}

export interface TrackPoint {
  x: number;
  y: number;
}

export interface Polyline {
  id: string;
  points: TrackPoint[];
  booster?: boolean;
  loop?: boolean;
  finish?: boolean;
}

export type HazardKind = "saw" | "laser" | "ceiling";

export interface Hazard {
  id: string;
  kind: HazardKind;
  x: number;
  y: number;
  r: number;
  w?: number;
  h?: number;
  motion?: "spin" | "oscillate" | "static";
  amp?: number;
  speed?: number;
  phase?: number;
  axis?: "x" | "y";
}

export interface Crystal {
  id: string;
  x: number;
  y: number;
  taken: boolean;
}

export type MoverKind = "collapse" | "elevator" | "tipper" | "gear" | "switch";

export interface Mover {
  id: string;
  kind: MoverKind;
  polylineId: string;
  x: number;
  y: number;
  w: number;
  h: number;
  delay?: number;
  amp?: number;
  speed?: number;
  phase?: number;
  triggeredAt?: number;
  angle?: number;
}

export interface ChunkDef {
  id: string;
  name: string;
  tier: 1 | 2 | 3 | 4;
  weight: number;
  isBreather: boolean;
  length: number;
  entryY: number;
  entryAngle: number;
  exitY: number;
  exitAngle: number;
  build: (ox: number, oy: number) => ChunkBuild;
}

export interface ChunkBuild {
  polylines: Polyline[];
  hazards: Hazard[];
  crystals: Crystal[];
  movers: Mover[];
}

export interface PlacedChunk {
  def: ChunkDef;
  ox: number;
  oy: number;
  index: number;
}

export interface BuiltTrack {
  chunks: PlacedChunk[];
  polylines: Polyline[];
  hazards: Hazard[];
  crystals: Crystal[];
  movers: Mover[];
  finishX: number | null;
  length: number;
}

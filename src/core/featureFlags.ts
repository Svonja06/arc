export const DEFAULT_FLAGS: Record<string, boolean> = {
  infiniteRide: true,
  challenges: true,
  garage: true,
  highscores: true,
  themeCycle: true,
  demoAttract: true,
};

export function resolveFlags(saved?: Record<string, boolean>): Record<string, boolean> {
  return { ...DEFAULT_FLAGS, ...(saved ?? {}) };
}

export function isEnabled(flags: Record<string, boolean>, key: string): boolean {
  return flags[key] !== false;
}

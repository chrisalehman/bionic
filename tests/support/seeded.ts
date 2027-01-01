// The one source of made inputs: numbers that come as if by chance and are the same on every run, so that what fails once fails again.

export interface Draws {
  /** A whole number from 0 up, and below the limit. */
  readonly below: (limit: number) => number;
  readonly pick: <T>(from: readonly T[]) => T;
}

export function seeded(seed: number): Draws {
  let state = seed;
  const below = (limit: number): number => {
    state = (Math.imul(state, 1_103_515_245) + 12_345) >>> 0;
    return (state >>> 8) % limit;
  };
  return {
    below,
    pick: (from) => {
      const one = from[below(from.length)];
      if (one === undefined) throw new Error("nothing to pick from");
      return one;
    },
  };
}

/** As many as are asked for, each made with what one seed gives. */
export function some<T>(seed: number, count: number, make: (pick: Draws["pick"], below: Draws["below"]) => T): readonly T[] {
  const { pick, below } = seeded(seed);
  return Array.from({ length: count }, () => make(pick, below));
}

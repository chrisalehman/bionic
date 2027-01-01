// What the rules of this module share: a rule that looks for several faults speaks only where it found one.

/** The facts of what was found, and null where nothing was. */
export const ifAny = <Facts>(found: readonly unknown[], facts: Facts): Facts | null => (found.length === 0 ? null : facts);

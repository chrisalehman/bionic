/** Names as a sentence has them, with “and” before the last. */
export const together = (names: readonly string[]): string => (names.length < 2 ? names.join("") : `${names.slice(0, -1).join(", ")} and ${names.slice(-1).join("")}`);

/** What stands in a list of names where there are none to name. */
export const NONE = "none";
export const isNone = (names: readonly string[]): boolean => names.length === 1 && names[0] === NONE;

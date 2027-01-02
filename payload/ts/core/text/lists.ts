/** Names as a sentence has them, with “and” before the last. */
export const together = (names: readonly string[]): string => (names.length < 2 ? names.join("") : `${names.slice(0, -1).join(", ")} and ${names.slice(-1).join("")}`);

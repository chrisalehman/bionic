/** Names as a sentence has them, with “and” before the last. */
export const together = (names: readonly string[]): string => (names.length < 2 ? names.join("") : `${names.slice(0, -1).join(", ")} and ${names.slice(-1).join("")}`);
/** Names one after the other. That there are none is said, for an empty place would leave its reader to guess. */
export const listed = (names: readonly string[]): string => (names.length === 0 ? "none" : names.join(", "));
/** A line with what it is about and how many there are, and under it each of them. That there are none is said in the line itself. */
export const itemized = (name: string, each: readonly string[], about = ""): readonly string[] => (each.length === 0 ? [`${name}: none`] : [`${name} (${each.length})${about}:`, ...each.map((one) => `  - ${one}`)]);

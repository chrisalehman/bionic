/** A commit as a sentence shows it: its first twelve characters, which a person can compare and git still knows it by. */
export const short = (commit: string): string => commit.slice(0, 12);

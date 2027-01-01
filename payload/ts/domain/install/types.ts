// What the machine has and what bionic needs of it. It is decided with no run open.

/** One thing setup can do on this machine. */
export interface SetupOffer {
  readonly item: string;
  /** Bionic does not work without a core one, and a basic one is set up unless it is refused. The others are asked for. */
  readonly class: "core" | "basic" | "when-needed" | "extra";
  readonly state: "done" | "to-do" | "not-known";
  /** What it would change, for the principal to read before they say yes. */
  readonly changes: readonly string[];
}

/** A text file of the principal's in which the lines between two marks are bionic's. Everything else in it is theirs and stays as it is. */
export type MarkedText =
  | { readonly found: "none"; readonly text: string }
  | { readonly found: "one"; readonly before: string; readonly ours: string; readonly after: string }
  /** A mark with no other, or more than one pair: what is bionic's cannot be told, so nothing is changed. */
  | { readonly found: "not-clear"; readonly line: number };

/** A program bionic needs, and the version that is there. */
export interface NeededVersion {
  readonly program: string;
  readonly needed: string;
  /** Null where it is not installed. */
  readonly found: string | null;
  readonly enough: boolean | "not-known";
}

/** One line of the health report. */
export type DoctorLine = { readonly fact: string; readonly value: string } & (
  | { readonly state: "good" | "not-known" }
  /** What mends it: setup, a command the principal types, or the principal by hand. */
  | { readonly state: "broken"; readonly mendedBy: "setup" | "command" | "principal"; readonly how: string }
);
export type DoctorReport = readonly DoctorLine[];

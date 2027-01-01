// The table of a run's criteria: for each what is tested, how, and the fault it would find. It stands in the plan or, where the plan has
// no section for it, in the design. Its names and the closed words of its cells stand once, as values, and the domain takes its types from them.

/** The names its section may have. */
export const CRITERIA_SECTIONS = ["Test design", "Eval design"] as const;

/** Its columns, by the names a table that was read gives them. */
export const CRITERIA_COLUMNS = ["requirement", "approach", "criterion", "test-type", "test", "fails-when", "task"] as const;

/** How near to a person's use of the program a criterion is shown, by the word a person writes for each. */
export const TEST_TYPES = {
  static: "static",
  unit: "unit",
  hermetic: "hermetic",
  live: "live",
  human: "human",
  measure: "measured",
} as const;
export type TestType = (typeof TEST_TYPES)[keyof typeof TEST_TYPES];

/** The same by number, as some designs write it. */
export const TEST_TIERS = { t0: "static", t1: "unit", t2: "hermetic", t3: "live", t4: "human" } as const;

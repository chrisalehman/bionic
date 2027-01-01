// § BREACHES: each test of the source finds the breach kept for it.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { breachOf, hasRule, kept, saidBy, sections } from "./breaches.ts";

/** The sections that hold what only the source can show. */
const OWED = ["copy", "state", "formats", "pure", "imports", "messages", "helpers", "tested"];
/** Those of them that may not stand yet: each owes its breach from the day it does. */
const LATER = ["glossary", "harness-names", "thin-plugin"];

describe("BREACHES", () => {
  test("every section with a rule for any tree has a breach kept for it, and every breach has its section", () => {
    const standing = sections();
    expect(kept()).toEqual(standing.filter(hasRule));
    expect([...OWED, ...LATER.filter((name) => standing.includes(name))].filter((name) => !kept().includes(name))).toEqual([]);
  });

  for (const section of kept()) {
    test(`${section} finds its breach`, async () => {
      const { root, faults } = breachOf(section);
      expect(faults.length).toBeGreaterThan(0);
      expect([...(await saidBy(section, root))].sort()).toEqual([...faults].sort());
    }, 60_000);
  }
});

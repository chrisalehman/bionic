// Where a fact stands that a rule trusts. Each such kind of file lies in the protected store, and what is kept outside it is named here
// whole, with why no rule takes it at its word. What is kept for the whole machine is the one exception: it decides how much runs at
// once, and no rule reads it to decide whether an act is allowed.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { renameSync } from "node:fs";
import { dirname, join } from "node:path";
import { EVENT_NAMES } from "../../payload/ts/events/table.ts";
import { formats } from "../../payload/ts/formats/table.ts";
import { write } from "../../payload/ts/formats/format.ts";
import { coresInUse } from "../../payload/ts/formats/home-store/cores-in-use.ts";
import { machineSettings } from "../../payload/ts/formats/home-store/machine-settings.ts";
import { clock } from "../../payload/ts/system/clock.ts";
import type { World } from "../start/planted.ts";
import { admissionAt } from "../support/admission-record.ts";
import { decided, PASSED, saidOnce, startOf } from "../support/deciding-state.ts";
import { besideOthers } from "../support/few-at-once.ts";
import { heardOf, worldOf } from "../support/guarded-command.ts";
import { full, heldFor, openWith } from "../support/held-command.ts";
import { owedCases } from "../support/owed-cases.ts";
import { put } from "../support/run-on-disk.ts";

const LIMIT = 60_000;

/** Every kind of file that is kept outside the protected store, by its name. */
const OUTSIDE = {
  "state-folder": [
    // It is read by whom it was written for, and its digest stands in the run's record.
    "rendered-document",
    // It tells a person whether the monitor runs.
    "monitor-pass",
    // It asks for a turn and says nothing of it.
    "turn-request",
  ],
  "home-store": [
    // These are of the whole machine, and decide how much runs at once.
    "admission-record", "cores-in-use", "measured-costs", "machine-settings",
    // It names processes, and the system is asked whether they run.
    "live-session",
  ],
};

/** The ways the home store may stand that are not the truth. Each is of everything admission control reads, so that what one file says is not made up for by another. */
const home = (one: World): string => join(one.claudeHome, "bionic-3");
const WRONG: Readonly<Record<string, (one: World) => void | Promise<void>>> = {
  "taken away": (one) => { renameSync(home(one), join(dirname(one.project), "home-away")); },
  "filled with what is no entry": (one) => {
    for (const file of ["admission/record.jsonl", "admission/costs.jsonl", "admission/cores-in-use.json", "settings.json"]) put(join(home(one), file), "{\n");
  },
  "told that the machine is full": async (one) => {
    await full(one);
    put(join(dirname(admissionAt(one)), "cores-in-use.json"), write(coresInUse, { at: clock.now(), cores: 500, overSeconds: 1 }));
    put(join(home(one), "settings.json"), write(machineSettings, { sharePercent: 1, coresKeptBack: 0, notifications: null }));
  },
};

/** The test runner's own, which has no type for what it gives back. */
const containing: (text: string) => unknown = expect.stringContaining;

describe("TRUSTED-PLACES", () => {
  const event = owedCases("TRUSTED-PLACES", besideOthers);

  describe("the places of what a rule trusts", () => {
    test("every kind of file is kept in the protected store, but for those named here", () => {
      const outside = formats.filter(({ place }) => place.in !== "protected-store");
      expect(Object.fromEntries(Object.entries(Object.groupBy(outside, ({ place }) => place.in)).map(([place, held]) => [place, held.map(({ name }) => name)]))).toEqual(OUTSIDE);
    });

    for (const name of EVENT_NAMES) for (const [way, change] of Object.entries(WRONG)) {
      event(`${name}: what is kept for the whole machine changes no answer where it is ${way}`, async () => {
        expect(await saidOnce(name, change)).toEqual(await saidOnce(name));
      }, LIMIT);
    }

    event("before-shell-command, before-agent-start: a full machine holds back a heavy command and one more agent that writes, and nothing else", async () => {
      const one = worldOf({ worktrees: { w1: { agent: "digger", task: "T1" }, w2: { agent: "walker", task: "T2" } } });
      await full(one);
      await using claude = openWith(heldFor(1), one);
      const typed = async (command: string): Promise<readonly unknown[]> => decided(await heardOf(claude, one, command, {}, { timeout: 60_000 }));
      const starts = async (name: string, role: string): Promise<readonly unknown[]> => decided(await claude.happened("PreToolUse", "Agent", { tool_use_id: `toolu_${name}`, tool_input: startOf(name, role) }));
      expect(await typed("git status")).toEqual(PASSED);
      expect(await typed("npm test")).toEqual(["refused", [containing("bionic: this command was not run, because the machine has no room for it.")]]);
      expect(await starts("digger", "bionic:implementor")).toEqual(PASSED);
      expect(await starts("walker", "bionic:implementor")).toEqual(["refused", [containing("bionic: no agent was started, because the machine has no room for one more:")]]);
      expect(await starts("reader", "bionic:critic")).toEqual(PASSED);
    }, LIMIT);
  });
});

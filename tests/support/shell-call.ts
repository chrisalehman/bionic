// What the event before a shell call leaves for the events after it, put there as entries: a test run that is to be made, and the slot a
// heavy command holds.
import { appendFileSync, mkdirSync } from "node:fs";
import { dirname } from "node:path";
import { maskCommand } from "../../payload/ts/core/mask.ts";
import { digestOf } from "../../payload/ts/core/text/digest.ts";
import { write } from "../../payload/ts/formats/format.ts";
import { testRuns } from "../../payload/ts/formats/records/test-runs.ts";
import { clock } from "../../payload/ts/system/clock.ts";
import { idOf } from "../formats/samples.ts";
import type { World } from "../start/planted.ts";
import { keepInAdmission, lineIn } from "./admission-record.ts";
import { headOf, TESTS } from "./guarded-command.ts";
import { CORE, keptAt, SESSION } from "./recorded-session.ts";
import { at } from "./rule-cases.ts";

interface Intended {
  readonly call: string;
  readonly worktree?: string;
  readonly clean?: boolean;
}
/** A run of the full test command in this worktree, at the commit the main checkout is at. */
export function intended(one: World, { call, worktree = "main-checkout", clean = true }: Intended): void {
  const record = keptAt(one, testRuns.place, { worktree });
  mkdirSync(dirname(record), { recursive: true, mode: 0o700 });
  appendFileSync(record, `\n${write(testRuns, {
    at: at(3), core: CORE, session: idOf("session", SESSION), call: idOf("tool-call", call), override: null,
    entry: { kind: "test-run-intended", command: maskCommand({ raw: TESTS }), typed: digestOf(TESTS), configuration: digestOf(`regression-command: ${TESTS}\n`), state: { commit: headOf(one.project), clean } },
  })}`);
}
/** The slot a heavy command asked for with its call. */
export const heldByCommand = (one: World, call: string): void => keepInAdmission(one, [lineIn(clock.now(), {
  kind: "slot-requested", request: idOf("slot-request", call), harness: CORE, cores: 1, room: { inUse: 0, capacity: 8 }, work: { kind: "heavy-command", session: idOf("session", SESSION), call: idOf("tool-call", call) },
})]);

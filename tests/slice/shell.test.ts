// The guardrail on a shell command from end to end, with one of its rules: where a session's agents cannot be told apart, no command
// runs. What it decides on is the session's record, and a record it cannot rest on lets no command through.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { mkdirSync } from "node:fs";
import type { SessionEntry } from "../../payload/ts/formats/records/session-record.ts";
import { sessionRecord } from "../../payload/ts/formats/records/session-record.ts";
import { parseTimestamp } from "../../payload/ts/core/time.ts";
import type { Called } from "../stub/claude-code.ts";
import { CORE, keptAt, lineOf, recorded, SESSION } from "../support/recorded-session.ts";
import { valueOf } from "../support/value-of.ts";

const SINCE = "2026-12-31T08:00:02Z";
const entry = (second: number, one: SessionEntry["entry"]): string => lineOf(valueOf(parseTimestamp(`2026-12-31T08:00:0${second}Z`)), one);

const ACTIVE = entry(1, { kind: "session-activated", page: "canonical-sdlc" });
const WITHOUT_ID = entry(2, { kind: "agent-started-without-id" });
const ANOTHER_CORE = entry(3, { kind: "core-started", bionic: "3.0.0", harness: "2.1.358", startedBy: { process: CORE, program: "claude" } });

/** Whether a command ran, and what was said of it. */
const told = ({ ran, before: { decision, reasons, context, notices } }: Called): readonly unknown[] => [ran, decision, reasons, context, notices];
const PASSED = [true, "none", [], [], []];
const COMMAND = { command: "echo one" };

describe("SHELL", () => {
  test("once an agent's start named no agent, an active session's command is refused by the rule, and does not run", async () => {
    await using claude = recorded([ACTIVE, WITHOUT_ID]).claude;
    for (const tool of ["Bash", "Monitor"]) {
      const called = await claude.call(tool, COMMAND);
      expect(called.before.entries).toEqual([{ tool: "before-shell-command", came: "answer" }]);
      expect(told(called)).toEqual([false, "refused", [
        `bionic: this session's agents cannot be told apart. The start of one was reported without its id at ${SINCE}, so a call that seems the main thread's may be an agent's. Start the session again, which starts bionic's core with it, and then make this call again.`,
      ], [], []]);
    }
  });

  test("the rule holds a command of an agent's too", async () => {
    await using claude = recorded([ACTIVE, WITHOUT_ID]).claude;
    const heard = await claude.happened("PreToolUse", "Bash", { tool_input: COMMAND, tool_use_id: "toolu_1", agent_id: "a7f3c21", agent_type: "bionic:implementor" });
    expect(heard.decision).toBe("refused");
  });

  const silent: readonly (readonly [string, readonly string[], string?])[] = [
    ["a session with no record", []],
    ["an active session in which every start named its agent", [ACTIVE]],
    ["a session in which bionic is not active, whatever its record says", [WITHOUT_ID]],
    ["a session whose core was started again since", [ACTIVE, WITHOUT_ID, ANOTHER_CORE]],
    ["a session beside another that cannot tell its agents apart", [ACTIVE, WITHOUT_ID], "another-session"],
  ];
  for (const [what, lines, of] of silent) {
    test(`it says nothing in ${what}`, async () => {
      await using claude = recorded(lines, of).claude;
      const called = await claude.call("Bash", COMMAND);
      expect(called.before.entries).toEqual([{ tool: "before-shell-command", came: "answer" }]);
      expect(told(called)).toEqual(PASSED);
    });
  }

  const unsure: readonly (readonly [string, readonly string[]])[] = [
    ["a line that was cut short", [ACTIVE, WITHOUT_ID.slice(0, 40)]],
    ["a line of another kind before the one that activates it", ["{}\n", ACTIVE]],
    ["a line of a version that is not known", [ACTIVE, WITHOUT_ID.replace(/"version": ?1/, '"version": 2')]],
  ];
  for (const [what, lines] of unsure) {
    test(`no command runs where the session's record holds ${what}`, async () => {
      await using claude = recorded(lines).claude;
      const called = await claude.call("Bash", COMMAND);
      expect([called.ran, called.before.decision]).toEqual([false, "refused"]);
      expect(called.before.entries).toEqual([{ tool: "before-shell-command", came: "failure" }]);
    });
  }

  test("no command runs where the session's record cannot be read, and the next command is answered again", async () => {
    const { one, claude } = recorded([]);
    await using open = claude;
    mkdirSync(keptAt(one, sessionRecord.place, { session: SESSION }), { recursive: true });
    expect((await open.call("Bash", COMMAND)).ran).toBe(false);
    expect(told(await open.call("Read", { file_path: "/work/a" }))).toEqual(PASSED);
    expect(open.printed()).toBe("");
  });
});

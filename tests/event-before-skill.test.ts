// The activation of a session by bionic's main skill, used as a skill or typed as a command page, from end to end: which pages activate,
// what the principal is shown, and that the page does not open where the activation could not be recorded. Each case is put to the plugin
// as it ships, through the stub, and to the released shell, whose answer stands beside ours.
import "./preload.ts";
import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { chmodSync, existsSync, mkdirSync, readFileSync } from "node:fs";
import { dirname } from "node:path";
import { answerEntrance, readEvent } from "../payload/ts/claude-code/events-in.ts";
import { timestampAt } from "../payload/ts/core/time.ts";
import { BIONIC_VERSION } from "../payload/ts/core/version.ts";
import { HANDLERS } from "../payload/ts/events/handlers.ts";
import { deadlineOf } from "../payload/ts/events/table.ts";
import { read } from "../payload/ts/formats/format.ts";
import { type SessionEntry, sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { wordingOfMessage } from "../payload/ts/messages/message.ts";
import { wordingOfRule } from "../payload/ts/messages/rule.ts";
import { type Clock, clock } from "../payload/ts/system/clock.ts";
import { FINAL_BUILD } from "../tools/ts/recorded.ts";
import { type Answer as Compared, shellAnswers } from "./compare/tool.ts";
import { session, SHIPPED, storeOf, type World, world } from "./start/planted.ts";
import type { ClaudeCode, Heard } from "./stub/claude-code.ts";
import { handedOver, SAMPLES } from "./support/listed-event.ts";
import { keepLines, keptAt, lineOf } from "./support/recorded-session.ts";
import { valueOf } from "./support/value-of.ts";

type Way = "skill" | "page";
const WAYS = ["skill", "page"] as const;
const ENTRANCE = { skill: "before-skill", page: "command-page-expanded" } as const;
const REFUSES = { skill: "no-skill-without-activation", page: "no-page-without-activation" } as const;

const MAIN = "bionic:canonical-sdlc";
const VERSION_LINE = wordingOfMessage({ message: "setup-version", facts: { version: BIONIC_VERSION, folder: SHIPPED } });
const answered = (way: Way) => [{ tool: ENTRANCE[way], came: "answer" }];
const told = ({ entries, decision, reasons, context, notices, input }: Heard): readonly unknown[] => [entries, decision, reasons, context, notices, input];
/** The page opens, and nothing is said but what is shown to the principal. */
const opens = (way: Way, ...notices: readonly string[]): readonly unknown[] => [answered(way), "none", [], [], notices, null];
/** The reason of a refused skill goes to Claude, so the principal is shown a line of their own. That of a page that does not expand is shown to them. */
const refused = (way: Way, page: string, why: string): readonly unknown[] =>
  [answered(way), "refused", [wordingOfRule({ rule: REFUSES[way], facts: { page, why } })], [], way === "skill" ? [wordingOfMessage({ message: "skill-not-loaded", facts: { page, why } })] : [], null];

let one: World;
let claude: ClaudeCode;
beforeAll(() => {
  one = world();
  claude = session(SHIPPED, {}, one);
});
afterAll(() => claude.close());

/** A page is opened in a session, as Claude Code reports it. */
const open = (way: Way, of: string, page: string, by: ClaudeCode = claude): Promise<Heard> =>
  way === "skill"
    ? by.happened("PreToolUse", "Skill", { session_id: of, tool_input: { skill: page }, tool_use_id: `toolu_${of}` })
    : by.happened("UserPromptExpansion", page, { session_id: of, command_args: "" });
const recordAt = (of: string, where: World = one): string => keptAt(where, sessionRecord.place, { session: of });
/** What the record of a session holds, and null where there is none. */
function kept(of: string, where: World = one): readonly SessionEntry[] | null {
  if (!existsSync(recordAt(of, where))) return null;
  const { entries, damaged } = valueOf(read(sessionRecord, { ok: true, value: readFileSync(recordAt(of, where)) }));
  expect(damaged).toEqual([]);
  return entries;
}
const activated = (page: string): SessionEntry["entry"] => ({ kind: "session-activated", page });
const AGO = valueOf(timestampAt(Date.now() / 1000 - 600));

/** Every name the main skill may be called by. A command page is reported by two of them alone, and Claude Code asks no entry for the others. */
const NAMES: readonly (readonly [Way, string])[] = [
  ["skill", MAIN], ["skill", "canonical-sdlc"], ["skill", `/${MAIN}`], ["skill", "/canonical-sdlc"], ["page", MAIN], ["page", "canonical-sdlc"],
];
const OTHERS: readonly (readonly [Way, string])[] = [
  ["skill", "bionic:status"], ["skill", "superpowers:brainstorming"], ["skill", "other:canonical-sdlc"], ["skill", "canonical-sdlc-2"], ["skill", "//canonical-sdlc"],
  ["page", "bionic:setup"], ["page", "bionic:canonical-sdlc-2"],
];
const idOfCase = (at: number, [way, page]: readonly [Way, string]): string => `${way}-${at}-${page.replaceAll(/[^a-z0-9]/g, "-")}`;

describe("a page that is opened", () => {
  NAMES.forEach(([way, page], at) => {
    test(`${REFUSES[way]} lets it open, and the session is recorded as active before: the ${way} ${page}`, async () => {
      const of = idOfCase(at, [way, page]);
      expect(kept(of)).toBeNull();
      expect(told(await open(way, of, page))).toEqual(opens(way, VERSION_LINE));
      expect<unknown>(kept(of)).toMatchObject([{ session: of, call: way === "skill" ? `toolu_${of}` : null, override: null, entry: activated(page) }]);
    });
  });
  OTHERS.forEach(([way, page], at) => {
    test(`no other page activates: the ${way} ${page}`, async () => {
      const of = idOfCase(at, [way, page]);
      expect(told(await open(way, of, page))).toEqual(opens(way));
      expect(kept(of)).toBeNull();
      expect(told(await open(way, of, MAIN))).toEqual(opens(way, VERSION_LINE));
      expect(kept(of)).toHaveLength(1);
    });
  });
  for (const way of WAYS) {
    test(`an active session is left as it is, and the version is shown again: the ${way}`, async () => {
      const of = `again-${way}`;
      keepLines(one, [lineOf(AGO, activated("canonical-sdlc"), of)], of);
      for (let times = 0; times < 2; times += 1) expect(told(await open(way, of, MAIN))).toEqual(opens(way, VERSION_LINE));
      expect(kept(of)).toMatchObject([{ at: AGO, entry: activated("canonical-sdlc") }]);
    });
    test(`from then on the guardrails hold in the session, and not in another: the ${way}`, async () => {
      const stop = async (of: string): Promise<string> => (await claude.happened("PreToolUse", "TaskStop", { session_id: of, tool_input: { task_id: "ghost" }, tool_use_id: "toolu_stop" })).decision;
      const [of, next] = [`holds-${way}`, `beside-${way}`];
      expect([await stop(of), await stop(next)]).toEqual(["none", "none"]);
      await open(way, of, MAIN);
      expect([await stop(of), await stop(next)]).toEqual(["refused", "none"]);
    });
  }
  test("an agent that uses the skill activates the session it works in, as the main thread does", async () => {
    expect((await claude.happened("PreToolUse", "Skill", { session_id: "by-agent", tool_input: { skill: MAIN }, tool_use_id: "toolu_a", agent_id: "a7f3c21", agent_type: "bionic:implementor" })).decision).toBe("none");
    expect(kept("by-agent")).toMatchObject([{ session: "by-agent", entry: activated(MAIN) }]);
  });
});

describe("whose session it is", () => {
  for (const way of WAYS) {
    test(`the event names it, and an environment that names another is not asked: the ${way}`, async () => {
      const apart = world();
      await using cleared = session(SHIPPED, { session: "after-the-clear", coreSession: "before-the-clear" }, apart);
      expect(told(await open(way, cleared.session, MAIN, cleared))).toEqual(opens(way, VERSION_LINE));
      expect(kept("after-the-clear", apart)).toHaveLength(1);
      expect(kept("before-the-clear", apart)).toBeNull();
    });
  }
  test("an event that carries no tool call id is read and answered, and a permission request names its question by the tool and its input", async () => {
    const page = { ...SAMPLES["command-page-expanded"], command_name: MAIN };
    for (const sent of [page, SAMPLES["permission-request"]]) expect(sent).not.toHaveProperty("tool_use_id");
    const store = await storeOf(world());
    const answer = await answerEntrance({ tool: "command-page-expanded", arguments: handedOver("command-page-expanded", page), id: null }, HANDLERS, { clock, store }, new AbortController().signal);
    expect(answer).toMatchObject({ failed: false });
    expect(answer?.text).not.toContain("refuses");
    const asked = valueOf(readEvent("permission-request", handedOver("permission-request", SAMPLES["permission-request"])));
    expect(asked.requested).toEqual({ of: "bionic-tool", call: { tool: "run_status", arguments: { run: "wave-1" } } });
  });
});

describe("where the activation cannot be recorded", () => {
  for (const way of WAYS) {
    test(`${REFUSES[way]}: the page does not open, and opens once the cause is mended: nothing can be written`, async () => {
      const of = `closed-${way}`;
      const folder = dirname(recordAt(of));
      mkdirSync(folder, { recursive: true, mode: 0o700 });
      chmodSync(folder, 0o500);
      expect(told(await open(way, of, MAIN))).toEqual(refused(way, MAIN, `EACCES, at ${recordAt(of)}`));
      expect(told(await open(way, of, "bionic:setup"))).toEqual(opens(way));
      chmodSync(folder, 0o700);
      expect(kept(of)).toBeNull();
      expect(told(await open(way, of, MAIN))).toEqual(opens(way, VERSION_LINE));
      expect(kept(of)).toHaveLength(1);
    });
    test(`${REFUSES[way]}: the page does not open: the session's record cannot be read or has a damaged line`, async () => {
      const of = `unread-${way}`;
      const at = `sessions/${of}/record.jsonl`;
      keepLines(one, [lineOf(AGO, activated("canonical-sdlc"), of)], of);
      chmodSync(recordAt(of), 0);
      expect(told(await open(way, of, MAIN))).toEqual(refused(way, MAIN, `${at} was not read: EACCES`));
      // What is no page of the main skill's is not held up by it.
      expect(told(await open(way, of, "bionic:setup"))).toEqual(opens(way));
      chmodSync(recordAt(of), 0o600);
      expect(told(await open(way, of, MAIN))).toEqual(opens(way, VERSION_LINE));
      keepLines(one, ["{}\n"], of);
      expect(told(await open(way, of, MAIN))).toEqual(refused(way, MAIN, `${at} is damaged at line 4`));
      expect(told(await open(way, of, "bionic:setup"))).toEqual(opens(way));
    });
  }
  test("the line for the principal names the skill and the cause", () => {
    const line = wordingOfMessage({ message: "skill-not-loaded", facts: { page: MAIN, why: "EACCES, at /p/record.jsonl" } });
    for (const said of [MAIN, "EACCES, at /p/record.jsonl", "do not hold in this session"]) expect(line).toContain(said);
    expect(line).not.toContain("\n");
  });
  test("a skill that is refused is not loaded", async () => {
    const apart = world();
    await using shut = session(SHIPPED, { session: "shut" }, apart);
    const folder = dirname(recordAt("shut", apart));
    mkdirSync(folder, { recursive: true, mode: 0o700 });
    chmodSync(folder, 0o500);
    expect((await shut.call("Skill", { skill: MAIN })).ran).toBe(false);
    chmodSync(folder, 0o700);
    expect((await shut.call("Skill", { skill: MAIN })).ran).toBe(true);
  });
  for (const way of WAYS) {
    test(`once the time is over the page does not open, and nothing is recorded any more: the ${way}`, async () => {
      const apart = world();
      const store = await storeOf(apart);
      const name = ENTRANCE[way];
      const sent = way === "skill" ? { ...SAMPLES["before-skill"], session_id: "late" } : { ...SAMPLES["command-page-expanded"], command_name: MAIN, session_id: "late" };
      /** The time is over at once, while the handler still reads, or never. */
      const answer = async (isLate: boolean): Promise<string> => {
        const timed: Clock = { ...clock, passed: () => 0, after: (_, work) => { if (isLate) queueMicrotask(work); return () => {}; } };
        return (await answerEntrance({ tool: name, arguments: handedOver(name, sent), id: null }, HANDLERS, { clock: timed, store }, new AbortController().signal))?.text ?? "";
      };
      const late = JSON.stringify(wordingOfMessage({ message: "event-late", facts: { seconds: deadlineOf(name) } }));
      expect(await answer(true)).toContain(late);
      // The handler goes on reading after it was given up. What it would still change, it has changed by then.
      await Bun.sleep(500);
      expect(kept("late", apart)).toBeNull();
      expect(await answer(false)).not.toContain(late);
      expect(kept("late", apart)).toHaveLength(1);
    });
  }
});

describe("beside the shell", () => {
  interface Case {
    readonly way: Way;
    readonly page: string;
    readonly active: boolean;
  }
  /** Whether the session is active afterwards, and whether the principal is shown a version. */
  type Did = { readonly active: boolean; readonly version: boolean; readonly stops: boolean };
  const cases: readonly Case[] = [...NAMES, ...OTHERS].flatMap(([way, page]) => [false, true].map((active) => ({ way, page, active })));
  const SESSION = "5f6c0d9e-1111-4222-8333-444455556666";
  let asked: Promise<readonly Compared<Case, Did>[]> | undefined;
  /** Both scripts of the shell's that stand on the event, each asked with the same input, as Claude Code asks them. */
  const shell = (): Promise<readonly Compared<Case, Did>[]> => (asked ??= shellAnswers<Case, Did>({
    commit: FINAL_BUILD, load: [], inputs: cases,
    ask: `
      git init -q .
      sent="$(jq -c --arg folder "$PWD" '.cwd = $folder')"
      for script in engage opening-line; do
        printf '%s' "$sent" | env -u CLAUDE_PROJECT_DIR -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CONFIG_DIR bash "$SHELL_TREE/hooks/$script.sh" || echo "stops"
      done
      [ -f .bionic/tmp/engaged-${SESSION}.state ] && echo active`,
    given: ({ way, page, active }) => ({
      ...(active ? { files: { [`.bionic/tmp/engaged-${SESSION}.state`]: "plan=none\n" } } : {}),
      input: JSON.stringify({ session_id: SESSION, ...(way === "skill" ? { hook_event_name: "PreToolUse", tool_name: "Skill", tool_input: { skill: page }, tool_use_id: "toolu_1" } : { hook_event_name: "UserPromptExpansion", command_name: page, command_args: "" }) }),
    }),
    read: ({ out }) => {
      const lines = out.split("\n");
      return { active: lines.includes("active"), version: lines.some((line) => line.startsWith('{"systemMessage":"bionic ')), stops: lines.includes("stops") };
    },
  }));
  cases.forEach((made, at) => {
    const { way, page, active } = made;
    test(`the ${way} ${page} in a session that is ${active ? "active" : "not active"}: both do the same`, async () => {
      const of = `shell-${at}`;
      if (active) keepLines(one, [lineOf(AGO, activated("canonical-sdlc"), of)], of);
      const heard = await open(way, of, page);
      const ours: Did = { active: kept(of) !== null, version: heard.notices.includes(VERSION_LINE), stops: heard.decision !== "none" };
      expect((await shell())[at]).toMatchObject({ input: made, value: ours });
    }, 400_000);
  });
});

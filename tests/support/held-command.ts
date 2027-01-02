// A machine on which a heavy command is held for room: full until a test makes room on it, and with the plugin as it ships but for what
// the machine is busy with, so that what else runs beside the tests changes no answer, and for the core's own measuring, so that each one
// there was is an event's or a tool's.
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { parseTimestamp, secondsBetween, type Timestamp } from "../../payload/ts/core/time.ts";
import { HOLD_SECONDS } from "../../payload/ts/domain/admission/load-rules.ts";
import { wordingOfRule } from "../../payload/ts/messages/rule.ts";
import { clock } from "../../payload/ts/system/clock.ts";
import { ownIdentity } from "../../payload/ts/system/processes.ts";
import { deadlineIn } from "../../payload/ts/system/signals.ts";
import { idOf } from "../formats/samples.ts";
import { instead, planted, type World, session } from "../start/planted.ts";
import type { ClaudeCode, Heard } from "../stub/claude-code.ts";
import { keepInAdmission, lineIn, MEASURES_NOTHING_ITSELF } from "./admission-record.ts";
import { heardOf, type Setting, type Typed } from "./guarded-command.ts";
import { keepLines, lineOf, SESSION } from "./recorded-session.ts";
import { valueOf } from "./value-of.ts";

/** Every measuring takes its time, finds a machine with nearly nothing in use, and says in Claude Code's folder that there was one. */
const MEASURED = "measurings";
const loads = (seconds: number) => ({
  ...MEASURES_NOTHING_ITSELF,
  "ts/system/load.ts": (text: string): string => [
    (of: string): string => of.replace(/(?<=\nconst BETWEEN = )\d+(?=;\n)/, String(seconds)),
    instead("import { statfs }", "import { appendFile, statfs }"),
    instead("  const began = clock.passed();\n", `  const began = clock.passed();\n  await appendFile(\`\${process.env["CLAUDE_CONFIG_DIR"]}/${MEASURED}\`, "one\\n");\n`),
    instead("const cores = Number((", "const cores = 0.1 + 0 * Number(("),
  ].reduce((changed, change) => change(changed), text),
});
/** How long a measuring takes. */
export const LOOK = 2;
const SETTING = `export const HOLD_SECONDS = ${HOLD_SECONDS};`;
/** The plugin with its one setting of how long a command is held at this value, and with a measuring that takes so long. */
export const heldFor = (seconds: number, look = LOOK): string => planted({ ...loads(look), "ts/domain/admission/load-rules.ts": instead(SETTING, `export const HOLD_SECONDS = ${seconds};`) });
export const asItShips = (): string => planted(loads(LOOK));
export const openWith = (plugin: string, one: World): ClaudeCode => session(plugin, { session: SESSION }, one);
/** How many times the cores in use were measured. */
export function measurings({ claudeHome }: World): number {
  const path = join(claudeHome, MEASURED);
  return existsSync(path) ? readFileSync(path, "utf8").trim().split("\n").length : 0;
}

/** Ends the slot of a request, as its end does. Without its work the machine has room. */
export const givenBack = (one: World, request: string): void => keepInAdmission(one, [lineIn(clock.now(), { kind: "slot-given-back", request: idOf("slot-request", request) })]);
let works = 0;
/** Work of another session, under a Claude Code that runs, which is promised more than the machine has. It gives the name of its request. */
export async function full(one: World, cores = 500): Promise<string> {
  const request = `work-${works += 1}`;
  const harness = valueOf(await ownIdentity(deadlineIn(5000)));
  const work = { kind: "agent-message", session: idOf("session", "6a7d1e0f-1111-4222-8333-444455556666"), call: idOf("tool-call", "toolu_other"), agent: idOf("agent", "a5") } as const;
  keepInAdmission(one, [lineIn(clock.now(), { kind: "slot-requested", request: idOf("slot-request", request), harness, cores, room: { inUse: 0, capacity: 8 }, work })]);
  return request;
}

/** What the session was told last of its waits for room: that one ended in room, or that a refusal holds until a time. */
export const toldOfRoom = (one: World, last: "a wait ended in room" | Timestamp): void => keepLines(one, [lineOf(clock.now(), {
  kind: "told", ...(last === "a wait ended in room" ? { what: "heavy-command-is-held", about: "toolu_0" } : { what: "no-heavy-command-without-room", about: last }),
})]);

export interface Answered {
  readonly heard: Heard;
  /** From the event to its answer. */
  readonly seconds: number;
  readonly at: Timestamp;
}
/** What the guardrail says of a command, and how long that took. */
export async function answered(claude: ClaudeCode, one: World, command: string, typed: Typed = {}, setting: Setting = {}): Promise<Answered> {
  const from = performance.now();
  const heard = await heardOf(claude, one, command, setting, typed);
  return { heard, seconds: (performance.now() - from) / 1000, at: clock.now() };
}
/** The time a refusal for want of room names. It throws where the command was not refused so, in these words and no others. */
export function tryAgainAt({ heard: { decision, reasons, input } }: Answered): Timestamp {
  const [said = "", ...more] = reasons;
  const found = /\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ/.exec(said)?.[0] ?? "";
  if (decision !== "refused" || more.length > 0 || input !== null || said !== wordingOfRule({ rule: "no-heavy-command-without-room", facts: { tryAgainAt: found } })) throw new Error(`it was not refused for want of room: ${decision}: ${reasons.join("\n")}`);
  return valueOf(parseTimestamp(found));
}
/** In how many seconds from its answer the refused command is to be typed again. */
export const secondsToWait = (one: Answered): number => secondsBetween(one.at, tryAgainAt(one));

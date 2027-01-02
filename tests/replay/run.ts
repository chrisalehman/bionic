// The replay: each recorded call of 2.x is put to the new program through the stub of Claude Code, in a world put back as it was before
// the call, at the recorded second, and its decision and its rule are held to the shell's. A core is started for each call, so that
// none works on a state a core wrote. A recording that cannot be read ends the replay, and no call is passed over.
import { existsSync, mkdtempSync, readdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { type Lists, readLists } from "../../tools/ts/place-lists.ts";
import { FINAL_BUILD } from "../../tools/ts/recorded.ts";
import { recordingsOf, rowsOf } from "../../tools/ts/record.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { findPlaces, lineOf, type Place } from "../../tools/ts/shell-places.ts";
import { contentsOf, lines } from "../record/recordings.ts";
import { SHIPPED } from "../start/planted.ts";
import { type Heard, claudeCode } from "../stub/claude-code.ts";
import { readAnswer } from "../stub/answer.ts";
import { isEventKind, EVENTS } from "../stub/events.ts";
import { isList, isObject, isText, parsed } from "../stub/json.ts";
import { type Converted, converter, literal, type RecordedCall } from "./convert.ts";
import { FAULT, NAMES, SECOND } from "./pinned.ts";
import { putBack } from "./put-back.ts";

export const RECORDINGS = recordingsOf(ROOT, FINAL_BUILD);
/** Whether this machine has the recordings, which hold private data and so are in no repository. */
export const isRecorded = existsSync(join(RECORDINGS, "calls"));
/** What a test that needs them adds to its name where it does not run. */
export const NOT_RUN = isRecorded ? "" : " -- did not run, because this machine has no recordings";
/** The shell's two scripts whose calls are replayed, each with the event it heard. */
const REPLAYED: ReadonlyMap<string, string> = new Map([["hooks/bash-walls.sh", "before a shell command"], ["hooks/canonical-sdlc-governing-skill.sh", "before a file write"]]);
/** The other scripts of the shell that decide, whose calls are not replayed yet. */
export const NOT_YET: ReadonlyMap<string, string> = new Map([
  ["hooks/dispatch-preflight.sh", "before an agent's start"], ["hooks/permission-answer.sh", "a permission request"], ["hooks/stop.sh", "the end of a turn and the stop of an agent"],
]);

// ---- an answer

export type Decision = Heard["decision"];
/** What carries a sentence of the shell into the new program, as the lists of its places say it. */
export type Carrier = { readonly by: "rule"; readonly rule: string } | { readonly by: "difference"; readonly number: number } | { readonly by: "no-rule"; readonly reason: string };
/** The shell's answer, with what carries each of its sentences. */
export interface Before {
  readonly decision: Decision;
  readonly carriers: readonly Carrier[];
}
export interface Now {
  readonly decision: Decision;
  /** The rules that refused, or those that asked where none did. */
  readonly rules: readonly string[];
  /** Why no rule was asked, where the answer came from no rule: a core that cannot run, a handler that failed, or a time that ran out. */
  readonly fault: string | null;
}
/** How the two answers stand to each other. A failure says what differs, and no word of the call. */
export type Found = { readonly is: "same" } | { readonly is: "difference"; readonly numbers: readonly number[] } | { readonly is: "failing"; readonly what: string };
export interface Call {
  /** The test file and the number in it. */
  readonly test: string;
  readonly n: number;
  readonly event: string;
}
export type Outcome = Call & ({ readonly is: "not-carried"; readonly why: string } | (Found & {
  readonly before: Before;
  readonly now: Now;
  /** How long the last answer took. */
  readonly ms: number;
  /** How often its time ran out. */
  readonly late: number;
}));

const shown = (decision: Decision, by: readonly string[]): string => `${decision}${by.length === 0 ? "" : ` by ${[...by].sort().join(", ")}`}`;

/** Two answers are the same where they decide the same by one rule. An answer that came from no rule is none, and no difference excuses it. */
export function compared(before: Before, now: Now): Found {
  const rules = before.carriers.flatMap((one) => (one.by === "rule" ? [one.rule] : []));
  if (now.fault === null && before.decision === now.decision && (now.decision === "none" || now.rules.some((rule) => rules.includes(rule)))) return { is: "same" };
  const numbers = [...new Set(before.carriers.flatMap((one) => (one.by === "difference" ? [one.number] : [])))];
  if (now.fault === null && numbers.length > 0) return { is: "difference", numbers };
  return { is: "failing", what: `${shown(before.decision, rules)} -> ${shown(now.decision, now.fault === null ? now.rules : [`no rule: ${now.fault}`])}` };
}

// ---- a sentence of the shell

interface Said {
  readonly carrier: Carrier;
  /** What stands in it between what the shell puts in, all of it. */
  readonly parts: readonly string[];
  /** Each text between quotes that can be the whole of a heading. */
  readonly headings: readonly RegExp[];
}
const oneLine = (text: string): string => text.replace(/\s+/g, " ").trim();
/** What stands for something the shell or `printf` puts in. */
const FILLED = "\u0000";
/** The texts of a place as they come out: those between quotes, where there are any, else the whole. */
function textsOf({ said }: Place): readonly string[] {
  // What is put in by another command may hold quotes of its own, and so goes first.
  let plain = said;
  for (let before = ""; before !== plain;) [before, plain] = [plain, plain.replace(/\$\([^()]*\)/g, FILLED)];
  const quoted = [...plain.matchAll(/"((?:[^"\\]|\\[^])*)"|'([^']*)'/g)].map((one) => one[1] ?? one[2] ?? "");
  return (quoted.length === 0 ? [plain] : quoted).map((text) => text.replace(/\$\{[^{}]*\}|\$\w+|\$[@*#?]|%[-.\d]*[a-z]|…|\\[nt]/g, FILLED).replace(/\\(.)/g, "$1"));
}
const isTelling = (part: string): boolean => /[a-z]{2,} [a-z]{2,}/i.test(part) && part.length > 8;
const partsOf = (texts: readonly string[]): readonly string[] => texts.flatMap((text) => text.split(FILLED)).map(oneLine).filter(isTelling);
const headingsOf = (texts: readonly string[]): readonly RegExp[] => texts.map(oneLine).filter((text) => text.split(FILLED).some((part) => isTelling(oneLine(part))))
  .map((text) => new RegExp(`^${text.split(FILLED).map(literal).join(".*")}$`));
/** What a refusal of the shell's says it refuses for: `bionic: push refused — <this> (<what to do>)`. */
const headingIn = (line: string): string | undefined => /^bionic: [\w-]+ refused — (.*) \([^()]*\)$/.exec(line.trim())?.[1];
function carrierOf(text: string): Carrier {
  // A place whose tool is still to be written names nothing yet, so it carries nothing.
  if (text === "") return { by: "no-rule", reason: "what carries it is not written yet" };
  const number = /^difference (\d+)$/.exec(text)?.[1];
  if (number !== undefined) return { by: "difference", number: Number(number) };
  return text.startsWith("no-rule ") ? { by: "no-rule", reason: text.slice("no-rule ".length) } : { by: "rule", rule: text };
}
/** Gives what carries the sentences of a refusal or a question of the shell. */
function sentences(lists: Lists): (text: string) => readonly Carrier[] {
  const carried = new Map([...lists.values()].flat().map((line) => line.split("\t")).map((cells) => [cells.slice(0, 5).join("\t"), cells[5] ?? ""]));
  const all = findPlaces().filter(({ kind }) => kind !== "tells").flatMap((place): readonly Said[] => {
    const texts = textsOf(place);
    const parts = partsOf(texts);
    const by = carried.get(lineOf(place).split("\t").slice(0, 5).join("\t"));
    if (by === undefined) throw new Error(`no list says what carries ${place.file}:${String(place.line)}`);
    return parts.length === 0 ? [] : [{ carrier: carrierOf(by), parts, headings: headingsOf(texts) }];
  });
  return (text) => {
    const line = oneLine(text);
    // A long refusal is cut short, or says in another way what it met. Its heading is whole and is the one place's.
    const said = text.split("\n").flatMap((one) => headingIn(one) ?? []);
    const headed = all.filter(({ headings }) => said.some((one) => headings.some((heading) => heading.test(one)))).map(({ carrier }) => carrier);
    // What a refusal is for stands in its heading. A difference that only its further words tell of is not why it was refused.
    const isHeadedByARule = headed.some(({ by }) => by === "rule");
    const told = all.filter(({ parts }) => parts.every((part) => line.includes(part))).map(({ carrier }) => carrier).filter(({ by }) => by !== "difference" || !isHeadedByARule);
    const found = [...headed, ...told];
    return [...new Map(found.map((one) => [JSON.stringify(one), one])).values()];
  };
}

let places: ReturnType<typeof sentences> | undefined;
/** The sentences of the released shell, whose every place is found once: git is asked for each of its files. */
export const ofTheShell = (): ReturnType<typeof sentences> => (places ??= sentences(readLists()));

// ---- a recording

interface Recorded extends RecordedCall {
  readonly commit: string;
  readonly code?: number | null;
  readonly out: { readonly id?: string };
  readonly err: { readonly kind: string; readonly id?: string };
  readonly changed?: unknown;
}
const isContent = (one: unknown): boolean => isObject(one) && isText(one["kind"]) && ((one["id"] ?? null) === null || isText(one["id"]));
/** Reads a line of a recording. One that is not in its form ends the replay, and is named by its place alone. */
function recordedIn(line: string, place: string): Recorded {
  const one = parsed(line);
  const isCall = isObject(one) && ["commit", "test", "door", "cwd", "before"].every((name) => isText(one[name])) && ["n", "clock"].every((name) => typeof one[name] === "number")
    && isList(one["args"]) && isObject(one["env"]) && ["stdin", "out", "err"].every((name) => isContent(one[name])) && ("code" in one || "signal" in one);
  if (!isCall) throw new Error(`the recording cannot be read at ${place}`);
  return one as unknown as Recorded;
}

/** What Claude Code made of the shell's answer: a script that ended with 2 refused, and one that ended well said what it printed. */
function answered(call: Recorded, event: string, text: (id: string | undefined) => string, carriers: (said: string) => readonly Carrier[]): Before {
  if (!isEventKind(event)) throw new Error(`no event of Claude Code's: ${event}`);
  if (call.changed !== undefined) throw new Error(`a changed copy of the script answered ${call.test} ${String(call.n)}`);
  if (call.code === 2) return { decision: "refused", carriers: carriers(text(call.err.kind === "out" ? call.out.id : call.err.id)) };
  if (call.code !== 0) throw new Error(`the script did not end in ${call.test} ${String(call.n)}`);
  const said = readAnswer(event, text(call.out.id));
  return said === null || said.reason === null ? { decision: said?.decision ?? "none", carriers: [] } : { decision: said.decision, carriers: carriers(said.reason) };
}

// ---- the new program's answer

const namesIn = (printed: string): readonly { readonly refused: readonly string[]; readonly asked: readonly string[] }[] =>
  printed.split("\n").flatMap((line) => (line.startsWith(NAMES) ? [JSON.parse(line.slice(NAMES.length)) as { readonly refused: readonly string[]; readonly asked: readonly string[] }] : []));

/** Puts one event to the plugin through the stub, in the world it was recorded in. */
async function ask(plugin: string, call: RecordedCall, { sent, project, claudeHome }: Converted, given: (text: string) => string): Promise<{ readonly now: Now; readonly ms: number; readonly isLate: boolean }> {
  const { session_id: session, hook_event_name: event, ...more } = JSON.parse(given(JSON.stringify(sent))) as Record<string, unknown>;
  const kind = String(event);
  if (!isEventKind(kind)) throw new Error(`no event of Claude Code's: ${kind}`);
  const recorded = Object.fromEntries(Object.entries(call.env).map(([name, value]) => [name, given(value)]));
  const own = Object.fromEntries(Object.keys(process.env).map((name) => [name, undefined]));
  const { matched } = EVENTS[kind];
  await using code = claudeCode({
    plugin, project: given(project), session: String(session),
    env: {
      ...own, ...recorded, CLAUDE_PROJECT_DIR: given(project), CLAUDE_CONFIG_DIR: given(claudeHome), PATH: `${dirname(process.execPath)}:${recorded["PATH"] ?? ""}`,
      BUN_OPTIONS: `--preload=${join(ROOT, "tests/replay/pinned.ts")}`, [SECOND]: String(call.clock),
    },
  });
  // The core is up before the event, so that the time is the answer's alone.
  await code.tools();
  const from = performance.now();
  const heard = await code.happened(kind, matched === null ? null : String(more[matched]), more);
  const ms = Math.round(performance.now() - from);
  if (heard.entries.length === 0) throw new Error(`the plugin lists nothing for ${kind}`);
  await code.close();
  // What a core says when its time has run out is heard by nobody.
  if (heard.entries.some(({ came }) => came === "late")) return { now: { decision: heard.decision, rules: [], fault: "its time ran out" }, ms, isLate: true };
  const printed = code.printed();
  const named = namesIn(printed);
  const rules = [...new Set(named.flatMap(({ refused, asked }) => (heard.decision === "refused" ? refused : heard.decision === "asked" ? asked : [])))];
  const failed = printed.split("\n").find((line) => line.startsWith(FAULT))?.slice(FAULT.length);
  const said = heard.reasons.join(" ");
  const cannotRun = /^bionic cannot run, because [^(]*\(([\w-]+)/.exec(said)?.[1];
  // No path of a recording goes into what is kept of an answer.
  const fault = heard.decision === "none" || rules.length > 0 ? null : (failed ?? (cannotRun === undefined ? said : `the core cannot run (${cannotRun})`)).replaceAll(/\/\S+/g, "…");
  return { now: { decision: heard.decision, rules, fault }, ms, isLate: false };
}

// ---- the whole

export interface Replay {
  readonly recordings?: string;
  readonly plugin?: string;
  /** The calls that are put to it. The rest is read all the same. */
  readonly only?: (call: Call) => boolean;
}
/** How many cores are asked at a time. */
const AT_ONCE = 8;
/** How often a call is put whose time runs out. */
const TRIES = 3;
/** The calls of one test file are put to the core one after the other in one folder, this many at most. */
const IN_ONE_FOLDER = 25;

/** Replays the calls of a recording, and gives what came of each in the order of the files. */
export async function replay({ recordings = RECORDINGS, plugin = SHIPPED, only = () => true }: Replay = {}): Promise<readonly Outcome[]> {
  const contents = contentsOf(recordings);
  const text = (id: string | undefined): string => (id === undefined ? "" : Buffer.from(contents.read(id)).toString());
  const carriers = ofTheShell();
  const fixed = lines(join(recordings, "made-in"))[0] ?? "";
  const run = process.env["BIONIC_FENCE_RUN"] ?? "";
  const files = readdirSync(join(recordings, "calls")).sort();
  if (files.length === 0) throw new Error("the recording holds no call");

  const outcomes: Outcome[] = [];
  const work: (readonly (readonly [number, Call, Recorded, Converted])[])[] = [];
  for (const file of files) {
    const convert = converter(contents.read);
    const kept: (readonly [number, Call, Recorded, Converted])[] = [];
    for (const [at, line] of lines(join(recordings, "calls", file)).entries()) {
      const recorded = recordedIn(line, `${file}:${String(at + 1)}`);
      const event = REPLAYED.get(recorded.door);
      if (event === undefined) continue;
      const call: Call = { test: recorded.test, n: recorded.n, event };
      const found = convert(recorded);
      if (!found.carried) { outcomes.push({ ...call, is: "not-carried", why: found.why[0] ?? "" }); continue; }
      // What the script heard after a file was written is no decision.
      if (found.sent["hook_event_name"] !== "PreToolUse" || !only(call)) continue;
      kept.push([outcomes.length, call, recorded, found]);
      outcomes.push({ ...call, is: "not-carried", why: "" });
    }
    for (let from = 0; from < kept.length; from += IN_ONE_FOLDER) work.push(kept.slice(from, from + IN_ONE_FOLDER));
  }
  // The long ones first, so that none is left over at the end.
  const waiting = work.toSorted((a, b) => b.length - a.length).values();
  async function lane(): Promise<void> {
    for (const calls of waiting) {
      const [first] = calls;
      if (first === undefined) continue;
      const world = /\/(r\d+)(?:\/|$)/.exec(first[2].cwd.slice(fixed.length))?.[1];
      if (world === undefined) throw new Error(`${first[1].test} worked in no world of the recording`);
      const back = putBack(contents.read, fixed, world, mkdtempSync(join(run, "replay-")));
      try {
        for (const [at, call, recorded, converted] of calls) {
          const before = answered(recorded, String(converted.sent["hook_event_name"]), text, carriers);
          // A time that ran out says nothing of a rule, and may be the machine's that stood still.
          for (let late = 0, tries = 1; ; tries++) {
            await back.put(recorded, converted);
            const { now, ms, isLate } = await ask(plugin, recorded, converted, back.given);
            if (isLate) late++;
            outcomes[at] = { ...call, ...compared(before, now), before, now, ms, late };
            if (!isLate || tries === TRIES) break;
          }
        }
      } finally {
        back.remove();
      }
    }
  }
  await Promise.all(Array.from({ length: AT_ONCE }, lane));
  return outcomes;
}

/** How many calls there are of each deciding event that is not replayed yet. */
export function notReplayed(recordings: string = RECORDINGS): ReadonlyMap<string, number> {
  const doors = readdirSync(join(recordings, "calls")).flatMap((file) => lines(join(recordings, "calls", file)).map((line, at) => recordedIn(line, `${file}:${String(at + 1)}`).door));
  return new Map([...NOT_YET].map(([door, event]) => [event, doors.filter((one) => one === door).length]));
}

let whole: Promise<readonly Outcome[]> | undefined;
/** What came of every recorded call. Bun keeps this file from one test file to the next, so the sections share one replay. */
export function recorded(): Promise<readonly Outcome[]> {
  whole ??= replay().then((outcomes) => {
    writeFileSync(join(process.env["BIONIC_SANDBOX_KEEP"] ?? "", "replayed.jsonl"), outcomes.map((one) => `${JSON.stringify(one)}\n`).join(""));
    return outcomes;
  });
  return whole;
}

export function countsOf(outcomes: readonly Outcome[]): ReadonlyMap<Outcome["is"], number> {
  const counts = new Map<Outcome["is"], number>();
  for (const { is } of outcomes) counts.set(is, (counts.get(is) ?? 0) + 1);
  return counts;
}

/** The calls that fail, as they are listed: the test file, the number in it, the event that owes the call, and what differs. */
export const OWED = rowsOf(join(ROOT, "tests/replay/failing.tsv"));
/** What is wrong between the calls that fail and their list. */
export function unlisted(outcomes: readonly Outcome[], rows: readonly (readonly string[])[]): readonly string[] {
  const nameOf = (test: string, n: string | number): string => `${test} ${String(n)}`;
  const failing = new Map(outcomes.flatMap((one) => (one.is === "failing" ? [[nameOf(one.test, one.n), one.what] as const] : [])));
  const listed = new Map(rows.map(([test = "", n = "", , what = ""]) => [nameOf(test, n), what]));
  const names = rows.map(([test = "", n = ""]) => nameOf(test, n));
  return [
    ...names.filter((name, at) => names.indexOf(name) !== at).map((name) => `${name}: is listed twice`),
    ...[...failing].flatMap(([name, what]) => (listed.get(name) === what ? [] : [`${name}: ${listed.has(name) ? "fails otherwise than it is listed" : "fails and is not listed"}: ${what}`])),
    ...[...listed.keys()].filter((name) => !failing.has(name)).map((name) => `${name}: does not fail, so its line goes`),
  ];
}

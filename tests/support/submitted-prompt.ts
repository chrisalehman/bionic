// A prompt as it reaches the plugin that ships, through the stub: the world it is submitted in, what is sent, and what came of it. It is
// for the tests of the event and for those of what counts as the principal's word.
import { expect } from "bun:test";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { type Timestamp, timestampAt } from "../../payload/ts/core/time.ts";
import type { FactsByRule } from "../../payload/ts/domain/declared.ts";
import type { FoundMessage } from "../../payload/ts/domain/monitor/news-and-actions.ts";
import { pathOf, read, write } from "../../payload/ts/formats/format.ts";
import { turnRequest } from "../../payload/ts/formats/home-store/turn-request.ts";
import { runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../../payload/ts/formats/records/session-record.ts";
import { type DeclaredMessage, wordingOfMessage } from "../../payload/ts/messages/message.ts";
import { wordingOfRule } from "../../payload/ts/messages/rule.ts";
import { idOf } from "../formats/samples.ts";
import { session, SHIPPED, storeOf, type World } from "../start/planted.ts";
import type { ClaudeCode, Heard } from "../stub/claude-code.ts";
import { keepLines, keptAt, lineOf, SESSION } from "./recorded-session.ts";
import { beginRun, planAt, put, repositoryWorld, RUN, runEntriesOf } from "./run-on-disk.ts";
import { valueOf } from "./value-of.ts";

export const MINUTE = 60;
export const ago = (seconds: number): Timestamp => valueOf(timestampAt(Date.now() / 1000 - seconds));
type Told = SessionEntry["entry"];

// ---- the worlds

export const keep = (one: World, seconds: number, ...entries: readonly Told[]): void => keepLines(one, entries.map((entry) => lineOf(ago(seconds), entry)));
export const ACTIVE: Told = { kind: "session-activated", page: "canonical-sdlc" };
export const onThePlan = (one: World): Told => ({ kind: "session-plan-set", plan: planAt(one), run: idOf("run", RUN) });
export const LATE: Told = { kind: "answer-was-late", event: "before-shell-command" };
/** A session an hour into its run, whose third turn has ended. */
export function between(...entries: readonly Told[]): World {
  const one = repositoryWorld();
  beginRun(one, ago(60 * MINUTE), "# A plan\n");
  keep(one, 60 * MINUTE, ACTIVE, onThePlan(one));
  keep(one, 5 * MINUTE, { kind: "turn-started", turn: 3 }, { kind: "turn-ended", turn: 3 }, ...entries);
  return one;
}
/** How a person's Claude Code says it was started. */
export const ATTENDED = { CLAUDE_CODE_ENTRYPOINT: "cli", CLAUDE_CODE_SESSION_ATTENDED: "1" };
/** And how one in print mode does, at which nobody sits. */
export const PRINT = { CLAUDE_CODE_ENTRYPOINT: "sdk-cli", CLAUDE_CODE_SESSION_ATTENDED: "0" };
export async function inWorld(one: World, then: (claude: ClaudeCode) => Promise<void>, env: Readonly<Record<string, string>> = ATTENDED): Promise<void> {
  await using claude = session(SHIPPED, { env }, one);
  await then(claude);
}

// ---- what is sent and what comes of it

export const prompted = (claude: ClaudeCode, prompt = "go on", more: Readonly<Record<string, unknown>> = {}): Promise<Heard> => claude.happened("UserPromptSubmit", null, { session_id: SESSION, prompt, ...more });
const ANSWERED = [{ tool: "prompt-submitted", came: "answer" }];
export interface Says {
  readonly says: string;
  readonly notices: readonly string[];
}
/** The added context of an answer as its paragraphs, where the event was answered and nothing else was done with the prompt. */
export function saidIn({ entries, decision, reasons, context, notices }: Heard): Says {
  expect<readonly unknown[]>([entries, decision, reasons]).toEqual([ANSWERED, "none", []]);
  return { says: context.join("\n\n"), notices };
}
export const NOTHING: Says = { says: "", notices: [] };
/** What is said by these words, one after another. */
export const saying = (...words: readonly string[]): Says => ({ says: words.join("\n\n"), notices: [] });
export const worded = <Name extends FoundMessage["message"]>(rule: Name, facts: FactsByRule[Name]): string => wordingOfRule({ rule, facts });
export const message = (one: DeclaredMessage): string => wordingOfMessage(one);
export const stands = (facts: Partial<FactsByRule["prompt-is-told-what-stands"]>): string => wordingOfRule({ rule: "prompt-is-told-what-stands", facts: { actions: 0, news: 0, left: 0, ...facts } });
export const LATE_IS_TOLD = worded("late-answer-is-told", { event: "before-shell-command", times: 1 });
export const DECISIONS = message({ message: "decisions-go-through-the-skill", facts: {} });
/** What a session hears as it opens, where it directs this run and nothing else is there to tell. */
export const OPENING = [wordingOfRule({ rule: "session-is-told-its-run", facts: { directs: "one", run: RUN, step: 0 } }), DECISIONS] as const;

export const entriesOf = (one: World): readonly Told[] => {
  const record = keptAt(one, sessionRecord.place, { session: SESSION });
  return existsSync(record) ? valueOf(read(sessionRecord, { ok: true, value: new Uint8Array(readFileSync(record)) })).entries.map(({ entry }) => entry) : [];
};
export const turnsOf = (one: World): readonly number[] => entriesOf(one).flatMap((entry) => (entry.kind === "turn-started" ? [entry.turn] : []));
/** The actions and the news a turn was told of, by the records of the run and of the session. */
export const toldOf = (one: World): readonly string[] => [
  ...(existsSync(keptAt(one, runRecord.place, { run: RUN })) ? runEntriesOf(one) : []).flatMap((entry) => (entry.kind === "pending-action-told" ? [`${entry.action} ${entry.about}`] : [])), ...entriesOf(one).flatMap((entry) => (entry.kind === "told" ? [`${entry.what} ${entry.about}`] : [])),
];

/** Leaves a turn request as the monitor does, so many seconds ago, and gives where it lies. */
export async function requestAt(one: World, seconds: number): Promise<string> {
  const { folder, names } = placeOfRequest(await storeOf(one));
  const file = join(folder, ...names);
  put(file, write(turnRequest, { at: ago(seconds) }));
  return file;
}
function placeOfRequest(store: Awaited<ReturnType<typeof storeOf>>): { readonly folder: string; readonly names: readonly string[] } {
  const { owner, names } = pathOf(store.state, turnRequest.place, { session: idOf("session", SESSION) });
  return { folder: owner.path, names };
}

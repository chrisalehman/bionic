// A world whose sessions have records, for a test that goes from end to end or reads a session's state from the disk. The lines are
// put there as text, so that a test can leave one that was cut short.
import { appendFileSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { type Timestamp, timestampAt } from "../../payload/ts/core/time.ts";
import { type AgentJoin, agentJoin } from "../../payload/ts/formats/claims/agent-join.ts";
import { type Place, read, write } from "../../payload/ts/formats/format.ts";
import { type SessionEntry, sessionRecord } from "../../payload/ts/formats/records/session-record.ts";
import { idOf } from "../formats/samples.ts";
import { session, SHIPPED, type World, world } from "../start/planted.ts";
import type { ClaudeCode } from "../stub/claude-code.ts";
import { valueOf } from "./value-of.ts";

export const SESSION = "5f6c0d9e-1111-4222-8333-444455556666";
/** The core every entry made here is of. */
export const CORE: SessionEntry["core"] = { pid: 4242, startedAt: valueOf(timestampAt(1_798_704_000)) };

/** One entry, as its record has it. */
export const lineOf = (at: Timestamp, entry: SessionEntry["entry"], of = SESSION): string =>
  write(sessionRecord, { at, core: CORE, session: idOf("session", of), call: null, override: null, entry });

/** Where a file of the protected store of this world lies. */
export const keptAt = <Kind extends string>({ git }: World, place: Place<Kind>, ids: Readonly<Record<NoInfer<Kind>, string>>): string =>
  join(git, "bionic-3", ...place.names.map((name) => (typeof name === "string" ? name : ids[name.id])));
/** Adds these lines to a session's record. */
export function keepLines(one: World, lines: readonly string[], of = SESSION): void {
  const record = keptAt(one, sessionRecord.place, { session: of });
  mkdirSync(dirname(record), { recursive: true, mode: 0o700 });
  for (const line of lines) appendFileSync(record, `\n${line}`);
}
/** What a session's record holds. */
export const keptLines = (one: World, of = SESSION): readonly SessionEntry[] =>
  valueOf(read(sessionRecord, { ok: true, value: new Uint8Array(readFileSync(keptAt(one, sessionRecord.place, { session: of }))) })).entries;
/** Joins an agent to the entry made for it at the call that started it. */
export function keepJoin(one: World, agentCall: string, agent: string, at: Timestamp): void {
  const joined: AgentJoin = { at, core: CORE, session: idOf("session", SESSION), agent: idOf("agent", agent) };
  const file = keptAt(one, agentJoin.place, { "tool-call": agentCall });
  mkdirSync(dirname(file), { recursive: true, mode: 0o700 });
  writeFileSync(file, write(agentJoin, joined));
}

/** A session with the plugin as it ships, in a world where the record of this session or of another holds these lines. */
export function recorded(lines: readonly string[], of = SESSION): { readonly one: World; readonly claude: ClaudeCode } {
  const one = world();
  if (lines.length > 0) keepLines(one, lines, of);
  return { one, claude: session(SHIPPED, { session: SESSION }, one) };
}

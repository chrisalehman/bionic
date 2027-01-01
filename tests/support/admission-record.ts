// Admission control's record in a world, for a test that goes from end to end: the slots that stand in it, put there as entries, and
// what stands in it afterwards.
import { appendFileSync, mkdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import type { Timestamp } from "../../payload/ts/core/time.ts";
import { slotsOf } from "../../payload/ts/domain/admission/slots.ts";
import { read, write } from "../../payload/ts/formats/format.ts";
import { type AdmissionEntry, admissionRecord } from "../../payload/ts/formats/home-store/admission-record.ts";
import { idOf } from "../formats/samples.ts";
import type { World } from "../start/planted.ts";
import { CORE, SESSION } from "./recorded-session.ts";
import { valueOf } from "./value-of.ts";

type Told = AdmissionEntry["entry"];

/** Where the record of this world lies. */
export const admissionAt = ({ claudeHome }: World): string => join(claudeHome, "bionic-3", ...admissionRecord.place.names.map((name) => (typeof name === "string" ? name : "")));

/** Adds these lines to the record as they are. */
export function keepInAdmission(one: World, lines: readonly string[]): void {
  mkdirSync(dirname(admissionAt(one)), { recursive: true, mode: 0o700 });
  appendFileSync(admissionAt(one), lines.map((line) => `\n${line}`).join(""));
}
const requested = (request: string, work: Extract<Told, { readonly kind: "slot-requested" }>["work"]): Told =>
  ({ kind: "slot-requested", request: idOf("slot-request", request), work, harness: CORE, cores: 1, room: { inUse: 1, capacity: 8 } });
const call = idOf("tool-call", "call-of-the-slot");
const session = idOf("session", SESSION);
/** The entries of a slot an agent works in: one it was started in, or one a message to it was let in by. */
export const slotOf = (agent: string, by: "start" | "message", request = `slot-${agent}`): readonly Told[] => (by === "start"
  ? [requested(request, { kind: "agent-start", session, call }), { kind: "reservation-joined", request: idOf("slot-request", request), agent: idOf("agent", agent) }]
  : [requested(request, { kind: "agent-message", session, call, agent: idOf("agent", agent) })]);
export const lineIn = (at: Timestamp, entry: Told): string => write(admissionRecord, { at, entry });

export interface Admission {
  readonly entries: readonly Told[];
  /** The requests of the slots that stand. */
  readonly standing: readonly string[];
}
export function admissionOf(one: World): Admission {
  const { entries } = valueOf(read(admissionRecord, { ok: true, value: new Uint8Array(readFileSync(admissionAt(one))) }));
  return { entries: entries.map(({ entry }) => entry), standing: slotsOf(entries).map(({ request: { request } }) => request) };
}

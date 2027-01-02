// What the tool that asks for an override does: the principal is shown the refused action and every refusal of it, as the session's record
// kept them, and their yes at the prompt lets that action through once.
import { consult } from "../../core/consult.ts";
import type { Id } from "../../core/ids.ts";
import { keyNamed, noOverrideOfWhatCannotBeShown, overrideIsAsked, shortNameOf } from "../../domain/permissions/override.ts";
import { notKept } from "../../formats/change.ts";
import { sessionRecord } from "../../formats/records/session-record.ts";
import type { Store } from "../../system/store.ts";
import { type BeforeAsking, type Called, type CallToCome, did, not, type ToolAnswer } from "../caller.ts";
import { failsOnUnread, recordAt } from "../kept.ts";
import { commitOfOverrides } from "../overrides.ts";
import { directionOf } from "../principals-answers.ts";
import { runUnderWay } from "../run-read.ts";
import { addToRun, openRunOf, type OpenRun } from "../runs.ts";

type Refused = NonNullable<Parameters<typeof noOverrideOfWhatCannotBeShown.decide>[0]["shown"]>;
/** The refusal of this session that goes by this name. The last of several is as the action was last tried. Null where none does, or where the action was not kept. */
async function refusedAs(name: string, session: Id<"session">, store: Store): Promise<Refused | null> {
  const all = (await recordAt(sessionRecord, { session }, store, failsOnUnread)).flatMap(({ entry }) => (entry.kind === "refused" ? [entry] : []));
  const key = keyNamed(name, all.map((one) => one.key));
  const last = key === null ? undefined : all.findLast((one) => one.key !== null && shortNameOf(one.key) === name);
  return key === null || last === undefined || last.action === null ? null : { key, action: { raw: last.action }, refusals: last.said };
}

const MAY = [noOverrideOfWhatCannotBeShown] as const;
const ASKED = [overrideIsAsked] as const;
interface ToAsk {
  readonly says: BeforeAsking;
  readonly key: Refused["key"] | null;
  /** The commit a yes holds at. */
  readonly commit: Id<"commit"> | null;
}
async function toAsk(name: string, { run }: OpenRun, { caller: { session }, store }: CallToCome): Promise<ToAsk> {
  const [shown, commit] = [await refusedAs(name, session, store), await commitOfOverrides(await runUnderWay(run, session, store))];
  const refusals = consult(MAY, { name, shown, commit }, [], "never");
  return { says: { refusals, shows: refusals.length > 0 ? [] : consult(ASKED, shown, [], "never") }, key: shown?.key ?? null, commit };
}

export async function beforeOverride(name: string, call: CallToCome): Promise<BeforeAsking> {
  const own = await openRunOf(call);
  return own.ok ? (await toAsk(name, own.value, call)).says : { refusals: [], shows: [] };
}
export async function requestOverride(name: string, called: Called): Promise<ToolAnswer> {
  const own = await openRunOf(called);
  if (!own.ok) return own.error;
  const { says, key, commit } = await toAsk(name, own.value, called);
  if (says.refusals.length > 0 || key === null || commit === null) return not(...says.refusals);
  const fault = notKept(await addToRun(own.value.run.run, called.caller.session, { kind: "override-given", key, commit, direction: directionOf(called) }, called, called.call));
  return fault === null ? did({ message: "override-was-given", facts: { commit } }) : not({ message: "override-not-recorded", facts: { fault } });
}

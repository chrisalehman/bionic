// An approval the principal gives before what it is of is there. It is of the tasks that wait for it, in the words they had when it was
// asked for: so it is asked for and given with the text of those tasks, and where one of them changed between the two nothing is given.
import { consult } from "../core/consult.ts";
import type { Id } from "../core/ids.ts";
import { type Digest, digestOfValue } from "../core/text/digest.ts";
import { readPlan, soundOf } from "../domain/plan/reader.ts";
import type { Task } from "../domain/plan/types.ts";
import { approvalAnswersARequest, approvalIsOfWhatWasPut } from "../domain/steps/approval-rules.ts";
import { approvalsWaitedFor, tasksWaitingFor, textOfTask } from "../domain/steps/approvals.ts";
import type { Refusal } from "../domain/declared.ts";
import type { Way } from "../domain/steps/direction.ts";
import { earlyApprovalIsOfWhatATaskWaitsFor, earlyApprovalLeavesOutWhatIsAskedEachTime } from "../domain/steps/question-rules.ts";
import { earlyApprovalInWords } from "../messages/tell/standing.ts";
import type { Said } from "../messages/said.ts";
import { addAndRead } from "./added.ts";
import { type Called, did, not, openedIn, type ToolAnswer } from "./caller.ts";
import { type Adding, giveInAdvance } from "./numbered.ts";
import { named, putToPrincipal } from "./put-to-principal.ts";
import type { OpenRun } from "./runs.ts";

/** A name that something is approved by, and the tasks of the plan that wait for it now. */
interface Waited {
  readonly of: string;
  readonly tasks: readonly Task[];
}
/** Each name once, in the order they came. */
function waitedBy(names: readonly string[], { plan: document }: OpenRun): { readonly waited: readonly Waited[]; readonly waitedFor: readonly string[] } {
  const plan = soundOf(readPlan(document));
  return { waited: [...new Set(names)].map((of) => ({ of, tasks: tasksWaitingFor(of, plan) })), waitedFor: approvalsWaitedFor(plan) };
}
/** Of the names and of the text of each task that waits for them, which is all that the question names. */
const digestOf = (waited: readonly Waited[]): Digest => digestOfValue(waited.map(({ of, tasks }) => ({ of, tasks: tasks.map(textOfTask) })));
const replyTo = (waited: readonly Waited[]): string => `approve early ${waited.map(({ of }) => of).join(", ")}`;
/** One question for the same names, also where it is put again once the plan has changed. */
const questionOf = (waited: readonly Waited[]) => named("open-question", `early-${digestOfValue(waited.map(({ of }) => of)).slice(0, 12)}`);

const MAY = [earlyApprovalLeavesOutWhatIsAskedEachTime, earlyApprovalIsOfWhatATaskWaitsFor] as const;
function refusedOf({ waited, waitedFor }: ReturnType<typeof waitedBy>, called: Pick<Called, "opened">): readonly Refusal[] {
  return waited.flatMap(({ of }) => consult(MAY, { of, waitedFor }, openedIn(MAY, called), "at-first-refusal"));
}

/** Puts the question, and gives nothing yet. */
export async function askEarly(names: readonly string[], open: OpenRun, called: Called): Promise<ToolAnswer> {
  const found = waitedBy(names, open);
  const refused = refusedOf(found, called);
  if (refused.length > 0) return not(...refused);
  const { waited } = found;
  const each = waited.flatMap(({ of, tasks }) => tasks.map(({ id, does }) => ({ of, id, does })));
  const reply = replyTo(waited);
  const put = await putToPrincipal({
    question: questionOf(waited), about: null, ...earlyApprovalInWords({ waiting: each, reply }), digest: digestOf(waited), replies: [reply],
  }, open.run.run, called);
  return put.ok ? did(...put.value) : not({ message: "given-in-advance-not-recorded", facts: { what: "question", fault: put.error } });
}

const COUNTS = [approvalAnswersARequest, approvalIsOfWhatWasPut] as const;
type Judged = { readonly is: "give"; readonly waited: readonly Waited[] } | { readonly is: "refused"; readonly refusals: readonly Refusal[] };
/**
 * What stands against a yes to these names as the plan is now. What was put is known by the reply that answers it. Where the plan has
 * changed what waits for one of them since, they said yes to something else.
 */
export function judgedEarly(names: readonly string[], reply: Id<"reply">, open: OpenRun, by: Pick<Called, "opened">): Judged {
  const found = waitedBy(names, open);
  const { waited } = found;
  const put = open.run.replies.get(reply);
  const refusals = [
    ...refusedOf(found, by),
    ...consult(COUNTS, { of: waited.map(({ of }) => of).join(", "), put: put?.digest ?? null, now: digestOf(waited) }, openedIn(COUNTS, by), "at-first-refusal"),
  ];
  return refusals.length > 0 ? { is: "refused", refusals } : { is: "give", waited };
}
/** Records the principal's yes to what was judged, each name under a number of its own. Whoever calls this used their reply up. */
export async function giveEarly(waited: readonly Waited[], direction: Way<"waiting-reply">, { run }: Pick<OpenRun, "run">, by: Adding): Promise<{ readonly given: readonly Said[]; readonly fault: string | null }> {
  const given: Said[] = [];
  for (const { of, tasks } of waited) {
    const added = await giveInAdvance("early-approval", (number) => ({ kind: "approval-given", of, documents: tasks.map(textOfTask), commit: null, early: true, number, direction }), run.run, by);
    if (!added.ok) return { given, fault: added.error };
    given.push({ message: "early-approval-was-given", facts: { number: added.value, of, tasks: tasks.map(({ id }) => id) } });
  }
  const closed = await addAndRead(run, { kind: "open-question-closed", question: questionOf(waited), how: "answered", reason: null, direction }, by);
  return { given: [...given, ...(closed.ok ? [] : [{ message: "question-stays-open", facts: { question: questionOf(waited), fault: closed.error } } as const])], fault: null };
}

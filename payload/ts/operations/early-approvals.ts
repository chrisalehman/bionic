// An approval the principal gives before what it is of is there. It is of the tasks that wait for it, in the words they had when it was
// asked for: so it is asked for and given with the text of those tasks, and where one of them changed between the two nothing is given.
import { consult } from "../core/consult.ts";
import { type Digest, digestOfValue } from "../core/text/digest.ts";
import { readPlan, soundOf } from "../domain/plan/reader.ts";
import type { Task } from "../domain/plan/types.ts";
import { approvalAnswersARequest, approvalIsOfWhatWasPut } from "../domain/steps/approval-rules.ts";
import { approvalsWaitedFor, tasksWaitingFor, textOfTask } from "../domain/steps/approvals.ts";
import type { Way } from "../domain/steps/direction.ts";
import { earlyApprovalIsOfWhatATaskWaitsFor, earlyApprovalLeavesOutWhatIsAskedEachTime } from "../domain/steps/question-rules.ts";
import { wordingOfMessage } from "../messages/message.ts";
import { addAndRead } from "./added.ts";
import { type Called, did, not, openedIn, type Said, type ToolAnswer } from "./caller.ts";
import { giveInAdvance } from "./numbered.ts";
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
function refusedOf({ waited, waitedFor }: ReturnType<typeof waitedBy>, called: Called): readonly Said[] {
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
    question: questionOf(waited), about: null, words: wordingOfMessage({ message: "early-approval-is-asked", facts: { names: waited.map(({ of }) => of) } }), digest: digestOf(waited), replies: [reply],
    sentence: wordingOfMessage({ message: "early-approval-sentence", facts: { names: each.map(({ of }) => of), tasks: each.map(({ id }) => id), does: each.map(({ does }) => does) } }),
    replyLine: wordingOfMessage({ message: "early-approval-reply-line", facts: { reply } }),
  }, open.run.run, called);
  return put.ok ? did(...put.value) : not({ message: "given-in-advance-not-recorded", facts: { what: "question", fault: put.error } });
}

const COUNTS = [approvalAnswersARequest, approvalIsOfWhatWasPut] as const;
/**
 * Records the principal's yes to these names, each under a number of its own. What was put is known by the reply that answers it. Where the
 * plan has changed what waits for one of them since, nothing is recorded, for they said yes to something else.
 */
export async function giveEarly(names: readonly string[], direction: Way<"waiting-reply">, open: OpenRun, called: Called): Promise<ToolAnswer> {
  const found = waitedBy(names, open);
  const { waited } = found;
  const put = open.run.replies.get(direction.reply);
  const refused = [
    ...refusedOf(found, called),
    ...consult(COUNTS, { of: waited.map(({ of }) => of).join(", "), put: put?.digest ?? null, now: digestOf(waited) }, openedIn(COUNTS, called), "at-first-refusal"),
  ];
  if (refused.length > 0) return not(...refused);
  const { run } = open.run;
  const given: Said[] = [];
  for (const { of, tasks } of waited) {
    const added = await giveInAdvance("early-approval", (number) => ({ kind: "approval-given", of, documents: tasks.map(textOfTask), commit: null, early: true, number, direction }), run, called);
    if (!added.ok) return not(...given, { message: "given-in-advance-not-recorded", facts: { what: "early-approval", fault: added.error } });
    given.push({ message: "early-approval-was-given", facts: { number: added.value, of, tasks: tasks.map(({ id }) => id) } });
  }
  const closed = await addAndRead(open.run, { kind: "open-question-closed", question: questionOf(waited), how: "answered", reason: null, direction }, called);
  return did(...given, ...(closed.ok ? [] : [{ message: "question-stays-open", facts: { question: questionOf(waited), fault: closed.error } } as const]));
}

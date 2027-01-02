// What the tools on a session say, beside what a rule says.
import { counted } from "../../core/text/count.ts";
import { paragraphs } from "../../core/text/paragraphs.ts";
import { folderOf } from "../../core/text/paths.ts";
import type { Wordings } from "../wording.ts";

export type Facts = {
  readonly "run-without-sessions": { readonly run: string };
  readonly "session-of-run": { readonly run: string; readonly session: string; readonly since: string; readonly directs: boolean };

  readonly "session-without-run": {};
  readonly "session-not-read": { readonly fault: string };
  readonly "nothing-pending": { readonly run: string };
  /** What stands in the run. `held`: an open question holds it. `news`: it is there to be known, and no turn is held for it. */
  readonly "pending-action": { readonly action: string; readonly about: string; readonly stands: "to-do" | "held" | "news" };
  readonly "action-acknowledged": { readonly action: string; readonly about: string; readonly why: string };
  readonly "action-not-acknowledged": { readonly action: string; readonly about: string; readonly fault: string };

  readonly "no-turn-was-held": { readonly run: string };
  readonly "turn-was-held": { readonly at: string; readonly actions: number };
  readonly "action-stands-no-more": { readonly action: string; readonly about: string };

  readonly "session-was-activated": { readonly session: string; readonly project: string };
  readonly "session-is-active": { readonly session: string; readonly project: string };
  readonly "session-not-activated": { readonly session: string; readonly fault: string };
  /** Said wherever a session starts. */
  readonly "session-process-not-kept": { readonly session: string; readonly fault: string };

  /** Every session that left something, by its id. `bound`: it is dead, and one that stays took an agent from it or gave it one. */
  readonly "sessions-cleaned-up": { readonly isDryRun: boolean; readonly removed: readonly string[]; readonly living: readonly string[]; readonly unknown: readonly string[]; readonly bound: readonly string[] };
  /** Nobody can tell from whom it took an agent, so any session may be one of those. */
  readonly "takers-not-known": { readonly session: string; readonly record: string; readonly fault: string };
  readonly "session-not-removed": { readonly session: string; readonly fault: string };
};

/** An action as a call names it, by the two arguments it takes. */
const named = (action: string, about: string): string => (about === "" ? action : `${action}, about “${about}”`);
const STANDS: { readonly [Stands in Facts["pending-action"]["stands"]]: string } = { "to-do": "To do", "held": "Waits for the answer to an open question", "news": "To know" };

function cleanedUp({ isDryRun, removed, living, unknown, bound }: Facts["sessions-cleaned-up"]): string {
  const some = (sessions: readonly string[], words: string): readonly string[] => (sessions.length === 0 ? [] : [`${words}: ${sessions.join(", ")}.`]);
  const gone = counted(removed.length, "dead session");
  const what = isDryRun ? `bionic: nothing was removed. A cleanup would remove what ${gone} left` : `bionic: what ${gone} left was removed`;
  return paragraphs([
    removed.length === 0 ? `${what}.` : `${what}: ${removed.join(", ")}.`,
    ...some(living, "Left as it is, because the session is at work"), ...some(unknown, "Left as it is, because whether the session lives is not known"),
    ...some(bound, "Left as it is, because the entry of an agent that another session works with rests on it"),
  ]);
}

export const wordings: Wordings<Facts> = {
  "run-without-sessions": ({ run }) => `bionic: no session has taken up the run ${run}.`,
  "session-of-run": ({ run, session, since, directs }) => `${session} took up the run ${run} at ${since}${directs ? " and directs it" : ""}.`,

  "session-without-run": () => "bionic: this session directs no run, so nothing waits in it.",
  "session-not-read": ({ fault }) => `bionic: whether anything waits in this session is not known, because not all of it could be read: ${fault}.`,
  "nothing-pending": ({ run }) => `bionic: nothing waits to be done in the run ${run}.`,
  "pending-action": ({ action, about, stands }) => `${STANDS[stands]}: ${named(action, about)}.`,
  "action-acknowledged": ({ action, about, why }) => `bionic: recorded that nothing is done for ${named(action, about)}: ${why}. It is told no more until what it says changes.`,
  "action-not-acknowledged": ({ action, about, fault }) => `bionic: ${named(action, about)} was not recorded as seen, and it is pending still: ${fault}.`,

  "no-turn-was-held": ({ run }) => `bionic: no turn of this session was held for the run ${run}.`,
  "turn-was-held": ({ at, actions }) => `bionic: the last turn that was held, at ${at}, was told of ${counted(actions, "action")}. Each is given as it stands now.`,
  "action-stands-no-more": ({ action, about }) => `Done or changed since: ${named(action, about)}.`,

  "session-was-activated": ({ session, project }) => `bionic: its rules apply from here on in this session (${session}), for the project ${project}.`,
  "session-is-active": ({ session, project }) => `bionic: its rules apply in this session already (${session}), for the project ${project}. Nothing was changed.`,
  "session-not-activated": ({ session, fault }) => `bionic: its rules do not apply in this session (${session}), because that could not be recorded: ${fault}.`,
  "session-process-not-kept": ({ session, fault }) =>
    `bionic: in which process this session (${session}) runs could not be recorded: ${fault}. Until it is, a cleanup in another session may take this one for ended and remove what it recorded. Tell the principal.`,

  "sessions-cleaned-up": cleanedUp,
  "takers-not-known": ({ session, record, fault }) =>
    `bionic: what ${session} did cannot be read whole: ${fault}. It may have taken an agent from any other session, so nothing is removed while that stands. You may not change it yourself. Tell the principal that there are two ways out, both for their own terminal: mend ${record}, by taking out the damaged line or giving back the right to read it; or, if that session has ended and nothing of it is needed, take the folder ${folderOf(record)} out of bionic's store. Then call this again.`,
  "session-not-removed": ({ session, fault }) => `bionic: what the session ${session} left is not gone, or not all of it: ${fault}.`,
};

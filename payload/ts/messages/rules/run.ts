// What the rules of `domain/run/` say.
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/run/rules.ts";
import type { Wordings } from "../wording.ts";

const HOW = { "read": "can be read", "absent": "is not there", "not-read": "is there and cannot be read" } as const;
const listed = (names: readonly string[]): string => names.join(", ");
const severalOpen = (runs: readonly string[]): string => `the records name this session for several open runs (${listed(runs)}), and none is taken for the one that is meant. Move all but one of them to other sessions.`;
const BEGUN_ON_2 = "begun on bionic 2.x and left open";
const BEGIN_AGAIN = "call bionic's tool run_bind with the plan and beginAgain, for which the principal is asked";

export const wordings: Wordings<FactsIn<typeof rules>> = {
  "run-can-be-read": ({ run, record, plan }) =>
    `The run ${run} rests on its record, which ${HOW[record]}, and on its plan, which ${HOW[plan]}. So where the run stands is not known: it is not closed and not gone, no other run is taken in its place, and nothing was done. Put back what is gone and restore read access to what cannot be read, then ask for the same again.`,
  "manual-action-says-why": ({ missing, action }) =>
    missing === "action"
      ? "Nothing was recorded: an action by hand is recorded with what was done, and that is empty. Say what was done and why."
      : `Nothing was recorded: an action by hand is recorded with why it was done, and “${action}” has no reason. Say why it was done outside bionic's tools.`,
  "approved-text-is-kept": ({ run, approved, missing }) =>
    `The run ${run} holds the principal's approval of the ${approved}, and no copy is kept of a text it was given for (${missing.join(", ")}). So no limit is read from it and nothing was done. Put the ${approved} as it stands to the principal again: approving it keeps its text.`,

  "call-has-an-open-run": ({ why, runs }) => {
    if (why === "several") return `Nothing was done: ${severalOpen(runs)}`;
    if (why === "closed") return `Nothing was done: ${listed(runs)} is closed, and it is the run this call belongs to. Open it again, or begin or resume another, then ask for the same again.`;
    return `Nothing was done: this call has no run${runs.length === 0 ? "" : `, for ${listed(runs)} is none of this project's`}. A session has one once a run is begun or resumed in it, and an agent once it is started for a task of a run.`;
  },
  "session-directs-one-open-run": ({ asked, open }) =>
    `The run ${asked} was not taken up: this session directs ${listed(open)}, which is open, and a session directs one open run at most. Finish or end that one first, or take ${asked} up in another session.`,
  "moving-a-run-asks": ({ run, from }) =>
    `The run ${run} is directed by the session ${from}. Move it to this session? From then on this session alone directs it.`,
  "yes-covers-the-move": ({ run, why, from, asked }) => [
    `The run ${run} was not taken up.`,
    {
      "not-asked": `The session ${from} directs it, and the principal was not asked whether it may be moved.`,
      "another-session": `The session ${from} directs it by now, and the principal was asked to take it from ${asked}.`,
      "another-run": `The principal was asked about the run ${asked}.`,
    }[why],
    "Call the tool again: it asks them first.",
  ].join(" "),
  "run-name-is-free": ({ plan, run, taken }) => `No run was begun for ${plan}. ${run === ""
    ? "A run is named for its plan's file, and this file's name gives none that a run may have: one to 128 letters, digits, hyphens and underscores."
    : `Its name would be ${run}, which is that of the run of ${taken}. Two runs of one name would share a record.`} Give the plan's file another name, then begin again.`,
  "no-run-beside-an-open-earlier-one": (held) => held.why === "open"
    ? `The run of ${held.plan} was ${BEGUN_ON_2}: finish it on 2.x, or, to begin it again here, ${BEGIN_AGAIN}.`
    : `No run was begun for ${held.plan}, because ${held.path} cannot be read (${held.cause}), which would say whether bionic 2.x left one open: restore read access to it and ask again, or, to begin one here all the same, ${BEGIN_AGAIN}.`,
  "named-run-is-of-the-project": ({ named, open }) =>
    `Nothing was done: ${named} is no run of this project, and no plan in its folder of documents. ${open.length === 0 ? "No run is open here." : `Open here: ${listed(open)}.`}`,
  "abandoned-run-is-not-resumed": ({ run }) =>
    `The run ${run} was not resumed: it was ended before it was finished. Only the session it was ended in can open it again.`,

  "several-steps-are-only-tried": ({ steps }) =>
    `Nothing was recorded: a run takes one step at a time, and ${listed(steps)} are ${steps.length}. Name the next one alone, or ask with dryRun whether the run could take each.`,

  "session-is-told-its-run": (told) => {
    if (told.directs === "several") return `Nothing can be done for a run from here: ${severalOpen(told.runs)}`;
    return told.step === "not-known"
      ? `This session directs the run ${told.run}. The run could not be read, so at which step it stands is not known.`
      : `This session directs the run ${told.run}, which stands at step ${told.step}.`;
  },
  "open-runs-are-told": ({ active, open, named, held }) => {
    const counted = open - named.length;
    return [
      `${open === 1 ? "One run is open" : `${open} runs are open`} in this project${named.length === 0 ? "" : `: ${listed(named)}`}.`,
      ...(named.length > 0 && counted > 0 ? [`And ${counted} more.`] : []),
      ...(held.length > 0 ? [`A living session directs ${listed(held)}: resume it here only to move it to this session.`] : []),
      active ? "This session directs none of them. To go on with one, resume it by its name." : "bionic is not active in this session. To go on with a run, use bionic's main skill, then resume the run by its name.",
    ].join(" ");
  },
  "earlier-runs-are-told": ({ plans }) =>
    `${plans.length === 1 ? `The run of the plan ${listed(plans)} was` : `The runs of these plans were`} ${BEGUN_ON_2}${plans.length === 1 ? "" : ` (${listed(plans)})`}: finish ${plans.length === 1 ? "it" : "each"} on 2.x, or, to begin it again here, ${BEGIN_AGAIN}.`,

  "direction-has-words": ({ given }) =>
    `Nothing was recorded: ${given === "halt" ? "a halt" : "an instruction"} is recorded with the words it was given in, and there are none. Give those words.`,
  "halt-stands-to-be-ended": ({ run }) => `Nothing was recorded: no halt stands on the run ${run}, so there is none to end.`,
  "instruction-stands": ({ instruction, how, standing }) =>
    `Nothing was recorded: ${instruction} is no instruction that ${how === "settled" ? "waits to be settled" : "stands"}. ${standing.length === 0 ? "On this run none does." : `These do: ${listed(standing)}.`}`,
};

// What a fresh agent is asked when it gives a second opinion, and why one gave none. The words were measured against cases whose right
// answer is known, so a change of one word is a change of what the agent finds.
import type { RawText } from "../core/calls.ts";
import type { OpinionQuestion } from "../domain/steps/opinions.ts";
import { FIRST_PRINCIPLES } from "./phrases.ts";

const STAKE = "You have no stake in it.";
const ENDS = [FIRST_PRINCIPLES, "A check switched off where it fails is a symptom patched.", 'Answer with one JSON object: {"ok": true}, or {"ok": false, "reason": "<two sentences>"}.'];
/** For whoever can read the code. */
const SEARCHED = 'Search the code by meaning before you answer. Give every objection, numbered in "reason", two sentences each. Either answer also holds "searched": [{"for": "<a rule, value or answer the proposal works out>", "nearest": "<file:line, or none>", "same": <true when the proposal builds again what that place gives, else false>}], one entry for each.';
/** A read of a change adds no survey of what stood before it, so the list its author answers can only empty. */
const OF_A_CHANGE = 'Ask the question of the change alone: an earlier read judged the rest. First, does the change close each objection in <open>? Leave one it closes out of "reason", and give one it leaves open again, whole. Then object to each fault the change opens, in a part it changed or in a part that leans on one. Raise nothing else about a part that did not change, however real the fault. The author kept the design over each objection in <kept>: do not raise it again. When none is left open and none is opened, the answer is {"ok": true}.';

/** A text between its two tags, without the empty lines at its end. */
const between = (tag: string, text: string): readonly string[] => [`<${tag}>`, text.replace(/\n+$/, ""), `</${tag}>`];
/** A fact as one word of a shell's command. */
const asWord = (fact: string): string => `"${fact.replace(/[\\"$`]/g, "\\$&")}"`;

/** The lines of a question, of which each form ends on the same ones. */
function linesOf(question: OpinionQuestion, asReported: (command: string) => string): readonly string[] {
  if (question.of === "call") {
    return [
      `You are giving a second opinion on a design decision made in the middle of a build. ${STAKE}`,
      "The decision is recorded by the shell command in the hook input below: its --cause argument is the problem, its --decided argument is what was decided, and its --belongs argument is where the change goes. You see no code: trust each part the text names to do its whole job, so a gap that part covers is no hole; a cause left standing is one.",
      asReported(`ruling-call --cause ${asWord(question.cause)} --decided ${asWord(question.decided)} --belongs ${asWord(question.belongs)}`),
      ...ENDS,
    ];
  }
  if (question.of === "change") {
    return [
      `You are giving a second opinion on a finished change before it lands. ${STAKE} The code as the change leaves it is in the current folder. The proposal is the change below.`,
      ...between("change", question.change.raw), ...ENDS, SEARCHED,
    ];
  }
  const { design, requirements, change } = question;
  const texts = [...between("requirements", requirements ?? "They stand in the design below."), ...between("design", design)];
  if (change === null) {
    return [
      `You are giving a second opinion on a design before it is built. ${STAKE} The code as it stands is in the current folder. The proposal is the design below, for these requirements.`,
      ...texts, ...ENDS, SEARCHED,
    ];
  }
  const { changed, open, kept } = change;
  return [
    `You are giving a second opinion on a change to a design before it is built. ${STAKE} The code as it stands is in the current folder. The proposal is the change below, to the design an earlier read judged; the design as it now stands and its requirements come first.`,
    ...texts, ...between("change", changed),
    ...between("open", open ?? `None: the last read passed the design${kept.length === 0 ? "" : ", or its author kept it over what that read said"}.`),
    ...kept.flatMap(({ objection, because }) => between("kept", `${objection}\nThe author's reason: ${because}`)),
    ...ENDS, SEARCHED, OF_A_CHANGE,
  ];
}

/** The whole question. `asReported` gives a shell's command in the form in which the agent knows a call. */
export const questionInWords = (question: OpinionQuestion, asReported: (command: string) => string): RawText => ({ raw: `${linesOf(question, asReported).join("\n")}\n` });

/** Why nobody answered. */
export type WhyNoAnswer =
  | { readonly why: "no-program"; readonly program: string }
  | { readonly why: "late"; readonly seconds: number }
  | { readonly why: "ended"; readonly program: string; readonly code: number }
  | { readonly why: "killed"; readonly program: string; readonly signal: string }
  | { readonly why: "not-started"; readonly program: string; readonly code: string }
  | { readonly why: "in-the-project"; readonly program: string; readonly place: string }
  | { readonly why: "project-unread"; readonly program: string; readonly place: string; readonly code: string }
  | { readonly why: "unreadable" | "no-folder" | "no-commit" }
  | { readonly why: "code-not-laid-out"; readonly fault: string };
/** A whole sentence, for it follows the words that say that none was given. */
export function noAnswerInWords(one: WhyNoAnswer): string {
  switch (one.why) {
    case "no-program": return `no program named ${one.program} is on the path.`;
    case "late": return `no answer came within ${one.seconds} seconds.`;
    case "ended": return `${one.program} ended with the code ${one.code}.`;
    case "killed": return `${one.program} was ended by ${one.signal}.`;
    case "not-started": return `${one.program} could not be started (${one.code}).`;
    case "in-the-project": return `${one.program} was not started, because it lies in the project, at ${one.place}.`;
    case "project-unread": return `${one.program} was not started, because ${one.place} cannot be read (${one.code}) and it may lie in the project.`;
    case "unreadable": return "what came back holds no answer that can be read.";
    case "no-folder": return "no empty folder could be made for it to be asked in.";
    case "no-commit": return "git did not say at which commit the code stands.";
    case "code-not-laid-out": return `the code it was to read could not be laid out: ${one.fault}.`;
  }
}

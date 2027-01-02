// What the tools on a run's beginning and its course say, beside what a rule says.
import { paragraphs } from "../../core/text/paragraphs.ts";
import type { Wordings } from "../wording.ts";

export type Facts = {
  /** The run that the session directs from here on, and what stands on it. A text that is empty stands for nothing of its kind. */
  readonly "run-taken-up": {
    readonly run: string; readonly plan: string; readonly step: number; readonly isFinished: boolean;
    /** The words it was halted with. */
    readonly halt: string;
    /** Each with its name. */
    readonly instructions: readonly string[];
    /** The questions that wait for the principal, each with its name. */
    readonly waiting: readonly string[];
    /** The handoff page it is gone on with from. */
    readonly page: string;
  };
  readonly "waiting-not-known": { readonly fault: string };
  /** `part` is what could not be recorded. What stood before it is recorded, and the same call again does the rest. */
  readonly "run-not-taken-up": { readonly run: string; readonly part: "beginning" | "activation" | "orchestrator" | "session"; readonly fault: string };

  /** `lines` are those of the head of that document that say so. */
  readonly "setting-recorded": { readonly run: string; readonly setting: string; readonly value: string; readonly document: "plan" | "design"; readonly lines: readonly string[] };
  readonly "setting-taken-back": { readonly run: string; readonly setting: string; readonly document: "plan" | "design"; readonly lines: readonly string[] };
  readonly "halt-recorded": { readonly run: string; readonly words: string };
  readonly "halt-was-ended": { readonly run: string };
  readonly "manual-action-recorded": { readonly run: string; readonly action: string; readonly why: string };
  readonly "entry-not-recorded": { readonly run: string; readonly fault: string };

  readonly "step-was-taken": { readonly run: string; readonly from: number; readonly step: number };
  /** What the step needs could not be looked at. */
  readonly "step-not-judged": { readonly run: string; readonly step: number; readonly fault: string };
  readonly "step-was-tried": { readonly step: number; readonly canBeTaken: boolean };
};

const PART: { readonly [Part in Facts["run-not-taken-up"]["part"]]: string } = {
  beginning: "that it begins",
  activation: "that bionic is active in this session",
  orchestrator: "that this session directs it",
  session: "in the record of this session that it directs the run",
};
const HEAD = { plan: "the head of the plan", design: "the head of the design" } as const;
const quoted = (lines: readonly string[]): string => lines.map((line) => `\`${line}\``).join(" and ");
const some = (these: readonly string[], words: string): readonly string[] => (these.length === 0 ? [] : [`${words}\n${these.map((one) => `- ${one}`).join("\n")}`]);

export const wordings: Wordings<Facts> = {
  "run-taken-up": ({ run, plan, step, isFinished, halt, instructions, waiting, page }) => paragraphs([
    `bionic: this session directs the run ${run}, and no other session does. It stands at step ${step}. Its plan is ${plan}.`,
    ...(isFinished ? ["The run is finished. What is still done in it is a correction of what it released, and nothing else."] : []),
    ...(halt === "" ? [] : [`The principal halted it, so no task and no test run starts: “${halt}”. It goes on once they say so, through the tool run continue.`]),
    ...some(instructions, "These instructions stand for it:"),
    ...some(waiting, "This waits for the principal's answer:"),
    ...(page === "" ? [] : [`Read the page ${page} whole, then do what its section Next says first.`]),
    "The tool report status says in full where the run stands.",
  ]),
  "waiting-not-known": ({ fault }) => `What waits for the principal's answer in it is not known: ${fault}.`,
  "run-not-taken-up": ({ run, part, fault }) => `bionic: the run ${run} was not taken up, because it could not be recorded ${PART[part]}: ${fault}. Mend that, then call the tool again: what was recorded before it stands.`,

  "setting-recorded": ({ run, setting, value, document, lines }) =>
    `bionic: recorded for the run ${run} that the principal chose ${setting}: ${value}. ${lines.length === 0
      ? `Nothing in ${HEAD[document]} has to say so. Take out a line that says another choice.`
      : `Write ${quoted(lines)} into ${HEAD[document]}, in the place of what it says of ${setting} now.`} The tool run set takes the choice back.`,
  "setting-taken-back": ({ run, setting, document, lines }) =>
    `bionic: the principal's choice of ${setting} is taken back for the run ${run}.${lines.length === 0 ? "" : ` Take ${quoted(lines)} out of ${HEAD[document]}: with no choice behind it the line is refused.`}`,
  "halt-recorded": ({ run, words }) => `bionic: the run ${run} is halted: “${words}”. No task and no test run starts until the principal says that it goes on, which the tool run continue records.`,
  "halt-was-ended": ({ run }) => `bionic: the halt of the run ${run} is ended. Tasks and test runs start again.`,
  "manual-action-recorded": ({ run, action, why }) => `bionic: recorded for the run ${run} that this was done outside bionic's tools: ${action}. The reason given: ${why}. It counts as evidence of nothing.`,
  "entry-not-recorded": ({ run, fault }) => `bionic: it could not be made sure that this was recorded for the run ${run}: ${fault}. Mend that, then call the tool again.`,

  "step-was-taken": ({ run, from, step }) => `bionic: the run ${run} stands at step ${step} from here on. It stood at step ${from}.`,
  "step-not-judged": ({ run, step, fault }) => `bionic: whether the run ${run} can take step ${step} is not known: ${fault}. Nothing was recorded. Mend that, then call the tool again.`,
  "step-was-tried": ({ step, canBeTaken }) => (canBeTaken ? `Step ${step} could be taken now. Nothing was recorded.` : `Step ${step} could not be taken now, for what follows. Nothing was recorded.`),
};

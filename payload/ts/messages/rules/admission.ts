// What the rules of `domain/admission/` say.
import { counted } from "../../core/text/count.ts";
import { together } from "../../core/text/lists.ts";
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/admission/rules.ts";
import type { Wordings } from "../wording.ts";

type Facts = FactsIn<typeof rules>;

// ---- the order of task starts

const listed = (names: readonly string[]): string => names.join(", ");
const ifAny = (names: readonly string[], sentence: (names: string) => string): readonly string[] => (names.length === 0 ? [] : [sentence(listed(names))]);
const has = (names: readonly string[]): string => (names.length === 1 ? "has" : "have");

const ALSO: { readonly [What in Facts["no-start-before-its-waits-are-met"]["also"][number]]: string } = {
  "approved-plan": "the plan is approved and the run stands at the step of the work",
  "code": "code has landed for it to read, for there is no code that was not read",
  "merge": "the merge of the release is done",
  "full-test-run": "a full test run has passed on the working branch as it is now",
  "reviews": "the reviews stand on the working branch as it is now",
  "earlier-steps": "the run has come to the step of this task",
};

const MERGE: { readonly [Merge in Facts["no-correction-before-the-merge"]["merge"]]: string } = {
  "not-seen": "the branch the release goes to has not got the merge yet. Start this task once it has",
  "not-known": "the merge could not be read from the branch the release goes to. Fetch that branch and start this task again",
  "no-branch": "the plan names no branch the release goes to. Name it in the plan's line “integration-branch:” and start this task again",
};

const ROLE: { readonly [Kind in "review" | "other"]: (kind: string, roles: readonly string[]) => string } = {
  "review": (_, roles) => (roles.length === 0
    ? "the plan states no rigor, and that says which role reads for a review. State the rigor in its header"
    : `its questions are read by more than one role (${listed(roles)}). Give it only the questions of one role, or name the role that is to read them all`),
  "other": (kind, roles) => `the plan does not say how complex it is, and a task of the kind ${kind} is done by one of these roles: ${listed(roles)}. Add “complexity: standard” or “complexity: complex” to what the task says, or name the role`,
};

// ---- slots

/** Cores are measured to a hundredth at best. */
const inCores = (cores: number): number => Number(cores.toFixed(2));
const NO_ROOM: { readonly [Why in Facts["no-agent-work-without-room"]["why"]]: (facts: Facts["no-agent-work-without-room"]) => string } = {
  "no-room": ({ cores, free, inUse, capacity, promised }) =>
    `there is no room for it on this machine now. It needs ${counted(inCores(cores), "core")}, and ${inCores(free)} free: of ${inCores(capacity)} for work, ${inCores(inUse)} in use and ${inCores(promised)} promised to work that was let in before. Try again once some of the work on this machine is done`,
  "not-measured": () => "the cores in use could not be read, and then an agent is set to work only where nothing else is at work on this machine. Try again once some of it is done, or once the machine can be measured",
  "over": () => "its request for room was over before it was answered. Try again",
};

// ---- capacity, the load and heavy commands

const WORK: { readonly [Kind in Facts["heavy-command-goes-to-an-agent"]["kinds"][number]]: string } = {
  "test-run": "a test run", "perhaps-test-run": "what may be a test run", "install": "an install", "build": "a build", "browser": "a run of a browser", "compile": "a build or a server of the project", "check": "a check",
};
const isWork = (what: string): what is keyof typeof WORK => what in WORK;
/** Kinds of work, and programs by their names. */
const workIn = (what: readonly string[]): string => together(what.map((one) => (isWork(one) ? WORK[one] : `\`${one}\``)));

const NO_ROOM_TO_WRITE: { readonly [Why in Facts["no-writing-agent-without-room"]["why"]]: (facts: Facts["no-writing-agent-without-room"]) => string } = {
  "cores": ({ needs, free, inUse, cores, keptBack, promised }) => `it needs ${counted(inCores(needs), "core")} and ${inCores(free)} are free: ${inCores(inUse)} of ${counted(cores, "core")} are in use, ${inCores(promised)} promised to work that was let in, and ${inCores(keptBack)} kept back from bionic`,
  "memory": ({ memory, share }) => `${memory}% of the memory is in use, or was before bionic's work began, and bionic's share is ${share}%`,
  "tests-wait": ({ waited, ran }) => `the commands that wait for room have waited ${waited} seconds, and those at work have run ${ran}, so one more agent would only make the line longer`,
  "not-measured": () => "its load could not be measured, and then nothing is started beside other work",
};

export const wordings: Wordings<Facts> = {
  "no-start-before-its-waits-are-met": ({ task, tasks, outside, decisions, files, also }) => `bionic: ${task} was not started, because it waits. It may start once all of this is so:\n${[
    ...ifAny(tasks, (names) => `${names} ${has(tasks)} landed, or ${tasks.length === 1 ? "was" : "were"} dropped or, for a review, recorded`),
    ...also.map((one) => ALSO[one]),
    ...ifAny(decisions, (names) => `the principal has ruled on ${names}`),
    ...ifAny(files, (names) => `no other task may write a file of its own that git cannot merge: ${names}`),
    ...ifAny(outside, (names) => `what the plan waits for outside the run is there: ${names}. bionic cannot see that: take it out of the task's waits in the plan once it is so`),
  ].map((one) => `- ${one}`).join("\n")}`,
  "no-start-under-a-halt": ({ words, at }) => `bionic: no agent was started, because the principal halted the run: “${words}” (${at}). Start it once the principal ends the halt.`,
  "no-more-writing-agents-than-allowed": ({ atMost, by, atWork }) =>
    `bionic: no agent was started, because ${by === "principal" ? "the principal" : "the plan's scale"} allows ${counted(atMost, "writing agent")} at once, and these are at work: ${listed(atWork)}. Start it once one of them is done. Only the principal raises that number.`,
  "no-second-reader-of-an-unrecorded-review": ({ task, questions, files }) =>
    `bionic: no agent was started for ${task}, because a review of ${listed(questions)} is written and not recorded: ${listed(files)}. Record it first. It may leave nothing more to read.`,
  "task-tells-its-role": ({ task, kind, roles }) => `bionic: no agent was started for ${task}, because no role was named and ${ROLE[kind === "review" ? "review" : "other"](kind, roles)}.`,
  "no-correction-before-the-merge": ({ task, merge }) => `bionic: ${task} was not started. Its worktree begins at the merge of the release, and ${MERGE[merge]}.`,
  "no-agent-work-without-room": (facts) => `bionic: no agent was set to work, because ${NO_ROOM[facts.why](facts)}.`,

  "no-writing-agent-without-room": (facts) => `bionic: no agent was started, because the machine has no room for one more: ${NO_ROOM_TO_WRITE[facts.why](facts)}. At work: ${listed(facts.atWork)}. Start it once one of them is done.`,
  "no-heavy-command-without-room": ({ tryAgainAt }) => `bionic: this command was not run, because the machine has no room for it. Type it again after ${tryAgainAt} (UTC), and no heavy command before that.`,
  "heavy-command-goes-to-an-agent": ({ kinds, role, shortMs, inTheBackground }) => `bionic: ${workIn(kinds)} does not run on your thread, because you hear no agent while it runs. Start an agent of the role ${role} with this command.${
    inTheBackground ? " The shell would send it to the background, where no time limit ends it: one that is short runs in the foreground." : ""}${
    shortMs === 0 ? "" : ` A call with a time limit of ${shortMs} milliseconds or less may stay here.`}`,
  "heavy-command-is-more-for-an-agent": ({ what, role, once }) => `bionic: ${workIn(what)} is work for an agent of the role ${role}, because you hear no agent while it runs.${once ? " You are told this once in a session." : ""}`,
  "heavy-command-runs-in-the-foreground": ({ kinds }) => `bionic: ${workIn(kinds)} does not run in the background, because nobody is told how it ended and it is evidence of nothing. Run it in the foreground, with no \`&\`, \`nohup\` or \`setsid\`, and give the call the time limit it needs.`,
  "no-full-test-run-by-an-agent": ({ instead }) => `bionic: an agent does not run every test. Show your change by the files that cover it, several in one call: \`${instead}\`.`,
  "test-file-runs-through-the-runner": ({ instead }) => `bionic: a file of tests runs through the project's runner, which gives it the surroundings it is written for: \`${instead}\`.`,
  "cores-kept-back-are-there": ({ keptBack, cores }) => `bionic: the machine has ${counted(cores, "core")}, so ${keptBack} cannot be kept back. Nothing was changed. Name a number from 0 to ${cores}.`,
};

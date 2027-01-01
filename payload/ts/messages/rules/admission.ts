// What the rules of `domain/admission/` say.
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/admission/rules.ts";
import type { Wordings } from "../wording.ts";

type Facts = FactsIn<typeof rules>;

// ---- capacity, the load and heavy commands

const WORK: { readonly [Kind in Facts["heavy-command-goes-to-an-agent"]["kinds"][number]]: string } = {
  "test-run": "a test run", "perhaps-test-run": "what may be a test run", "install": "an install", "build": "a build", "browser": "a run of a browser", "compile": "a build or a server of the project", "check": "a check",
};
const isWork = (what: string): what is keyof typeof WORK => what in WORK;
/** Kinds of work, and programs by their names. */
const workIn = (what: readonly string[]): string => what.map((one) => (isWork(one) ? WORK[one] : `\`${one}\``)).join(" and ");

const NO_ROOM: { readonly [Why in Facts["no-writing-agent-without-room"]["why"]]: (facts: Facts["no-writing-agent-without-room"]) => string } = {
  "cores": ({ needs, free, inUse, cores, keptBack, promised }) => `it needs ${needs} cores and ${free} are free: ${inUse} of ${cores} cores are in use, ${promised} promised to work that was let in, and ${keptBack} kept back from bionic`,
  "memory": ({ memory, share }) => `${memory}% of the memory is in use, or was before bionic's work began, and bionic's share is ${share}%`,
  "tests-wait": ({ waited, ran }) => `the commands that wait for room have waited ${waited} seconds, and those at work have run ${ran}, so one more agent would only make the line longer`,
  "not-measured": () => "its load could not be measured, and then nothing is started beside other work",
};

export const wordings: Wordings<Facts> = {
  "no-writing-agent-without-room": (facts) => `bionic: no agent was started, because the machine has no room for one more: ${NO_ROOM[facts.why](facts)}. At work: ${facts.atWork.join(", ")}. Start it once one of them is done.`,
  "no-heavy-command-without-room": ({ tryAgainAt }) => `bionic: this command was not run, because the machine has no room for it. Type it again after ${tryAgainAt} (UTC), and no heavy command before that.`,
  "heavy-command-goes-to-an-agent": ({ kinds, role, shortMs, inTheBackground }) => `bionic: ${workIn(kinds)} does not run on your thread, because you hear no agent while it runs. Start an agent of the role ${role} with this command.${
    inTheBackground ? " The shell would send it to the background, where no time limit ends it: one that is short runs in the foreground." : ""}${
    shortMs === 0 ? "" : ` A call with a time limit of ${shortMs} milliseconds or less may stay here.`}`,
  "heavy-command-is-more-for-an-agent": ({ what, role, once }) => `bionic: ${workIn(what)} is work for an agent of the role ${role}, because you hear no agent while it runs.${once ? " You are told this once in a session." : ""}`,
  "heavy-command-runs-in-the-foreground": ({ kinds }) => `bionic: ${workIn(kinds)} does not run in the background, because nobody is told how it ended and it is evidence of nothing. Run it in the foreground, with no \`&\`, \`nohup\` or \`setsid\`, and give the call the time limit it needs.`,
  "no-full-test-run-by-an-agent": ({ runner }) => `bionic: an agent does not run every test. Show your change by the files that cover it, several in one call: \`${runner} --only <file> <file>\`.`,
  "test-file-runs-through-the-runner": ({ files }) => `bionic: a file of tests runs through the project's runner, which gives it the surroundings it is written for: \`tests/run.sh --only ${files.join(" ")}\`.`,
  "cores-kept-back-are-there": ({ keptBack, cores }) => `bionic: the machine has ${cores} cores, so ${keptBack} cannot be kept back. Nothing was changed. Name a number from 0 to ${cores}.`,
};

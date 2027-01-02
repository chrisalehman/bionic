// What the tools on an agent's start and its work say, beside what a rule says.
import { counted } from "../../core/text/count.ts";
import type { Delivery, NotDelivered } from "../../domain/agents/types.ts";
import type { Wordings } from "../wording.ts";

/** Whether an agent did what its brief asks, or why that is not known: it was started with no brief, or the brief cannot be read. */
type Is = Delivery["is"] | "no-brief" | "brief-not-read";

/** What was looked for, or that it could not be had. */
export type Found<T extends string | number> = T | "not known";

/** A text is empty where there is nothing it could say: an agent with no role, no task or no brief, and an entry that is not closed. */
export type Facts = {
  /** What was found of the project and the machine. */
  readonly "readiness-seen": {
    readonly isRecorded: boolean; readonly branch: Found<string>; readonly commit: Found<string>; readonly uncommitted: Found<number>; readonly otherSessions: Found<number>;
    readonly cores: Found<number>; readonly memoryKb: Found<number>; readonly freeDiskKb: Found<number>;
  };
  readonly "readiness-not-recorded": { readonly fault: string };

  readonly "nothing-to-take-over": {};
  /** `address`: what a message and a stop name it by. */
  readonly "agent-taken-over": { readonly isDryRun: boolean; readonly agent: string; readonly role: string; readonly task: string; readonly from: string; readonly id: string; readonly address: string };
  readonly "agent-not-taken-over": { readonly agent: string; readonly from: string; readonly fault: string };
  /** Another session took it in the same moment, and has it. */
  readonly "agent-taken-by-another": { readonly agent: string; readonly by: string };
  readonly "agent-left-to-others": { readonly agent: string; readonly role: string; readonly from: string; readonly because: "another-run" | "no-run" | "record-not-read" | "no-agent-id"; readonly run: string };
  readonly "agents-not-read": { readonly sessions: readonly string[] };
  /** Said of an agent of this session's list. What it was given is recorded all the same. */
  readonly "agent-perhaps-taken-over": { readonly agent: string; readonly sessions: readonly string[] };

  /** `why` is said of an agent that owes no artifact. `closed` is how its entry was closed, at `closedAt`. */
  readonly "agent-delivery": {
    readonly agent: string; readonly task: string; readonly is: Is; readonly artifact: string; readonly because: NotDelivered | ""; readonly why: string;
    readonly closed: string; readonly closedAt: string; readonly progress: string; readonly lastSign: string;
  };
  readonly "agent-not-of-run": { readonly agent: string; readonly run: string; readonly agents: readonly string[] };
  readonly "run-without-agents": { readonly run: string };

  /** With no minutes, the time it had begins again. */
  readonly "agent-given-time": { readonly agent: string; readonly minutes: number | ""; readonly wasOpened: boolean; readonly why: string };
  readonly "agent-not-opened": { readonly agent: string; readonly fault: string };
  readonly "agent-not-given-time": { readonly agent: string; readonly wasOpened: boolean; readonly fault: string };

  /** `all` is every file it may write from here on. Where its brief cannot be read, those the brief names are not among them. */
  readonly "agent-given-files": { readonly agent: string; readonly added: readonly string[]; readonly all: readonly string[]; readonly isBriefRead: boolean; readonly why: string };
  readonly "agent-not-given-files": { readonly agent: string; readonly files: readonly string[]; readonly fault: string };

  readonly "agent-ruled": { readonly agent: string; readonly ruling: string; readonly task: string; readonly byPrincipal: boolean; readonly isClosed: boolean };
  /** It was started for no task and its id is not known yet, so there is nothing to keep a ruling for it under. */
  readonly "agent-not-reached": { readonly agent: string };
  readonly "agent-not-ruled": { readonly agent: string; readonly fault: string };
  readonly "ruling-of-agent": { readonly ruling: string; readonly words: string; readonly to: "every-agent" | "the-task" | "the-agent"; readonly byPrincipal: boolean; readonly isShown: boolean };
  readonly "no-rulings-for-agent": { readonly agent: string; readonly run: string };
};

/** What is known of an agent by its entry: its name, with its role and its task where it has them. */
const known = (agent: string, role: string, task: string): string => [agent, ...(role === "" ? [] : [`of the role ${role}`]), ...(task === "" ? [] : [`for task ${task}`])].join(", ");

// ---- the readiness

const BYTES_OF_A_KB = 1024;
const MB_OF_A_GB = 1024;
const gigabytes = (kb: Found<number>): string => (typeof kb === "string" ? kb : `${Math.round(kb / BYTES_OF_A_KB / MB_OF_A_GB)} GB`);
function readiness({ isRecorded, branch, commit, uncommitted, otherSessions, cores, memoryKb, freeDiskKb }: Facts["readiness-seen"]): string {
  return [
    `bionic: files can be written in the project's folder and in bionic's own, so an agent can be started${isRecorded ? "; this is recorded" : ". Nothing was recorded"}.`,
    `The project: branch ${branch}, commit ${commit}, files not committed: ${uncommitted}.`,
    `Other sessions of this project at work: ${otherSessions}.`,
    `The machine: cores: ${cores}, memory: ${gigabytes(memoryKb)}, free on the disk: ${gigabytes(freeDiskKb)}.`,
  ].join(" ");
}

// ---- agents of other sessions

const LEFT: { readonly [Because in Facts["agent-left-to-others"]["because"]]: (run: string) => string } = {
  "another-run": (run) => `it works for another run, ${run}, and stays with the session that directs that one`,
  "no-run": () => "it was started for no run, so nobody can say that it is of this one",
  "record-not-read": () => "the record of its session could not be read whole, so how it stands is not known. If the agent has ended, start the work again",
  "no-agent-id": () => "its id is not known, so no message and no stop would reach it. If it has ended, start the work again",
};

// ---- a ruling

/** Whom it binds beside the agent it is for. */
const BINDS: { readonly [To in Facts["ruling-of-agent"]["to"]]: string } = { "every-agent": "for every agent of the run", "the-task": "for the agent's task", "the-agent": "for this agent alone" };
function ruled({ agent, ruling, task, byPrincipal, isClosed }: Facts["agent-ruled"]): string {
  return [
    `bionic: ruling ${ruling} was recorded for ${known(agent, "", task)}${byPrincipal ? ", under the principal's name" : ""}.`,
    isClosed ? "Its entry is closed. It is shown the ruling only once it is set to work again and commits." : "It is shown the ruling when it next commits: that commit is refused once for it, and its work does not land before.",
    ...(task === "" ? [] : [`Another agent that is started for task ${task} has it too.`]),
  ].join(" ");
}

// ---- a delivery

const OWED: { readonly [Because in NotDelivered]: (artifact: string) => string } = {
  "climbs-out": (artifact) => `the path of its artifact, ${artifact}, goes up with ".."`,
  "missing": (artifact) => `its artifact ${artifact} is not there`,
  "empty": (artifact) => `its artifact ${artifact} is empty`,
  "a-link": (artifact) => `its artifact ${artifact} is a link and not the file itself`,
  "older-than-the-start": (artifact) => `its artifact ${artifact} is from before it started`,
  "not-said": () => "it has not said that it is done",
};
function delivery({ agent, task, is, artifact, because, why, closed, closedAt, progress, lastSign }: Facts["agent-delivery"]): string {
  const missing = because === "" ? "" : OWED[because](artifact);
  const said: { readonly [One in Is]: string } = {
    "delivered": artifact === "" ? "has done its work by its own word, for its brief names no artifact" : `has delivered ${artifact}`,
    "waived": `owes no artifact: ${why}`,
    "waits-for-answer": "has delivered, and has a message to answer",
    "at-work": `has not delivered yet, and is at work: ${missing}`,
    "owed": `has not delivered, and nothing shows that it is at work: ${missing}`,
    "no-brief": "was started with no brief that bionic kept, so what it owes is not known",
    "brief-not-read": "has a brief that cannot be read, so what it owes is not known",
  };
  return [
    `${known(agent, "", task)} ${said[is]}.`,
    closed === "" ? "Its entry is open." : `Its entry is closed (${closed}, at ${closedAt}).`,
    ...(progress === "" ? [] : [`It writes its progress to ${progress}.`]),
    `It last showed that it is there at ${lastSign}.`,
  ].join(" ");
}

export const wordings: Wordings<Facts> = {
  "readiness-seen": readiness,
  "readiness-not-recorded": ({ fault }) => `bionic: what was found of the project and the machine could not be recorded: ${fault}. Mend the cause and look again.`,

  "nothing-to-take-over": () => "bionic: there is nothing to take over: no other session of this project has an open agent.",
  "agent-taken-over": ({ isDryRun, agent, role, task, from, id, address }) =>
    `bionic: ${known(agent, role, task)}, ${isDryRun ? "would be" : "was"} taken over from session ${from}. Its id is ${id}. ${isDryRun ? "Nothing was recorded." : `Send it a message, or stop it, by naming it ${address}.`}`,
  "agent-not-taken-over": ({ agent, from, fault }) => `bionic: ${agent} was not taken over from session ${from}, because that could not be recorded: ${fault}. Mend the cause and take it over again.`,
  "agent-taken-by-another": ({ agent, by }) => `bionic: ${agent} was taken over by session ${by} in the same moment and belongs to that session.`,
  "agent-left-to-others": ({ agent, role, from, because, run }) => `bionic: ${known(agent, role, "")}, of session ${from}, was left as it is: ${LEFT[because](run)}.`,
  "agents-not-read": ({ sessions }) => `bionic: the records of ${counted(sessions.length, "session")} could not be read whole (${sessions.join(", ")}), so there may be an agent of theirs that is not named here.`,
  "agent-perhaps-taken-over": ({ agent, sessions }) =>
    `bionic: the records of ${counted(sessions.length, "session")} could not be read whole (${sessions.join(", ")}), so it is not known whether one of them took ${agent} over. If one did, ${agent} is that session's: leave it alone.`,

  "agent-delivery": delivery,
  "agent-not-of-run": ({ agent, run, agents }) => `bionic: no agent ${agent} was started for the run ${run}. ${agents.length === 0 ? "It has no agent." : `Its agents are: ${agents.join(", ")}.`}`,
  "run-without-agents": ({ run }) => `bionic: no agent was started for the run ${run}.`,

  "agent-given-time": ({ agent, minutes, wasOpened, why }) =>
    `bionic: ${wasOpened ? `the entry of ${agent} is open again, and ` : ""}${agent} has ${minutes === "" ? "the time it had, counted anew" : counted(minutes, "minute")} from now: ${why}.`,
  "agent-not-opened": ({ agent, fault }) => `bionic: the entry of ${agent} was not opened again and it was given no time, because that could not be recorded: ${fault}. Mend the cause and do it again.`,
  "agent-not-given-time": ({ agent, wasOpened, fault }) =>
    `bionic: ${agent} was given no time, because that could not be recorded: ${fault}. ${wasOpened ? "Its entry is open again all the same. " : ""}Mend the cause and do it again.`,

  "agent-given-files": ({ agent, added, all, isBriefRead, why }) =>
    `bionic: ${agent} may write ${added.join(", ")} too: ${why}. ${isBriefRead ? `All it may write: ${all.join(", ")}.` : `Its brief cannot be read, so which files it names is not known. Added to those so far: ${all.join(", ")}.`}`,
  "agent-not-given-files": ({ agent, files, fault }) => `bionic: ${agent} was not given ${files.join(", ")}, because that could not be recorded: ${fault}. Mend the cause and give them again.`,

  "agent-ruled": ruled,
  "agent-not-reached": ({ agent }) => `bionic: no ruling was recorded for ${agent}: it was started for no task and its id is not known yet, so the ruling would bind every agent of the run. Rule again once it has begun.`,
  "agent-not-ruled": ({ agent, fault }) => `bionic: no ruling was recorded for ${agent}: ${fault}. Mend the cause and rule again.`,
  "ruling-of-agent": ({ ruling, words, to, byPrincipal, isShown }) => `${ruling}, ${BINDS[to]}${byPrincipal ? ", by the principal's direction" : ""}, ${isShown ? "shown to the agent" : "not shown to the agent yet"}: ${words}`,
  "no-rulings-for-agent": ({ agent, run }) => `bionic: no ruling and no instruction of the run ${run} binds ${agent}.`,
};

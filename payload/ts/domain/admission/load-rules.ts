// The rules on what the machine has room for, what work is promised of it, and heavy commands: which are an agent's to run, how they are
// run, and how long one is held for room. Each refusal is a rule of its own, so that what stands in the way is said by name.
import { chooses, refuses, tells } from "../../core/rule.ts";
import { later, parseTimestamp, type Timestamp } from "../../core/time.ts";
import type { ConfigurationValues } from "../../formats/documents/configuration.ts";
import type { SessionEntry } from "../../formats/records/session-record.ts";
import type { Role } from "../agents/types.ts";
import { entriesOfKind } from "../run/entries.ts";
import { kindsIn, RUNNER, THESE_ALONE, weightOf } from "../shell-command/kinds.ts";
import type { CommandKind } from "../shell-command/types.ts";
import { canKeepBack, coresForWork, counted, freeCores, type FigureAsked, isFigureStale, type MachineNow, roomNow, shareOf, type WritingAgentsAsked, writingAgentsWithRoom, type WritingAgentsFit } from "./capacity.ts";
import { fetchesIn, heavyCommandsIn, isInTheBackground, isWhole, type SentBy, sentToTheBackgroundBy, testScriptsIn, type TypedCommand } from "./heavy-commands.ts";
import { type CommandToPromise, coresOfCommand, coresOfWritingAgent } from "./promised-cores.ts";
import type { HeavyCommandAnswer } from "./types.ts";

// ---- what is chosen

export const roomOfTheMachine = chooses({
  name: "room-of-the-machine",
  decides: "Work may use the cores the principal's share of the machine holds, less those kept back, and never less than one; none while the memory in use is over the share.",
  appliesTo: "tool",
  decide: (now: MachineNow) => roomNow(now),
});
export const loadIsMeasuredAgain = chooses({
  name: "load-is-measured-again",
  decides: "An answer on room may rest on a figure of the last 30 seconds, but before a no for want of cores they are measured while the caller waits, once for a call.",
  appliesTo: "tool",
  decide: (asked: FigureAsked) => isFigureStale(asked),
});
export const coresForACommand = chooses({
  name: "cores-for-a-command",
  decides: "A heavy command is promised the cores it took the last times, raised by what earlier promises turned out to be; one nobody measured is promised those of a test run, or all that are free.",
  appliesTo: "shell-command",
  decide: (command: CommandToPromise) => coresOfCommand(command),
});
export const coresForAWritingAgent = chooses({
  name: "cores-for-a-writing-agent",
  decides: "An agent that writes is promised what the agents of its plan took, and before any was measured those of the plans beside it, or a command of the project.",
  appliesTo: "agent-start",
  decide: (agent: Parameters<typeof coresOfWritingAgent>[0]) => coresOfWritingAgent(agent),
});

// ---- one more writing agent

interface WritingAgentsAtWork extends WritingAgentsAsked {
  /** The agents of the run that write and are at work, by their names. */
  readonly atWork: readonly string[];
}
export const writingAgentsThatFit = chooses({
  name: "writing-agents-that-fit",
  decides: "As many more agents that write may start as the free cores hold, and one where none is at work, or a busy machine would stop the run.",
  appliesTo: "tool",
  decide: ({ atWork, ...asked }: WritingAgentsAtWork): number => Math.max(atWork.length === 0 ? 1 : 0, writingAgentsWithRoom(asked).count),
});
type NoRoomForAWritingAgent = {
  readonly why: NonNullable<WritingAgentsFit["why"]>;
  readonly needs: number; readonly free: number; readonly inUse: number; readonly cores: number; readonly keptBack: number; readonly promised: number;
  readonly memory: number; readonly share: number; readonly waited: number; readonly ran: number; readonly atWork: readonly string[];
};
export const noWritingAgentWithoutRoom = refuses({
  name: "no-writing-agent-without-room",
  decides: "No agent that writes is started where the machine has no room for one more, but where none is at work.",
  // What is missing is room and no one's leave, and it comes back by itself.
  appliesTo: "agent-start", override: "never", measuredAfresh: ["why", "needs", "free", "inUse", "promised", "memory", "waited", "ran", "atWork"],
  decide: ({ atWork, ...asked }: WritingAgentsAtWork): NoRoomForAWritingAgent | null => {
    const { why } = writingAgentsWithRoom(asked);
    if (atWork.length === 0 || why === null) return null;
    const { machine: now, needs, testsWaited: waited, testsRan: ran } = asked;
    const { cores, load, promised } = now;
    return {
      why, needs, free: freeCores(now) ?? 0, inUse: load.cores?.cores ?? 0, cores, keptBack: counted(cores - coresForWork(now)), promised, memory: load.memoryUsedPercent ?? 0, share: shareOf(now), waited, ran, atWork,
    };
  },
});

// ---- a heavy command held for room

/** How long an answer is held for room. Nothing shows while it lasts, and every later call of the same message waits behind it. */
export const HOLD_SECONDS = 20;
/** How long after a refusal the next try is worth its wait. By then a measuring has seen what was let in meanwhile. */
export const TRY_AGAIN_SECONDS = 60;

/** What becomes of one in the background, for which no answer can wait: whoever types it is to go on. One the tool sends there asks once and needs its room, and one its own text sends there runs as it was typed. */
const IN_THE_BACKGROUND = { "its-text": "goes-on", "the-tool": "asks-once" } as const satisfies Readonly<Record<SentBy, string>>;

interface HeldCommand {
  readonly sentBy: SentBy | null;
  /** Whether admission control lets it in. Null before it was asked. */
  readonly letIn: boolean | null;
  /** As `roomRefusedUntil` gives it. */
  readonly refusedUntil: Timestamp | null;
  readonly heldSeconds: number;
  /** The setting of how long it may be held. */
  readonly holdSeconds: number;
  readonly now: Timestamp;
}
/** Before the time a refusal named, the next command is not held again: the waits of one message would add up. */
function answerOf({ sentBy, letIn, refusedUntil, heldSeconds, holdSeconds, now }: HeldCommand): HeavyCommandAnswer {
  const how = sentBy === null ? "waits" : IN_THE_BACKGROUND[sentBy];
  if (how === "goes-on") return { answer: "goes-on" };
  if (refusedUntil !== null && now < refusedUntil) return { answer: "no-room", tryAgainAt: refusedUntil };
  if (letIn === true) return { answer: "goes-on" };
  if (letIn === null || (how === "waits" && heldSeconds < holdSeconds)) return { answer: "wait" };
  return { answer: "no-room", tryAgainAt: later(now, TRY_AGAIN_SECONDS) };
}
export const heavyCommandIsHeld = chooses({
  name: "heavy-command-is-held",
  decides: "A heavy command waits for room as long as the setting lets it, 20 seconds, and goes on as it was typed once it is let in; one in the background is not waited for.",
  appliesTo: "shell-command",
  decide: answerOf,
});
/**
 * Until when the last refusal of a session for want of room holds, from what the session was told. Null where there was none, and where a
 * hold that ended in room came after it: the session's wait was used, and its next command is held anew.
 */
export function roomRefusedUntil(ofSession: readonly SessionEntry[]): Timestamp | null {
  const last = entriesOfKind(ofSession, "told").findLast(({ what }) => what === noHeavyCommandWithoutRoom.name || what === heavyCommandIsHeld.name);
  if (last === undefined || last.what === heavyCommandIsHeld.name) return null;
  const until = parseTimestamp(last.about);
  if (!until.ok) throw new Error(`the last refusal for want of room names no time: ${last.about}`);
  return until.value;
}
type TryAgain = { readonly tryAgainAt: string };
export const noHeavyCommandWithoutRoom = refuses({
  name: "no-heavy-command-without-room",
  decides: "A heavy command that found no room while it was held is refused with the time to try again, and so is at once every heavy command of its session before that time.",
  appliesTo: "shell-command", override: "never", measuredAfresh: ["tryAgainAt"],
  decide: (held: HeldCommand): TryAgain | null => {
    const answer = answerOf(held);
    return answer.answer === "no-room" ? { tryAgainAt: answer.tryAgainAt } : null;
  },
});

// ---- who runs a heavy command, and how

interface FromAThread {
  readonly typed: TypedCommand;
  readonly byAgent: boolean;
}
interface OnTheMainThread extends FromAThread {
  readonly settings: Pick<ConfigurationValues, "farm-out-mode" | "farm-out-short-ms">;
  /** It is, to the letter, the command a tool of bionic's gave the orchestrator to type. */
  readonly namedByATool: boolean;
  /** What the session was told once, of this rule. */
  readonly toldBefore: readonly string[];
}
/** A call that ends within so many milliseconds may stay on the orchestrator's thread, where the configuration says nothing else. */
const SHORT_MS = 120_000;
const kindsOf = (commands: readonly { readonly kind: CommandKind }[]): readonly CommandKind[] => [...new Set(commands.map(({ kind }) => kind))];
const roleFor = (kinds: readonly CommandKind[]): Role => (kinds.includes("test-run") ? "test-runner" : "implementor");

type ForAnAgent = { readonly kinds: readonly CommandKind[]; readonly role: Role; readonly shortMs: number; readonly inTheBackground: boolean };
/** The work of a text that would keep the orchestrator from hearing its agents. What is perhaps a test is none of it. */
function forAnAgent({ typed, byAgent, settings, namedByATool }: OnTheMainThread): ForAnAgent | null {
  const kinds = kindsOf(kindsIn(typed.run, typed.declared)).filter((kind) => weightOf(kind) !== "perhaps-heavy");
  if (byAgent || namedByATool || settings["farm-out-mode"] === "off" || kinds.length === 0) return null;
  const shortMs = settings["farm-out-short-ms"] ?? SHORT_MS;
  // The harness ends the shell at the call's limit, and not what the shell sent to the background.
  const inTheBackground = sentToTheBackgroundBy(typed) === "its-text";
  const isShort = typed.timeLimitMs !== null && Number.isInteger(typed.timeLimitMs) && typed.timeLimitMs > 0 && typed.timeLimitMs <= shortMs;
  return isShort && !inTheBackground ? null : { kinds, role: roleFor(kinds), shortMs, inTheBackground };
}
export const heavyCommandGoesToAnAgent = refuses({
  name: "heavy-command-goes-to-an-agent",
  decides: "A test run, an install, a build or other heavy work is not run on the orchestrator's thread unless its call is short or a tool named it: an agent runs it.",
  appliesTo: "shell-command", override: "allowed", measuredAfresh: [],
  decide: (one: OnTheMainThread): ForAnAgent | null => (one.settings["farm-out-mode"] === "advisory" ? null : forAnAgent(one)),
});
type MoreForAnAgent = { readonly what: readonly string[]; readonly role: Role; readonly once: boolean };
export const heavyCommandIsMoreForAnAgent = tells({
  name: "heavy-command-is-more-for-an-agent",
  decides: "Where the project only wants it said, the orchestrator is told that heavy work is more for an agent; and it is told once a session of a clone and once of a container.",
  appliesTo: "shell-command",
  decide: (one: OnTheMainThread): MoreForAnAgent | null => {
    const { typed, byAgent, settings, toldBefore } = one;
    const heavy = settings["farm-out-mode"] === "advisory" ? forAnAgent(one) : null;
    if (heavy !== null) return { what: heavy.kinds, role: heavy.role, once: false };
    const fetches = byAgent || settings["farm-out-mode"] === "off" ? [] : fetchesIn(typed).filter((name) => !toldBefore.includes(name));
    return fetches.length === 0 ? null : { what: fetches, role: "implementor", once: true };
  },
});

export const heavyCommandRunsInTheForeground = refuses({
  name: "heavy-command-runs-in-the-foreground",
  decides: "A test run is not sent to the background, and no heavy command of an agent's is: how it ended would be told to nobody, and it would be evidence of nothing.",
  appliesTo: "shell-command", override: "never", measuredAfresh: [],
  decide: ({ typed, byAgent }: FromAThread): { readonly kinds: readonly CommandKind[] } | null => {
    const kinds = kindsOf(heavyCommandsIn(typed)).filter((kind) => kind === "test-run" || (byAgent && weightOf(kind) === "heavy"));
    return kinds.length > 0 && isInTheBackground(typed) ? { kinds } : null;
  },
});

/** The command that has the project's runner run these files alone. */
const runOf = (files: readonly string[]): string => [RUNNER, THESE_ALONE, ...files].join(" ");
interface WithARunner extends FromAThread {
  /** The worktree it runs in has the runner, and that takes files to run alone. */
  readonly hasRunner: boolean;
  /** The project's folder. */
  readonly project: string;
}
export const noFullTestRunByAnAgent = refuses({
  name: "no-full-test-run-by-an-agent",
  decides: "No agent runs every test of a project, as its runner does where no file is named or where it takes no single files: an agent shows its change by the files that cover it.",
  appliesTo: "shell-command", override: "never", measuredAfresh: [],
  decide: ({ typed, byAgent, hasRunner, project }: WithARunner): { readonly instead: string } | null =>
    (byAgent && testScriptsIn(typed, project).some((script) => isWhole(script) || (script.is === "runner" && !hasRunner)) ? { instead: runOf(["<file>", "<file>"]) } : null),
});
export const testFileRunsThroughTheRunner = refuses({
  name: "test-file-runs-through-the-runner",
  decides: "An agent runs a file of tests through the project's runner where there is one, for that gives the tests the surroundings they are written for.",
  appliesTo: "shell-command", override: "never", measuredAfresh: [],
  decide: ({ typed, byAgent, hasRunner, project }: WithARunner): { readonly instead: string } | null => {
    const files = byAgent && hasRunner ? testScriptsIn(typed, project).flatMap((script) => (script.is === "file" ? [script.name ?? "<file>"] : [])) : [];
    return files.length === 0 ? null : { instead: runOf(files) };
  },
});

// ---- the settings of the machine

export const coresKeptBackAreThere = refuses({
  name: "cores-kept-back-are-there",
  decides: "The principal can keep back no more cores than the machine has.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  /** `keptBack` is what the call asks for. Null where it leaves the setting as it is. */
  decide: ({ keptBack, cores }: { readonly keptBack: number | null; readonly cores: number }): { readonly keptBack: number; readonly cores: number } | null =>
    (keptBack === null || canKeepBack(keptBack, cores) ? null : { keptBack, cores }),
});

export const loadRules = [
  roomOfTheMachine, loadIsMeasuredAgain, coresForACommand, coresForAWritingAgent, writingAgentsThatFit, noWritingAgentWithoutRoom, heavyCommandIsHeld, noHeavyCommandWithoutRoom,
  heavyCommandGoesToAnAgent, heavyCommandIsMoreForAnAgent, heavyCommandRunsInTheForeground, noFullTestRunByAnAgent, testFileRunsThroughTheRunner, coresKeptBackAreThere,
] as const;

// What the tool that writes the handoff says, beside what a rule says, and the words of what bionic itself knows on the page.
import { short } from "../../core/text/commit.ts";
import { itemized, listed } from "../../core/text/lists.ts";
import type { Delivery } from "../../domain/agents/types.ts";
import type { Step } from "../../domain/plan/types.ts";
import type { TaskState } from "../../domain/run/types.ts";
import type { MergedStep } from "../../domain/steps/condition-rules.ts";
import type { Wordings } from "../wording.ts";
import { STATE_OF_TASK } from "./report.ts";

export type Facts = {
  /** The page's last line, with which another session goes on. It holds the page's path. */
  readonly "handoff-written": { readonly last: string };
  readonly "handoff-not-recorded": { readonly page: string; readonly run: string; readonly why: string };
  readonly "handoff-not-written": { readonly page: string; readonly why: string };
};
export const wordings: Wordings<Facts> = {
  "handoff-written": ({ last }) => last,
  "handoff-not-recorded": ({ page, run, why }) => `bionic: ${page} is written, and the record of the run ${run} does not lead to it, because the entry could not be added: ${why}. Have the handoff written again.`,
  "handoff-not-written": ({ page, why }) => `bionic: nothing was written. The handoff could not be put at ${page}: ${why}. Put that right, then ask again.`,
};

// ---- what is so, on the page

/** What git says of a folder. A branch and a head are null where there is none. */
export type HandedFolder =
  | { readonly is: "no-repository" | "not-read" }
  | { readonly is: "read"; readonly branch: string | null; readonly head: string | null; readonly changes: readonly { readonly path: string; readonly state: "changed" | "untracked" | "conflict" }[] };
export interface HandedBranch {
  /** Null where the plan names none. */
  readonly name: string | null;
  /** Null where the branch is not there. */
  readonly head: string | null;
  /** Whether git said where it stands, or that it is not there. */
  readonly isRead: boolean;
}
export interface HandedAgent {
  readonly name: string;
  /** Null where its start named none. */
  readonly role: string | null;
  /** Null where its brief cannot be read. */
  readonly delivery: Delivery["is"] | null;
  /** Null where it was given none. */
  readonly brief: string | null;
  readonly progress: string | null;
}
export interface HandedTask {
  readonly task: string;
  readonly is: TaskState["is"];
  /** The agents on the list for it that are open. */
  readonly agents: readonly string[];
  /** Its folder, or its id where its record does not say that or cannot be read. */
  readonly worktree: { readonly named: string; readonly isRead: boolean } | null;
}
/** The commit that a landing under way would move the working branch to. */
export interface HandedLanding {
  readonly task: string;
  readonly commit: string;
}
export type HandedRun =
  | {
    readonly is: "open";
    readonly plan: string;
    readonly step: Step;
    readonly working: HandedBranch;
    readonly integration: HandedBranch;
    /** Whether a full test run goes on, or why that is not known. */
    readonly isTested: boolean | { readonly unread: string };
    readonly landings: readonly HandedLanding[];
    readonly tasks: readonly HandedTask[];
  }
  | {
    readonly is: "finished";
    readonly plan: string;
    /** When it was closed, as the machine's own zone has it. */
    readonly when: string;
    /** Null where its plan is gone or cannot be read. That names the branches too. */
    readonly isPutOff: boolean | null;
    readonly working: HandedBranch;
    readonly integration: HandedBranch;
    /** Whether the second holds the first. Null where no commit of the first is known. */
    readonly merge: MergedStep["merge"] | null;
    /** The page on the end of the run. */
    readonly continuation: { readonly is: "there"; readonly page: string } | { readonly is: "absent" | "not-read" };
  };
export interface HandedState {
  /** Where the open run stands, in one line, or why that could not be worked out. Null outside one. */
  readonly status: { readonly line: string } | { readonly unread: string } | null;
  /** What could not be read of the open run, or is not there. */
  readonly lacks: readonly string[];
  /** In the words they were asked in, each of the run with what it holds back. */
  readonly questions: readonly string[];
  readonly folder: HandedFolder;
  /** Those this session holds. */
  readonly agents: readonly HandedAgent[];
  /** When the monitor made its last pass, as the machine's own zone has it. */
  readonly monitored: { readonly is: "at"; readonly when: string } | { readonly is: "never" | "not-read" };
  /** Null outside a run. */
  readonly run: HandedRun | null;
}

/** A point of the page with what it is about, and under it each of them. */
const all = (name: string, each: readonly string[], about = ""): readonly string[] => itemized(`- ${name}`, each, about);
const branchAt = ({ name, head, isRead }: HandedBranch, hasNone: string): string =>
  (name === null ? "the plan names none" : `${name}${head !== null ? ` at ${short(head)}` : isRead ? `, ${hasNone}` : ", and git did not say where it stands"}`);
const branch = (one: HandedBranch): string => branchAt(one, "which is not there");
/** Its head is that of everybody's copy, and there is none to tell where the branch is not there or origin's was never fetched. */
const branchOfRelease = (one: HandedBranch): string => branchAt(one, "of which git knows no commit here");
const CHANGED = { "changed": "changed", "untracked": "untracked", "conflict": "in conflict" } as const;
function folderSaid(folder: HandedFolder): readonly string[] {
  if (folder.is !== "read") return [`- Branch, head and uncommitted files: ${folder.is === "not-read" ? "git did not say" : "none, for this is no repository of git"}`];
  const { branch: on, head, changes } = folder;
  return [`- Branch: ${on ?? "none, the head is detached"}`, `- Head: ${head === null ? "none, there is no commit yet" : short(head)}`, ...all("Uncommitted", changes.map(({ path, state }) => `${path} · ${CHANGED[state]}`))];
}
const DELIVERY: { readonly [Is in Delivery["is"]]: string } = {
  "at-work": "at work", "owed": "owes what its brief asks", "delivered": "delivered", "waived": "its brief asks for no file", "waits-for-answer": "waits for an answer",
};
const agentSaid = ({ name, role, delivery, brief, progress }: HandedAgent): string => `${name} · ${role ?? "no role named"} · ${delivery === null ? "what it owes is not known, for its brief cannot be read" : DELIVERY[delivery]} · brief: ${brief ?? "none"} · progress: ${progress ?? (delivery === null ? "not known" : "none named")}`;
const taskSaid = ({ task, is, agents, worktree }: HandedTask): string => `${task} · ${STATE_OF_TASK[is]} · agent: ${listed(agents)} · worktree: ${worktree === null ? "none" : worktree.isRead ? worktree.named : `${worktree.named}, whose record cannot be read`}`;
function runSaid(run: HandedRun): readonly string[] {
  const { plan, working, integration } = run;
  if (run.is === "open") {
    const { isTested } = run;
    return [
      ...(typeof isTested === "boolean" ? [] : [`- Full test run: whether one goes on is not known: ${isTested.unread}`]),
      ...all("Running", [...(isTested === true ? ["a full test run"] : []), ...run.landings.map(({ task, commit }) => `the landing of ${task}, prepared at ${short(commit)}`)]),
      `- Plan: ${plan}`, `- Step: ${run.step}`, `- Working branch: ${branch(working)}`, `- Integration branch: ${branchOfRelease(integration)}`, ...all("Open tasks", run.tasks.map(taskSaid)),
    ];
  }
  const { when, isPutOff, merge, continuation } = run;
  const end = `- On its end: ${continuation.is === "there" ? continuation.page : continuation.is === "absent" ? "no page is there" : "whether a page is there cannot be told"}`;
  if (isPutOff === null) return [`- Plan: ${plan}, which is gone or cannot be read. Its branches and whether it was put off are not known.`, `- Closed: ${when}`, end];
  const into = integration.name ?? "the integration branch";
  const merged = merge === null ? "" : { "seen": `, merged into ${into}`, "not-seen": `, not merged into ${into}`, "not-known": `. Git did not say whether ${into} holds it`, "no-branch": "" }[merge];
  const went = integration.name === null ? ". Its plan names no branch that it went to" : `, into ${branchOfRelease(integration)}`;
  return [
    `- Plan: ${plan}`,
    isPutOff ? `- Put off: ${when}, on ${branch(working)}. The section “## Wake Note” of its plan says what it waits for.` : `- Nothing to go on with: the run was delivered ${when}${went}.`,
    `- Working branch: ${branch(working)}${merged}`, end,
  ];
}
/** What bionic read, line by line. The moment it was read is the page's own, at its head. */
export const stateOfAHandoff = ({ status, lacks, questions, folder, agents, monitored, run }: HandedState): string => [
  ...(status === null ? [] : [`- Status: ${"line" in status ? status.line : `not known, for not all of the run can be read: ${status.unread}`}`]), ...(lacks.length === 0 ? [] : all("Could not be read, so what rests on it may be missing here", lacks)), ...all("Questions open to the principal", questions), ...folderSaid(folder), ...all("Agents", agents.map(agentSaid), ", open on this session's list"), ...(run === null ? [] : runSaid(run)),
  `- Monitor: ${monitored.is === "at" ? `its last pass was ${monitored.when}` : monitored.is === "never" ? "no pass was made yet" : "when its last pass was cannot be read"}`,
].join("\n");
/** Where the rulings of a run are found, for a page that does not hold them. */
export const RULINGS_LISTED = "- Every ruling of this run is in its record. The tool that lists the decisions gives them.";

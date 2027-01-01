// What the rules of `domain/agents/` say.
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/agents/rules.ts";
import { READ_ONLY_TYPES } from "../../domain/agents/roles.ts";
import type { Wordings } from "../wording.ts";

const MAIN = "/bionic:canonical-sdlc";

const notActivated = ({ page, why }: { readonly page: string; readonly why: string }): string =>
  `bionic: ${page} was not opened, because this session could not be recorded as active: ${why}. Without that record none of bionic's rules would hold here. Mend the cause and open the page again.`;
const notToldApart = ({ since }: { readonly since: string }): string =>
  `bionic: this session's agents cannot be told apart. The start of one was reported without its id at ${since}, so a call that seems the main thread's may be an agent's. Start the session again, which starts bionic's core with it, and then make this call again.`;
const unrecorded = ({ agent }: { readonly agent: string }): string =>
  `bionic: agent ${agent} cannot do this, because its start is not recorded: it has no task and no worktree of its own. Report this to the orchestrator, which can stop this agent and start the work again.`;

export const wordings: Wordings<FactsIn<typeof rules>> = {
  "no-skill-without-activation": notActivated,
  "no-page-without-activation": notActivated,
  "no-activation-without-folder": ({ folder }) => `bionic: ${folder} is no folder, so nothing was activated. Name the project's folder.`,
  "no-work-in-inactive-session": ({ session }) => `bionic: it is not active in this session (${session}), so nothing was done. Use ${MAIN} first.`,

  "no-tool-with-agents-not-told-apart": notToldApart,
  "no-write-with-agents-not-told-apart": notToldApart,
  "no-command-with-agents-not-told-apart": notToldApart,
  "no-tool-without-recorded-start": unrecorded,
  "no-write-without-recorded-start": unrecorded,
  "no-command-without-recorded-start": unrecorded,
  "no-write-by-read-only-agent": ({ role }) => `bionic: an agent of the role ${role} writes no file. What it found belongs in its report.`,
  "no-commit-by-read-only-agent": ({ role }) => `bionic: an agent of the role ${role} commits nothing. Leave the files as they are and send the report; the orchestrator lands the work.`,

  "no-writer-started-by-agent": ({ type }) =>
    `bionic: an agent cannot start ${type === "" ? "an agent of no type" : `an agent of the type ${type}`}, because it may change files and only the orchestrator starts those. An agent may start one of: ${READ_ONLY_TYPES.join(", ")}. For any other, report to the orchestrator what is needed.`,
  "no-agent-started-from-worktree": ({ worktree, checkout }) =>
    `bionic: no agent is started from the worktree ${worktree}, which belongs to the agent it was made for. Start the agent from the main checkout, ${checkout}.`,
  "no-name-in-use": ({ name, state }) => `bionic: the name ${name} is in use: an open entry of this session's agent list holds it, and its agent is ${state}. Close that entry once its agent is done, or start this one under another name.`,
  "one-writer-for-task": ({ task, writer, session, ofThisSession }) =>
    `bionic: task ${task} has a writing agent already, ${writer === "" ? "one with no name" : writer}, whose entry is open in ${ofThisSession ? "this session" : `session ${session}`}. Two would write in one worktree. Let it finish, or stop it${ofThisSession ? "" : " once this session has taken it over"}, and close its entry; then start this agent again.`,
  "no-foreground-start-of-role-agent": ({ type }) => `bionic: an agent of the type ${type} is started in the background. Only then is its id known while it works, and with it its task. Start it again in the background.`,
  "no-agent-work-without-entry": ({ why }) => `bionic: no agent was set to work, because its entry on the agent list could not be kept: ${why}. No rule could later say whose agent it is. Mend the cause and try again.`,
  "agent-list-not-read": ({ sessions }) => `bionic: the agents of ${sessions.join(", ")} could not be read and are counted as none. One of them may be at work on this task.`,

  "no-change-to-unlisted-agent": ({ agent }) => `bionic: ${agent} is no agent on this session's agent list, so nothing was changed. If another session started it, take it over first.`,
  "no-files-for-task-not-started": ({ task }) => `bionic: no agent was started for task ${task} yet, so nothing was changed. Its files are those the plan names: change them there, and then start it.`,
  "no-files-for-closed-entry": ({ agent, how, at }) => `bionic: the entry of agent ${agent} is closed (${how}, at ${at}), so it was given no file. A message sets it to work again and opens its entry; to change the task's files for a new agent, change them in the plan.`,
  "no-files-already-held": ({ files }) => `bionic: nothing was changed, because the agent may write ${files.length === 0 ? "nothing new by this: it names no file" : `each of these already: ${files.join(", ")}`}.`,

  "no-cleanup-with-nothing-dead": ({ sessions }) => `bionic: nothing was removed. Of the ${sessions} sessions that left something, each is still at work, could not be asked after, or holds the entry of an agent another session took over.`,
  "agents-of-earlier-sessions": ({ sessions, agents }) => `bionic: ${agents === 1 ? "1 agent" : `${agents} agents`} of other sessions of this project are on the agent list as open: ${sessions.join(", ")}. Take them over before you start an agent.`,
};

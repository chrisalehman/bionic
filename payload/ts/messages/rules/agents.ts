// What the rules of `domain/agents/` say.
import { typedIn } from "../../core/text/typed-command.ts";
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/agents/rules.ts";
import type { NotDelivered } from "../../domain/agents/types.ts";
import { tasksOfPlan } from "../tasks-of-plan.ts";
import type { Wordings } from "../wording.ts";

const MAIN = "/bionic:canonical-sdlc";

const notActivated = ({ page, why }: { readonly page: string; readonly why: string }): string =>
  `bionic: ${page} was not opened, because this session could not be recorded as active: ${why}. Without that record none of bionic's rules would hold here. Mend the cause and open the page again.`;
const notToldApart = ({ since }: { readonly since: string }): string =>
  `bionic: this session's agents cannot be told apart. The start of one was reported without its id at ${since}, so a call that seems the main thread's may be an agent's. Start the session again, which starts bionic's core with it, and then make this call again.`;
const unrecorded = ({ agent }: { readonly agent: string }): string =>
  `bionic: agent ${agent} cannot do this, because its start is not recorded: it has no task and no worktree of its own. Report this to the orchestrator, which can stop this agent and start the work again.`;

const owed = (artifact: string): { readonly [Because in NotDelivered]: string } => ({
  "climbs-out": `The path of its artifact, ${artifact}, goes up with "..". Report to the orchestrator that the brief needs a path in the project.`,
  "missing": `Its artifact ${artifact} is not there. Write it.`,
  "empty": `Its artifact ${artifact} is empty. Write it.`,
  "a-link": `Its artifact ${artifact} is a link. Write the file itself at that path.`,
  "older-than-the-start": `Its artifact ${artifact} is from before this agent started. Write what this agent did.`,
  "not-said": "It has not said that it is done. Send the report.",
});
const inAnothers = ({ worktree, of }: { readonly worktree: string; readonly of: string }): string =>
  `bionic: this agent may not write in ${worktree}, which belongs to ${of === "" ? "no agent" : of}. An agent works in its own worktree alone. Write there, or report to the orchestrator what is needed in the other.`;

export const wordings: Wordings<FactsIn<typeof rules>> = {
  "no-skill-without-activation": notActivated,
  "no-page-without-activation": notActivated,
  "no-activation-without-folder": ({ folder }) => `bionic: ${folder} is no folder, so nothing was activated. Name the project's folder.`,
  "activation-is-for-this-project": ({ folder, project }) => `bionic: ${folder} is of another project than this session, which was started in ${project}, so nothing was activated. Open a session there.`,
  "no-work-in-inactive-session": ({ session }) => `bionic: it is not active in this session (${session}), so nothing was done. Use ${MAIN} first.`,

  "no-tool-with-agents-not-told-apart": notToldApart,
  "no-write-with-agents-not-told-apart": notToldApart,
  "no-command-with-agents-not-told-apart": notToldApart,
  "no-tool-without-recorded-start": unrecorded,
  "no-write-without-recorded-start": unrecorded,
  "no-command-without-recorded-start": unrecorded,
  "no-write-by-read-only-agent": ({ role }) => `bionic: an agent of the role ${role} writes no file. What it found belongs in its report.`,
  "no-commit-by-read-only-agent": ({ role }) => `bionic: an agent of the role ${role} commits nothing. Leave the files as they are and send the report; the orchestrator lands the work.`,

  "no-writing-agent-started-by-agent": ({ type, mayStart }) =>
    `bionic: an agent cannot start ${type === "" ? "an agent of no type" : `an agent of the type ${type}`}, because it may change files and only the orchestrator starts those. An agent may start one of: ${mayStart.join(", ")}. For any other, report to the orchestrator what is needed.`,
  "no-agent-started-from-worktree": ({ worktree, checkout }) =>
    `bionic: no agent is started from the worktree ${worktree}, which belongs to the agent it was made for. Start the agent from the main checkout, ${checkout}.`,
  "no-name-in-use": ({ name, state }) => `bionic: the name ${name} is in use: an open entry of this session's agent list holds it, and its agent is ${state}. Close that entry once its agent is done, or start this one under another name.`,
  "one-writing-agent-for-task": ({ task, writer, session, ofThisSession }) =>
    `bionic: task ${task} has a writing agent already, ${writer === "" ? "one with no name" : writer}, whose entry is open in ${ofThisSession ? "this session" : `session ${session}`}. Two would write in one worktree. Let it finish, or stop it${ofThisSession ? "" : " once this session has taken it over"}, and close its entry; then start this agent again.`,
  "no-foreground-start-of-role-agent": ({ type }) => `bionic: an agent of the type ${type} is started in the background. Only then is its id known while it works, and with it its task. Start it again in the background.`,
  "no-agent-work-without-entry": ({ why }) => `bionic: no agent was set to work, because its entry on the agent list could not be kept: ${why}. No rule could later say whose agent it is. Mend the cause and try again.`,
  "agent-list-not-read": ({ sessions }) => `bionic: the agents of ${sessions.join(", ")} could not be read and are counted as none. One of them may be at work on this task.`,

  "no-change-to-unlisted-agent": ({ agent }) => `bionic: ${agent} is no agent on this session's agent list, so nothing was changed. If another session has it, take it over first.`,
  "no-ruling-for-agent-not-reached": ({ agent }) => `bionic: no ruling was recorded for ${agent}: it was started for no task and its id is not known yet, so the ruling would bind every agent of the run. Rule again once it has begun.`,
  "no-files-for-task-not-started": ({ task }) => `bionic: no agent was started for task ${task} yet, so nothing was changed. Its files are those the plan names: change them there, and then start it.`,
  "no-files-for-closed-entry": ({ agent, how, at }) => `bionic: the entry of agent ${agent} is closed (${how}, at ${at}), so it was given no file. A message sets it to work again and opens its entry; to change the task's files for a new agent, change them in the plan.`,
  "no-files-already-held": ({ files }) => `bionic: nothing was changed, because the agent may write ${files.length === 0 ? "nothing new by this: it names no file" : `each of these already: ${files.join(", ")}`}.`,

  "no-cleanup-with-nothing-dead": ({ sessions }) => `bionic: nothing was removed. Of the ${sessions} sessions that left something, each is still at work, could not be asked after, or holds the entry of an agent another session took over.`,
  "agents-of-earlier-sessions": ({ sessions, agents }) => `bionic: ${agents === 1 ? "1 agent" : `${agents} agents`} of other sessions of this project are on the agent list as open: ${sessions.join(", ")}. Take them over before you start an agent.`,

  "no-start-where-nothing-can-be-written": ({ probed, cannotWrite }) => (probed
    ? `bionic: no agent was started, because nothing can be written in ${cannotWrite.map((place) => (place === "project" ? "the project's folder" : "bionic's folder of the project")).join(" and ")}. Its work would be lost. Make it writable and start the agent again.`
    : "bionic: no agent was started, because the readiness of this project was not looked at in this session. Look at it first and then start the agent."),
  "no-start-without-artifact": ({ task }) =>
    `bionic: the brief${task === "" ? "" : ` for task ${task}`} names no file that would show the work is done. Add a line that begins with "Expected artifact:" and gives its path, or one that begins with "Deliverable-waiver:" and says why there is none.`,
  "no-start-with-artifact-outside": ({ artifact, leadsTo, project }) => `bionic: the brief's artifact, ${artifact}, leads to ${leadsTo}, which is not in the project's folder ${project}. bionic could not see whether it was written. Name a path in the project.`,
  "no-start-without-duration": ({ stated }) =>
    `bionic: the brief ${stated === "" ? "does not say how long the work may take" : `says that the work may take "${stated}", which gives no time`}. Write a line such as "Expected duration: 1h 30m".`,
  "no-start-with-files-not-understood": ({ notPaths }) =>
    `bionic: the brief's line "Files:" ${notPaths.length === 0 ? "is empty" : `names what is no path: ${notPaths.join(", ")}`}. Write paths with a comma between them, and "none" where the agent is to write no file.`,
  "no-added-files-not-understood": ({ notPaths }) => `bionic: the agent was given no file, because this is no path: ${notPaths.join(", ")}. Name each file by its path and give them again.`,

  "no-start-for-unknown-task": ({ task, tasks }) => `bionic: the brief is for task ${task}, which the plan does not have. ${tasksOfPlan({ tasks })} Mend the line that begins with "Row:".`,
  "no-brief-for-unknown-task": ({ task, tasks }) => `bionic: no brief was made for task ${task}, because the plan does not have it. ${tasksOfPlan({ tasks })} Name one of the plan's tasks.`,
  "no-start-under-name-of-several-tasks": ({ name, tasks }) => `bionic: the name ${name} fits more than one task: ${tasks.join(", ")}. Say in the brief which it is for, with a line "Row: " and the task's id.`,
  "no-start-under-name-of-another-task": ({ name, task, ofName }) => `bionic: the agent's name, ${name}, is of task ${ofName.join(", ")}, and its brief is for task ${task}. Start it under a name that ends with -${task}, or with the brief of the other task.`,
  "no-brief-under-name-not-of-its-task": ({ name, task, ofName }) =>
    `bionic: no brief was made for task ${task} under the name ${name}, which is of ${ofName.length === 0 ? "no task" : `task ${ofName.join(", ")}`}. Use a name that is ${task} or ends with -${task}; an agent that is started again for it has -r and a number after that.`,

  "no-start-without-its-brief": ({ task, named, why }) =>
    `bionic: no agent was started${task === "" ? "" : ` for task ${task}`}, because ${{
      "names-none": "the first line of the call names no brief",
      "not-made-by-bionic": `it names ${named}, a brief that bionic did not make`,
      "gone": `the brief it names, ${named}, is gone or cannot be read`,
    }[why]}. Have bionic make the task's brief and put the line it answers with first.`,
  "no-start-with-changed-brief": ({ named }) => `bionic: the brief ${named} was changed after bionic made it, so the agent would not be told what the plan says. Have bionic make it again and start the agent with that one.`,
  "no-start-with-brief-of-another": ({ named, madeFor, ofTask, name, task }) =>
    `bionic: the brief ${named} was made for the agent ${madeFor} and ${ofTask === "" ? "no task" : `task ${ofTask}`}, and this start is of ${name === "" ? "an agent with no name" : `the agent ${name}`}${task === "" ? "" : ` for task ${task}`}. Start it with its own brief, or under the name the brief was made for.`,
  "no-start-without-search-for-reuse": ({ task, stated }) =>
    `bionic: task ${task} builds something, and its brief ${stated === "" ? "does not say whether it stands already" : `says only "${stated}" of what stands already`}. Search first, and write in the task's section of the plan: Reuse: searched '<words>' in <paths> · reused <what>, or none fits: <why>. Then have the brief made again.`,

  "no-prototype-for-task": ({ task }) => `bionic: this prototype's brief names task ${task}. A prototype is thrown away, so no task is done by it. Take the line that begins with "Row:" out of the brief.`,
  "no-prototype-without-its-worktree": ({ given, name, madeFor, isWorktree }) =>
    `bionic: the prototype's brief gives ${given}, which is ${isWorktree ? `a worktree made for ${madeFor === "" ? "no agent" : madeFor}` : "no worktree"}. Make a worktree for ${name === "" ? "this agent, under a name of its own," : name} and name that one.`,
  "no-prototype-write-where-it-ships": ({ tracked, outside }) =>
    `bionic: a prototype writes only records and files of its own worktree. ${[
      ...(tracked.length === 0 ? [] : [`Of its brief's files git tracks ${tracked.join(", ")}.`]), ...(outside.length === 0 ? [] : [`In neither place: ${outside.join(", ")}.`]),
    ].join(" ")} Take them out of the brief's files.`,

  "no-brief-over-another-document": ({ path }) => `bionic: no brief was made, because ${path} stands already and was not made as this brief. It is kept as it is. Make the brief under the name its agent is to have.`,
  "no-brief-from-changed-section": ({ task }) =>
    `bionic: no brief was made, because the plan's section of task ${task} is not as it was approved. Put it back as it was and make the brief again; a change reaches the agent as a ruling once it works.`,
  "no-label-in-task-section": ({ task, labels }) => `bionic: no brief was made, because the plan's section of task ${task} types what bionic writes into the brief itself: ${labels.join(", ")}. Take each of these lines out of the section and make the brief again.`,
  "no-brief-naming-unknown-tool": ({ task, tools }) => `bionic: no brief was made, because the one for task ${task} would name what is no tool of bionic's: ${tools.join(", ")}. Mend the plan's section of the task and make the brief again.`,

  "no-turn-end-before-delivery": ({ artifact, because }) => `bionic: this agent's work is not done. ${owed(artifact)[because]} After this one time bionic lets the turn end.`,
  "no-turn-end-with-undeclared-files": ({ files }) =>
    `bionic: this agent's branch changes files its brief does not give it: ${files.join(", ")}. Undo those changes, or ask the orchestrator to give this agent the files. After this one time bionic lets the turn end.`,

  "no-stop-without-target": () => "bionic: nothing was stopped, because the call names nothing. Give the id or the name of the agent to stop.",
  "no-stop-of-unknown-target": ({ target }) => `bionic: ${target} was not stopped. It is no agent of this session and no shell command in the background. Look at the agent list for the right name; to stop an agent that is on no list, ask for its stop first.`,
  "no-stop-of-several-agents": ({ name, agents }) => `bionic: nothing was stopped, because more than one agent at work has the name ${name}: ${agents.join(", ")}. Stop the one you mean by its id.`,
  "no-stop-at-wrong-address": ({ target, name, addresses }) =>
    `bionic: ${target} was not stopped. ${addresses.length === 0 ? `No session of this project has an agent named ${name}` : `An agent of that name is at ${addresses.join(", ")}`}. Name the agent as the agent list has it.`,
  "no-stop-of-agent-without-id": ({ target }) => `bionic: ${target} was not stopped, because its id is not known, so nobody can see what it did and nothing shows that it is done. Ask for its stop first, and then stop it.`,
  "no-stop-without-use-of-its-request": ({ target, why }) => `bionic: ${target} was not stopped, because the use of the request for it could not be recorded: ${why}. Mend the cause, or ask for the stop again, and then stop it.`,

  "no-observation-without-id": ({ agent }) => `bionic: nothing can be said of ${agent}, because this session knows no id of such an agent. Name one that is on the agent list and has started.`,
  "no-unlisted-stop-of-listed-agent": ({ agent, sessions, ofThisSession }) =>
    `bionic: nothing was recorded, because ${agent} is on the agent list of ${ofThisSession ? "this session. Ask for its stop as that of a listed agent." : `session ${sessions.join(", ")}. Let that session stop it, or take it over first.`}`,
  "no-unlisted-stop-unseen": ({ agent }) => `bionic: nothing was recorded, because it cannot be seen whether ${agent} runs. Have the running agents listed and ask for the stop again at once.`,
  "no-unlisted-stop-of-absent-agent": ({ agent }) => `bionic: nothing was recorded, because no agent ${agent} runs. There is nothing to stop; look at the list of the running agents for the right name.`,
  "no-stop-confirmed-unseen": ({ agent }) => `bionic: ${agent} was not recorded as stopped, because no stop of it was reported and it cannot be seen whether it runs. Stop it if it runs; otherwise have the running agents listed, and then record it again.`,
  "no-stop-confirmed-while-running": ({ agent }) => `bionic: ${agent} was not recorded as stopped, because it still runs. Stop it, and then record it again.`,
  "no-stop-confirmed-with-its-process": ({ agent, process }) => `bionic: ${agent} was not recorded as stopped, because the process it waited for still runs: ${process}. End that process, and then record it again.`,

  "no-worktree-before-brief": ({ task, name }) => `bionic: no worktree was made, because there is no brief yet for task ${task} under the name ${name}. Make the brief first, and then the worktree.`,
  "no-worktree-for-integration": ({ task }) => `bionic: no worktree was made for task ${task}, which brings the work of others together. What it leaves is a record: write that from the main checkout.`,
  "no-worktree-from-unknown-commit": ({ base }) => `bionic: no worktree was made, because ${base} is no commit, branch or tag of this project. Name one that is.`,
  "no-worktree-on-unfit-branch-name": ({ branch }) => `bionic: no worktree was made, because git takes no branch named ${branch}. Use letters, digits, - and /.`,
  "no-worktree-on-existing-branch": ({ branch, head, subject }) => `bionic: no worktree was made, because the branch ${branch} stands already, at ${head} (${subject}). Its commits may be on no other branch. Use another name, or look at what the branch holds first.`,
  "no-worktree-without-room": ({ freeKb, neededKb }) => `bionic: no worktree was made, because the disk has ${freeKb} KB free and the largest worktree here takes ${neededKb} KB. Make room, or remove a worktree whose work has landed.`,
  "no-worktree-over-what-stands": ({ path }) => `bionic: no worktree was made, because something stands at ${path} already. Use another name, or remove the worktree that is there.`,

  "no-write-in-anothers-worktree": inAnothers,
  "no-command-in-anothers-worktree": inAnothers,
  "no-change-to-what-is-no-worktree": ({ given, found }) => `bionic: nothing was changed, because ${found === "nothing" ? `nothing stands at ${given}` : `${given} is no worktree of this project`}. Name a worktree from the list of this project's worktrees.`,
  "no-change-to-worktree-of-another-run": ({ worktree, madeFor, run }) => (madeFor === ""
    ? `bionic: nothing was changed, because bionic did not make the worktree ${worktree}, and so nothing says whose work is in it. For an agent of this run, make a new worktree. This one stays with whoever made it: when nobody needs it any more, \`${typedIn([["git", "worktree", "remove", worktree]])}\` removes it, and git itself refuses that while it holds uncommitted work.`
    : `bionic: nothing was changed, because the worktree ${worktree} was made for the run ${madeFor}, and this call belongs to the run ${run}. Make the call in the session that directs ${madeFor}.`),
  "no-removal-with-uncommitted-work": ({ worktree, changed }) => `bionic: the worktree ${worktree} was not removed, because these changes are in no commit: ${changed.join(", ")}. Commit what is to be kept and undo the rest, and then remove it.`,
  "no-removal-before-landing": ({ worktree, head, landed }) => `bionic: the worktree ${worktree} was not removed. Its head ${head} is not in what landed, ${landed}, so it holds commits made since. Land them too, or remove the worktree once they are kept elsewhere.`,
  "no-landing-with-state-folder": ({ branch, onto, path, commit }) =>
    `bionic: the branch ${branch} did not land on ${onto}, because it commits ${path}${commit === "" ? "" : ` (at ${commit})`}, which is in bionic's own folder of the project. Merged, it would stand in the place of that folder. Take it out of each commit of the branch and land it again.`,
};

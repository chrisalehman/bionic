// The table from a message's name to its wording. Each group of tools and each kind of event has one file of it under `tell/`, which
// declares its messages, each by its name and its facts, and words them: one without a wording fails the compiler there.
import type { Message } from "../core/rule.ts";
import * as afterFailedShellCommand from "./tell/after-failed-shell-command.ts";
import * as afterToolCall from "./tell/after-tool-call.ts";
import * as agentEnd from "./tell/agent-end.ts";
import * as agentStart from "./tell/agent-start.ts";
import * as agentStartReviewPages from "./tell/agent-start-review-pages.ts";
import * as agentStartTaskPages from "./tell/agent-start-task-pages.ts";
import * as agentTurnEnd from "./tell/agent-turn-end.ts";
import * as agentWork from "./tell/agent-work.ts";
import * as approval from "./tell/approval.ts";
import * as beforeAgentStart from "./tell/before-agent-start.ts";
import * as beforeBionicTool from "./tell/before-bionic-tool.ts";
import * as beforeFileWrite from "./tell/before-file-write.ts";
import * as beforeShellCommand from "./tell/before-shell-command.ts";
import * as beforeSkill from "./tell/before-skill.ts";
import * as beforeTaskStop from "./tell/before-task-stop.ts";
import * as commandPageExpanded from "./tell/command-page-expanded.ts";
import * as criterion from "./tell/criterion.ts";
import * as decision from "./tell/decision.ts";
import * as event from "./tell/event.ts";
import * as evidence from "./tell/evidence.ts";
import * as finding from "./tell/finding.ts";
import * as handoff from "./tell/handoff.ts";
import * as heavyCommandHold from "./tell/heavy-command-hold.ts";
import * as instruction from "./tell/instruction.ts";
import * as landing from "./tell/landing.ts";
import * as machine from "./tell/machine.ts";
import * as monitor from "./tell/monitor.ts";
import * as override from "./tell/override.ts";
import * as permissionRequest from "./tell/permission-request.ts";
import * as promptSubmitted from "./tell/prompt-submitted.ts";
import * as question from "./tell/question.ts";
import * as release from "./tell/release.ts";
import * as removal from "./tell/removal.ts";
import * as report from "./tell/report.ts";
import * as reportAccounts from "./tell/report-accounts.ts";
import * as review from "./tell/review.ts";
import * as runCourse from "./tell/run-course.ts";
import * as runEnd from "./tell/run-end.ts";
import * as session from "./tell/session.ts";
import * as sessionStartAgain from "./tell/session-start-again.ts";
import * as setup from "./tell/setup.ts";
import * as standing from "./tell/standing.ts";
import * as task from "./tell/task.ts";
import * as test from "./tell/test.ts";
import * as tool from "./tell/tool.ts";
import * as turnEnd from "./tell/turn-end.ts";
import * as worktree from "./tell/worktree.ts";
import { type Table, type Wording, wording } from "./wording.ts";

/** The facts of every message, by its name. */
export type FactsByMessage =
  & afterFailedShellCommand.Facts
  & afterToolCall.Facts
  & agentEnd.Facts
  & agentStart.Facts
  & agentStartReviewPages.Facts
  & agentStartTaskPages.Facts
  & agentTurnEnd.Facts
  & agentWork.Facts
  & approval.Facts
  & beforeAgentStart.Facts
  & beforeBionicTool.Facts
  & beforeFileWrite.Facts
  & beforeShellCommand.Facts
  & beforeSkill.Facts
  & beforeTaskStop.Facts
  & commandPageExpanded.Facts
  & criterion.Facts
  & decision.Facts
  & event.Facts
  & evidence.Facts
  & finding.Facts
  & handoff.Facts
  & heavyCommandHold.Facts
  & instruction.Facts
  & landing.Facts
  & machine.Facts
  & monitor.Facts
  & override.Facts
  & permissionRequest.Facts
  & promptSubmitted.Facts
  & question.Facts
  & release.Facts
  & removal.Facts
  & report.Facts
  & reportAccounts.Facts
  & review.Facts
  & runCourse.Facts
  & runEnd.Facts
  & session.Facts
  & sessionStartAgain.Facts
  & setup.Facts
  & standing.Facts
  & task.Facts
  & test.Facts
  & tool.Facts
  & turnEnd.Facts
  & worktree.Facts;
export type MessageName = keyof FactsByMessage;
export type DeclaredMessage = { [Name in MessageName]: Message<Name, FactsByMessage[Name]> }[MessageName];

const table: Table<FactsByMessage> = {
  ...afterFailedShellCommand.wordings,
  ...afterToolCall.wordings,
  ...agentEnd.wordings,
  ...agentStart.wordings,
  ...agentStartReviewPages.wordings,
  ...agentStartTaskPages.wordings,
  ...agentTurnEnd.wordings,
  ...agentWork.wordings,
  ...approval.wordings,
  ...beforeAgentStart.wordings,
  ...beforeBionicTool.wordings,
  ...beforeFileWrite.wordings,
  ...beforeShellCommand.wordings,
  ...beforeSkill.wordings,
  ...beforeTaskStop.wordings,
  ...commandPageExpanded.wordings,
  ...criterion.wordings,
  ...decision.wordings,
  ...event.wordings,
  ...evidence.wordings,
  ...finding.wordings,
  ...handoff.wordings,
  ...heavyCommandHold.wordings,
  ...instruction.wordings,
  ...landing.wordings,
  ...machine.wordings,
  ...monitor.wordings,
  ...override.wordings,
  ...permissionRequest.wordings,
  ...promptSubmitted.wordings,
  ...question.wordings,
  ...release.wordings,
  ...removal.wordings,
  ...report.wordings,
  ...reportAccounts.wordings,
  ...review.wordings,
  ...runCourse.wordings,
  ...runEnd.wordings,
  ...session.wordings,
  ...sessionStartAgain.wordings,
  ...setup.wordings,
  ...standing.wordings,
  ...task.wordings,
  ...test.wordings,
  ...tool.wordings,
  ...turnEnd.wordings,
  ...worktree.wordings,
};

/**
 * The words of a message. A function of the domain may return a message of any name, since the domain knows no wording. Here, and
 * nowhere before, one that no group declares with those facts fails the compiler.
 */
export const wordingOfMessage = <Name extends MessageName>({ message, facts }: Message<Name, FactsByMessage[Name]>): Wording => wording(table[message](facts));

// The handler of each tool, joined from the files of the groups. A tool of the table without one fails the compiler here.
import { agentEnd } from "./agent-end.ts";
import { agentWork } from "./agent-work.ts";
import { approval } from "./approval.ts";
import { criterion } from "./criterion.ts";
import { decision } from "./decision.ts";
import { evidence } from "./evidence.ts";
import { finding } from "./finding.ts";
import { handoff } from "./handoff.ts";
import { instruction } from "./instruction.ts";
import { landing } from "./landing.ts";
import { machine } from "./machine.ts";
import { override } from "./override.ts";
import { question } from "./question.ts";
import { release } from "./release.ts";
import { removal } from "./removal.ts";
import { report } from "./report.ts";
import { reportAccounts } from "./report-accounts.ts";
import { review } from "./review.ts";
import { runCourse } from "./run-course.ts";
import { runEnd } from "./run-end.ts";
import { session } from "./session.ts";
import { setup } from "./setup.ts";
import { standing } from "./standing.ts";
import { task } from "./task.ts";
import { test } from "./test.ts";
import { worktree } from "./worktree.ts";
import type { Handlers } from "./handler.ts";

export const HANDLERS: Handlers = {
  ...session,
  ...machine,
  ...runCourse,
  ...runEnd,
  ...approval,
  ...override,
  ...decision,
  ...question,
  ...instruction,
  ...standing,
  ...task,
  ...worktree,
  ...landing,
  ...agentWork,
  ...agentEnd,
  ...test,
  ...evidence,
  ...criterion,
  ...review,
  ...finding,
  ...report,
  ...reportAccounts,
  ...handoff,
  ...release,
  ...setup,
  ...removal,
};

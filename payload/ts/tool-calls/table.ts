// The table of tools: what Claude is offered, the reading of a call and who may make it all come from it, so no call is accepted that
// it does not show and nothing is offered that it refuses. A tool is named by its group and its job.
import type { Result } from "../core/result.ts";
import type { Json } from "../core/text/json.ts";
import type { HandoffHeading } from "../domain/close-out/types.ts";
import type { EvidenceName } from "../domain/evidence/types.ts";
import { ROLE_NAMES } from "../domain/agents/roles.ts";
import { ALLOWANCES, GROWTH_LIMITS } from "../formats/documents/head.ts";
import { RIGORS } from "../formats/documents/settings.ts";
import { REVIEW_QUESTIONS } from "../formats/documents/tasks-table.ts";
import { decision, task } from "../formats/parts.ts";
import { type RunEntry, runRecord } from "../formats/records/run-record.ts";
import { absolutePath, flag, id, listOf, members, oneOf, type Shape, timestamp, variants, wholeNumber, wordedText } from "../formats/shape.ts";
import { MAY_CALL } from "../messages/rules/permissions.ts";
import { type Arguments, argumentsSchema, criterionTest, decisionAnswer, findingName, formsText, type GivenIn, mark, maybe, nameForGit, needed, numberFromOne, percentage, readArguments, regressionWords, requirement, spanOfTime, step, type Unread, webAddress, YES_OR_NO } from "./arguments.ts";
import { atOnce, canDirect, directs, gives, type Line, onlyWith, type ProjectCommand, reads, unlessWith, writes } from "./line.ts";

// ---- arguments that more than one tool takes

const run = maybe(wordedText, "The run, by its name. Left out, it is the run of this session.");
const why = needed(wordedText, "The reason, which is recorded.");
const dryRun = maybe(mark, "Only say what would be done, and do nothing.");
const byPrincipal = maybe(mark, "The principal decided this, and it is recorded under their name.");
const taskIs = "The task, by its id in the plan, such as T7.";
const ofTask = needed(task, taskIs);
const ofAgent = needed(wordedText, "The agent, by the name it was started with.");
const maybeAgent = maybe(wordedText, "The agent it is for, by the name that agent is started with.");
const ofDecision = needed(decision, "The decision, by its number, such as D7.");
const criterion = needed(wordedText, "The criterion, by its id in the requirements, such as AC-1.2.");
const ofFinding = needed(findingName, "The finding of a review.");
const reviewFile = needed(wordedText, "The file, by its path from the folder of documents.");
const commit = maybe(nameForGit, "The commit. Left out, it is the newest of the working branch.");
const instruction = needed(id("instruction"), "The instruction, by its number, such as I3.");
const to = needed(wholeNumber, "Its new value.");
const adds = needed(wholeNumber, "The minutes it adds to the run.");
const kept = "Why the cleaner design that the objection names does not fit. What was decided then stands over the objection.";
/** What is said with any decision the orchestrator makes alone. A fresh agent reads it against the cleanest design. */
const ownDecision = {
  cause: needed(wordedText, "The cause behind it."),
  belongs: needed(wordedText, "Where in the design the change belongs."),
  adds,
  keepDesign: maybe(wordedText, kept),
} as const;

/** The kinds of entry a run's record holds, as its format has them. */
function entryKinds(): Shape<RunEntry["entry"]["kind"]> {
  const entry = runRecord.shape.is === "members" ? runRecord.shape.members["entry"] : undefined;
  if (entry?.is !== "variants") throw new Error("the run's record has no kinds of entry");
  return { is: "word", words: Object.keys(entry.variants) };
}
const evidenceKind: Shape<EvidenceName | "walk" | "review"> = oneOf("task", "landing-check", "full-test-run", "timed-test-run", "criterion", "release-check", "earlier-failure", "walk", "review");
const heading: Shape<HandoffHeading> = oneOf("summary", "goal", "state", "findings", "decisions", "ruled-out", "open", "suggested-skills", "next", "resume");

const home = "Where it lives on: in a task of the plan, in a requirement, in a file it is carried to, or in the project's own file of instructions.";
const ref = "The task or the requirement by its id, such as T7 or REQ-2, or the file by its path.";
const worktreePath = needed(wordedText, "The worktree, by its path.");
const shows = "What it is evidence of.";
const evidenceFiles = "The files that show it, by their paths from the folder of documents.";
const reviewKind = "What the review asks: whether the evidence holds, what breaks the work, or whether its structure is sound.";
const resolution = "What becomes of it: it is fixed in this run, or the release goes out with it.";
const sentence = "The sentence the release names it by.";
const tasks = maybe(mark, "Each task on a line of its own.");
const version = "The version, as the plan names it.";
const part = "Which part.";
const item = "The item, by the name the list gives it.";

// ---- what a task comes from

const ofFixes = { fixes: needed(listOf(findingName), "The findings it fixes.") };
const ofOwn = { own: needed(mark, "The orchestrator decided on it alone.") };
const ofRegression = { regression: needed(wordedText, "The test that failed in the full test run and that it mends.") };
/** A task past the third that fixes the same file says what changes in the approach. */
const changedApproach = { newApproach: needed(wordedText, "What changes in the approach, for one more fix of a file that was fixed three times."), cause: ownDecision.cause, belongs: ownDecision.belongs, keepDesign: ownDecision.keepDesign } as const;

// ---- a decision put to the principal

/** What an answer does beside being recorded, by the answer it follows from. */
const grantsOf = <T>(answer: Shape<T>) => maybe(listOf(variants("what", {
  "approval": { answer, approval: wordedText, words: wordedText },
  "allowance": { answer, allowance: oneOf(...ALLOWANCES), to: wholeNumber },
  "plan": { answer },
  "release-over-finding": { answer },
  "finding": { answer, finding: findingName, resolution: oneOf("fix", "defer") },
})), "What an answer permits or changes as soon as it is given.");
const decisionPut = {
  decision: needed(decision, "The decision, by its number, or `next` for a new one."),
  title: needed(wordedText, "What is decided, in one line."),
  holds: needed(listOf(wordedText), "The tasks and steps that wait for it, or `none`."),
  undoing: needed(oneOf("easy", "costly", "never"), "What undoing it would take."),
  undoingWhy: needed(wordedText, "Why undoing it would take that."),
  principle: maybe(wordedText, "The principle that decides. It may be left out only where undoing is easy."),
  facts: needed(listOf(wordedText), "The facts it rests on, one line each, or `none`."),
  why: needed(wordedText, "Why the recommended answer is the best, in one line."),
  changed: maybe(wordedText, "What has changed since it was put before."),
} as const;
const answer = "The answer recommended: the number of an option, or yes or no.";

// ---- the tools

/** The groups, and what the tools of each are for. */
export const GROUPS = {
  session: "One conversation with Claude: whether bionic acts in it, and what is left to do in it.",
  machine: "How much of this computer bionic may keep busy.",
  run: "One pass of the process over one plan, from its beginning to its close-out.",
  approval: "What the principal approves before the run goes on.",
  override: "The principal's yes to one action that a rule refused.",
  decision: "The numbered decisions the principal is asked to rule on.",
  question: "What waits for an answer of the principal's.",
  instruction: "What the principal or the orchestrator tells every agent of the run.",
  standing: "What the principal rules or permits in advance, until it is withdrawn.",
  task: "The pieces of work of the plan.",
  worktree: "The second checkouts of the repository, one for each task that changes files.",
  landing: "A task's work joining the working branch, with its check.",
  agent: "The agents that work on the tasks, from before their start to their stop.",
  test: "The run of the project's whole test command.",
  evidence: "What shows that the work was done.",
  criterion: "The acceptance criteria of the requirements.",
  review: "The readings of the work that look for faults.",
  finding: "The faults the reviews reported, and what becomes of each.",
  report: "Where the run stands, and what it took.",
  handoff: "The page another session goes on from.",
  release: "What is released, and what is said of it.",
  setup: "bionic on this machine: putting it on, looking after it and taking it off.",
} as const;
export type Group = keyof typeof GROUPS;

export const TABLE = {
  session_activate: writes("anyone", "Makes bionic's rules apply in this session, for one project.", { root: maybe(absolutePath, "The project's folder. Left out, it is the one of this session.") }),
  session_cleanup: writes("anyone", "Removes what sessions that are no longer alive left behind.", { dryRun }),
  session_pending: atOnce(reads("Says what this session has to do next, if anything.", {})),
  session_notice: reads("Says in full what the last notice at the end of a turn was about.", {}),
  session_acknowledge: writes("orchestrator", "Records that a pending action was seen and that nothing is done for it.", {
    action: needed(wordedText, "The pending action, by the name `session pending` gives it."),
    subjects: maybe(listOf(wordedText), "What it is about, where it is about something."),
    task: maybe(task, "The task that answers it, by its id in the plan. Only an objection to a change that landed is given to one."),
    why,
  }),
  session_list: reads("Lists the sessions that worked on a run.", { run }),

  machine_share: writes("orchestrator", "Says or sets how much of the machine bionic keeps busy. With no argument it only says it.", {
    share: maybe(percentage, "The part of the machine bionic may use, in percent."),
    reserve: maybe(wholeNumber, "How many processor cores are left to the person at the machine."),
  }),
  machine_probe: reads("Says what the machine has free at this moment.", {}),

  run_bind: directs("main-thread", ["orchestrator-named"], "Begins a run, or takes up an open one, in this session.", {
    plan: needed(wordedText, "The plan, by its path."),
    beginAgain: maybe(mark, "Begin it here although bionic 2.x left a run of this plan open."),
  }),
  run_resume: directs("main-thread", ["orchestrator-named"], "Goes on in this session with the run that a handoff page describes.", { handoff: needed(wordedText, "The handoff page, by its path.") }),
  run_advance: writes("orchestrator", "Takes the run to a step, where everything the step needs is there.", {
    steps: needed(listOf(step), "The step, by its number. More than one is taken only together with dryRun."),
    dryRun,
  }),
  run_set: directs("orchestrator", ["setting-chosen", "setting-withdrawn"], "Records what the principal chose for one setting of the run, or takes the choice back.",
    { setting: needed(oneOf("regression"), "The setting."), value: needed(regressionWords, "The value chosen.") },
    { setting: needed(oneOf("rigor"), "The setting."), value: needed(oneOf(...RIGORS), "The value chosen.") },
    { setting: needed(oneOf("design-interview"), "The setting."), value: needed(oneOf("true", "false"), "The value chosen.") },
    { setting: needed(oneOf("design"), "The setting."), value: needed(oneOf("required", "waived"), "The value chosen.") },
    { setting: needed(oneOf("regression", "rigor", "design-interview", "design"), "The setting."), undo: needed(mark, "Take the principal's choice back.") },
  ),
  run_halt: directs("orchestrator", ["halt-given"], "Records the principal's direction that no task and no test run starts.", { text: needed(wordedText, "The principal's words.") }),
  run_continue: directs("orchestrator", ["halt-ended"], "Ends the halt: tasks and test runs start again.", {}),
  "run_declare-manual": writes("orchestrator", "Records something that was done outside bionic's tools.", { text: needed(wordedText, "What was done."), why }),
  run_end: writes("orchestrator", "Ends the run before it is finished. `run reopen` undoes it.", {}),
  run_reopen: writes("orchestrator", "Opens this session's ended run again, as it was.", {}),
  "run_close-out": writes("orchestrator", "Closes the finished run out: the merge, the delivery and the archive.",
    { dryRun },
    {
      deployed: needed(wordedText, "What was deployed, and where."),
      verified: needed(wordedText, "How it was seen to work there."),
      monitored: needed(wordedText, "How it is watched from now on."),
      dryRun,
    },
  ),
  run_promote: writes("orchestrator-or-any-agent", "Puts a document of the run into the project's lasting documents.", {
    as: needed(oneOf("adr", "design", "requirement"), "What the document is to be: a record of a decision, a design or a requirement."),
    path: needed(wordedText, "The document, by its path."),
  }),
  run_show: reads("Shows a run: its step, its halt, its settings, its release and its last handoff page.", { run, setting: maybe(wordedText, "Show this setting alone.") }),
  run_log: reads("Shows the entries of a run's record.", {
    run,
    last: maybe(numberFromOne, "So many of the newest entries."),
    kinds: maybe(listOf(entryKinds()), "Only entries of these kinds."),
    lines: maybe(members({ first: numberFromOne, last: numberFromOne }), "Only the entries on these lines of the record, the first and the last among them."),
  }),

  approval_request: writes("orchestrator", "Checks what an approval needs, and puts it to the principal.",
    { name: needed(oneOf("step0", "step1", "step2", "plan"), "What is to be approved.") },
    { name: needed(oneOf("step2"), "What is to be approved."), whole: needed(mark, "Have the whole design read by a fresh agent, and not only what changed.") },
    { name: needed(oneOf("step2"), "What is to be approved."), keepDesign: needed(wordedText, kept) },
    { name: needed(oneOf("plan"), "What is to be approved."), amend: needed(mark, "It is a change to a plan already approved."), why },
  ),
  approval_record: directs("orchestrator", ["approval-given", "approval-withdrawn"], "Records an approval the principal gave, or takes it back.", {
    name: needed(wordedText, "What is approved: a step's document, `plan`, or a name the plan's tasks wait for."),
    undo: maybe(mark, "Take the approval back."),
  }),
  approval_raise: directs("orchestrator", ["allowance-raised"], "Raises a limit of the plan that only the principal can raise.",
    { allowance: needed(oneOf(...GROWTH_LIMITS, "review-passes", "live-spend"), "The limit."), to, adds },
    { allowance: needed(oneOf("live-spend", "landing-size"), "The limit."), to },
  ),
  approval_show: reads("Shows an approval, and the facts it is asked on.", { run, name: needed(wordedText, "What is approved, such as step2 or plan.") }),

  override_request: directs("orchestrator", ["override-given"], "Asks the principal to let one refused action go on, once.", { key: needed(wordedText, "The key, as the refusal gave it.") }),

  decision_list: reads("Lists the numbered decisions.",
    { run, open: maybe(mark, "Only those that are not ruled yet.") },
    { allRuns: needed(mark, "Those of every run of the project.") },
  ),
  decision_show: reads("Shows one decision: what was asked, the options and the ruling.", { run, decision: ofDecision }),
  decision_put: writes("orchestrator", "Puts a decision to the principal, in the one form every decision has.",
    {
      ...decisionPut,
      measures: needed(listOf(wordedText), "What the options are compared by."),
      options: needed(listOf(members({ text: wordedText, patch: flag, values: listOf(wordedText) })), "The options in order: what each is, whether it only patches the fault, and its value for each measure."),
      recommends: needed(numberFromOne, answer),
      grants: grantsOf(numberFromOne),
    },
    {
      ...decisionPut,
      yes: needed(wordedText, "What a yes does."),
      no: needed(wordedText, "What a no leaves as it is."),
      recommends: needed(oneOf(...YES_OR_NO), answer),
      grants: grantsOf(oneOf("yes")),
    },
    { decision: ofDecision, again: needed(mark, "Put it again as it was put before.") },
  ),
  decision_rule: unlessWith(directs("orchestrator", ["decision-ruled", "approval-given", "allowance-raised", "waiver-given", "cause-resolved"], "Records the ruling on a decision.",
    { decision: ofDecision, option: needed(numberFromOne, "The principal chose this option, by its number.") },
    { decision: ofDecision, yes: needed(mark, "The principal said yes.") },
    { decision: ofDecision, no: needed(mark, "The principal said no.") },
    { decision: ofDecision, reframe: needed(wordedText, "The principal wants it put differently: what they said of it.") },
    { decision: ofDecision, own: needed(wordedText, "The orchestrator rules alone, by this rule."), ...ownDecision },
    { each: needed(listOf(members({ decision, round: numberFromOne, answer: decisionAnswer })), "The principal's answers to several decisions at once: for each, its number, how often it had been put, and the option's number, or yes or no.") },
  ), "own"),

  question_list: reads("Lists what waits for an answer of the principal's.", { run, holding: maybe(mark, "Only what the run cannot go on without.") }),
  question_close: directs("orchestrator", ["open-question-closed"], "Closes a question that no longer needs an answer.", { question: needed(wordedText, "The question, by the name the list gives it."), why }),

  instruction_add: onlyWith(directs("orchestrator", ["instruction-given"], "Gives every agent of the run an instruction, until it is withdrawn or settled.", { text: needed(wordedText, "The instruction."), byPrincipal }), "byPrincipal"),
  instruction_withdraw: onlyWith(directs("orchestrator", ["instruction-ended"], "Withdraws an instruction.", { instruction, byPrincipal }), "byPrincipal"),
  instruction_settle: onlyWith(directs("orchestrator", ["instruction-ended"], "Says where an instruction lives on after the run, which settles it.",
    { instruction, home: needed(oneOf("task"), home), ref: needed(task, ref), byPrincipal },
    { instruction, home: needed(oneOf("requirement"), home), ref: needed(requirement, ref), byPrincipal },
    { instruction, home: needed(oneOf("carried"), home), ref: needed(wordedText, ref), byPrincipal },
    { instruction, home: needed(oneOf("file"), home), byPrincipal },
  ), "byPrincipal"),
  instruction_list: reads("Lists the instructions of a run.",
    { run },
    { run, unsettled: needed(mark, "Only those with no home yet.") },
    { run, all: needed(mark, "Those withdrawn or settled too.") },
  ),

  standing_list: reads("Lists what the principal has ruled, permitted or approved in advance.", { run }),
  standing_rule: directs("orchestrator", ["standing-ruling-given"], "Records a ruling of the principal's on something no decision asks yet.", { text: needed(wordedText, "The principal's words.") }),
  standing_permit: directs("orchestrator", ["standing-permission-given"], "Records that the principal permits one action on one thing in advance.", {
    text: needed(wordedText, "The principal's words."),
    action: needed(wordedText, "The action, by its name in the list of actions that ask the principal."),
    on: needed(wordedText, "The one thing it may be done to."),
  }),
  "standing_approve-early": writes("orchestrator", "Asks the principal to approve something before its step is reached.", { names: needed(listOf(wordedText), "What is to be approved, by the name a task of the plan waits for it by, such as deploy-db.") }),
  standing_withdraw: directs("orchestrator", ["standing-ruling-withdrawn", "standing-permission-withdrawn", "approval-withdrawn"], "Withdraws something the principal gave in advance.", { number: needed(numberFromOne, "Its number in the list.") }),

  task_start: writes("orchestrator", "Starts a task: its brief, its worktree, and the call that starts its agent.", {
    task: ofTask,
    agent: maybe(wordedText, "The name its agent is to have."),
    role: maybe(oneOf(...ROLE_NAMES), "The role of its agent, by the name of its page, such as implementor. Left out, it follows from the plan."),
  }),
  task_add: writes("orchestrator", "Registers a task that an edit of the plan has added.",
    { task: ofTask },
    { task: ofTask, ...ofFixes },
    { task: ofTask, ...ofOwn },
    { task: ofTask, ...ofRegression },
    { task: ofTask, ...ofFixes, ...changedApproach },
    { task: ofTask, ...ofOwn, ...changedApproach },
    { task: ofTask, ...ofRegression, ...changedApproach },
    { fromReview: needed(wordedText, "Register one task for each cause this review found that is to be fixed: the review's file.") },
  ),
  task_drop: directs("orchestrator", ["task-dropped"], "Records that a task's work is no longer needed.", { task: ofTask, why }),
  task_brief: writes("orchestrator-or-any-agent", "Writes the brief of a task for its agent.", { task: ofTask, agent: maybeAgent }),
  task_show: gives(reads("Shows one task: its line in the plan, its state, and what it waits for.", { run, task: ofTask }), "task-test-run", "landing-check"),
  task_list: reads("Lists the tasks of a run, each with its state.", { run, landed: maybe(mark, "Only those that have landed."), ordered: maybe(mark, "In the order they can be done in.") }),

  worktree_create: writes("orchestrator", "Makes a worktree with a branch of its own.", {
    base: needed(nameForGit, "The commit it starts from."),
    branch: needed(nameForGit, "The name of its branch."),
    parent: maybe(wordedText, "The folder to put it in. Left out, it is the one bionic keeps worktrees in."),
    agent: maybeAgent,
  }),
  worktree_assign: writes("orchestrator", "Gives a worktree to an agent.", { path: worktreePath, agent: ofAgent }),
  worktree_remove: writes("orchestrator", "Removes a worktree and keeps its branch.", { path: worktreePath }),

  landing_submit: writes("orchestrator-or-any-agent", "Says that a task is ready to land, puts it into the landing queue and prepares the merged tree its landing check runs on.", {
    task: maybe(task, "The task, by its id in the plan. Left out, it is the one of the worktree the call is made in."),
  }),
  landing_withdraw: directs("orchestrator", ["landing-returned"], "Takes a task out of the landing queue. It does not land.", { task: ofTask }),
  landing_manual: onlyWith(directs("orchestrator", ["manual-action"], "Lands a worktree's work by hand, without the landing queue.",
    { path: worktreePath, why, byPrincipal },
    {
      path: worktreePath, why, byPrincipal,
      tests: needed(listOf(wordedText), "The test files that were run."),
      greenAt: needed(nameForGit, "The commit they passed at."),
      log: needed(wordedText, "The file with what they printed, by its path."),
    },
  ), "byPrincipal"),
  "landing_set-check": directs("orchestrator", ["setting-chosen"], "Sets the commit whose checks judge every landing and the release from now on.", { commit }),

  "agent_check-readiness": writes("anyone", "Looks whether the machine is ready for an agent to be started, and records what it found.", { dryRun }),
  agent_adopt: writes("anyone", "Takes over the agents that an earlier session of this project left.", { dryRun, why: maybe(wordedText, "The reason, which is recorded.") }),
  agent_extend: writes("orchestrator", "Gives an agent more time, or opens its closed entry again.", {
    agent: ofAgent, why,
    to: maybe(spanOfTime, "The time expected from now on. Left out, the time it had begins again."),
  }),
  "agent_add-files": writes("orchestrator-or-own-agent", "Lets an agent write more files than its brief names.", { agent: ofAgent, files: needed(listOf(wordedText), "The files, by their paths in the repository."), why }),
  agent_rule: onlyWith(directs("orchestrator", ["instruction-given"], "Records a ruling for an agent at work, which it is told with its next tool call.", { agent: ofAgent, text: needed(wordedText, "The ruling."), ...ownDecision, byPrincipal }), "byPrincipal"),
  agent_rulings: reads("Lists the rulings for an agent, and which of them it has been told.", { run, agent: ofAgent }),
  "agent_check-delivery": reads("Says whether an agent has delivered what its brief asks.", { run, agent: maybe(wordedText, "The agent, by the name it was started with. Left out, it is every one.") }),
  agent_close: writes("orchestrator", "Closes the entries of agents that are done.", { agents: needed(listOf(wordedText), "The agents, by the names they were started with."), why: maybe(wordedText, "The reason, which is recorded.") }),
  agent_observe: reads("Says what an agent shows of its work, before anyone stops it.", {
    run, agent: ofAgent,
    deliverables: maybe(listOf(wordedText), "The files it is to deliver, by their paths."),
    progress: maybe(wordedText, "The file it writes its progress to, by its path."),
    claims: maybe(wordedText, "Words of the command it says it is running."),
  }),
  "agent_request-stop": writes("orchestrator", "Records a request that an agent stop its work.", { agent: ofAgent }),
  "agent_confirm-stopped": writes("orchestrator", "Records that an agent has stopped.", { agent: ofAgent }),
  "agent_stop-unlisted": writes("orchestrator", "Allows the stop of an agent that is on no list.", { agent: ofAgent, why }),
  "agent_stand-down": reads("Says which agents are done and can be stopped, and which are to be left alone.", { run }),

  "test_regression-status": gives(reads("Says whether the full test run is due, on which commit, and how the last one ended.", { run }), "full-test-run"),
  "test_measure-again": writes("orchestrator", "Has the time limits that were missed measured once more: it says the command to run, and reads what that showed.", {}),

  evidence_add: writes("orchestrator", "Records what shows that work was done.",
    { kind: needed(oneOf("full-test-run"), shows), evidence: needed(listOf(wordedText), evidenceFiles) },
    { kind: needed(oneOf("task"), shows), evidence: needed(listOf(wordedText), evidenceFiles) },
    { kind: needed(oneOf("walk"), shows), evidence: needed(listOf(wordedText), evidenceFiles), environments: maybe(listOf(wordedText), "Where the walk was made, by the names the plan gives them.") },
  ),
  "evidence_add-inherited": writes("orchestrator", "Records that a test failed before the run began, from a run of that test at the commit the plan starts from.", { test: needed(wordedText, "The test file, as the full test run names it.") }),
  evidence_check: reads("Says whether a file of evidence has the form that is asked of it.", { record: reviewFile, kind: maybe(oneOf(...REVIEW_QUESTIONS), "The review it is. Left out, the file says it.") }),
  evidence_list: reads("Lists the evidence of a run.", { run, commit, kind: maybe(evidenceKind, shows), task: maybe(task, taskIs) }),

  criterion_prove: writes("orchestrator", "Records that a criterion is met, from one file.", { criterion, record: reviewFile }),
  "criterion_set-test": directs("orchestrator", ["criterion-test-changed"], "Corrects which test shows that a criterion is met.", { criterion, test: needed(criterionTest, "The test that shows it."), why }),
  criterion_waive: directs("orchestrator", ["waiver-given"], "Records that the principal lets a criterion go unmet.", { criterion, why }),
  criterion_show: reads("Shows one criterion, and what shows that it is met.", { run, criterion }),

  review_add: writes("orchestrator", "Records a review.", { record: reviewFile, kind: needed(oneOf(...REVIEW_QUESTIONS), reviewKind), reviewer: needed(wordedText, "The agent that made it, by the name it was started with.") }),
  review_waive: directs("orchestrator", ["waiver-given"], "Records that the principal lets a review go.", { kind: needed(oneOf(...REVIEW_QUESTIONS, "all"), reviewKind), why }),
  review_diagnose: writes("orchestrator", "Records why a review failed again, before the next fix is begun.", {
    kind: needed(oneOf(...REVIEW_QUESTIONS), reviewKind),
    text: needed(wordedText, "What the next fix changes."),
    missed: needed(wordedText, "Why the last fix missed the cause."),
    ...ownDecision,
  }),
  review_list: reads("Lists the reviews of a run.", { run, commit: maybe(nameForGit, "Only those made at this commit.") }),

  finding_resolve: onlyWith(directs("orchestrator", ["cause-resolved"], "Records what becomes of a finding.",
    { finding: ofFinding, resolution: needed(oneOf("fix"), resolution), why, byPrincipal },
    { finding: ofFinding, resolution: needed(oneOf("defer"), resolution), why, sentence: maybe(wordedText, sentence), byPrincipal },
  ), "byPrincipal"),
  finding_link: writes("orchestrator", "Records which task a finding ends with.",
    { finding: ofFinding, fixedBy: needed(task, "The task that fixed it.") },
    { finding: ofFinding, carriedBy: needed(task, "The task whose landing will end it.") },
  ),
  finding_sentence: writes("orchestrator", "Sets how the release names a finding that is not fixed.", { finding: ofFinding, sentence: needed(wordedText, sentence) }),
  finding_list: reads("Lists the findings of a run's reviews.", { run, resolution: maybe(oneOf("fix", "defer", "fixed", "carried", "stated"), "Only those with this resolution.") }),

  report_status: atOnce(reads("Says where a run stands.", { run, line: maybe(mark, "In one line.") })),
  report_time: reads("Says what the run's time was spent on.", { run }),
  report_landings: reads("Reports the landings of a run.",
    { run, tasks },
    { run, tasks, manualActions: needed(mark, "What was done outside bionic's tools too."), since: maybe(timestamp, "From this moment on."), until: maybe(timestamp, "Up to this moment.") },
  ),
  report_scorecard: reads("Sets what the run came to beside what its plan foretold.", { run }),

  handoff_write: writes("orchestrator", "Writes the page another session goes on from.", {
    purpose: maybe(wordedText, "What the next session is for."),
    sections: needed(listOf(members({ heading, text: wordedText })), "What only this session knows, section by section."),
  }),

  release_propose: writes("orchestrator-or-any-agent", "Puts the release to the principal, with its facts.", {
    dryRun,
    against: maybe(listOf(wordedText), "What the orchestrator recommends against, by the key the page gives it."),
  }),
  release_publish: writes("orchestrator", "Pushes the approved release and opens its pull request, or records one that was opened by hand.",
    { version: needed(wordedText, version) },
    { version: maybe(wordedText, version), pullRequest: needed(webAddress, "The address of a pull request that was opened by hand. Nothing is pushed.") },
  ),
  release_correct: directs("orchestrator", [], "Keeps the release's approval over a change of its words.", {}),
  release_check: writes("orchestrator", "Reads the release check that was run on the newest commit, and records it.", {}),
  "release_write-part": writes("orchestrator-or-own-agent", "Writes one part of the release's entry in the project's list of changes.", { task: ofTask, part: needed(oneOf("reviews", "known-limits"), part) }),
  release_show: gives(reads("Shows one part of what is said of a release.",
    { run, part: needed(oneOf("landing-numbers"), part), commit, at: maybe(timestamp, "The moment the numbers are for. Left out, it is now.") },
    { run, part: needed(oneOf("pull-request-facts"), part) },
    { run, part: needed(oneOf("release-check"), part) },
  ), "release-check"),

  setup_run: onlyWith(directs("anyone", [], "Puts on this machine what bionic needs. With no argument it only lists what it would do.",
    {},
    { item: needed(wordedText, item), word: maybe(wordedText, "The word the test notification carried, for the item that sets notifications up.") },
    { all: needed(mark, "Every item, asked about once.") },
  ), "item", "all"),
  setup_list: reads("Lists the items of setup.", {}),
  setup_doctor: reads("Reports whether everything bionic needs is there and works.", { updates: maybe(mark, "Look for newer versions too.") }),
  setup_version: reads("Says which version of bionic runs in this session, and the folder it runs from.", {}),
  setup_dependency: onlyWith(directs("anyone", [], "Says whether a program bionic needs is there, or gives the command that installs it.", { name: needed(wordedText, "The program, by its name."), install: maybe(mark, "Give the command that installs it, where it is not there.") }), "install"),
  setup_remove: unlessWith(directs("anyone", [], "Takes off this machine what bionic put there.",
    { dryRun: needed(mark, "Only list what there is to remove.") },
    { item: needed(wordedText, item) },
    { all: needed(mark, "Every item, asked about once.") },
  ), "dryRun"),
} as const satisfies { readonly [name: `${Group}_${string}`]: Line };

// ---- what follows from the table

export type ToolName = keyof typeof TABLE;
/** What the handler of a tool is given. */
export type GivenTo = { readonly [Name in ToolName]: GivenIn<(typeof TABLE)[Name]["forms"]> };
export const isToolName = (name: string): name is ToolName => Object.hasOwn(TABLE, name);
export const TOOL_NAMES: readonly ToolName[] = Object.keys(TABLE).filter(isToolName);

const isGroup = (word: string): word is Group => Object.hasOwn(GROUPS, word);
/** A tool as people and pages name it: its group and its job. */
export function nameOf(name: ToolName): { readonly group: Group; readonly job: string } {
  const end = name.indexOf("_");
  const group = name.slice(0, end);
  if (!isGroup(group)) throw new Error(`${name} begins with no group`);
  return { group, job: name.slice(end + 1) };
}
/** A tool as a page or a job names it: its group and its job, with a blank between. */
export function spoken(name: ToolName): string {
  const { group, job } = nameOf(name);
  return `${group} ${job}`;
}

/** The reading of a call by the forms of its own tool, so that what its handler is given is what its line says. */
export function readCall<Name extends ToolName>(name: Name, given: Arguments): Result<GivenTo[Name], Unread>;
export function readCall(name: ToolName, given: Arguments): Result<Arguments, Unread> {
  return readArguments(TABLE[name].forms, given);
}

export const COMMAND_NAMES: Readonly<Record<ProjectCommand, string>> = {
  "task-test-run": "the task's own test run", "landing-check": "the landing check", "full-test-run": "the full test run", "release-check": "the release check",
};
/** What Claude reads to choose the tool: what it does, and then what its line says of it. */
function descriptionOf(line: Line): string {
  const { says, forms, mayCall, onlyReads, gives: commands } = line;
  return [
    says,
    ...(forms.length > 1 ? [`It is called in one of these ways, where what stands in brackets may be left out: ${formsText(forms)}.`] : []),
    ...(commands.length > 0 ? [`It gives the exact command for ${commands.map((command) => COMMAND_NAMES[command]).join(" and ")}.`] : []),
    ...(onlyReads ? ["It changes nothing."] : []),
    ...(mayCall === "anyone" ? [] : [`Only ${MAY_CALL[mayCall]} may call it.`]),
    ...(canDirect(line) ? ["What it records can stand under the principal's name, and then they are asked first."] : []),
  ].join(" ");
}

interface OfferedTool {
  readonly name: ToolName;
  readonly description: string;
  readonly offered: "at-once" | "on-demand";
  /** A JSON Schema of an object. */
  readonly arguments: Readonly<Record<string, Json>>;
}
/** The tools as the core offers them to Claude. */
export const OFFERED: readonly OfferedTool[] = TOOL_NAMES.map((name) => {
  const line: Line = TABLE[name];
  return { name, description: descriptionOf(line), offered: line.atOnce ? "at-once" : "on-demand", arguments: argumentsSchema(line.forms) };
});

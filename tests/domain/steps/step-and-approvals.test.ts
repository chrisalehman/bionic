// What a step asks before it is taken and of each commit made in it, and an approval: what it is of, when it may be given, and when it no
// longer holds. Every case is a value; nothing here reads a file or a clock.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { type Digest, digestOf } from "../../../payload/ts/core/text/digest.ts";
import { allRules } from "../../../payload/ts/domain/declared.ts";
import type { PlanHeader, Step, Task } from "../../../payload/ts/domain/plan/types.ts";
import type { GivenApproval } from "../../../payload/ts/domain/run/types.ts";
import { approvalOf, approvalsWaitedFor, tasksWaitingFor, textOfTask } from "../../../payload/ts/domain/steps/approvals.ts";
import { type AskedStep, type CommittingTask, environmentsIn, type HeldCommit, type PlacedCommit } from "../../../payload/ts/domain/steps/asked.ts";
import * as on from "../../../payload/ts/domain/steps/approval-rules.ts";
import * as of from "../../../payload/ts/domain/steps/condition-rules.ts";
import { conditionsOf, type FactsOfAStep } from "../../../payload/ts/domain/steps/conditions.ts";
import type { Approval } from "../../../payload/ts/domain/steps/types.ts";
import { wordings } from "../../../payload/ts/messages/rules/steps.ts";
import { idOf } from "../../formats/samples.ts";
import { at, faultsIn, placesOf, ruleCases, WRONG_CARRIERS } from "../../support/rule-cases.ts";
import { some } from "../../support/seeded.ts";

const { rule, tried } = ruleCases();

const yes = { how: "permission-prompt", call: idOf("tool-call", "toolu_1") } as const;
const DOC = digestOf("the requirements");
const LATER = digestOf("the requirements, changed");
const OTHER = digestOf("the design");
const HEAD = idOf("commit", "a".repeat(40));
const BEFORE = idOf("commit", "b".repeat(40));
const T1 = idOf("task", "T1");
const T2 = idOf("task", "T2");

const given = (name: string, documents: GivenApproval["documents"] = [], early = false): GivenApproval => ({ at: at(0), of: name, documents, commit: null, early, number: null, direction: yes });
const absent = (name: string): Approval => ({ is: "absent", of: name });
const standing = (name: string, documents: GivenApproval["documents"] = [DOC]): Approval => ({ is: "standing", of: name, given: given(name, documents) });
const outOfDate = (name: string): Approval => ({ is: "out-of-date", of: name, given: given(name, [DOC]), changed: [DOC, LATER] });
const taking = (step: Step): AskedStep => ({ step, before: "next-step" });
const commit = (step: Step): AskedStep => ({ step, before: "commit" });
const passing = <Input>(...cases: readonly (readonly [string, Input])[]): readonly (readonly [string, Input])[] => cases;

// ---- approvals

describe("state-of-an-approval", () => {
  tried.add("state-of-an-approval");
  const decide = ({ waiting = [], ...one }: Parameters<typeof approvalOf>[0] & { readonly waiting?: readonly Digest[] }) => on.stateOfAnApproval.decide({ ...one, waiting });
  test("it is absent where none was given, where only another was, and where only the early one was", () => {
    expect(decide({ of: "step1", given: [], now: [DOC] })).toEqual(absent("step1"));
    expect(decide({ of: "step1", given: [given("step2", [DOC])], now: [DOC] })).toEqual(absent("step1"));
    expect(decide({ of: "step1", given: [given("step1", [DOC], true)], now: [DOC] })).toEqual(absent("step1"));
  });
  test("it stands while each document is as it was approved, in any order, and for one of no document always", () => {
    expect(decide({ of: "step1", given: [given("step1", [DOC, OTHER])], now: [OTHER, DOC] })).toMatchObject({ is: "standing", given: { of: "step1" } });
    expect(decide({ of: "tools", given: [given("tools")], now: [] })).toMatchObject({ is: "standing" });
  });
  test("it is out of date once a document changed, was taken away or came new, and it says which digests differ", () => {
    const changed = (now: GivenApproval["documents"]) => decide({ of: "step1", given: [given("step1", [DOC, OTHER])], now });
    expect(changed([LATER, OTHER])).toMatchObject({ is: "out-of-date", changed: [DOC, LATER] });
    expect(changed([OTHER])).toMatchObject({ is: "out-of-date", changed: [DOC] });
    expect(changed([DOC, OTHER, LATER])).toMatchObject({ is: "out-of-date", changed: [LATER] });
  });
  test("the last one given is the one that counts, and a document put back as it was is approved again", () => {
    const both = [given("step1", [DOC]), given("step1", [LATER])];
    expect(decide({ of: "step1", given: both, now: [LATER] })).toMatchObject({ is: "standing", given: { documents: [LATER] } });
    expect(decide({ of: "step1", given: both, now: [DOC] })).toMatchObject({ is: "out-of-date" });
  });
  test("an early one counts while each task that waits is one it was given for, in the same words, and for none of them once one is not", () => {
    const early = (waiting: readonly Digest[], of = "deploy", all = [given(of, [DOC, OTHER], true)]) => decide({ of, given: all, now: [], waiting });
    for (const waiting of [[DOC, OTHER], [OTHER], [DOC]]) expect(early(waiting)).toMatchObject({ is: "standing", of: "deploy", given: { early: true } });
    for (const waiting of [[DOC, LATER], [LATER], [DOC, OTHER, LATER], []]) expect(early(waiting)).toEqual(absent("deploy"));
    // Given again, the last one is the one that counts.
    expect(early([DOC], "deploy", [given("deploy", [DOC], true), given("deploy", [LATER], true)])).toEqual(absent("deploy"));
    // The approval itself stands beside it, and a yes to another name is none to this one.
    expect(early([LATER], "deploy", [given("deploy", [DOC], true), given("deploy")])).toMatchObject({ is: "standing", given: { early: false } });
    expect(early([DOC], "deploy-web", [given("deploy", [DOC], true)])).toEqual(absent("deploy-web"));
    // One that was given at its time and is of something else now is asked for again, whatever was said before its time.
    expect(early([DOC], "deploy", [given("deploy", [DOC], true), given("deploy", [LATER])])).toMatchObject({ is: "out-of-date" });
  });
  test("what an early one is given for is what each task that waits is told to do and may write, and not its size or what it serves", () => {
    const needs = (name: string): Task["needs"] => [{ on: "approval", name }];
    const one: Task = { id: T1, step: 4, kind: "build", does: "deploy the database", needs: needs("deploy"), minutes: 30, serves: ["REQ-1"], files: [{ path: "deploy.sh", mergeable: false }], artifact: null, complexity: null };
    for (const [member, more] of Object.entries({ id: { id: T2 }, step: { step: 5 }, kind: { kind: "test" }, does: { does: "drop it" }, needs: { needs: [...one.needs, { on: "task", task: T2 }] }, files: { files: [] } } )) {
      expect([member, textOfTask(Object.assign({ ...one }, more)) === textOfTask(one)]).toEqual([member, false]);
    }
    expect(textOfTask({ ...one, minutes: 45, serves: [] })).toBe(textOfTask(one));
    const tasks = new Map([[T1, one], [T2, { ...one, id: T2, needs: needs("deploy-web") }]]);
    expect([tasksWaitingFor("deploy", { tasks }).map(({ id }) => id), tasksWaitingFor("dep", { tasks }), approvalsWaitedFor({ tasks })]).toEqual([[T1], [], ["deploy", "deploy-web"]]);
  });
  test("an early one never counts for what is asked each time, whatever the record holds", () => {
    for (const of of ["release", "plan", "amend", "merge", "push", "tag", "rewrite", "step2", "D1"]) expect(decide({ of, given: [given(of, [DOC], true)], now: [], waiting: [DOC] })).toEqual(absent(of));
  });
  test("it never stands over a digest it was not given for, whatever was given and whatever is there now", () => {
    const all = some(43, 400, (pick, below) => {
      const draw = (): readonly Digest[] => [DOC, LATER, OTHER].filter(() => below(2) === 0);
      const now = draw();
      const approval = approvalOf({ of: "step1", given: Array.from({ length: below(3) }, () => given("step1", draw(), pick([true, false, false]))), now });
      return { is: approval.is, isSame: approval.is !== "absent" && String(approval.given.documents) === String(now), isEarly: approval.is !== "absent" && approval.given.early };
    });
    for (const { is, isSame, isEarly } of all) expect({ isSame, isEarly }).toEqual({ isSame: is === "standing", isEarly: false });
    expect(new Set(all.map(({ is }) => is))).toEqual(new Set(["absent", "standing", "out-of-date"]));
  });
});

const ASKS = wordings["approval-is-asked"];
rule(on.approvalIsAsked, ASKS, [
  ["for the requirements, which nobody approved", { approval: absent("step1"), documents: ["docs/req.md"] }, { of: "step1", amends: false, documents: ["docs/req.md"] }, ["Do you approve these requirements", "docs/req.md"]],
  ["for a change to the design", { approval: outOfDate("step2"), documents: ["docs/design.md"] }, { of: "step2", amends: true, documents: ["docs/design.md"] }, ["Do you approve this change to the design"]],
  ["for the configuration", { approval: absent("step0"), documents: [] }, { of: "step0", amends: false, documents: [] }, ["Do you approve this configuration"]],
  ["for the plan", { approval: absent("plan"), documents: [] }, { of: "plan", amends: false, documents: [] }, ["Do you approve this plan"]],
  ["for an approval a task waits for", { approval: absent("tools"), documents: [] }, { of: "tools", amends: false, documents: [] }, ["Do you approve tools"]],
], passing(["what stands approved as it is", { approval: standing("step1"), documents: ["docs/req.md"] }]));

rule(on.documentIsSoundBeforeItIsApproved, wordings["document-is-sound-before-it-is-approved"], [
  ["a document that has faults", { of: "step2", faults: ["no goal", "no tests"] }, { of: "step2", faults: ["no goal", "no tests"] }, ["the design", "2 faults", "- no goal\n- no tests"]],
  ["one fault as much as many", { of: "plan", faults: ["no goal"] }, { of: "plan", faults: ["no goal"] }, ["the plan", "one fault"]],
], passing(["a document with none", { of: "plan", faults: [] }]));

rule(on.approvalAnswersARequest, wordings["approval-answers-a-request"], [
  ["an approval of what was never put to the principal", { of: "step1", put: null, now: null }, { of: "step1" }, ["nothing waits for it"]],
], passing(["one that was put", { of: "step1", put: DOC, now: DOC }], ["one that was put and changed since, which another rule answers", { of: "step1", put: DOC, now: LATER }]));

rule(on.approvalIsOfWhatWasPut, wordings["approval-is-of-what-was-put"], [
  ["a yes to a document that changed after it was put", { of: "step1", put: DOC, now: LATER }, { of: "step1" }, ["the requirements", "changed"]],
  ["a yes to what cannot be read now", { of: "step1", put: DOC, now: null }, { of: "step1" }, ["Put it to the principal again"]],
], passing(["a yes to what is there", { of: "step1", put: DOC, now: DOC }], ["what was never put, which another rule answers", { of: "step1", put: null, now: DOC }]));

rule(on.changedPlanIsApprovedAsAnAmendment, wordings["changed-plan-is-approved-as-an-amendment"], [
  ["a plan that changed after its approval", { approval: outOfDate("plan"), amends: false }, { changed: 2 }, ["as an amendment"]],
], passing(
  ["the same as an amendment", { approval: outOfDate("plan"), amends: true }], ["a first approval", { approval: absent("plan"), amends: false }],
  ["a plan that stands", { approval: standing("plan"), amends: false }], ["a design that changed, which is put again as it is", { approval: outOfDate("step2"), amends: false }],
));

rule(on.approvalStandsAlready, wordings["approval-stands-already"], [
  ["that what stands needs no second yes", standing("step1"), { of: "step1" }, ["the requirements", "nothing was recorded"]],
], passing(["what nobody approved", absent("step1")], ["what changed since", outOfDate("step1")], ["an approval of no document, which goes by its commit", standing("tools", [])]));

rule(on.approvalIsGivenOnceAtACommit, wordings["approval-is-given-once-at-a-commit"], [
  ["a second approval at the same commit", { approval: standing("tools", []), at: HEAD, head: HEAD }, { of: "tools", head: HEAD }, ["tools", "aaaaaaaaaaaa"]],
  ["a second one where no branch says at which commit it would be", { approval: standing("tools", []), at: BEFORE, head: null }, { of: "tools", head: "" }, ["names no working branch"]],
], passing(
  ["one at a later commit", { approval: standing("release", []), at: BEFORE, head: HEAD }], ["the first", { approval: absent("tools"), at: null, head: HEAD }],
  ["one that says no commit, once there is one", { approval: standing("tools", []), at: null, head: HEAD }],
  ["an approval of documents, which goes by their digests", { approval: standing("step1"), at: HEAD, head: HEAD }],
));

rule(on.approvalIsWaitedFor, wordings["approval-is-waited-for"], [
  ["a name no task waits for", { of: "tool", waitedFor: ["tools", "release"] }, { of: "tool", waitedFor: ["tools", "release"] }, ["tools, release"]],
  ["any name where nothing waits", { of: "tools", waitedFor: [] }, { of: "tools", waitedFor: [] }, ["No task waits"]],
], passing(["a name a task waits for", { of: "tools", waitedFor: ["tools"] }], ["what a step asks for", { of: "step0", waitedFor: [] }], ["the plan", { of: "plan", waitedFor: [] }]));

rule(on.principalConfirmsWhatAPersonSees, wordings["principal-confirms-what-a-person-sees"], [
  ["a criterion a test shows", { criterion: "AC-1", tier: "unit" }, { criterion: "AC-1", tier: "unit" }, ["AC-1", "unit"]],
  ["one that is shown in the real program", { criterion: "AC-1", tier: "live" }, { criterion: "AC-1", tier: "live" }, ["live"]],
], passing(["a criterion a person is to see", { criterion: "AC-2", tier: "human" }]));

rule(on.approvalStandsToBeTakenBack, wordings["approval-stands-to-be-taken-back"], [
  ["an approval that was not given", { of: "step1", given: [given("step2", [DOC])] }, { of: "step1", standing: ["step2"] }, ["step2"]],
  ["one where none was", { of: "step1", given: [] }, { of: "step1", standing: [] }, ["holds none"]],
], passing(["one that was given", { of: "step1", given: [given("step1", [DOC])] }], ["an early one", { of: "release", given: [given("release", [], true)] }]));

rule(on.settingChoiceStandsToBeTakenBack, wordings["setting-choice-stands-to-be-taken-back"], [
  ["a choice nobody made", { setting: "rigor", choices: [{ at: at(0), setting: "regression", value: "end", direction: yes }] }, { setting: "rigor", standing: ["regression"] }, ["regression"]],
  ["one where none was made", { setting: "rigor", choices: [] }, { setting: "rigor", standing: [] }, ["rigor"]],
], passing(["a choice that stands", { setting: "rigor", choices: [{ at: at(0), setting: "rigor", value: "single", direction: yes }] }]));

const LIMITS = { code: 900, comment: null, tests: null, tools: 0, "review-passes": null, "live-spend": null } satisfies PlanHeader["allowances"];
const raised = (allowance: "code" | "landing-size" | "comment", to: number) => ({ at: at(0), allowance, to, adds: null, direction: yes });
rule(on.limitHasAValueToRaise, wordings["limit-has-a-value-to-raise"], [
  ["a limit the approved plan does not state", { allowance: "comment", approved: LIMITS, raised: [raised("code", 1000)], to: 5 }, { allowance: "comment" }, ["comment"]],
], passing(
  ["one the plan states", { allowance: "code", approved: LIMITS, raised: [], to: 5 }], ["one it states as nought", { allowance: "tools", approved: LIMITS, raised: [], to: 5 }],
  ["one a raise gave a value", { allowance: "comment", approved: LIMITS, raised: [raised("comment", 3)], to: 5 }],
  ["the passes of a review, of which a plan that says nothing grants none", { allowance: "review-passes", approved: LIMITS, raised: [], to: 1 }],
  ["how far a landing may grow, which no plan states", { allowance: "landing-size", approved: LIMITS, raised: [], to: 5 }],
));
rule(on.raiseGoesAboveTheLimit, wordings["raise-goes-above-the-limit"], [
  ["a raise to what it is", { allowance: "code", approved: LIMITS, raised: [], to: 900 }, { allowance: "code", now: 900, to: 900 }, ["900"]],
  ["one below it", { allowance: "code", approved: LIMITS, raised: [], to: 899 }, { allowance: "code", now: 900, to: 899 }, ["899"]],
  ["no pass of a review where the plan grants none", { allowance: "review-passes", approved: LIMITS, raised: [], to: 0 }, { allowance: "review-passes", now: 0, to: 0 }, []],
  ["one that is above the plan and not above the last raise", { allowance: "code", approved: LIMITS, raised: [raised("code", 950), raised("code", 1200)], to: 1000 }, { allowance: "code", now: 1200, to: 1000 }, ["1200"]],
  ["a second size of a landing that is not above the first", { allowance: "landing-size", approved: LIMITS, raised: [raised("landing-size", 400)], to: 400 }, { allowance: "landing-size", now: 400, to: 400 }, ["landing-size"]],
], passing(
  ["one above it", { allowance: "code", approved: LIMITS, raised: [], to: 901 }], ["one above the last raise", { allowance: "code", approved: LIMITS, raised: [raised("code", 1200)], to: 1201 }],
  ["the first size of a landing", { allowance: "landing-size", approved: LIMITS, raised: [], to: 1 }], ["a limit with no value, which another rule answers", { allowance: "comment", approved: LIMITS, raised: [], to: 0 }],
));

const READY: on.ReleaseToBePut = { reviewers: [], unrecorded: [], unread: [], mending: [], refused: [] };
const wordsOfPut = wordings["release-is-put-once-only-the-principal-holds-it"];
const refusedBy = (said: on.ReleaseToBePut["refused"][number]): on.ReleaseToBePut => ({ ...READY, refused: [said] });
const atEight = { step: 8 } as const;
rule(on.releaseIsPutOnceOnlyThePrincipalHoldsIt, wordsOfPut, [
  ["while a reviewer is at work", { ...READY, reviewers: ["critic-1"], unread: ["evidence"] }, { why: "reviewer-at-work", of: ["critic-1"] }, ["critic-1"]],
  ["while what landed since the release was not read", { ...READY, unrecorded: ["T9"] }, { why: "review-not-recorded", of: ["T9"] }, ["T9"]],
  ["while a question was not read up to the version", { ...READY, unread: ["evidence"] }, { why: "question-not-read", of: ["evidence"] }, ["evidence"]],
  ["while work can still pass a failed review", { ...READY, mending: ["adversarial"] }, { why: "work-can-pass-a-review", of: ["adversarial"] }, ["adversarial"]],
  ["while a step asks for what no yes gives", refusedBy({ rule: "release-check-has-passed", says: "refuse", facts: { ...atEight, why: "failed" } }), { why: "step-asks-for-more", of: ["release-check-has-passed"] }, ["release-check-has-passed"]],
  ["while no full test run was made", refusedBy({ rule: "step-has-its-full-test-run", says: "refuse", facts: { ...atEight, why: "never-run", ran: "" } }), { why: "step-asks-for-more", of: ["step-has-its-full-test-run"] }, []],
  ["while a question beside a failed one was not read", refusedBy({ rule: "step-has-its-reviews", says: "refuse", facts: { ...atEight, notRead: ["evidence"], failing: ["adversarial"], notCovered: [], notChecked: [] } }), { why: "step-asks-for-more", of: ["step-has-its-reviews"] }, []],
  ["while documents of it were written that no release check read", refusedBy({ rule: "step-has-its-reviews", says: "refuse", facts: { ...atEight, notRead: [], failing: [], notCovered: [], notChecked: ["structure"] } }), { why: "step-asks-for-more", of: ["step-has-its-reviews"] }, []],
  ["while code landed that no review covers", refusedBy({ rule: "step-has-its-reviews", says: "refuse", facts: { ...atEight, notRead: [], failing: [], notCovered: ["structure"], notChecked: [] } }), { why: "step-asks-for-more", of: ["step-has-its-reviews"] }, []],
  ["while the evidence of a shown criterion is gone", refusedBy({ rule: "criterion-has-its-evidence", says: "refuse", facts: { ...atEight, notShown: ["AC-1"], failed: [], fileGone: ["AC-2"] } }), { why: "step-asks-for-more", of: ["criterion-has-its-evidence"] }, []],
], passing(
  ["a version nothing holds", READY],
  ["what the principal settles there", { ...READY, refused: [
    { rule: "version-is-approved-for-release", says: "refuse", facts: { head: HEAD, approved: "", why: "absent" } },
    { rule: "criterion-is-seen-by-the-principal", says: "refuse", facts: { ...atEight, criteria: ["AC-2"] } },
    { rule: "criterion-has-the-word-it-owes", says: "refuse", facts: { ...atEight, word: [], ruling: ["AC-1"] } },
    { rule: "step-has-its-reviews", says: "refuse", facts: { ...atEight, notRead: [], failing: ["adversarial"], notCovered: [], notChecked: [] } },
    { rule: "criterion-has-its-evidence", says: "refuse", facts: { ...atEight, notShown: ["AC-1"], failed: ["AC-3"], fileGone: [] } },
    { rule: "step-has-its-full-test-run", says: "refuse", facts: { ...atEight, why: "changed-since", ran: BEFORE } },
  ] }],
));

// ---- the step a commit is held to

describe("step-of-a-commit", () => {
  tried.add("step-of-a-commit");
  const held = (step: Step, ...tasks: readonly CommittingTask[]) => of.stepOfACommit.decide({ step, tasks });
  const task = (step: Step, is: CommittingTask["is"], kind: CommittingTask["kind"] = "build"): CommittingTask => ({ id: T1, step, kind, is });
  const byRun = (heldTo: Step, id: CommittingTask["id"] | null = null): HeldCommit => ({ heldTo, by: "run", task: id });
  const byTask = (heldTo: Step): HeldCommit => ({ heldTo, by: "task", task: T1 });
  const ahead: HeldCommit = { heldTo: null, by: "task", task: T1 };
  test("with no task, and with several of one worktree, it is held to the run's step", () => {
    expect(held(7)).toEqual(byRun(7));
    expect(held(7, task(4, "working"), { ...task(4, "working"), id: T2 })).toEqual(byRun(7));
  });
  test("a task of an earlier step is held to its own, at work or not", () => {
    expect(held(7, task(5, "working", "verify"))).toEqual(byTask(5));
    expect(held(7, task(4, "pending"))).toEqual(byTask(4));
    expect(held(5, task(2, "landed", "document"))).toEqual(byTask(2));
  });
  test("a task at work in the run's step is held to the step of the work, from that step on", () => {
    for (const is of ["working", "ready", "returned"] as const) expect(held(6, task(6, is))).toEqual(byTask(4));
    expect(held(4, task(4, "working"))).toEqual(byTask(4));
    expect(held(3, task(3, "working"))).toEqual(byRun(3, T1));
    for (const is of ["pending", "landed", "dropped"] as const) expect(held(6, task(6, is))).toEqual(byRun(6, T1));
  });
  test("a task ahead of the run is held to the step of the work while somebody works on it, but not the merge and not the close", () => {
    expect(held(4, task(5, "working", "test"))).toEqual(byTask(4));
    expect(held(3, task(4, "working"))).toEqual(ahead);
    expect(held(4, task(5, "pending", "test"))).toEqual(ahead);
    expect(held(4, task(8, "working", "integrate"))).toEqual(ahead);
    expect(held(4, task(9, "working", "close-out"))).toEqual(ahead);
  });
});

const ahead = (step: Step, tasks: PlacedCommit["tasks"]): PlacedCommit => ({ step, tasks });
rule(of.taskOfACommitIsNotAhead, wordings["task-of-a-commit-is-not-ahead"], [
  ["a commit for a task nobody works on yet", ahead(4, [{ id: T1, step: 6, kind: "review", is: "pending" }]), { task: "T1", itsStep: 6, step: 4 }, ["T1", "step 6", "step 4"]],
], passing(
  ["the same while it is worked on", ahead(4, [{ id: T1, step: 6, kind: "review", is: "working" }])], ["a commit of the run's own step", ahead(4, [])],
  ["one of an earlier step", ahead(6, [{ id: T1, step: 4, kind: "build", is: "landed" }])],
));

rule(of.commitLandsWhereItCanBeTold, wordings["commit-lands-where-it-can-be-told"], [
  ["a commit after a move nobody can follow", "move-not-followed", { why: "move-not-followed" }, ["a call of its own"]],
  ["one outside the project that cannot be placed", "outside-not-placed", { why: "outside-not-placed" }, ["a call of its own"]],
], passing(["a commit whose folder is known", "known"]));

rule(of.commitIsJudgedByASoundPlan, wordings["commit-is-judged-by-a-sound-plan"], [
  ["a commit while the plan has faults", { ...commit(4), faults: 3 }, { step: 4, faults: 3 }, ["3 faults"]],
  ["taking a step with such a plan", { ...taking(5), faults: 1 }, { step: 5, faults: 1 }, ["one fault"]],
], passing(["a sound plan", { ...commit(4), faults: 0 }]));

// ---- what each step asks

rule(of.stepFollowsAnApproval, wordings["step-follows-an-approval"], [
  ["the requirements before the configuration is approved", { ...taking(1), approvals: [] }, { step: 1, of: "step0", why: "absent" }, ["the configuration", "Step 1"]],
  ["the design over requirements that changed", { ...commit(2), approvals: [standing("step0"), outOfDate("step1")] }, { step: 2, of: "step1", why: "out-of-date" }, ["the requirements", "changed"]],
  ["the plan before the design is approved", { ...commit(3), approvals: [standing("step1")] }, { step: 3, of: "step2", why: "absent" }, ["the design"]],
], passing(
  ["a step whose approval stands", { ...taking(1), approvals: [standing("step0")] }], ["the first step", { ...commit(0), approvals: [] }],
  ["the work, which another rule answers", { ...taking(4), approvals: [] }], ["a later change to an earlier document", { ...taking(3), approvals: [outOfDate("step1"), standing("step2")] }],
));

rule(of.workBeginsOnAnApprovedPlan, wordings["work-begins-on-an-approved-plan"], [
  ["the work before the plan was approved", { ...taking(4), approvals: [standing("step2")] }, { step: 4 }, ["Step 4", "nobody approved"]],
  ["every later step", { ...commit(9), approvals: [] }, { step: 9 }, []],
], passing(
  ["the work on an approved plan", { ...commit(4), approvals: [standing("plan")] }], ["the work on a plan that changed since, which is amended", { ...commit(4), approvals: [outOfDate("plan")] }],
  ["the making of the plan", { ...commit(3), approvals: [] }],
));

rule(of.writingAgentStartsOnAnApprovedPlan, wordings["writing-agent-starts-on-an-approved-plan"], [
  ["an agent that writes, before the plan was approved", { agentType: "implementor", writes: true, isPrototype: false, plan: absent("plan") }, { agentType: "implementor" }, ["implementor"]],
], passing(
  ["one that only reads", { agentType: "researcher", writes: false, isPrototype: false, plan: absent("plan") }], ["one that tries something out", { agentType: "implementor", writes: true, isPrototype: true, plan: absent("plan") }],
  ["a writer on an approved plan", { agentType: "implementor", writes: true, isPrototype: false, plan: standing("plan") }], ["one on a plan that changed since", { agentType: "implementor", writes: true, isPrototype: false, plan: outOfDate("plan") }],
));

rule(of.taskHasTheApprovalsItWaitsFor, wordings["task-has-the-approvals-it-waits-for"], [
  ["a task whose approval was not given", { task: T1, waitsFor: ["tools", "release"], approvals: [standing("tools", [])], declined: [] }, { task: "T1", missing: ["release"], declined: [] }, ["T1", "release"]],
  ["one whose approval the principal declined", { task: T1, waitsFor: ["tools"], approvals: [], declined: ["tools", "other"] }, { task: "T1", missing: ["tools"], declined: ["tools"] }, ["said no"]],
], passing(
  ["a task whose approvals stand", { task: T1, waitsFor: ["tools"], approvals: [standing("tools", [])], declined: [] }], ["one that waits for none", { task: T1, waitsFor: [], approvals: [], declined: [] }],
  ["the plan, which another rule answers", { task: T1, waitsFor: ["plan"], approvals: [], declined: [] }],
));

rule(of.workHasABranchAndABase, wordings["work-has-a-branch-and-a-base"], [
  ["the work with no branch", { ...taking(4), header: { workingBranch: null, base: "abc" } }, { step: 4, missing: ["working-branch"] }, ["working-branch"]],
  ["the work with neither", { ...commit(4), header: { workingBranch: null, base: null } }, { step: 4, missing: ["working-branch", "base-sha"] }, ["base-sha"]],
], passing(["the work with both", { ...commit(4), header: { workingBranch: "wave/1", base: "abc" } }], ["another step", { ...commit(5), header: { workingBranch: null, base: null } }]));

rule(of.prototypeShowsNoCriterion, wordings["prototype-shows-no-criterion"], [
  ["a criterion that a prototype is to show", { ...commit(4), shownBy: [{ criterion: "AC-1", task: { id: T1, kind: "prototype" } }, { criterion: "AC-2", task: { id: T2, kind: "build" } }] }, { step: 4, criteria: ["AC-1"], tasks: ["T1"] }, ["AC-1", "T1"]],
], passing(
  ["criteria that other tasks show", { ...commit(6), shownBy: [{ criterion: "AC-2", task: { id: T2, kind: "build" } }] }],
  ["the same before the work", { ...commit(3), shownBy: [{ criterion: "AC-1", task: { id: T1, kind: "prototype" } }] }],
));

const grown = { bytes: 40, files: ["skills/a.md"] };
const inTask = { id: T1, is: "working", waits: true } as const;
rule(of.loadedTextGrowsByApproval, wordings["loaded-text-grows-by-approval"], [
  ["growth outside any task", { ...commit(4), grown, task: null, approvals: [standing("doctrine-growth", [])] }, { bytes: 40, files: ["skills/a.md"], task: "", lacks: ["task"] }, ["40", "skills/a.md"]],
  ["growth in a task that does not wait for the approval", { ...commit(4), grown, task: { ...inTask, waits: false }, approvals: [standing("doctrine-growth", [])] }, { bytes: 40, files: ["skills/a.md"], task: "T1", lacks: ["wait"] }, ["T1"]],
  ["growth in a task that was dropped", { ...commit(4), grown, task: { ...inTask, is: "dropped" }, approvals: [standing("doctrine-growth", [])] }, { bytes: 40, files: ["skills/a.md"], task: "T1", lacks: ["open-task"] }, []],
  ["growth in a task that is over, with no approval", { ...commit(1), grown, task: { ...inTask, is: "landed" }, approvals: [] }, { bytes: 40, files: ["skills/a.md"], task: "T1", lacks: ["open-task", "approval"] }, ["doctrine-growth"]],
], passing(
  ["growth the principal approved for its task", { ...commit(4), grown, task: inTask, approvals: [standing("doctrine-growth", [])] }], ["the same for a task nobody started", { ...commit(4), grown, task: { ...inTask, is: "pending" }, approvals: [standing("doctrine-growth", [])] }],
  ["text that did not grow", { ...commit(4), grown: { bytes: 0, files: [] }, task: null, approvals: [] }], ["text that shrank", { ...commit(4), grown: { bytes: -3, files: [] }, task: null, approvals: [] }],
));

const wave = { scale: "wave", rigor: "double", isMultiAgent: true } as const;
rule(of.requirementsAreThere, wordings["requirements-are-there"], [
  ["the design with no requirements", { ...taking(2), ...wave, requirements: null }, { step: 2, file: "" }, ["names no requirements"]],
  ["a later step once they are gone", { ...commit(6), ...wave, scale: "epic", requirements: { file: "specs/r.md", isThere: false } }, { step: 6, file: "specs/r.md" }, ["specs/r.md"]],
], passing(
  ["requirements that are there", { ...commit(2), ...wave, requirements: { file: "specs/r.md", isThere: true } }], ["the step that writes them", { ...commit(1), ...wave, requirements: null }],
  ["a single task's run", { ...commit(4), ...wave, scale: "task", requirements: null }], ["single rigor", { ...commit(4), ...wave, rigor: "single", requirements: null }],
  ["a run of one agent", { ...commit(4), ...wave, isMultiAgent: false, requirements: null }],
));

const tests = (when: "end" | "never", is: of.TestedStep["state"], isBeforeTheReviews = false) => ({ runs: { when }, state: is, isBeforeTheReviews }) as const;
const ran = { commit: BEFORE, at: at(0), passed: true };
rule(of.stepHasItsFullTestRun, wordings["step-has-its-full-test-run"], [
  ["the evidence with no full test run", { ...taking(5), ...tests("end", { is: "never-run" }) }, { step: 5, why: "never-run", ran: "" }, ["No full test run"]],
  ["the release's documents with none", { ...commit(7), ...tests("end", { is: "never-run" }) }, { step: 7, why: "never-run", ran: "" }, []],
  ["the reviews with none, where it was to come first", { ...commit(6), ...tests("end", { is: "never-run" }, true) }, { step: 6, why: "never-run", ran: "" }, []],
  ["taking the release's documents on code no run has seen", { ...taking(7), ...tests("end", { is: "changed-since", run: ran, changed: HEAD }) }, { step: 7, why: "changed-since", ran: BEFORE }, ["bbbbbbbbbbbb"]],
  ["taking the release on a failed run", { ...taking(8), ...tests("end", { is: "failed", run: { ...ran, passed: false } }) }, { step: 8, why: "failed", ran: BEFORE }, ["failed"]],
  ["taking the release where nobody can say what changed since", { ...taking(8), ...tests("end", { is: "not-known", run: ran }) }, { step: 8, why: "not-known", ran: BEFORE }, []],
  ["taking it where the run was made elsewhere", { ...taking(8), ...tests("end", { is: "run-elsewhere", run: ran }) }, { step: 8, why: "run-elsewhere", ran: BEFORE }, []],
], passing(
  ["a run that owes none", { ...taking(8), ...tests("never", { is: "never-run" }) }], ["a passed run", { ...taking(8), ...tests("end", { is: "passed", run: ran }) }],
  ["a failure the principal releases over", { ...taking(8), ...tests("end", { is: "released-over", commit: HEAD }) }], ["a commit after a failed run, which may mend it", { ...commit(7), ...tests("end", { is: "failed", run: ran }) }],
  ["the reviews before any", { ...taking(6), ...tests("end", { is: "never-run" }) }], ["the work", { ...commit(4), ...tests("end", { is: "never-run" }) }],
  ["taking the reviews on a run that is behind", { ...taking(6), ...tests("end", { is: "changed-since", run: ran, changed: HEAD }, true) }],
));

const shown = { criterion: "AC-1", state: "shown" } as const;
const walked = (is: "there" | "empty" | "absent") => ({ file: "record/walk.md", is });
rule(of.shownCriteriaRestOnAWalk, wordings["shown-criteria-rest-on-a-walk"], [
  ["shown criteria with no walk", { ...commit(5), walk: "required", criteria: [shown], newest: null }, { step: 5, why: "no-walk", file: "" }, ["walk: exempt"]],
  ["a criterion a review refuted, which was shown too", { ...commit(9), walk: null, criteria: [{ criterion: "AC-1", state: "refuted" }], newest: null }, { step: 9, why: "no-walk", file: "" }, []],
  ["a walk whose file is gone", { ...taking(6), walk: "required", criteria: [shown], newest: walked("absent") }, { step: 6, why: "absent", file: "record/walk.md" }, ["record/walk.md"]],
  ["a walk whose file is empty", { ...commit(5), walk: "required", criteria: [shown], newest: walked("empty") }, { step: 5, why: "empty", file: "record/walk.md" }, ["empty"]],
], passing(
  ["a walk whose file says something", { ...commit(5), walk: "required", criteria: [shown], newest: walked("there") }], ["a plan that owes no walk", { ...commit(5), walk: "exempt", criteria: [shown], newest: null }],
  ["nothing shown yet", { ...commit(5), walk: "required", criteria: [{ criterion: "AC-1", state: "not-shown" }, { criterion: "AC-2", state: "waived" }, { criterion: "AC-3", state: "failed" }], newest: null }],
  ["the work", { ...commit(4), walk: "required", criteria: [shown], newest: null }], ["taking the release, whose commits are asked instead", { ...taking(8), walk: "required", criteria: [shown], newest: null }],
));

const MAC = { name: "mac", untried: null };
const LINUX = { name: "linux", untried: { until: "the nightly run" } };
rule(of.environmentsWereTried, wordings["environments-were-tried"], [
  ["an environment that is untried with no way to try it", { ...commit(5), stated: [MAC, { name: "linux", untried: { until: " " } }], covered: ["mac"] }, { step: 5, why: "no-way", environments: ["linux"] }, ["linux"]],
  ["a walk that names none", { ...commit(5), stated: [MAC, LINUX], covered: [] }, { step: 5, why: "none-named", environments: ["mac"] }, ["mac"]],
  ["one that was left out", { ...commit(6), stated: [MAC, { name: "t3", untried: null }], covered: ["mac"] }, { step: 6, why: "left-out", environments: ["t3"] }, ["t3"]],
  ["one the plan says was not tried", { ...commit(5), stated: [MAC, LINUX], covered: ["mac", "linux"] }, { step: 5, why: "stated-as-untried", environments: ["linux"] }, ["linux"]],
  ["one the plan does not name", { ...taking(7), stated: [MAC], covered: ["mac", "bsd"] }, { step: 7, why: "not-stated", environments: ["bsd"] }, ["bsd"]],
], passing(
  ["each that is to be tried", { ...commit(5), stated: [MAC, LINUX], covered: ["mac"] }], ["a plan that names none", { ...commit(5), stated: [], covered: ["mac"] }],
  ["only such as are not tried, whatever the walk says", { ...commit(5), stated: [LINUX], covered: ["linux"] }], ["the work", { ...commit(4), stated: [MAC], covered: [] }], ["taking the release", { ...taking(8), stated: [MAC], covered: [] }],
));
test("the environments of a header: each name, and what is said of it in its brackets", () => {
  expect(environmentsIn("mac · linux (fog — cure: the nightly run) ·  t3 code (a person looks)·")).toEqual([{ name: "mac", untried: null }, LINUX, { name: "t3 code", untried: null }]);
  expect(environmentsIn("linux (fog)")).toEqual([{ name: "linux", untried: { until: "" } }]);
  expect(environmentsIn("linux (fog — cure: run (it) twice) ")).toEqual([{ name: "linux", untried: { until: "run (it) twice" } }]);
  expect(environmentsIn("(fog) · ")).toEqual([]);
});

const reviews = (...questions: of.ReviewedStep["questions"]) => ({ questions, releaseCheck: "passed" as const });
const DOCUMENTS_SINCE = { question: "structure", state: { is: "not-covered", owes: "release-check" } } as const;
rule(of.stepHasItsReviews, wordings["step-has-its-reviews"], [
  ["the reviews with a question nobody read", { ...commit(6), ...reviews({ question: "evidence", state: { is: "not-read" } }, { question: "structure", state: { is: "covered" } }) }, { step: 6, notRead: ["evidence"], failing: [], notCovered: [], notChecked: [] }, ["evidence"]],
  ["a question whose review failed", { ...taking(6), ...reviews({ question: "adversarial", state: { is: "failing" } }) }, { step: 6, notRead: [], failing: ["adversarial"], notCovered: [], notChecked: [] }, ["adversarial"]],
  ["taking the release's documents on code no review read", { ...taking(7), ...reviews({ question: "structure", state: { is: "not-covered", owes: "reading" } }) }, { step: 7, notRead: [], failing: [], notCovered: ["structure"], notChecked: [] }, ["structure"]],
  ["taking the release on documents of it that no release check read", { ...taking(8), ...reviews(DOCUMENTS_SINCE) }, { step: 8, notRead: [], failing: [], notCovered: [], notChecked: ["structure"] }, ["release check"]],
  ["the same in a project that has no such check", { ...taking(7), ...reviews(DOCUMENTS_SINCE), releaseCheck: "none" }, { step: 7, notRead: [], failing: [], notCovered: ["structure"], notChecked: [] }, ["structure"]],
  ["taking the release on it", { ...taking(8), ...reviews({ question: "structure", state: { is: "not-covered", owes: "reading" } }) }, { step: 8, notRead: [], failing: [], notCovered: ["structure"], notChecked: [] }, []],
], passing(
  ["questions that are answered", { ...taking(8), ...reviews({ question: "evidence", state: { is: "covered" } }) }], ["a commit of the release's documents before the check of them", { ...commit(7), ...reviews(DOCUMENTS_SINCE) }], ["a commit after a review, which the next step asks about", { ...commit(7), ...reviews({ question: "structure", state: { is: "not-covered", owes: "reading" } }) }],
  ["taking the reviews after one was read", { ...taking(6), ...reviews({ question: "structure", state: { is: "not-covered", owes: "reading" } }) }], ["the evidence", { ...commit(5), ...reviews({ question: "evidence", state: { is: "not-read" } }) }],
));

rule(of.releaseCheckHasPassed, wordings["release-check-has-passed"], [
  ["taking the release with no release check", { ...taking(8), releaseCheck: "not-run" }, { step: 8, why: "not-run" }, ["release check"]],
  ["taking the release's documents after it failed", { ...taking(7), releaseCheck: "failed" }, { step: 7, why: "failed" }, ["failed"]],
  ["taking it on a version it has not seen", { ...taking(8), releaseCheck: "behind" }, { step: 8, why: "behind" }, []],
], passing(
  ["a check that passed", { ...taking(8), releaseCheck: "passed" }], ["a project with none", { ...taking(8), releaseCheck: "none" }], ["the reviews", { ...taking(6), releaseCheck: "not-run" }], ["a commit", { ...commit(8), releaseCheck: "not-run" }],
));

rule(of.redLandingHasPassedSince, wordings["red-landing-has-passed-since"], [
  ["a suite that landed failing and has not passed since", { ...commit(6), owed: [{ suite: "a.test.ts", until: "approval:tools" }] }, { step: 6, suites: ["a.test.ts"], until: ["approval:tools"] }, ["a.test.ts", "approval:tools"]],
  ["the same before the release", { ...taking(8), owed: [{ suite: "a.test.ts", until: "T4" }] }, { step: 8, suites: ["a.test.ts"], until: ["T4"] }, []],
], passing(["none owed", { ...commit(6), owed: [] }], ["the evidence", { ...commit(5), owed: [{ suite: "a.test.ts", until: "T4" }] }]));

rule(of.releaseNamesItsDecisionRecords, wordings["release-names-its-decision-records"], [
  ["a plan that says nothing of them", { ...taking(7), records: null, absent: [] }, { step: 7, why: "not-said", records: [] }, ["adrs"]],
  ["one that says none without a reason", { ...commit(7), records: ["none"], absent: [] }, { step: 7, why: "no-reason", records: [] }, ["reason"]],
  ["one that names a record that is not there", { ...commit(7), records: ["adr/1.md", "adr/2.md"], absent: ["adr/2.md"] }, { step: 7, why: "absent", records: ["adr/2.md"] }, ["adr/2.md"]],
  ["an empty list", { ...commit(7), records: [], absent: [] }, { step: 7, why: "not-said", records: [] }, []],
], passing(
  ["records that are there", { ...commit(7), records: ["adr/1.md"], absent: [] }], ["none with its reason", { ...commit(7), records: ["none — nothing was decided"], absent: [] }], ["another step", { ...commit(6), records: null, absent: [] }],
));

const merged = (integrations: of.MergedStep["integrations"], merge: of.MergedStep["merge"], isParked = false) => ({ integrations, merge, isParked });
rule(of.releaseIsMerged, wordings["release-is-merged"], [
  ["a commit of the release before its merge landed", { ...commit(8), ...merged(["pending"], "seen") }, { step: 8, why: "not-landed" }, ["not landed"]],
  ["one whose merge the release's branch does not hold", { ...commit(8), ...merged(["landed"], "not-seen") }, { step: 8, why: "not-seen" }, []],
  ["one where nobody can say", { ...commit(8), ...merged(["landed"], "not-known") }, { step: 8, why: "not-known" }, ["could not be read"]],
], passing(
  ["a merge that is seen", { ...commit(8), ...merged(["landed"], "seen") }], ["one of several that landed", { ...commit(8), ...merged(["pending", "landed"], "seen") }], ["a plan that merges nothing", { ...commit(8), ...merged([], "not-seen") }],
  ["a plan that names no branch to merge into", { ...commit(8), ...merged(["landed"], "no-branch") }], ["a parked release", { ...commit(8), ...merged(["pending"], "not-seen", true) }],
  ["taking the release", { ...taking(8), ...merged(["pending"], "not-seen") }], ["another step", { ...commit(9), ...merged(["pending"], "not-seen") }],
));

rule(of.noWorktreeIsLeft, wordings["no-worktree-is-left"], [
  ["a worktree of a task that stands", { ...commit(8), standing: [{ worktree: ".worktrees/T1", kind: "build" }, { worktree: ".worktrees/T9", kind: "correction" }] }, { step: 8, worktrees: [".worktrees/T1"] }, [".worktrees/T1"]],
], passing(
  ["a correction's, which comes after the release", { ...commit(8), standing: [{ worktree: ".worktrees/T9", kind: "correction" }] }], ["none", { ...commit(8), standing: [] }],
  ["the work", { ...commit(4), standing: [{ worktree: ".worktrees/T1", kind: "build" }] }], ["taking the release", { ...taking(8), standing: [{ worktree: ".worktrees/T1", kind: "build" }] }],
));

const recorded = (step: Step, ...names: of.RecordedStep["evidence"][number]["name"][]): of.RecordedStep["evidence"] => names.map((name) => ({ step, name, value: "done" }));
rule(of.stepHasItsEvidence, wordings["step-has-its-evidence"], [
  ["a commit of the release that was not tidied", { ...commit(8), evidence: recorded(8, "cleanup"), deployTarget: null }, { step: 8, missing: ["temporary-files-removed", "tasks-done"] }, ["temporary-files-removed"]],
  ["the last step before the release was delivered", { ...commit(9), evidence: [], deployTarget: "none" }, { step: 9, missing: ["delivered"] }, ["delivered"]],
  ["a release that is to be deployed and was not", { ...commit(9), evidence: recorded(9, "delivered", "deployed"), deployTarget: "production" }, { step: 9, missing: ["verified", "monitored"] }, ["monitored"]],
  ["what another step recorded", { ...commit(8), evidence: recorded(9, "cleanup", "temporary-files-removed", "tasks-done"), deployTarget: null }, { step: 8, missing: ["cleanup", "temporary-files-removed", "tasks-done"] }, []],
], passing(
  ["a release that is tidied", { ...commit(8), evidence: recorded(8, "cleanup", "temporary-files-removed", "tasks-done"), deployTarget: null }],
  ["one with nothing to tidy", { ...commit(8), evidence: [{ step: 8, name: "cleanup", value: "n/a: nothing was made" }], deployTarget: null }],
  ...["none", "N/A", "n/a: a library", ""].map((target) => [`a delivered release that is deployed nowhere, which the plan says as “${target}”`, { ...commit(9), evidence: recorded(9, "delivered"), deployTarget: target }] as const),
  ["a deployed one", { ...commit(9), evidence: recorded(9, "delivered", "deployed", "verified", "monitored"), deployTarget: "production" }], ["another step", { ...commit(7), evidence: [], deployTarget: "production" }], ["taking the release", { ...taking(8), evidence: [], deployTarget: null }],
));

// ---- criteria

describe("criterion-is-due", () => {
  tried.add("criterion-is-due");
  const due = (step: Step, task: { step: Step; isDone: boolean } | null, state: "not-shown" | "failed" | "shown" | "refuted" = "not-shown", isDelivered = false) => of.criterionIsDue.decide({ step, task, state, isDelivered });
  test("one whose task is of a later step, or of this one and not done, is not due", () => {
    expect(due(6, { step: 7, isDone: true })).toBe(false);
    expect(due(6, { step: 6, isDone: false })).toBe(false);
    expect(due(6, { step: 6, isDone: false }, "failed")).toBe(false);
    expect(due(6, { step: 6, isDone: true })).toBe(true);
    expect(due(6, { step: 5, isDone: false })).toBe(true);
  });
  test("one of the last step is due once the release is delivered, whatever its task is", () => {
    expect(due(9, { step: 9, isDone: true })).toBe(false);
    expect(due(9, { step: 9, isDone: false }, "not-shown", true)).toBe(true);
  });
  test("one that no task is named for, and one that was shown, is due at once", () => {
    expect(due(6, null)).toBe(true);
    expect(due(6, { step: 9, isDone: false }, "shown")).toBe(true);
    expect(due(6, { step: 9, isDone: false }, "refuted")).toBe(true);
  });
});

const evident = (...criteria: of.EvidentStep["evident"]) => ({ evident: criteria });
rule(of.criterionHasItsEvidence, wordings["criterion-has-its-evidence"], [
  ["a criterion nothing has shown", { ...commit(6), ...evident({ criterion: "AC-1", state: "not-shown", isDue: true, isFileThere: null }) }, { step: 6, notShown: ["AC-1"], failed: [], fileGone: [] }, ["AC-1"]],
  ["one whose evidence failed", { ...taking(7), ...evident({ criterion: "AC-1", state: "failed", isDue: true, isFileThere: true }) }, { step: 7, notShown: [], failed: ["AC-1"], fileGone: [] }, ["AC-1"]],
  ["a refuted one whose file is gone, for what refuted it is read beside it", { ...commit(6), ...evident({ criterion: "AC-1", state: "refuted", isDue: true, isFileThere: false }) }, { step: 6, notShown: [], failed: [], fileGone: ["AC-1"] }, ["AC-1"]],
  ["a shown one whose file is gone, at the evidence already", { ...commit(5), ...evident({ criterion: "AC-1", state: "shown", isDue: true, isFileThere: false }, { criterion: "AC-2", state: "not-shown", isDue: true, isFileThere: null }) }, { step: 5, notShown: [], failed: [], fileGone: ["AC-1"] }, ["no longer there"]],
  ["taking the release over one nothing has shown, one whose last walk failed and one whose file is gone", {
    ...taking(8), ...evident({ criterion: "AC-1", state: "not-shown", isDue: true, isFileThere: null }, { criterion: "AC-2", state: "failed", isDue: true, isFileThere: true }, { criterion: "AC-3", state: "shown", isDue: true, isFileThere: false }),
  }, { step: 8, notShown: ["AC-1"], failed: ["AC-2"], fileGone: ["AC-3"] }, ["AC-1", "AC-2", "AC-3"]],
  ["a commit of the release after it", { ...commit(8), ...evident({ criterion: "AC-1", state: "failed", isDue: true, isFileThere: true }) }, { step: 8, notShown: [], failed: ["AC-1"], fileGone: [] }, ["AC-1"]],
], passing(
  ["one that was shown", { ...commit(6), ...evident({ criterion: "AC-1", state: "shown", isDue: true, isFileThere: true }) }], ["one the principal waived", { ...commit(6), ...evident({ criterion: "AC-1", state: "waived", isDue: true, isFileThere: null }) }],
  ["one that is not due", { ...commit(6), ...evident({ criterion: "AC-1", state: "not-shown", isDue: false, isFileThere: null }) }], ["one that is being shown", { ...commit(5), ...evident({ criterion: "AC-1", state: "not-shown", isDue: true, isFileThere: null }) }],
  ["a refuted one, whose word another rule asks for", { ...commit(6), ...evident({ criterion: "AC-1", state: "refuted", isDue: true, isFileThere: true }) }],
  ["the work", { ...commit(4), ...evident({ criterion: "AC-1", state: "not-shown", isDue: true, isFileThere: null }) }],
  ["taking the release over one the principal waived", { ...taking(8), ...evident({ criterion: "AC-1", state: "waived", isDue: true, isFileThere: null }) }],
  ["taking the release before one whose task is still to come", { ...taking(8), ...evident({ criterion: "AC-1", state: "not-shown", isDue: false, isFileThere: null }, { criterion: "AC-2", state: "failed", isDue: false, isFileThere: true }) }],
));

const judged = (criterion: string, owes: of.WordedStep["judged"][number]["owes"], more: Partial<of.WordedStep["judged"][number]> = {}) => ({ criterion, tier: "unit", state: "shown", isDue: true, isSeen: false, owes, ...more }) as const;
rule(of.criterionHasTheWordItOwes, wordings["criterion-has-the-word-it-owes"], [
  ["a criterion no evidence review said anything of", { ...commit(6), judged: [judged("AC-1", "word-of-the-review")] }, { step: 6, word: ["AC-1"], ruling: [] }, ["AC-1"]],
  ["taking the release on one that nobody confirmed", { ...taking(8), judged: [judged("AC-1", "ruling"), judged("AC-2", "nothing")] }, { step: 8, word: [], ruling: ["AC-1"] }, ["AC-1", "the principal"]],
  ["one for a person that the review did not confirm, seen or not", { ...taking(8), judged: [judged("AC-1", "ruling", { tier: "human", isSeen: true })] }, { step: 8, word: [], ruling: ["AC-1"] }, []],
], passing(
  ["one that owes nothing", { ...commit(8), judged: [judged("AC-1", "nothing")] }], ["one that is not due", { ...commit(6), judged: [judged("AC-1", "ruling", { isDue: false })] }],
  ["one that waits for the principal to see it, which another rule asks for", { ...taking(8), judged: [judged("AC-1", "ruling", { tier: "human" })] }], ["the evidence", { ...commit(5), judged: [judged("AC-1", "word-of-the-review")] }],
));
rule(of.criterionIsSeenByThePrincipal, wordings["criterion-is-seen-by-the-principal"], [
  ["a criterion a person is to see, at any rigor", { ...taking(8), judged: [judged("AC-1", "nothing", { tier: "human" }), judged("AC-2", "ruling", { tier: "human" })] }, { step: 8, criteria: ["AC-1", "AC-2"] }, ["AC-1, AC-2"]],
  ["a refuted one where no ruling is asked for", { ...commit(8), judged: [judged("AC-1", "nothing", { tier: "human", state: "refuted" })] }, { step: 8, criteria: ["AC-1"] }, []],
  ["a commit of the release before it", { ...commit(8), judged: [judged("AC-1", "nothing", { tier: "human" })] }, { step: 8, criteria: ["AC-1"] }, []],
], passing(
  ["one the principal saw", { ...taking(8), judged: [judged("AC-1", "nothing", { tier: "human", isSeen: true })] }], ["one a test shows", { ...taking(8), judged: [judged("AC-1", "nothing")] }],
  ["a refuted one that waits for a ruling first", { ...taking(8), judged: [judged("AC-1", "ruling", { tier: "human", state: "refuted" })] }],
  ["one that was not shown yet, or was waived", { ...taking(8), judged: [judged("AC-1", "ruling", { tier: "human", state: "not-shown" }), judged("AC-2", "nothing", { tier: "human", state: "waived" })] }], ["the steps before the release", { ...commit(7), judged: [judged("AC-1", "nothing", { tier: "human" })] }],
));

// ---- taking the last steps

const release = (approval: Approval, more: Partial<of.ReleasedStep> = {}): of.ReleasedStep => ({ ...taking(8), isMerged: true, approvals: [approval], approvedAt: HEAD, head: HEAD, since: [], ...more });
rule(of.versionIsApprovedForRelease, wordings["version-is-approved-for-release"], [
  ["taking the release without the principal's yes", release(absent("release")), { head: HEAD, approved: "", why: "absent" }, ["approve"]],
  ["taking it where nothing was committed, whatever the yes is of", release(standing("release", []), { head: null, since: "not-read" }), { head: "", approved: "", why: "no-version" }, ["no commit"]],
  ["taking it there without a yes", release(absent("release"), { head: null, since: [] }), { head: "", approved: "", why: "no-version" }, []],
  ["a yes that is of no commit", release(standing("release", []), { approvedAt: null }), { head: HEAD, approved: "", why: "no-commit" }, []],
  ["a yes to a version before code was changed", release(standing("release", []), { approvedAt: BEFORE, since: [{ commit: HEAD, changes: "code" }] }), { head: HEAD, approved: BEFORE, why: "changed-since" }, ["bbbbbbbbbbbb", "aaaaaaaaaaaa"]],
  ["one where a document of the release changed", release(standing("release", []), { approvedAt: BEFORE, since: [{ commit: BEFORE, changes: "prose" }, { commit: HEAD, changes: "release-documents" }] }), { head: HEAD, approved: BEFORE, why: "changed-since" }, []],
  ["a yes to a commit of another branch", release(standing("release", []), { approvedAt: BEFORE, since: "elsewhere" }), { head: HEAD, approved: BEFORE, why: "elsewhere" }, []],
  ["a yes where git cannot say what came after", release(standing("release", []), { approvedAt: BEFORE, since: "not-read" }), { head: HEAD, approved: BEFORE, why: "not-read" }, []],
], passing(
  ["a yes to this version", release(standing("release", []))], ["a yes after which only prose came", release(standing("release", []), { approvedAt: BEFORE, since: [{ commit: HEAD, changes: "prose" }] })],
  ["a run that merges nothing", release(absent("release"), { isMerged: false })], ["a commit of the release", { ...release(absent("release")), ...commit(8) }], ["taking another step", { ...release(absent("release")), ...taking(7) }],
));

rule(of.lastStepIsTheCloseOuts, wordings["last-step-is-the-close-outs"], [["taking the last step by itself", taking(9), { step: 9 }, ["close-out"]]], passing(["the step before it", taking(8)], ["a commit in the last step", commit(9)]));
rule(of.runStandsAtTheStep, wordings["run-stands-at-the-step"], [["that the run is there already", { ...taking(5), now: 5 }, { step: 5 }, ["step 5"]]], passing(["a step it has not taken", { ...taking(6), now: 5 }], ["a commit", { ...commit(5), now: 5 }]));
rule(of.releaseGoesWhereItsEpicDoes, wordings["release-goes-where-its-epic-does"], [
  ["that the plan's branch is not its epic's", { ...commit(8), own: "main", ofTheEpic: "next" }, { own: "main", ofTheEpic: "next" }, ["main", "next"]],
], passing(["one branch for both", { ...commit(8), own: "main", ofTheEpic: "main" }], ["a plan of no epic", { ...commit(8), own: "main", ofTheEpic: null }], ["a plan that names none", { ...commit(8), own: null, ofTheEpic: "main" }], ["another step", { ...commit(7), own: "main", ofTheEpic: "next" }]));

// ---- all the conditions of a step together

describe("the conditions of a step", () => {
  const sound: Omit<FactsOfAStep, "step" | "before"> = {
    approvals: [standing("step0"), standing("step1"), standing("step2"), standing("plan"), standing("release", [])], faults: 0, header: { workingBranch: "w", base: "b" }, shownBy: [],
    ...wave, requirements: { file: "r.md", isThere: true }, grown: { bytes: 0, files: [] }, task: null, ...tests("end", { is: "passed", run: ran }), walk: "required", criteria: [shown], newest: walked("there"),
    stated: [MAC], covered: ["mac"], questions: [{ question: "evidence", state: { is: "covered" } }], releaseCheck: "passed", owed: [], records: ["a.md"], absent: [], ...merged(["landed"], "seen"), standing: [],
    evidence: [...recorded(8, "cleanup", "temporary-files-removed", "tasks-done"), ...recorded(9, "delivered")], deployTarget: null, evident: [], judged: [], isMerged: true, approvedAt: HEAD, head: HEAD, since: [],
  };
  const unmet = (facts: FactsOfAStep) => conditionsOf(facts).filter(({ state }) => state !== "met").map(({ name, state }) => `${name}: ${state}`);
  const named = (facts: FactsOfAStep) => conditionsOf(facts).map(({ name }) => name);

  test("where all is there, every step has conditions and each is met", () => {
    for (const step of [1, 2, 3, 4, 5, 6, 7, 8] as const) for (const before of ["next-step", "commit"] as const) {
      const all = conditionsOf({ ...sound, step, before });
      expect(all.length).toBeGreaterThan(1);
      expect(unmet({ ...sound, step, before })).toEqual([]);
      for (const one of all) expect(one).toMatchObject({ step, before });
    }
  });
  test("a step names the conditions it has and no other's", () => {
    expect(named({ ...sound, ...taking(1) })).toEqual(["commit-is-judged-by-a-sound-plan", "step-follows-an-approval", "loaded-text-grows-by-approval"]);
    expect(named({ ...sound, ...taking(8) })).toEqual([
      "step-has-its-full-test-run", "step-has-its-reviews", "release-check-has-passed", "red-landing-has-passed-since", "criterion-has-its-evidence", "criterion-has-the-word-it-owes", "criterion-is-seen-by-the-principal", "version-is-approved-for-release",
    ]);
    expect(named({ ...sound, ...commit(8) })).toContain("release-is-merged");
    expect(named({ ...sound, ...commit(8) })).not.toContain("version-is-approved-for-release");
  });
  test("the release is not taken over a criterion that is due and was not shown or failed, though no word is owed on it", () => {
    for (const state of ["not-shown", "failed"] as const) {
      const one = { criterion: "AC-1", state, isDue: true } as const;
      const facts = { ...sound, evident: [{ ...one, isFileThere: state === "failed" ? true : null }], judged: [judged("AC-1", "nothing", { state })] };
      for (const asked of [taking(7), commit(7), taking(8), commit(8)]) expect(unmet({ ...facts, ...asked })).toEqual(["criterion-has-its-evidence: not-met"]);
    }
  });
  test("what is missing is not met, and what nobody could read is not known", () => {
    expect(unmet({ ...sound, ...taking(6), questions: [{ question: "evidence", state: { is: "not-read" } }] })).toEqual(["step-has-its-reviews: not-met"]);
    expect(unmet({ ...sound, ...taking(8), since: "not-read", approvedAt: BEFORE })).toEqual(["version-is-approved-for-release: not-known"]);
    expect(unmet({ ...sound, ...taking(8), ...tests("end", { is: "not-known", run: ran }) })).toEqual(["step-has-its-full-test-run: not-known"]);
    expect(unmet({ ...sound, ...commit(8), ...merged(["landed"], "not-known") })).toEqual(["release-is-merged: not-known"]);
  });
  test("a condition is met exactly where its rule lets pass, whatever is missing", () => {
    const all = some(44, 400, (pick, below) => {
      const facts: FactsOfAStep = {
        ...sound, step: pick([1, 2, 3, 4, 5, 6, 7, 8, 9] as const), before: pick(["next-step", "commit"] as const), approvals: sound.approvals.filter(() => below(5) > 0), faults: below(2),
        questions: [{ question: "evidence", state: pick([{ is: "not-read" }, { is: "failing" }, { is: "not-covered", owes: pick(["reading", "release-check"] as const) }, { is: "covered" }] as const) }], criteria: pick([[], [shown]]), newest: pick([null, walked("there"), walked("empty")]),
        records: pick([null, ["a.md"]]), releaseCheck: pick(["passed", "failed", "none"] as const), covered: pick([[], ["mac"]]),
      };
      return { refused: of.conditionRules.filter((one) => one.consult(facts) !== null).map(({ name }) => String(name)).toSorted(), unmet: unmet(facts).map((one) => one.split(":")[0] ?? "").toSorted() };
    });
    for (const { refused, unmet: names } of all) expect(names).toEqual(refused);
    expect(all.some(({ refused }) => refused.length === 0)).toBe(true);
    expect(new Set(all.flatMap(({ refused }) => refused)).size).toBeGreaterThan(8);
  });
});

// ---- the module

describe("the rules of this part", () => {
  const rules = [...of.stepRules, ...on.approvalRules];
  test("each rule that stands has cases here", () => expect(rules.map(({ name }) => name).filter((name) => !tried.has(name))).toEqual([]));

  /** What no yes of the principal to a single call can stand in for: each keeps what their words mean. */
  const NEVER = ["approval-is-of-what-was-put", "approval-stands-to-be-taken-back", "setting-choice-stands-to-be-taken-back", "limit-has-a-value-to-raise", "release-is-put-once-only-the-principal-holds-it"];
  test("the principal may go over every refusal but those that guard what their words mean", () => {
    expect(rules.flatMap((one): readonly string[] => ("override" in one && one.override === "never" ? [one.name] : []))).toEqual(NEVER);
  });

  /** A place that nothing carries yet is asked for where the last part of the module is tested. */
  const ofThisPart = placesOf("steps").filter(({ carriedBy }) => carriedBy !== "");

  test("no place of this part is without what carries it", () => {
    expect(ofThisPart.length).toBeGreaterThan(200);
    expect(faultsIn(ofThisPart, allRules)).toEqual([]);
  });
  test("a place that says nothing, or names no rule, is seen", () => {
    for (const wrong of WRONG_CARRIERS) {
      const places = ofThisPart.map((place, index) => (index === 0 ? { ...place, carriedBy: wrong } : place));
      expect(faultsIn(places, allRules)).toEqual([`hooks/poker/judge.sh 10: ${wrong === "" ? "nothing carries it" : wrong}`]);
    }
  });
  test("each rule is named by a place, but the two that the shell decides without a word", () => {
    const carried = new Set(ofThisPart.map(({ carriedBy }) => carriedBy));
    expect(rules.map(({ name }) => name).filter((name) => !carried.has(name))).toEqual(["criterion-is-due", "state-of-an-approval"]);
  });
});

// What the record, the pages and git say of the reviews of a run, and where each question then stands. The pages are files and the branch
// is a repository of git's. A case says what its record holds, and the rules on a question are the domain's own.
import "./preload.ts";
import { beforeAll, describe, expect, test } from "bun:test";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { digestOf } from "../payload/ts/core/text/digest.ts";
import { timestampAt } from "../payload/ts/core/time.ts";
import { type QuestionState, questionState, type Reading, type ReviewedQuestion } from "../payload/ts/domain/evidence/reviews.ts";
import { readPlan } from "../payload/ts/domain/plan/reader.ts";
import type { Plan, ReviewQuestion } from "../payload/ts/domain/plan/types.ts";
import { stateOf } from "../payload/ts/domain/run/state.ts";
import type { RunEntry } from "../payload/ts/formats/records/run-record.ts";
import { readWrittenDocument } from "../payload/ts/formats/documents/written-document.ts";
import { type AskedReviews, decisionRecorded, questionsReviewed } from "../payload/ts/operations/reviews.ts";
import { askGit, type Commit, COMMANDS } from "../payload/ts/system/git.ts";
import { deadlineIn } from "../payload/ts/system/signals.ts";
import { TASK_COLUMNS } from "../payload/ts/formats/documents/tasks-table.ts";
import { bytesOf, idOf } from "./formats/samples.ts";
import { codeHost, git } from "./support/host.ts";
import { CORE, SESSION } from "./support/recorded-session.ts";
import { valueOf } from "./support/value-of.ts";

const LIMIT = 60_000;
type Entry = RunEntry["entry"];
const PROMPT = { how: "permission-prompt", call: idOf("tool-call", "toolu_1") } as const;

// ---- the repository: the run begins at the first commit of `work`

let main = "";
const put = (name: string, text: string): void => {
  mkdirSync(dirname(join(main, name)), { recursive: true });
  writeFileSync(join(main, name), text);
};
/** Commits one file, and gives the commit. */
function commit(name: string, text: string): Commit {
  put(name, text);
  git(main, "add", name);
  git(main, "commit", "-q", "-m", name);
  return head();
}
const head = (): Commit => idOf("commit", git(main, "rev-parse", "HEAD"));
const NONE = idOf("commit", "0".repeat(40));
/** Each is made before the first test. */
const at = { base: NONE, first: NONE, fix: NONE, prose: NONE, merge: NONE, written: NONE, beside: NONE };
beforeAll(() => {
  main = codeHost().clone;
  put(".gitignore", ".bionic/\n");
  at.base = commit(".gitignore", ".bionic/\n");
  git(main, "checkout", "-q", "-b", "work");
  at.first = commit("a.ts", "one\n");
  at.fix = commit("a.ts", "two\n");
  at.prose = commit("docs/a.md", "words\n");
  git(main, "checkout", "-q", "main");
  commit("b.ts", "of the integration branch\n");
  git(main, "push", "-q", "origin", "main");
  git(main, "checkout", "-q", "work");
  git(main, "merge", "-q", "--no-ff", "-m", "the integration branch", "main");
  at.merge = head();
  git(main, "checkout", "-q", "main");
  commit("c.ts", "more of it\n");
  git(main, "checkout", "-q", "work");
  git(main, "merge", "-q", "--no-ff", "--no-commit", "main");
  put("c.ts", "more of it, and a word by hand\n");
  git(main, "add", "c.ts");
  git(main, "commit", "-q", "-m", "a merge somebody wrote in");
  at.written = head();
  git(main, "checkout", "-q", "-b", "side");
  commit("d.ts", "of another branch\n");
  git(main, "checkout", "-q", "work");
  git(main, "merge", "-q", "--no-ff", "-m", "another branch", "side");
  at.beside = head();
});

/** What was committed since the base, up to a commit. */
async function since(last: keyof typeof at): Promise<NonNullable<AskedReviews["branch"]>> {
  const found = valueOf(await askGit(COMMANDS.lineage(main, { from: at[last], since: at.base }), deadlineIn(20_000)));
  return { base: at.base, since: found.toReversed().map((one) => ({ commit: one.commit, changes: one.commit === at.prose ? "prose" as const : "code" as const })) };
}

// ---- the plan and the record

function planWith(head: string, needs = "-"): Plan {
  const line = (cells: readonly string[]): string => `| ${cells.join(" | ")} |`;
  const row = (name: string, step: string, kind: string, files: string, on = "-"): string => line([name, step, kind, "dig", on, "30m", "REQ-1", files, "none"]);
  const text = [
    "---", "canonical_sdlc_version: 15", "rigor: double", "integration-branch: main", "working-branch: work", ...head.split("\n"), "---", "", "## Tasks", "", line(TASK_COLUMNS), line(TASK_COLUMNS.map(() => "---")),
    row("T1", "4", "build", "a.ts", needs), row("T2", "6", "review", "record/T2.md"), "",
  ].join("\n");
  const document = valueOf(readWrittenDocument({ ok: true, value: bytesOf(text) }));
  const read = readPlan(document.found ? document.value : (() => { throw new Error("no document"); })());
  if (!read.valid) throw new Error(`no plan: ${Bun.inspect(read.faults)}`);
  return read.plan;
}
const EPIC = "scale: epic";

const file = (name: string): string => join(main, ".bionic/docs/record", name);
/** Writes a page whole, or adds a reading to one, and gives its entry. */
function page(name: string, text: string, question: ReviewQuestion, of: Commit, result: string, entries?: Partial<Extract<Entry, { kind: "review-recorded" }>>): Extract<Entry, { kind: "review-recorded" }> {
  mkdirSync(dirname(file(name)), { recursive: true });
  writeFileSync(file(name), text);
  return { kind: "review-recorded", question, commit: of, reviewer: null, file: file(name), digest: digestOf(new Uint8Array(readFileSync(file(name)))), result, ...entries };
}
const reading = (from: Commit, to: Commit, question: ReviewQuestion, result: string, { scope = "piece", causes = [] }: { readonly scope?: string; readonly causes?: readonly string[] } = {}): string =>
  [`reviewed: ${from.slice(0, 9)}..${to}`, `question: ${question}`, `result: ${result}`, `scope: ${scope}`, `causes: ${causes.length}`, ...causes.flatMap((title, index) => cause(index + 1, title)), ""].join("\n");
const cause = (number: number, title: string): readonly string[] => [
  `cause: ${number} S2 on ${title}`, `met-by: ${number} whoever pays`, `by-mistake: ${number} no`, `sentence: ${number} A bill is a cent too high.`, `shown: ${number} bun test a`, `refutes: ${number} AC-1.1`, `finding: ${number} a.ts:1 the sum`,
];
const resolved = ({ digest: review }: Extract<Entry, { kind: "review-recorded" }>, other: Partial<Extract<Entry, { kind: "cause-resolved" }>> = {}): Entry =>
  ({ kind: "cause-resolved", review, cause: 1, resolution: "fix", reason: "it is wrong", task: null, direction: null, ...other });
const landed = (of: Commit, task = "T1"): Entry => ({ kind: "landed", how: "queue", task: idOf("task", task), commit: of });
const waived = (of: string, commit: Commit): Entry => ({ kind: "waiver-given", of, commit, reason: "not this year", direction: PROMPT });
const checked = (commit: Commit, value = "passed"): Entry => ({ kind: "evidence-recorded", step: 8, name: "release-check", value, failed: [], commit, file: null });

interface Other extends Partial<AskedReviews> {
  /** The seconds between one entry and the next. */
  readonly apart?: number;
}
async function reviewed(entries: readonly Entry[], { apart = 1, ...other }: Other = {}): Promise<Readonly<Record<ReviewQuestion, ReviewedQuestion>>> {
  const head = { core: CORE, session: idOf("session", SESSION), call: null, override: null };
  const moment = (seconds: number) => valueOf(timestampAt(1_798_704_000 + seconds));
  const run = stateOf({
    run: idOf("run", "a"), replyUses: new Map(), entries: entries.map((entry, index) => ({ ...head, at: moment(index * apart), entry })),
    begun: { core: CORE, session: head.session, at: moment(0), bionic: "3.0.0", plan: join(main, "a.plan.md"), project: main, recordFolder: join(main, "record"), beginsAgain: false },
  });
  const all = await questionsReviewed({ run, plan: planWith(EPIC), main, branch: await since("fix"), tests: [], ...other });
  const of = (question: ReviewQuestion): ReviewedQuestion => all.find((one) => one.question === question) ?? (() => { throw new Error(`no ${question}`); })();
  return { evidence: of("evidence"), adversarial: of("adversarial"), structure: of("structure") };
}
const readings = ({ links }: ReviewedQuestion): readonly Reading[] => links.flatMap((link) => (link.is === "reading" ? [link.reading] : []));
const told = (state: QuestionState): string => (state.is === "failing" ? `failing, waits for a ${state.waits}` : state.is === "not-covered" ? `not covered, owes a ${state.owes}` : state.is);
async function where(entries: readonly Entry[], other?: Other, question: ReviewQuestion = "evidence"): Promise<string> {
  return told(questionState((await reviewed(entries, other))[question]));
}

// ---- where a question stands

describe("where a question stands", () => {
  test("one that passed covers what it read, and not the code after it", async () => {
    const passed = (to: Commit) => page("pass.md", reading(at.base, to, "evidence", "pass"), "evidence", to, "pass");
    expect(await where([])).toBe("not-read");
    expect(await where([passed(at.fix)])).toBe("covered");
    expect(await where([passed(at.fix)], { branch: await since("prose") })).toBe("covered");
    expect(await where([passed(at.first)])).toBe("not covered, owes a reading");
    expect(await where([passed(at.fix)], { branch: null })).toBe("not covered, owes a reading");
  }, LIMIT);

  test("one that failed is answered by a later reading of its fixes, and by a waiver, and not for good by neither", async () => {
    const found = page("found.md", reading(at.base, at.first, "evidence", "flag", { causes: ["the total is wrong"] }), "evidence", at.first, "flag");
    const again = page("again.md", reading(at.first, at.fix, "evidence", "pass"), "evidence", at.fix, "pass");
    const made = resolved(found, { task: idOf("task", "T1") });
    expect(await where([found])).toBe("failing, waits for a decision");
    expect(await where([found, resolved(found)])).toBe("failing, waits for a fix");
    expect(await where([found, made, landed(at.fix)])).toBe("failing, waits for a confirming-reading");
    expect(await where([found, made, landed(at.fix), again])).toBe("covered");
    expect(await where([found, resolved(found), waived("evidence", at.fix)])).toBe("covered");
    expect(await where([found, resolved(found), waived("all", at.fix)])).toBe("covered");
    expect(await where([found, resolved(found), waived("structure", at.fix)])).toBe("failing, waits for a fix");
    // The same two in the other order: what was read after the waiver is not answered by it.
    expect(await where([waived("evidence", at.fix), found])).toBe("failing, waits for a decision");
    expect(await where([found, waived("evidence", at.fix)], { apart: 0 })).toBe("failing, waits for a decision");
    // What was given up is no fault of the reading any more.
    expect(await where([found, resolved(found, { resolution: "defer" })], { branch: await since("first") })).toBe("covered");
  }, LIMIT);

  test("a page that is gone, was changed, or has a fault makes its reading a failed one, whatever its entry says", async () => {
    const text = reading(at.base, at.fix, "evidence", "pass");
    const passed = page("changed.md", text, "evidence", at.fix, "pass");
    expect(await where([passed])).toBe("covered");
    writeFileSync(passed.file, text.replace("scope: piece", "scope: whole"));
    expect(await where([passed])).toBe("failing, waits for a fix");
    expect(await where([{ ...passed, file: file("none.md") }])).toBe("failing, waits for a fix");
    expect(await where([page("fault.md", text.replace("scope: piece", "scope: all"), "evidence", at.fix, "pass")])).toBe("failing, waits for a fix");
    expect(await where([page("other.md", text, "evidence", at.fix, "said well")])).toBe("failing, waits for a fix");
    // The entry says so of a question nobody is dealt.
    expect(await where([{ ...passed, question: "taste" }])).toBe("not-read");
  }, LIMIT);

  test("the code is read as a whole where the scale asks for it, and the evidence is not", async () => {
    const piece = (question: ReviewQuestion, scope = "piece") => page(`${question}.md`, reading(at.base, at.fix, question, "pass", { scope }), question, at.fix, "pass");
    const wave = { plan: planWith("scale: wave") };
    expect(await where([piece("structure")], wave, "structure")).toBe("not-read");
    expect(await where([piece("structure", "whole")], wave, "structure")).toBe("covered");
    expect(await where([piece("structure")], {}, "structure")).toBe("covered");
    expect(await where([piece("evidence")], wave)).toBe("covered");
  }, LIMIT);
});

// ---- what needs no reading

describe("what needs no reading", () => {
  const upTo = (to: Commit, question: ReviewQuestion = "evidence"): Entry => page(`to-${question}.md`, reading(at.base, to, question, "pass"), question, to, "pass");

  test("git's own merge of the integration branch needs none, and one that somebody wrote in or of another branch does", async () => {
    expect(await where([upTo(at.fix)], { branch: await since("merge") })).toBe("covered");
    expect(await where([upTo(at.fix)], { branch: await since("written") })).toBe("not covered, owes a reading");
    expect(await where([upTo(at.merge)], { branch: await since("written") })).toBe("not covered, owes a reading");
    expect(await where([upTo(at.written)], { branch: await since("written") })).toBe("covered");
    expect(await where([upTo(at.written)], { branch: await since("beside") })).toBe("not covered, owes a reading");
  }, LIMIT);

  test("a clean merge counts by the integration branch as it was last fetched, and by the local one where it never was", async () => {
    const own = await since("merge");
    const merged = (): Promise<string> => where([upTo(at.fix)], { branch: own });
    const fetched = git(main, "rev-parse", "refs/remotes/origin/main");
    git(main, "update-ref", "refs/remotes/origin/main", at.base);
    expect(await merged()).toBe("not covered, owes a reading");
    git(main, "update-ref", "-d", "refs/remotes/origin/main");
    expect(await merged()).toBe("covered");
    git(main, "update-ref", "refs/remotes/origin/main", fetched);
    expect(await merged()).toBe("covered");
  }, LIMIT);

  test("documents of the release need none once the release check passed at them or later", async () => {
    const { base, since: all } = await since("fix");
    const branch = { base, since: all.map((one) => (one.commit === at.fix ? { ...one, changes: "release-documents" as const } : one)) };
    expect(await where([upTo(at.first)], { branch })).toBe("not covered, owes a release-check");
    expect(await where([upTo(at.first), checked(at.fix)], { branch })).toBe("covered");
    expect(await where([upTo(at.first), checked(at.first)], { branch })).toBe("not covered, owes a release-check");
    expect(await where([upTo(at.first), checked(at.fix), checked(at.fix, "failed")], { branch })).toBe("not covered, owes a release-check");
    const further = { base, since: [...branch.since, { commit: at.prose, changes: "prose" as const }] };
    expect(await where([upTo(at.first), checked(at.prose)], { branch: further })).toBe("covered");
  }, LIMIT);

  test("what the principal ordered needs none after their waiver, and does after a reading", async () => {
    const plan = planWith(EPIC, "approval:D1");
    const decided = (direction: Extract<Entry, { kind: "decision-ruled" }>["direction"], ruling = "1"): readonly Entry[] => [
      { kind: "decision-put", decision: idOf("decision", "D1"), question: "Which one?", options: ["this", "that"], recommended: null, whole: null }, { kind: "decision-ruled", decision: idOf("decision", "D1"), ruling, settled: null, direction },
    ];
    const waiver = waived("evidence", at.first);
    expect(await where([waiver, landed(at.fix)], { plan })).toBe("not covered, owes a reading");
    expect(await where([...decided(PROMPT), waiver, landed(at.fix)], { plan })).toBe("covered");
    expect(await where([...decided(null), waiver, landed(at.fix)], { plan })).toBe("not covered, owes a reading");
    expect(await where([...decided(PROMPT, "no"), waiver, landed(at.fix)], { plan })).toBe("not covered, owes a reading");
    expect(await where([...decided(PROMPT), waiver, landed(at.fix)])).toBe("not covered, owes a reading");
    expect(await where([...decided(PROMPT), upTo(at.first), landed(at.fix)], { plan })).toBe("not covered, owes a reading");
  }, LIMIT);
});

// ---- what was recorded of a reading

test("a reading has the result and the findings that were recorded of it, whatever its page or another reading says", async () => {
  const one = page("one.md", reading(at.base, at.first, "evidence", "pass"), "evidence", at.first, "flag");
  const two = page("two.md", reading(at.first, at.fix, "evidence", "pass"), "evidence", at.fix, "pass");
  const found = (review: Entry & { kind: "review-recorded" }, title: string): Entry => ({ kind: "finding-recorded", review: review.digest, finding: 1, cause: 1, severity: "S2", reach: "on", title });
  const read = readings((await reviewed([one, two, found(one, "of the first"), found(two, "of the second")])).evidence);
  expect(read.map(({ result, findings }) => [result, ...findings.map(({ title }) => title)])).toEqual([["flag", "of the first"], ["pass", "of the second"]]);
}, LIMIT);

// ---- what was recorded of a cause

describe("what became of a cause", () => {
  const causesOf = async (entries: readonly Entry[]) => readings((await reviewed(entries)).evidence).map(({ causes }) => causes);

  test("is told by the page as it is now, and by what was decided on it under an earlier digest", async () => {
    const name = "twice.md";
    const first = reading(at.base, at.first, "evidence", "flag", { causes: ["the total is wrong"] });
    const one = page(name, first, "evidence", at.first, "flag");
    const made = resolved(one, { task: idOf("task", "T1") });
    const linked: Entry = { kind: "cause-linked", review: one.digest, cause: 1, task: idOf("task", "T3") };
    const sentence: Entry = { kind: "cause-sentence-given", review: one.digest, cause: 1, sentence: "A bill may be wrong." };
    const two = page(name, `${first}\n${reading(at.first, at.fix, "evidence", "flag", { causes: ["the total is still wrong"] })}`, "evidence", at.fix, "flag");
    const all = await causesOf([one, made, linked, sentence, landed(at.fix), landed(at.fix, "T3"), two]);
    expect(all).toMatchObject([
      [{ title: "the total is wrong", sentence: "A bill may be wrong.", resolution: { resolution: "fix" }, decidedOn: { title: "the total is wrong" }, fixes: [{ task: "T1", is: "made-for-it", commit: at.fix }, { task: "T3", is: "linked" }] }],
      [{ title: "the total is still wrong", review: two.digest, resolution: { review: one.digest }, decidedOn: { title: "the total is wrong" }, fixes: [{ task: "T1", is: "made-for-it" }, { task: "T3", is: "made-for-it" }] }],
    ]);
    expect(all.map((causes) => causes.length)).toEqual([1, 1]);
  }, LIMIT);

  test("an earlier entry has what the page says up to its commit where the page was put right since and recorded again", async () => {
    const wrong = reading(at.base, at.first, "evidence", "flag", { causes: ["a wrong word"] });
    const one = page("right.md", wrong, "evidence", at.first, "flag");
    const two = page("right.md", `${wrong.replace("a wrong word", "the right word")}${reading(at.first, at.fix, "evidence", "pass")}`, "evidence", at.fix, "pass");
    expect((await causesOf([one, two])).map((causes) => causes.map(({ title }) => title))).toEqual([["the right word"], []]);
    // One whose commit no reading of the page goes up to has nothing there.
    expect((await causesOf([{ ...one, commit: at.prose }, two])).map((causes) => causes.length)).toEqual([0, 0]);
  }, LIMIT);

  test("is waived where the principal waived every criterion it refutes after it was last to be fixed", async () => {
    const found = page("waived.md", reading(at.base, at.fix, "evidence", "flag", { causes: ["the total is wrong"] }), "evidence", at.fix, "flag");
    const isWaived = async (...entries: readonly Entry[]) => (await causesOf([found, ...entries]))[0]?.map((one) => one.waived);
    expect(await isWaived()).toEqual([false]);
    expect(await isWaived(waived("AC-1.1", at.fix))).toEqual([true]);
    expect(await isWaived(waived("AC-1.2", at.fix))).toEqual([false]);
    expect(await isWaived(resolved(found), waived("AC-1.1", at.fix))).toEqual([true]);
    expect(await isWaived(waived("AC-1.1", at.fix), resolved(found))).toEqual([false]);
  }, LIMIT);

  test("is fixed by what landed or was named for it since it was last decided, and a later decision takes an earlier fix back", async () => {
    const found = page("back.md", reading(at.base, at.first, "evidence", "flag", { causes: ["the total is wrong"] }), "evidence", at.first, "flag");
    const fixes = async (...entries: readonly Entry[]) => (await causesOf([found, ...entries]))[0]?.flatMap((one) => one.fixes.map(({ task }) => String(task)));
    const made = resolved(found, { task: idOf("task", "T1") });
    const linked = (task: string): Entry => ({ kind: "cause-linked", review: found.digest, cause: 1, task: idOf("task", task) });
    expect(await fixes(made, landed(at.fix))).toEqual(["T1"]);
    expect(await fixes(made, landed(at.fix), resolved(found, { reason: "it leaks still" }))).toEqual([]);
    expect(await fixes(linked("T3"), landed(at.fix, "T3"), resolved(found, { resolution: "defer" }))).toEqual([]);
    expect(await fixes(linked("T3"), resolved(found), landed(at.fix, "T3"))).toEqual(["T3"]);
    expect(await fixes(landed(at.fix, "T3"), resolved(found), linked("T3"))).toEqual(["T3"]);
    expect(await where([found, made, landed(at.fix)])).toBe("failing, waits for a confirming-reading");
    expect(await where([found, made, landed(at.fix), resolved(found, { reason: "it leaks still" })])).toBe("failing, waits for a fix");
  }, LIMIT);

  test("is asked about while the decision that would decide it is not ruled, by whichever digest its page then had", async () => {
    const name = "asked.md";
    const text = reading(at.base, at.first, "evidence", "flag", { causes: ["the total is wrong"] });
    const found = page(name, text, "evidence", at.first, "flag");
    const puts = (decision: string, number: number): Entry => ({
      kind: "decision-put", decision: idOf("decision", decision), question: "Does it ship?", options: ["yes", "no"], recommended: "no",
      whole: {
        form: "yes-or-no", holds: [], undoing: "easy", undoingWhy: "", principle: null, facts: [], why: "", changed: null, yes: "it ships", no: "it is fixed", recommends: "no",
        grants: [{ what: "cause", answer: "yes", cause: `${name}#${number}`, review: found.digest, number, resolution: "defer" }],
      },
    });
    const asked = async (...entries: readonly Entry[]) => (await causesOf([found, ...entries])).map(([one]) => one?.asked);
    const ruled: Entry = { kind: "decision-ruled", decision: idOf("decision", "D1"), ruling: "yes", settled: null, direction: PROMPT };
    expect(await asked(puts("D1", 1))).toEqual([idOf("decision", "D1")]);
    expect(await where([found, puts("D1", 1)])).toBe("failing, waits for a ruling");
    expect(await asked(puts("D1", 2))).toEqual([null]);
    expect(await asked(puts("D1", 1), ruled)).toEqual([null]);
    const later = page(name, `${text}\n${reading(at.first, at.fix, "evidence", "flag", { causes: ["the total is still wrong"] })}`, "evidence", at.fix, "flag");
    expect(await asked(puts("D1", 1), later)).toEqual([idOf("decision", "D1"), idOf("decision", "D1")]);
  }, LIMIT);

  test("where it is decided, the sentence goes before the decision, and only the principal's word lets the criteria it refutes go", () => {
    const review = digestOf(bytesOf("a page"));
    const one = { cause: { review, cause: 1, refutes: ["AC-1.1", "AC-1.2"] }, resolution: "defer", reason: "not this year", sentence: "A bill may be wrong.", direction: PROMPT, head: at.fix } as const;
    const [sentence, decision] = [{ kind: "cause-sentence-given", review, cause: 1, sentence: one.sentence }, { kind: "cause-resolved", review, cause: 1, resolution: "defer", reason: one.reason, task: null, direction: PROMPT }] as const;
    expect(decisionRecorded(one)).toEqual([sentence, decision, waived("AC-1.1", at.fix), waived("AC-1.2", at.fix)]);
    expect(decisionRecorded({ ...one, sentence: null, direction: null })).toEqual([{ ...decision, direction: null }]);
    expect(decisionRecorded({ ...one, sentence: null, resolution: "fix" })).toEqual([{ ...decision, resolution: "fix" }]);
  });

  test("a decision by the principal is theirs, and a page names another by the file its entry has", async () => {
    const one = page("named.md", reading(at.base, at.first, "evidence", "flag", { causes: ["the total is wrong"] }), "evidence", at.first, "flag");
    const two = page("names.md", `${reading(at.first, at.fix, "evidence", "flag", { causes: ["said otherwise"] })}restates: 1 record/named.md#1\n`, "evidence", at.fix, "flag");
    const all = await causesOf([one, resolved(one, { resolution: "defer", direction: PROMPT }), two]);
    expect(all).toMatchObject([[{ resolution: { resolution: "defer", direction: PROMPT } }], [{ resolution: null, restates: { file: file("named.md"), cause: 1 } }]]);
    expect(await where([one, resolved(one, { resolution: "defer", direction: PROMPT }), two])).toBe("covered");
  }, LIMIT);
});

test("a criterion is said to be met by the test a page names beside it, as the design names that test or once did", async () => {
  const table = "\n| AC | verdict | why |\n|---|---|---|\n| AC-1.1 | CONFIRMED | tests/a.test.ts § ONE |\n| AC-1.2 | CONFIRMED | tests/b.test.ts § TWO |\n| AC-1.3 | CONFIRMED | tests/c.test.ts § THREE |\n";
  const one = page("met.md", `${reading(at.base, at.fix, "evidence", "pass")}${table}`, "evidence", at.fix, "pass");
  const corrected: Entry = { kind: "criterion-test-changed", criterion: "AC-1.2", from: "tests/b.test.ts § TWO", to: "tests/b.test.ts § OTHER", why: null, direction: PROMPT };
  const [read] = readings((await reviewed([one, corrected], { tests: [{ file: "tests/a.test.ts", title: "ONE" }] })).evidence);
  expect(read?.criterionResults.map(({ criterion, test: named }) => [criterion, named?.title ?? null])).toEqual([["AC-1.1", "ONE"], ["AC-1.2", "TWO"], ["AC-1.3", null]]);
  expect([read?.from.commit, read?.scope]).toEqual([at.base, "piece"]);
}, LIMIT);

// What of an approval or of a limit is read from the words of a plan: the approvals its tasks wait for, the tasks that wait for one, the
// limits its head states, and the test a criterion says stands.
import "../../preload.ts";
import { expect, test } from "bun:test";
import { standingTestNamedIn } from "../../../payload/ts/domain/plan/criteria.ts";
import { readPlan, soundOf } from "../../../payload/ts/domain/plan/reader.ts";
import { limitsStated } from "../../../payload/ts/domain/steps/amendment.ts";
import { approvalsByName, approvalsWaitedFor, tasksWaitingFor, textOfTask } from "../../../payload/ts/domain/steps/approvals.ts";
import { documentOf } from "../../formats/documents/reading.ts";

const plan = (head: readonly string[], ...rows: readonly string[]) => documentOf([
  "---", ...head, "---", "## Tasks", "", "| id | step | kind | task | deps | size | serves | files |", "| --- | --- | --- | --- | --- | --- | --- | --- |", ...rows, "",
].join("\n"));
const waiting = (deps: string, size = "30") => soundOf(readPlan(plan([], "| T1 | 4 | build | Dig | approval:plan, approval:tools | 30 | - | a.ts |", `| T2 | 4 | build | Fill | ${deps} | ${size} | - | b.ts |`)));

test("the approvals a plan waits for are those its tasks name, each once, and only a yes to its name gives one that is no document and no decision", () => {
  const found = waiting("approval:tools, approval:D7, ext:rain, T1");
  expect(approvalsWaitedFor(found)).toEqual(["plan", "tools", "D7"]);
  expect(approvalsByName(found)).toEqual(["tools"]);
  expect(approvalsByName(waiting("T1, approval:release"))).toEqual(["tools", "release"]);
  expect(tasksWaitingFor("tools", found).map(({ id }) => String(id))).toEqual(["T1", "T2"]);
});
test("the text of a task changes with what it waits for, and not with its size", () => {
  const textOf = (deps: string, size?: string) => textOfTask(tasksWaitingFor("tools", waiting(deps, size))[1] ?? tasksWaitingFor("tools", waiting(deps, size))[0]!);
  expect(textOf("approval:tools", "90")).toBe(textOf("approval:tools"));
  expect(textOf("approval:tools, T1")).not.toBe(textOf("approval:tools"));
});
test("the limits a plan states are its allowances and how often a kind of task may be started, and a line that gives no kind and number states none", () => {
  const stated = (...head: readonly string[]) => { const document = plan(head); return limitsStated(document, soundOf(readPlan(document)).header); };
  const found = stated("passes: 2", "starts-raise: build: 20", "starts-raise: review 9", "starts-raise: many");
  expect([found.allowances["review-passes"], [...found.startsOfAKind]]).toEqual([2, [["build", 20], ["review", 9]]]);
  expect([...stated("passes: 2").startsOfAKind]).toEqual([]);
});
test("a test stands where its cell does not say before the title that it is new", () => {
  const named = { file: "tests/pond.test.ts", title: "it is deep" };
  expect(standingTestNamedIn("`tests/pond.test.ts` § it is deep")).toEqual(named);
  expect(standingTestNamedIn("`tests/pond.test.ts` § new: it is deep")).toEqual({ ...named, title: "new: it is deep" });
  expect(standingTestNamedIn("`tests/pond.test.ts` new § it is deep")).toBeNull();
});

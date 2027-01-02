// What the brief of a task says beside the plan's own cells: where its work is shown, what its shell tests read, which tools its text
// names, and the names its agent and its branch get.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { branchForTheTask, nameForTheTask, pathsOfATask, pinsIn, shellTestsOf, toolsNamedIn } from "../../../payload/ts/domain/agents/task-brief.ts";
import type { ReviewQuestion, Task } from "../../../payload/ts/domain/plan/types.ts";
import { idOf } from "../../formats/samples.ts";

const T1 = idOf("task", "T1");
interface Made {
  readonly kind?: Exclude<Task["kind"], "review">;
  readonly files?: readonly string[];
  readonly artifact?: string | null;
  readonly does?: string;
}
const cells = ({ files = [], artifact = null, does = "Dig the pond" }: Made) =>
  ({ id: T1, step: 4, does, needs: [], minutes: 30, serves: [], files: files.map((path) => ({ path, mergeable: false })), artifact, complexity: null } as const);
const made = ({ kind = "build", ...other }: Made = {}): Task => ({ ...cells(other), kind });
const review = (other: Made = {}): Task => ({ ...cells(other), kind: "review", questions: null });

describe("PATHS", () => {
  const folder = "record/w";
  const paths = (task: Task, pages: readonly (readonly [ReviewQuestion, readonly string[]])[] = []) => pathsOfATask(task, { folder, pages: new Map(pages) });

  const SHOWN: Readonly<Record<string, readonly [Task, string | null]>> = {
    "the file the plan names": [made({ artifact: "record/w/pond.md", files: ["record/w/T1.md"] }), "record/w/pond.md"],
    "the record that is named for the task, before another": [made({ artifact: "two words", files: ["record/w/other.md", "record/w/T1-pond.md"] }), "record/w/T1-pond.md"],
    "the first record it writes": [made({ files: ["a.ts", "record/w/other.md", "record/w/more.md"] }), "record/w/other.md"],
    "a record its words name": [made({ does: "Dig it, as `record/w/plan-of-it.md` says" }), "record/w/plan-of-it.md"],
    "none, where a task that builds names none": [made({ files: ["a.ts", "record/w/*.md"] }), null],
    "neither its progress nor the assumptions": [made({ files: ["record/w/T1.progress.md", "record/w/assumptions.md"] }), null],
    "a record of its own, where one that only looks names none": [made({ kind: "verify" }), "record/w/T1.md"],
  };
  for (const [what, [task, artifact]] of Object.entries(SHOWN)) test(`what shows the work is ${what}`, () => { expect(paths(task).artifact).toBe(artifact); });
  test("a record that the kind alone gives is one of the files the task may write, and its progress lies beside the run's records", () => {
    expect(paths(made({ kind: "walk", files: ["a.ts"] }))).toEqual({ files: ["a.ts", "record/w/T1.md"], artifact: "record/w/T1.md", progress: "record/w/T1.progress.md" });
    expect(paths(made({ files: ["record/w/dig.progress.md"] })).progress).toBe("record/w/dig.progress.md");
  });
  test("a question that was read on a later page goes on there, each question for itself, and for a review alone", () => {
    const files = ["record/w/critic-evidence.md", "record/w/critic-structure-2.md", "src/critic-evidence.md"];
    const pages = [["evidence", ["/p/record/w/critic-evidence.md", "/p/record/w/critic-evidence-12.md", "/p/record/w/critic-evidence-3.md"]]] as const;
    expect(paths(review({ files }), pages).files).toEqual(["record/w/critic-evidence-12.md", "record/w/critic-structure-2.md", "src/critic-evidence.md"]);
    expect(paths(made({ files }), pages).files).toEqual(files);
    expect(paths(review({ files }), [["evidence", ["/p/record/w/critic-evidence.md"]]]).files).toEqual(files);
  });
});

describe("TESTS", () => {
  test("the shell tests of a task are told by their names, each once, and no pattern is one", () => {
    expect(shellTestsOf({ files: ["tests/a.test.sh", "b.test.sh", "tests/more/a.test.sh", "tests/*.test.sh", "tests/.test.sh", "a.test.ts"] })).toEqual(["a.test.sh", "b.test.sh"]);
  });
  test("what a test reads is said in the comment it begins with, and a line further down that looks the same says nothing", () => {
    expect(pinsIn({ raw: "#!/bin/sh\n\n# pins: a.ts  lib/b.sh\n# of the pond\n# pins:\tc.ts\n# pins:none.ts\necho\n# pins: d.ts\n" })).toEqual(["a.ts", "lib/b.sh", "c.ts"]);
    expect(pinsIn({ raw: "# pins: a.ts" })).toEqual(["a.ts"]);
    expect(pinsIn({ raw: "" })).toEqual([]);
  });
});

describe("NAMES", () => {
  test("an agent has the name of its task, and one that is started again the first that nobody had", () => {
    expect([[], ["T2"], ["T1"], ["T1", "T1-r3"], ["T1", "T1-r2", "T1-r3"]].map((taken) => nameForTheTask({ id: T1 }, taken))).toEqual(["T1", "T1", "T1-r2", "T1-r2", "T1-r4"]);
  });
  test("a branch is named by the numbers of the epic and the run, by the whole name where one has none, and by the task", () => {
    const branch = (run: string, epic: string | null): string => branchForTheTask({ id: T1 }, { run: idOf("run", run), epic });
    expect([branch("wave-03-ponds", "epic-24-water"), branch("wave-03", "plans/epic-24-water"), branch("wave-3-ponds", null), branch("ponds", "water")]).toEqual(["wt/24-03-T1", "wt/24-03-T1", "wt/3-T1", "wt/water-ponds-T1"]);
  });
  test("a tool is named in a text by the whole name Claude gives it, with the plugin's before it or not", () => {
    expect(toolsNamedIn({ raw: "Call mcp__plugin_bionic_bionic__task_show, then `mcp__bionic__landing_set-check`. task_drop is none, and mcp__other__task_add neither." })).toEqual(["task_show", "landing_set-check"]);
  });
});

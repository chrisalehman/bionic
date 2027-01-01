// A plan is read as the shell reads it: what each setting of its header says, what each cell of its tasks says, which of them are a
// fault, and what its scale sets. What the shell refuses a plan for beside that is another comparison's.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { readPlan } from "../../payload/ts/domain/plan/reader.ts";
import { rules } from "../../payload/ts/domain/plan/rules.ts";
import type { Dependency, FullTestRuns, Plan, PlanFault, PlanReading, Task } from "../../payload/ts/domain/plan/types.ts";
import { GROWTH_LIMITS, SCALES } from "../../payload/ts/formats/documents/head.ts";
import { KINDS } from "../../payload/ts/formats/documents/tasks-table.ts";
import { FINAL_BUILD } from "../../tools/ts/recorded.ts";
import { documentOf, printed } from "../formats/documents/reading.ts";
import { plans, row } from "./plans.ts";
import { comparison } from "./tool.ts";

const LIBRARIES = ["run.sh", "plan-read.sh", "plan.sh", "units.sh", "proof.sh", "scale.sh"].map((name) => `payload/scripts/lib/${name}`);
const given = (text: string) => ({ files: { "a.plan.md": text } });

const planOf = (reading: PlanReading): Plan => (reading.valid ? reading.plan : reading.sound);
const faultsOf = (reading: PlanReading): readonly PlanFault[] => (reading.valid ? [] : reading.faults);

// ---- the header of both sides, as the same lines

const WORDS = ["intent", "rigor", "scale", "walk", "architecture"] as const;
const TEXTS = [["epic", "epic"], ["wave", "wave"], ["base", "base-sha"], ["requirements", "requirements"], ["design", "spec"], ["release", "release"], ["deployTarget", "deploy_target"]] as const;
const [ofScale, byDefault] = rules;
const landings = (runs: FullTestRuns): string => (runs.when === "after-landings" ? String(runs.count) : runs.when === "never" ? "no" : "end");

function headerOf(reading: PlanReading): string {
  const { header } = planOf(reading);
  /** What was written at a setting and is none of its words, which the shell gives back as it stands. */
  const wrong = (setting: string): PlanFault | undefined => faultsOf(reading).find((fault) => fault.in.part === "header" && fault.in.setting === setting);
  const amount = (value: number | null, setting: string): string => (wrong(setting) === undefined ? String(value ?? "-") : "?");
  return printed([
    ...WORDS.map((name) => `${name} ${header[name] ?? wrong(name)?.found ?? ""}`), ...TEXTS.map(([name]) => `${name} ${header[name] ?? ""}`),
    `workingBranch ${header.workingBranch ?? ""}`, `integrationBranch ${header.integrationBranch ?? ""}`, `full ${landings(byDefault.decide(header.fullTestRuns))}`,
    ...header.goals.map(({ theme, measure, readFrom }) => `${theme}\t${measure ?? ""}\t${readFrom ?? "-"}`),
    ...GROWTH_LIMITS.map((name) => `${name} ${amount(header.allowances[name], `overrun-${name}`)}`),
    `passes ${amount(header.allowances["review-passes"], "passes")}`, `spend ${amount(header.allowances["live-spend"], "live-spend")}`,
  ]);
}
/** The plan with the settings of its head in the other order, so that of two lines of one setting the last is taken. */
function turned(text: string): string {
  const lines = text.split("\n");
  const end = lines.indexOf("---", 1);
  return end === -1 ? text : [...lines.slice(0, 1), ...lines.slice(1, end).toReversed(), ...lines.slice(end)].join("\n");
}

// ---- the tasks of both sides, as the same lines

const CRITERIA = ["AC-1.1", "AC-2.1", "REQ-1", "REQ-7"];
/** The plan with these criteria and no others, since the shell says which tasks serve a criterion only where the plan's table of tests has it. */
const withCriteria = (text: string): string =>
  [text.replace(/^(##[ \t]+)(?=(?:Test|Eval) design)/gim, "$1Once "), "## Test design", "", row(["criterion", "test type", "test"]), row(["---", "---", "---"]), ...CRITERIA.map((id) => row([id, "unit", "a"])), ""].join("\n");

interface Shown {
  readonly id: string;
  readonly step: number;
  readonly kind: string;
  readonly task: string;
  readonly minutes: string;
  readonly questions: string;
  readonly role: string;
  readonly waits: readonly string[];
  readonly files: readonly string[];
  readonly artifact: string;
}
const lineOf = (one: Shown): string => JSON.stringify({ ...one, waits: one.waits.toSorted() });

/** What is wrong in a task, in the words both sides give it. */
function faultOf({ in: where, why, found }: PlanFault): readonly string[] {
  if (where.part === "tasks") return [`missing ${where.column}`];
  if (where.part !== "task") return [];
  const wrong = ((): string => {
    switch (where.column) {
      case null: return "too many cells";
      case "id": return why === "given-twice" ? "again" : "id";
      case "deps": return `waits for ${found}`;
      case "task": return why === "out-of-place" ? "questions of no review" : "questions";
      default: return `${where.column} ${found ?? "(empty)"}`;
    }
  })();
  return [`${where.task}: ${wrong}`];
}
const waitOf = (need: Dependency): string => (need.on === "task" ? need.task : need.on === "approval" ? `approval:${need.name}` : need.on === "outside" ? `ext:${need.name}` : need.on);
const wordOf = (kind: Task["kind"]): string => Object.entries(KINDS).find(([, one]) => one === kind)?.[0] ?? "";
/** The shell gives a task to one of two roles by its mark, and only where its kind is one of these. */
const MARKED: readonly string[] = ["build", "test", "correction"];

function tasksOf(reading: PlanReading): string {
  const tasks = [...planOf(reading).tasks.values()];
  return printed([
    ...faultsOf(reading).flatMap(faultOf).sort(),
    ...tasks.map((task) => lineOf({
      id: task.id, step: task.step, kind: wordOf(task.kind), task: task.does, minutes: String(task.minutes ?? ""), questions: task.kind === "review" ? task.questions?.join(",") ?? "" : "",
      role: !MARKED.includes(task.kind) || task.complexity === null ? "" : task.complexity === "complex" ? "senior-implementor" : "implementor",
      waits: [...new Set(task.needs.map(waitOf))], files: task.files.map(({ path, mergeable }) => `${path}${mergeable ? "" : "!"}`), artifact: task.artifact ?? "",
    })),
    ...CRITERIA.map((id) => `${id} ${tasks.filter(({ serves }) => serves.includes(id)).map((task) => task.id).join(",")}`),
  ]);
}

/** What the shell accuses a table of. With null it is of a rule on more than one cell, which is no matter of reading them. */
const ACCUSED: readonly (readonly [RegExp, string | null])[] = [
  [/^## Tasks: missing column (.*)$/, "missing $1"], [/^(.*): id does not match .*$/, "$1: id"], [/^(.*): duplicate id$/, "$1: again"], [/^(.*): step (.*) is outside 3-9$/, "$1: step $2"],
  [/^(.*): kind (.*) is not one of .*$/, "$1: kind $2"], [/^(.*): task declares questions: .*; only a review row is dealt questions$/, "$1: questions of no review"],
  [/^(.*): task declares questions: .*, which is no list of questions: .*$/, "$1: questions"], [/^(.*): dep (.*) names no row in the table$/, "$1: waits for $2"], [/^(.*): \d+ cells for \d+ columns .*$/, "$1: too many cells"],
  [/: a correction row comes after the merge: /, null], [/: read cycle through /, null], [/; the order is build, regression, review, release: /, null], [/^## Tasks: no table found /, null],
];
function accusation(line: string): readonly string[] {
  const [pattern, form] = ACCUSED.find(([one]) => one.test(line)) ?? [];
  if (pattern === undefined || form === undefined) throw new Error(`the shell accuses a plan of what is not foreseen: ${line}`);
  return form === null ? [] : [line.replace(pattern, form).replace(/^missing Files$/, "missing files")];
}

/** The shell reads every row and says beside it which are wrong. The sound ones here are those it accuses of nothing, less those that wait for a row whose id it accuses. */
function shellTasks(out: string): string {
  const lines = out.split("\n").map((line) => line.split("\t"));
  const of = (name: string): readonly (readonly string[])[] => lines.filter(([first]) => first === name).map((line) => line.slice(1));
  const faults = of("fault").flatMap(([line = ""]) => accusation(line));
  const accused = new Set(faults.map((fault) => fault.slice(0, fault.indexOf(": "))));
  const noId = new Set(faults.filter((fault) => fault.endsWith(": id")).map((fault) => fault.slice(0, -": id".length)));
  const cells = (name: string, id: string): readonly string[] => of(name).filter(([own]) => own === id).map(([, cell = ""]) => cell);
  const sound = of("row").flatMap(([id = "", step = "", kind = "", task = ""]) => {
    const [, all = "", implied = ""] = of("waits").find(([own]) => own === id) ?? [];
    const waits = [...new Set(all.split(","))].filter((token) => token !== "" && !implied.split(",").includes(token));
    if (accused.has(id) || waits.some((token) => noId.has(token))) return [];
    const [artifact = ""] = cells("artifact", id);
    return [{
      id, step: Number(step), kind, task, minutes: cells("minutes", id)[0] ?? "", questions: cells("questions", id)[0] ?? "", role: cells("role", id)[0] ?? "", waits, files: cells("file", id),
      // Where the shell looks for the file it passes over these words.
      artifact: artifact === "none" || !/[A-Za-z0-9]/.test(artifact) ? "" : artifact,
    }];
  });
  const ids = sound.map(({ id }) => id);
  return printed([
    ...faults.toSorted(), ...sound.map(lineOf),
    ...CRITERIA.map((id) => `${id} ${(of("serves").find(([own]) => own === id)?.[1] ?? "").split(",").filter((task) => ids.includes(task)).join(",")}`),
  ]);
}

// ---- the comparisons

describe("PLAN", () => {
  test("the plans compared are valid and not, and their sound tasks are of every kind", () => {
    const readings = plans.map((text) => readPlan(documentOf(text)));
    expect(readings.filter(({ valid }) => valid).length).toBeGreaterThan(20);
    expect(readings.filter(({ valid }) => !valid).length).toBeGreaterThan(20);
    const tasks = readings.flatMap((reading) => [...planOf(reading).tasks.values()]);
    expect(tasks.length).toBeGreaterThan(200);
    expect(new Set(tasks.map(({ kind }) => kind))).toEqual(new Set(Object.values(KINDS)));
  });

  test("among them an amount stands with commas, twice, with nothing after it, and with what is no number", () => {
    const amounts: ReadonlySet<string> = new Set(["passes", "live-spend", ...GROWTH_LIMITS.map((limit) => `overrun-${limit}`)]);
    const statedIn = plans.flatMap((text) => {
      const stated = documentOf(text).head.stated.filter(({ key }) => amounts.has(key));
      return [...amounts].map((setting) => stated.filter(({ key }) => key === setting).map(({ words }) => words));
    });
    const first = statedIn.flatMap(([words]) => words ?? []);
    for (const form of [/^[0-9]+,[0-9]+$/, /^$/, /^[^0-9]+$/]) expect(first.filter((words) => form.test(words)).length).toBeGreaterThan(10);
    expect(statedIn.filter((lines) => lines.length > 1).length).toBeGreaterThan(10);
  });

  describe("header", () => comparison<string, string>({
    commit: FINAL_BUILD, load: LIBRARIES, inputs: plans, given,
    ask: `
      p=a.plan.md; head="$(plan_read_header $p)"
      for k in ${WORDS.join(" ")}; do printf '%s %s\\n' "$k" "$(if [ "$k" = scale ]; then plan_scale $p; else plan_header_value "$head" "$k"; fi)"; done
      ${TEXTS.map(([name, key]) => `printf '%s %s\\n' ${name} "$(plan_header_value "$head" ${key})"`).join("; ")}
      echo "workingBranch $(plan_working_branch $p)"; echo "integrationBranch $(plan_integration_branch $p)"; echo "full $(plan_regression_at $p)"
      plan_goals $p
      plan_budgets $p | awk '{ print $1, $3 }'
      # Where the header says nothing the shell may put an amount of its own, which is not the plan's.
      amount() { if ! plan_header_value "$head" "$2" >/dev/null; then echo "$1 -"; elif v="$(allowance_value $p "$2")"; then echo "$1 \${v% *}"; else echo "$1 ?"; fi; }
      amount passes passes; amount spend live-spend`,
    read: ({ out }) => out,
    ours: (text) => headerOf(readPlan(documentOf(text))),
    // Of two lines of one setting it takes the last.
    fault: (text) => headerOf(readPlan(documentOf(turned(text)))),
  }));

  describe("tasks", () => comparison<string, string>({
    commit: FINAL_BUILD, load: LIBRARIES, inputs: plans, given: (text) => ({ files: { "a.plan.md": text, "b.plan.md": withCriteria(text) } }),
    // Two of these readings stand inside a larger function of the shell, so their lines are taken out of its file and run alone.
    ask: `
      p=a.plan.md; lib="$SHELL_TREE/payload/scripts/lib"
      rows="$(_units_read_table $p | sed 1d)"
      [ -z "$rows" ] || while IFS= read -r row; do
        units_field_v id "$row" id; units_field_v kind "$row" kind; units_field_v task "$row" task
        printf 'row\\t%s\\n' "$row"
        printf 'questions\\t%s\\t%s\\n' "$id" "$(units_questions "$row")"
        printf 'role\\t%s\\t%s\\n' "$id" "$(units_kind_role "$kind" "$task")"
      done <<< "$rows"
      plan_row_minutes $p | sed 's/^/minutes\t/'
      plan_read_waits $p | awk -F'\\t' '$2 == "kind" { print "waits\\t" $1 "\\t" $4 "\\t" $5 }'
      plan_read_criterion_task b.plan.md | sed 's/^/serves\t/'
      printf '%s\\n' "$rows" | awk -F'\\t' '$1 != "" { m = split($9, a, ","); for (k = 1; k <= m; k++) {
        '"$(sed -n '/^ *e = a\\[k\\]; gsub(/,/ continue$/p' "$lib/plan-read.sh")"'
        print "file\\t" $1 "\\t" e } }'
      plan_read_rows $p Tasks | awk -F'\\t' '{ split("", c); for (k = 1; k <= NF; k++) { i = index($k, "="); if (!(substr($k, 1, i - 1) in c)) c[substr($k, 1, i - 1)] = substr($k, i + 1) }
        '"$(sed -n '/^ *e = c\\["artifact"\\]/p' "$lib/units.sh")"'
        print "artifact\\t" c["id"] "\\t" e }'
      units_validate $p | sed 's/^/fault\t/'
      :`,
    read: ({ out }) => shellTasks(out),
    ours: (text) => tasksOf(readPlan(documentOf(text))),
    // A file git cannot merge is read as one it can.
    fault: (text) => tasksOf(readPlan(documentOf(text.replaceAll("!", "")))),
  }));

  describe("scale", () => {
    const COLUMNS = ["patrol", "rigor", "writers", "regression", "branch", "dealing"] as const;
    const cellOf = (scale: (typeof SCALES)[number], column: (typeof COLUMNS)[number]): string => {
      const { monitored, rigor, writersAtMost, fullTestRuns, workingBranch, wholeReviewed } = ofScale.decide(scale);
      const usual = landings(fullTestRuns) === landings(byDefault.decide(null));
      const cells = {
        patrol: monitored ? "yes" : "no", rigor, writers: String(writersAtMost ?? "uncapped"), branch: workingBranch ?? "any", dealing: wholeReviewed ? "piece+whole" : "piece",
        // The cell is the word a new plan is given, and `yes` stands for the usual number of landings.
        regression: usual ? "yes" : landings(fullTestRuns),
      };
      return `${cells[column]}\n`;
    };
    comparison<readonly [(typeof SCALES)[number], (typeof COLUMNS)[number]], string>({
      commit: FINAL_BUILD, load: LIBRARIES, inputs: SCALES.flatMap((scale) => COLUMNS.map((column) => [scale, column] as const)), given: (args) => ({ args }),
      ask: "scale_cell \"$1\" \"$2\"",
      read: ({ out }) => out,
      ours: ([scale, column]) => cellOf(scale, column),
      // Every scale sets what a wave does.
      fault: ([, column]) => cellOf("wave", column),
    });
  });
});

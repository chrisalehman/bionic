// The header of a plan: what each setting of the document's head means to a run.
import { trimmed } from "../../core/text/blanks.ts";
import type { HeadValues } from "../../formats/documents/head.ts";
import type { WrittenDocument } from "../../formats/documents/written-document.ts";
import { USUAL_FULL_TEST_RUNS } from "./scales.ts";
import type { FullTestRuns, Goal, PlanFault, PlanHeader } from "./types.ts";

/** The settings that take certain words alone. The reading of the head has settled already which words are one. */
const OF_CERTAIN_WORDS: ReadonlySet<string> = new Set<keyof HeadValues>(["intent", "rigor", "scale", "walk", "architecture", "regression"]);
/** Each allowance a header states, and its setting. */
const ALLOWANCE_SETTINGS = {
  code: "overrun-code",
  comment: "overrun-comment",
  tests: "overrun-tests",
  tools: "overrun-tools",
  "review-passes": "passes",
  "live-spend": "live-spend",
} as const satisfies Record<keyof PlanHeader["allowances"], keyof HeadValues>;

export function readHeader({ head, faults }: WrittenDocument): { readonly header: PlanHeader; readonly faults: readonly PlanFault[] } {
  const { values } = head;
  const allowance = (name: keyof typeof ALLOWANCE_SETTINGS): number | null => numberIn(values[ALLOWANCE_SETTINGS[name]] ?? "");
  const header: PlanHeader = {
    intent: values.intent,
    rigor: values.rigor,
    scale: values.scale,
    epic: values.epic,
    wave: values.wave,
    base: values["base-sha"],
    workingBranch: branchIn(values["working-branch"] ?? ""),
    integrationBranch: branchIn(values["integration-branch"] ?? ""),
    requirements: values.requirements,
    design: values.spec,
    release: values.release,
    walk: values.walk,
    architecture: values.architecture,
    fullTestRuns: fullTestRunsIn(values.regression),
    deployTarget: values.deploy_target,
    allowances: {
      code: allowance("code"), comment: allowance("comment"), tests: allowance("tests"), tools: allowance("tools"),
      "review-passes": allowance("review-passes"), "live-spend": allowance("live-spend"),
    },
    goals: values.goals.flatMap(goalsIn),
  };
  const ofWords = faults.flatMap((fault): readonly PlanFault[] => (fault.how === "not-a-value" && OF_CERTAIN_WORDS.has(fault.key)
    ? [{ line: fault.line, in: { part: "header", setting: fault.key }, why: "not-understood", found: fault.part }] : []));
  const ofNumbers = Object.values(ALLOWANCE_SETTINGS).flatMap((setting): readonly PlanFault[] => {
    const stated = head.stated.find(({ key }) => key === setting);
    if (stated === undefined || numberIn(stated.words) !== null) return [];
    const nothing = stated.words === "";
    return [{ line: stated.line, in: { part: "header", setting }, why: nothing ? "missing" : "not-understood", found: nothing ? null : stated.words }];
  });
  return { header, faults: [...ofWords, ...ofNumbers].toSorted((a, b) => (a.line ?? 0) - (b.line ?? 0)) };
}

/** A whole number, which a person may write with a comma between its thousands. */
function numberIn(words: string): number | null {
  const figures = words.replaceAll(",", "");
  return /^[0-9]+$/.test(figures) ? Number(figures) : null;
}

/** A branch is named by the first word. One quotation mark on each side of that word is no part of it, though the head has taken off those about the whole. */
function branchIn(words: string): string | null {
  const name = words.replace(/[ \t\v\f\r].*$/s, "").replace(/^["']/, "").replace(/["']$/, "");
  return name === "" ? null : name;
}

function fullTestRunsIn(said: HeadValues["regression"]): FullTestRuns | null {
  switch (said) {
    case null: return null;
    case "no": return { when: "never" };
    case "end": return { when: "end" };
    case "yes": return USUAL_FULL_TEST_RUNS;
    default: return { when: "after-landings", count: said };
  }
}

const BEFORE_THE_MEASURE = " · ";
/** The last words of a measure, in round brackets, say where its figure is read. */
const WHERE_IT_IS_READ = /^(.*?)[ \t]*\(([^()]*)\)$/s;
/** The goals of one line, which a `;` stands between. */
const goalsIn = (words: string): readonly Goal[] => words.split(";").map(trimmed).filter((goal) => goal !== "").map((goal) => {
  const end = goal.indexOf(BEFORE_THE_MEASURE);
  if (end === -1) return { theme: goal, measure: null, readFrom: null };
  const said = goal.slice(end + BEFORE_THE_MEASURE.length);
  const [, measure = said, readFrom = null] = WHERE_IT_IS_READ.exec(said) ?? [];
  return { theme: goal.slice(0, end), measure, readFrom };
});

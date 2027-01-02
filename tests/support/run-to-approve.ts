// A run at its beginning whose four documents are sound, so that each can be put to the principal: the configuration, the pages of the
// requirements and of the design, and the plan. A test writes over the one it is about.
import { readFileSync } from "node:fs";
import { join } from "node:path";
import type { Timestamp } from "../../payload/ts/core/time.ts";
import { digestOf } from "../../payload/ts/core/text/digest.ts";
import { type RunEntry, runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { valueOf } from "./value-of.ts";
import { read } from "../../payload/ts/formats/format.ts";
import { idOf } from "../formats/samples.ts";
import type { World } from "../start/planted.ts";
import { git } from "./host.ts";
import { keepLines, keptAt, lineOf, SESSION } from "./recorded-session.ts";
import { at } from "./rule-cases.ts";
import { beginRun, keepInRun, planAt, put, repositoryWorld, RUN } from "./run-on-disk.ts";

type Entry = RunEntry["entry"];
export const CONFIGURATION = "regression-command: sh all-tests.sh\n";
export const REQUIREMENTS = "---\nscale: task\n---\n## Goal\n\nA pond that holds water.\n\n## Water\n\n### REQ-1 — It is deep\n\nprovenance: asked by the owner\n\n- AC-1.1 It is two metres deep.\n- AC-1.2 It looks well.\n";
export const DESIGN = [
  "---", "scale: task", "---", "## Goal", "", "Dig it by hand.", "", "## Design", "", "### Component boundaries", "", "- Dig it by hand (D1; REQ-1).", "",
  "## Test design", "", "| requirement | approach | criterion | test-type | test | fails-when |", "| --- | --- | --- | --- | --- | --- |",
  "| REQ-1 | dig | AC-1.1 | unit | `tests/pond.test.ts` new § it is deep | the pond is flat |", "| REQ-1 | dig | AC-1.2 | human | the owner looks at it | it looks ill |", "",
].join("\n");
export interface Plan {
  /** Lines of the head beside those a sound one has. */
  readonly head?: readonly string[];
  readonly tasks?: readonly string[];
  readonly after?: readonly string[];
}
export const TASKS = ["| T1 | 4 | build | Dig the pond adds: 40 tests-adds: 20 | - | 30 | REQ-1 | src/pond.ts | - |", "| T2 | 8 | document | Write of it | approval:deploy-window | 20 | REQ-1 | guide.md | - |"];
export const planText = (base: string, { head = [], tasks = TASKS, after = [] }: Plan = {}): string => [
  "---", "canonical_sdlc_version: 15", "scale: task", "rigor: double", "multi_agent: true", "working-branch: main", `base-sha: ${base}`, "requirements: docs/requirements.md", "spec: docs/design.md",
  "architecture: exempt", "architecture-reason: one file", "walk: exempt", "fix-forecast: 2", "overrun-code: 50", "overrun-tests: 40", "passes: 1", ...head, "---",
  "## Goal", "", "A pond that holds water.", "", "## Tasks", "",
  "| id | step | kind | task | deps | size | serves | files | artifact |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- |", ...tasks, "",
  "## T1 — Dig the pond", "", "reuse: searched 'pond' in src · none fits: there is no pond yet", "", ...after, "",
].join("\n");

export const requirementsAt = ({ project }: World): string => join(project, "docs/requirements.md");
export const designAt = ({ project }: World): string => join(project, "docs/design.md");
export const configurationAt = ({ project }: World): string => join(project, ".bionic/config.yaml");
export const fileAt = { step0: configurationAt, step1: requirementsAt, step2: designAt, plan: planAt } as const;
export const digestAt = (path: string) => digestOf(new Uint8Array(readFileSync(path)));
export const headOf = ({ project }: World) => idOf("commit", git(project, "rev-parse", "HEAD"));

/** The run is the session's own, with these entries in its record after it began. */
export function runToApprove(entries: readonly (Entry | readonly [Timestamp, Entry])[] = [], plan: Plan = {}): World {
  const one = repositoryWorld();
  put(configurationAt(one), CONFIGURATION);
  put(requirementsAt(one), REQUIREMENTS);
  put(designAt(one), DESIGN);
  beginRun(one, at(0), planText(headOf(one), plan));
  for (const entry of entries) keepInRun(one, "kind" in entry ? at(1) : entry[0], ["kind" in entry ? entry : entry[1]]);
  keepLines(one, [lineOf(at(0), { kind: "session-activated", page: "canonical-sdlc" }), lineOf(at(0), { kind: "session-plan-set", plan: planAt(one), run: idOf("run", RUN) })]);
  return one;
}
/** The whole record of the run, with who made each entry. */
export const recordOf = (one: World): readonly RunEntry[] => valueOf(read(runRecord, { ok: true, value: new Uint8Array(readFileSync(keptAt(one, runRecord.place, { run: RUN }))) })).entries;
/** A file of the protected store, and null where it is not there. */
export { SESSION };

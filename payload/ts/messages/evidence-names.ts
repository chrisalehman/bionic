// What each kind of evidence is called in a sentence, for every tool that names one.
import type { EvidenceName } from "../domain/evidence/types.ts";

const NAMES: Readonly<Record<EvidenceName | "walk" | "review", string>> = {
  "task": "a task", "landing-check": "the check of a landing", "full-test-run": "a full test run", "timed-test-run": "the timed tests", "criterion": "a measurement", "release-check": "the release check",
  "earlier-failure": "a test that failed before the run began", "walk": "a walk", "review": "a review",
  "cleanup": "the tidying up", "temporary-files-removed": "the removal of the temporary files", "tasks-done": "the end of every task", "delivered": "the delivery", "archived": "the archive of the run",
  "deployed": "the deployment", "verified": "the look at what was deployed", "monitored": "the watch over what was deployed",
};
const byName: Readonly<Record<string, string>> = NAMES;
/** An entry of a later bionic may have a name that is not known here, and goes by it. */
export const evidenceInWords = ({ kind }: { readonly kind: string }): string => byName[kind] ?? kind;

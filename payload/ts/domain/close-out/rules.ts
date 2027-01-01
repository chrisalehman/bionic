// The rules on how a run ends.
import { correctionRules } from "./correction.ts";
import { listOfChangesRules } from "./list-of-changes.ts";
import { pullRequestRules } from "./pull-request.ts";
import { releaseCheckRules } from "./release-check.ts";
import { releaseRules } from "./release.ts";

export const rules = [...releaseRules, ...releaseCheckRules, ...listOfChangesRules, ...pullRequestRules, ...correctionRules] as const;

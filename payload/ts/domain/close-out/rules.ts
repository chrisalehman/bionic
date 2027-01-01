// The rules on how a run ends.
import { archiveRules } from "./archive.ts";
import { beforeRules } from "./before.ts";
import { closeOutCallRules } from "./calls.ts";
import { continuationRules } from "./continuation.ts";
import { correctionRules } from "./correction.ts";
import { endingRules } from "./ending.ts";
import { handoffRules } from "./handoff.ts";
import { issueRules } from "./issues.ts";
import { lastingDocumentRules } from "./lasting-documents.ts";
import { listOfChangesRules } from "./list-of-changes.ts";
import { pullRequestRules } from "./pull-request.ts";
import { releaseCheckRules } from "./release-check.ts";
import { releaseRules } from "./release.ts";
import { reopeningRules } from "./reopening.ts";

export const rules = [
  ...releaseRules, ...releaseCheckRules, ...listOfChangesRules, ...pullRequestRules, ...correctionRules,
  ...closeOutCallRules, ...beforeRules, ...endingRules, ...issueRules, ...continuationRules, ...archiveRules,
  ...handoffRules, ...reopeningRules, ...lastingDocumentRules,
] as const;

// The table of formats: every kind of file the store keeps. A kind's name, version, form and place stand in its own module and are read
// from it here. Why each must outlast the core's process is said in `rules/reasons.tsv`, one line to a kind.
import { agentJoin } from "./claims/agent-join.ts";
import { closeOutCall } from "./claims/close-out-call.ts";
import { consentUse } from "./claims/consent-use.ts";
import { consents } from "./claims/consents.ts";
import { documentCopy } from "./claims/document-copy.ts";
import { overrideUse } from "./claims/override-use.ts";
import { replyUse } from "./claims/reply-use.ts";
import { runBegun } from "./claims/run-begun.ts";
import { stopRequestUse } from "./claims/stop-request-use.ts";
import { toolCallClaim } from "./claims/tool-call-claim.ts";
import { renderedDocument } from "./documents/rendered-document.ts";
import type { Format } from "./format.ts";
import { admissionRecord } from "./home-store/admission-record.ts";
import { coresInUse } from "./home-store/cores-in-use.ts";
import { liveSession } from "./home-store/live-session.ts";
import { machineSettings } from "./home-store/machine-settings.ts";
import { measuredCosts } from "./home-store/measured-costs.ts";
import { monitorPass } from "./home-store/monitor-pass.ts";
import { turnRequest } from "./home-store/turn-request.ts";
import { runRecord } from "./records/run-record.ts";
import { sessionRecord } from "./records/session-record.ts";
import { testRuns } from "./records/test-runs.ts";
import { toolCall } from "./records/tool-call.ts";
import { worktreeOwner } from "./records/worktree-owner.ts";

export const formats: readonly Format[] = [
  // the protected store
  runRecord, runBegun, closeOutCall, documentCopy,
  sessionRecord, toolCall, toolCallClaim, agentJoin,
  worktreeOwner, testRuns,
  overrideUse, replyUse, stopRequestUse, consents, consentUse,
  // the state folder
  renderedDocument, monitorPass, turnRequest,
  // the home store
  admissionRecord, coresInUse, measuredCosts, machineSettings, liveSession,
];

// What the event after a shell command that failed does: it keeps that the session's shell reports a failure, and how a run of the tests
// ended. It can refuse nothing, and the harness goes on where it is lost.
import type { FailedShellCommand, ShellCommandCall } from "../../core/calls.ts";
import type { AddedContext } from "../../domain/declared.ts";
import type { Working } from "../apply.ts";
import { type EndedShellCall, shellCallEnded } from "../shell-call-ended.ts";

export interface ReportedFailure extends Pick<EndedShellCall, "session" | "toolCall" | "folder"> {
  readonly shellCommand: Pick<ShellCommandCall, "command">;
  readonly failure: FailedShellCommand;
}
export const afterFailedCommand = ({ session, toolCall, folder, shellCommand: { command }, failure }: ReportedFailure, working: Working): Promise<readonly AddedContext[]> =>
  shellCallEnded({ session, toolCall, folder, command, end: { failed: true, ...failure } }, working);

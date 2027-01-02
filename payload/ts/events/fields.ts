// What a listed event may hand to its handler, each thing under one name and in bionic's own terms. The adapter reads every one of
// them from what the harness sent, so no name of the harness's stands here.
import type {
  AgentStartCall, FailedShellCommand, FileWriteCall, PermissionMode, RawText, Requested, ShellCommandCall, ShellReport, SkillStartCall, TaskStopCall,
} from "../core/calls.ts";
import type { AgentId, SessionId, ToolCallId } from "../core/ids.ts";
import type { CalledTool } from "../domain/permissions/types.ts";

/** A tool call that ended without a failure. */
export type EndedCall =
  | { readonly of: "shell-command"; readonly call: ShellCommandCall; readonly report: ShellReport }
  /** `newFile` is null where the report does not say whether the file was there before. */
  | { readonly of: "file-write"; readonly call: FileWriteCall; readonly newFile: boolean | null }
  /** `agent` is the one that was started, and null where the report names none. */
  | { readonly of: "agent-start"; readonly call: AgentStartCall; readonly agent: AgentId | null }
  | { readonly of: "other" };

export interface Fields {
  /** The one the event names. The core's environment may name another, and is never asked. */
  readonly session: SessionId;
  /** Null for the main thread of the session, and null too where an event about an agent names none. */
  readonly agent: AgentId | null;
  /** Free text of the harness's: a role of bionic's is one of many. Null where the event gives none. */
  readonly agentType: string | null;
  /** The working folder, a whole path. */
  readonly folder: string;
  readonly toolCall: ToolCallId;
  readonly permission: PermissionMode;
  /** The harness's own file of the session's conversation, and null where the event names none. */
  readonly transcript: string | null;
  /** The harness's folder for the session's passing files, and null where the event names none. */
  readonly scratch: string | null;

  readonly shellCommand: ShellCommandCall;
  readonly fileWrite: FileWriteCall;
  readonly agentStart: AgentStartCall;
  readonly taskStop: TaskStopCall;
  readonly skillStart: SkillStartCall;
  readonly bionicTool: CalledTool;
  readonly ended: EndedCall;
  readonly failure: FailedShellCommand;
  readonly requested: Requested;

  readonly prompt: RawText;
  readonly commandPage: { readonly name: string; readonly arguments: RawText };
  readonly startedAgainAfter: "clear" | "compaction";

  /** The turn goes on because an earlier end of it was held, so holding it again could go on for ever. */
  readonly heldBefore: boolean;
  /** The whole text of the turn's last message, and null where the event gives none. */
  readonly lastMessage: RawText | null;
  /** The ids of what the harness still runs for the session. Null where the event does not say, which is not the same as none. */
  readonly stillRunning: readonly string[] | null;
}

// What a listed event may hand to its handler, each thing under one name and in bionic's own terms. The adapter reads every one of
// them from what the harness sent, so no name of the harness's stands here.
import type { AgentStartCall, Call, FileWriteCall, RawText, ShellCommandCall, SkillStartCall, TaskStopCall } from "../core/calls.ts";
import type { AgentId, SessionId, ToolCallId } from "../core/ids.ts";

/** A call of one of bionic's own tools. */
export interface BionicToolCall {
  /** Its name in the table of tools. */
  readonly tool: string;
  /** Unread: the tool's line says what each may be. The object has no prototype. */
  readonly arguments: Readonly<Record<string, unknown>>;
}

/**
 * What the harness reported of a shell call that did not fail. A call that is still running, or was cut off, is not completed. A report
 * in a form the adapter does not know is a value of its own, so that nobody takes it for a completed call.
 */
export type ShellReport = "completed" | "not-completed" | "unknown";

/** A tool call that ended without a failure. */
export type EndedCall =
  | { readonly of: "shell-command"; readonly call: ShellCommandCall; readonly report: ShellReport }
  /** `newFile` is null where the report does not say whether the file was there before. */
  | { readonly of: "file-write"; readonly call: FileWriteCall; readonly newFile: boolean | null }
  /** `agent` is the one that was started, and null where the report names none. */
  | { readonly of: "agent-start"; readonly call: AgentStartCall; readonly agent: AgentId | null }
  | { readonly of: "other" };

export interface FailedShellCommand {
  /** It was cut off, and did not end by itself. */
  readonly interrupted: boolean;
  /** Null where the report gives none in the form the harness promises. */
  readonly exitCode: number | null;
}

/** What the harness is about to ask the principal to permit. */
export type Requested =
  | { readonly of: "call"; readonly call: Call }
  | { readonly of: "bionic-tool"; readonly call: BionicToolCall }
  | { readonly of: "file-read"; readonly path: string }
  /** The tool puts something to the principal itself, so only they can answer. */
  | { readonly of: "question" }
  /** The name is the harness's, and is only ever shown. */
  | { readonly of: "other"; readonly tool: string };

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
  /** Whether the harness answers permission questions by itself: by its own judgment, by never asking, or not. */
  readonly permission: "judged" | "never-asked" | "asked";
  /** The harness's own file of the session's conversation, and null where the event names none. */
  readonly transcript: string | null;
  /** The harness's folder for the session's passing files, and null where the event names none. */
  readonly scratch: string | null;

  readonly shellCommand: ShellCommandCall;
  readonly fileWrite: FileWriteCall;
  readonly agentStart: AgentStartCall;
  readonly taskStop: TaskStopCall;
  readonly skillStart: SkillStartCall;
  readonly bionicTool: BionicToolCall;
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

// The five calls the rules decide on, and how a shell call was reported to end, in bionic's own terms. The adapter makes them from what
// the harness sends; no name of the harness's stands here. Each is data the compiler checks whole, so a call is written as a literal and
// has no maker.

/**
 * Text somebody typed or a file holds, which may carry a secret: a command, a file's content, a brief. It is no string, so
 * none reaches a fact, a kept file or a wording unless the code that takes it out says so. Rules decide on `raw`.
 */
export interface RawText {
  readonly raw: string;
}

export interface ShellCommandCall {
  readonly kind: "shell-command";
  readonly command: RawText;
  readonly background: boolean;
  /** Null where the call names none. */
  readonly timeLimitMs: number | null;
}

/**
 * What the harness reported of a shell call that did not fail. A call that is still running, or was cut off, is not completed. A report
 * in a form the adapter does not know is a value of its own, so that nobody takes it for a completed call.
 */
export type ShellReport = "completed" | "not-completed" | "unknown";

export interface FailedShellCommand {
  /** It was cut off, and did not end by itself. */
  readonly interrupted: boolean;
  /** Null where the report gives none in the form the harness promises. */
  readonly exitCode: number | null;
}

export interface FileWriteCall {
  readonly kind: "file-write";
  /** As the call gave it: nothing has resolved it. */
  readonly path: string;
  readonly change:
    | { readonly how: "whole"; readonly content: RawText }
    | { readonly how: "replace"; readonly from: RawText; readonly to: RawText; readonly every: boolean }
    /** No rule reads a cell, only which notebook it is in. */
    | { readonly how: "notebook-cell" };
}

/** A new agent, or a message to one: both set an agent to work, so one guardrail answers for both. */
export type AgentStartCall =
  | {
    readonly kind: "agent-start";
    readonly how: "new";
    readonly agentType: string | null;
    /** What the call names the agent: free text, and no id. */
    readonly name: string | null;
    readonly model: string | null;
    readonly brief: RawText;
    readonly background: boolean;
  }
  | {
    readonly kind: "agent-start";
    readonly how: "message";
    /** An agent's id or a name, as the call gave it. Null where it gave none. */
    readonly recipient: string | null;
    readonly message: RawText;
    /** Whether it is text. An object of the harness's own protocol between agents is none, and its JSON is the message. */
    readonly isText: boolean;
  };

export interface TaskStopCall {
  readonly kind: "task-stop";
  /** What is to stop, by the id the harness gave it. It is no task of a plan. */
  readonly target: string | null;
}

export interface SkillStartCall {
  readonly kind: "skill-start";
  readonly skill: string;
  readonly arguments: RawText | null;
}

export type Call = ShellCommandCall | FileWriteCall | AgentStartCall | TaskStopCall | SkillStartCall;

// ---- what is asked for a permission

/** A call of one of bionic's own tools. */
export interface BionicToolCall {
  /** Its name in the table of tools. */
  readonly tool: string;
  /** Unread: the tool's line says what each may be. The object has no prototype. */
  readonly arguments: Readonly<Record<string, unknown>>;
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

/** Whether the harness answers permission questions by itself: by its own judgment, by never asking, or not. */
export type PermissionMode = "judged" | "never-asked" | "asked";

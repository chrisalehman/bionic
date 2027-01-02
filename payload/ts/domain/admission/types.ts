// What may start now. The machine's room is counted in cores, and so is what each piece of work is promised: neither is a whole number.
import type { DecisionId, TaskId, ToolCallId } from "../../core/ids.ts";
import type { MaskedText } from "../../core/mask.ts";
import type { Timestamp } from "../../core/time.ts";
import type { AdmissionEntry } from "../../formats/home-store/admission-record.ts";
import type { CoresInUse } from "../../formats/home-store/cores-in-use.ts";
import type { MachineSettings } from "../../formats/home-store/machine-settings.ts";
import type { MeasuredCost } from "../../formats/home-store/measured-costs.ts";
import type { Liveness } from "../agents/types.ts";
import type { WaitsFor } from "../plan/types.ts";
import type { EntryOf } from "../run/types.ts";

// ---- the order in which tasks may start

/** What keeps a task from starting. */
export type TaskWait =
  /**
   * What its cell names or its kind adds. `tasks` are those of the plan that are to be over first: none where it is for no task, as for an
   * approval. A review that waits for the code and names none has nothing to read that was not read.
   */
  | { readonly for: "dependency"; readonly dependency: WaitsFor; readonly tasks: readonly TaskId[] }
  /** Another task may write the same file, and git cannot merge it. That task is at work, or stands before this one in the plan. */
  | { readonly for: "file"; readonly path: string; readonly task: TaskId }
  /** It was put to the principal, and the work on this task rests on the ruling. */
  | { readonly for: "decision"; readonly decision: DecisionId }
  /** One that is under way or due for what has landed shares the machine with no agent, so it holds every start. */
  | { readonly for: "full-test-run" }
  | { readonly for: "halt" };

/** A task not yet started, and its place among them. One that waits for nothing may start as soon as the machine has room. */
export interface TaskStart {
  readonly task: TaskId;
  readonly place: number;
  readonly waits: readonly TaskWait[];
}

// ---- slots

/** A request for a slot: the cores it is promised where it is let in, and what it was decided on. */
export interface SlotRequest extends EntryOf<AdmissionEntry, "slot-requested"> {}

/** A slot kept for a start until its agent joins, or for a heavy command until the cores in use tell of it. It lapses. */
export interface Reservation {
  readonly is: "reserved";
  /** Its room is the one that was seen last. */
  readonly request: SlotRequest;
  /** When that room was seen: with the request, or later while it waited. No reservation is let in before, so its life begins here. */
  readonly seenAt: Timestamp;
}

/** What a piece of work holds of the machine, from its request to its end. Which slots there are is worked out from the entries alone, so every session counts the same. */
export type Slot =
  | Reservation
  | {
    readonly is: "held";
    readonly request: SlotRequest;
    /** Null for a message, whose request names its agent. */
    readonly joined: EntryOf<AdmissionEntry, "reservation-joined"> | null;
  };

/** The harness's process in which admitted work runs. Its slot is given back once it is dead, and never because nobody could say. */
export interface SlotHolder {
  readonly harness: SlotRequest["harness"];
  readonly alive: Liveness;
}

// ---- the machine

/** The room a request is decided on: the cores in use, and the cores there are for work. */
export type Capacity = NonNullable<SlotRequest["room"]>;

/** The cores the principal keeps back from all work. It is a setting of the machine: with every core kept back one stays for work, so that what has begun can end. */
export type Pause = Pick<MachineSettings, "coresKeptBack">;

/** How busy the machine is. A member is null where it could not be measured, which is never taken for idle. */
export interface MachineLoad {
  readonly cores: CoresInUse | null;
  readonly memoryUsedPercent: number | null;
}

// ---- heavy commands

/** A costly command of the project, about to run. */
export interface HeavyCommand {
  readonly call: ToolCallId;
  readonly command: MaskedText;
  /** What it costs is remembered under this, from one run to the next. */
  readonly key: EntryOf<MeasuredCost, "command-measured">["key"];
  /** It runs every test of the project. */
  readonly whole: boolean;
  /** What it is to be promised. */
  readonly cores: number;
}

export type HeavyCommandAnswer =
  | { readonly answer: "goes-on" }
  /** There may be room before the event must be answered, so it is asked again. */
  | { readonly answer: "wait" }
  | { readonly answer: "no-room"; readonly tryAgainAt: Timestamp };

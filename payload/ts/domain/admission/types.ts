// What may start now. The machine's room is counted in cores, and so is what each piece of work is promised: neither is a whole number.
import type { AgentId, Id, TaskId, ToolCallId } from "../../core/ids.ts";
import type { MaskedText } from "../../core/mask.ts";
import type { Timestamp } from "../../core/time.ts";
import type { AdmissionEntry } from "../../formats/home-store/admission-record.ts";
import type { CoresInUse } from "../../formats/home-store/cores-in-use.ts";
import type { MachineSettings } from "../../formats/home-store/machine-settings.ts";
import type { Liveness } from "../agents/types.ts";
import type { Dependency } from "../plan/types.ts";
import type { EntryOf } from "../run/types.ts";

// ---- the order in which tasks may start

/** What keeps a task from starting. */
export type TaskWait =
  | { readonly for: "dependency"; readonly dependency: Dependency }
  /** Another task that is at work may write the same file. */
  | { readonly for: "file"; readonly path: string; readonly task: TaskId }
  | { readonly for: "halt" };

/** A task not yet started, and its place among them. One that waits for nothing may start as soon as the machine has room. */
export interface TaskStart {
  readonly task: TaskId;
  readonly place: number;
  readonly waits: readonly TaskWait[];
}

// ---- slots

/** A request for a slot, with the cores it is promised where it is let in. */
export interface SlotRequest extends Omit<EntryOf<AdmissionEntry, "slot-requested">, "capacity"> {
  readonly cores: number;
  /** What it was decided on. Null where the cores in use could not be read: it is then let in only where nothing else is. */
  readonly room: { readonly inUse: number; readonly capacity: number } | null;
}

/** The harness's process in which the work runs. The slot is given back once it is dead, and never because nobody could say. */
export interface SlotHolder {
  readonly harness: SlotRequest["harness"];
  readonly alive: Liveness;
}

/** A slot kept for a start whose agent has not joined yet. It lapses where none joins. */
export interface Reservation {
  readonly is: "reserved";
  readonly request: SlotRequest;
  readonly holder: SlotHolder;
  readonly lapsesAt: Timestamp;
}

/** One admitted piece of work. */
export type Slot =
  | Reservation
  | {
    readonly is: "held";
    readonly request: SlotRequest;
    readonly holder: SlotHolder;
    /** Null for a heavy command. */
    readonly agent: AgentId | null;
  };

// ---- the machine

/** The cores the principal keeps back from all work. It is a setting of the machine: with every core kept back nothing new starts. */
export type Pause = Pick<MachineSettings, "coresKeptBack">;

/** The cores there are for work, and how many of them are promised. */
export interface Capacity extends Pause {
  readonly cores: number;
  readonly promised: number;
}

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
  readonly knownAs: MaskedText;
  /** It runs every test of the project. */
  readonly whole: boolean;
  readonly cores: number;
}

export type HeavyCommandAnswer =
  | { readonly answer: "admitted"; readonly request: Id<"slot-request"> }
  /** There may be room before the event must be answered, so it is asked again. */
  | { readonly answer: "wait" }
  | { readonly answer: "no-room"; readonly tryAgainAt: Timestamp };

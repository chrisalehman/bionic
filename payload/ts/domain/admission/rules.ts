// The rules on what may start now: the order of task starts, slots, capacity, pauses and the holding of a heavy command.
import { slotRules } from "./slot-rules.ts";

export const rules = [...slotRules] as const;

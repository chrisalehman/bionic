// The rules on what may start now: the order of task starts, slots, capacity, pauses and the holding of a heavy command.
import { startRules } from "./start-rules.ts";

export const rules = [...startRules] as const;

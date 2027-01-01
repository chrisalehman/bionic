// The rules on what may start now: the order of task starts, slots, capacity, pauses and the holding of a heavy command.
import { loadRules } from "./load-rules.ts";

export const rules = [...loadRules] as const;

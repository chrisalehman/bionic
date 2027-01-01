// The one reading of a plan, from the value its document was read as. A fault here is what the document says and no reading
// understands; what a plan that is understood still owes is for the rules.
import type { WrittenDocument } from "../../formats/documents/written-document.ts";
import { readHeader } from "./header.ts";
import { readTasks } from "./tasks.ts";
import type { Plan, PlanReading } from "./types.ts";

export function readPlan(document: WrittenDocument): PlanReading {
  const { header, faults: ofHeader } = readHeader(document);
  const { tasks, faults: ofTasks } = readTasks(document);
  const faults = [...ofHeader, ...ofTasks];
  return faults.length === 0 ? { valid: true, plan: { header, tasks } } : { valid: false, faults, sound: { header, tasks } };
}

/** What of a plan was sound, whether it has a fault or none. */
export const soundOf = (reading: PlanReading): Plan => (reading.valid ? reading.plan : reading.sound);

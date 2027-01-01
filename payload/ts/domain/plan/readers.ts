// Which questions a review answers, and which role reads for each.
import { REVIEW_QUESTIONS } from "../../formats/documents/tasks-table.ts";
import type { ReviewQuestion, Rigor, Task } from "./types.ts";

/** A review that names no question answers them all. */
export const questionsOf = ({ questions }: Pick<Extract<Task, { readonly kind: "review" }>, "questions">): readonly ReviewQuestion[] => questions ?? REVIEW_QUESTIONS;

export type Reader = "auditor" | "critic";
/** At the higher rigor the evidence is read by an agent that reads nothing else. */
export const readersAt = (rigor: Rigor): Readonly<Record<ReviewQuestion, Reader>> => ({ evidence: rigor === "double" ? "auditor" : "critic", adversarial: "critic", structure: "critic" });

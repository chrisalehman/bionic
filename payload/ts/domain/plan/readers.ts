// Which role reads for each question of a review.
import type { ReviewQuestion, Rigor } from "./types.ts";

export type Reader = "auditor" | "critic";
/** At the higher rigor the evidence is read by an agent that reads nothing else. */
export const readersAt = (rigor: Rigor): Readonly<Record<ReviewQuestion, Reader>> => ({ evidence: rigor === "double" ? "auditor" : "critic", adversarial: "critic", structure: "critic" });

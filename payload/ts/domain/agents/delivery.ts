// Whether an agent did what its brief asks, by what stands where its artifact is to be.
import { secondsOf, type Timestamp } from "../../core/time.ts";
import type { Brief, Delivery, NotDelivered } from "./types.ts";

/** What stands at the artifact's path. A folder is dated by the newest file in it, and with too many files it is not dated. */
export type AtPath =
  | { readonly is: "missing" | "empty" | "a-link" }
  | { readonly is: "written"; readonly at: Timestamp | null };

export interface ToJudge {
  readonly brief: Brief;
  readonly startedAt: Timestamp;
  /** Null where the brief names no artifact. */
  readonly found: AtPath | null;
  /** Whether the agent said that it is done. Null where nothing could be read that would say so. */
  readonly saidDone: boolean | null;
  /** The process it waits for lives, or it wrote what it has done within the time its brief gives between two reports. */
  readonly atWork: boolean;
  /** A message was sent to it that it has not answered. */
  readonly messageWaits: boolean;
}

/** A path that goes up is none here, though it may lead back in: it would hide which folder was meant. */
const climbs = (path: string): boolean => path.split("/").includes("..");

function notDelivered({ startedAt, found, saidDone }: ToJudge, path: string | null): NotDelivered | null {
  if (path !== null && climbs(path)) return "climbs-out";
  if (path !== null && (found === null || found.is !== "written")) return found?.is ?? "missing";
  // What was there when the agent started is not its work.
  if (found?.is === "written" && found.at !== null && secondsOf(found.at) <= secondsOf(startedAt)) return "older-than-the-start";
  return saidDone === false ? "not-said" : null;
}

export function deliveryOf(judged: ToJudge): Delivery {
  const { artifact } = judged.brief;
  if (artifact !== null && "none" in artifact) return { is: "waived", why: artifact.none };
  const path = artifact?.path ?? null;
  const because = notDelivered(judged, path);
  if (because === null) return judged.messageWaits ? { is: "waits-for-answer" } : { is: "delivered", artifact: path };
  return { is: judged.atWork ? "at-work" : "owed", artifact: path, because };
}

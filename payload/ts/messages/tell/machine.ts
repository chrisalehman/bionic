// What the tools on the machine say, beside what a rule says.
import { counted } from "../../core/text/count.ts";
import { inGigabytes } from "../gigabytes.ts";
import type { Wordings } from "../wording.ts";

/** `not-read`: the system did not say. */
type Measured = number | "not-read";
export type Facts = {
  /** `isSet`: this call set it. `forWork`: the cores the share leaves for work. */
  readonly "machine-share": { readonly isSet: boolean; readonly share: number; readonly keptBack: number; readonly cores: number; readonly forWork: number };
  readonly "machine-share-not-set": { readonly fault: string };
  readonly "machine-free": {
    readonly cores: number; readonly coresInUse: Measured; readonly coresPromised: number;
    /** As room is decided on: `memory-over` lets nothing in, and `not-read` only what comes where nothing else is. */
    readonly freeForWork: Measured | "memory-over";
    readonly memoryKb: number; readonly memoryUsedPercent: Measured; readonly share: number; readonly freeDiskKb: Measured;
  };
};

const NOT_KNOWN = "could not be read, and that is not taken for none";

function free({ cores, coresInUse, coresPromised, freeForWork, memoryKb, memoryUsedPercent, share, freeDiskKb }: Facts["machine-free"]): string {
  const used = coresInUse === "not-read" ? `How many of the ${counted(cores, "core")} are in use ${NOT_KNOWN}.` : `${coresInUse} of ${counted(cores, "core")} in use${coresPromised > 0 ? `, and ${coresPromised} more promised to work bionic let in` : ""}.`;
  const left = typeof freeForWork === "number" ? ` ${freeForWork} free for more work within bionic's share.` : "";
  const letsIn = typeof freeForWork === "number" ? "" : freeForWork === "not-read" ? " While a figure is missing, work is let in only where nothing else of bionic's is at work or waits."
    : ` No more work is let in: the memory counts as over bionic's share of ${share} %. While work of bionic's runs, no less is counted than was in use before it.`;
  const memory = memoryUsedPercent === "not-read" ? `How much of the ${inGigabytes(memoryKb)} of memory is in use ${NOT_KNOWN}.` : `${memoryUsedPercent} % of ${inGigabytes(memoryKb)} of memory in use.`;
  const disk = freeDiskKb === "not-read" ? `How much room the disk has ${NOT_KNOWN}.` : `${inGigabytes(freeDiskKb)} free on the project's disk.`;
  return `bionic: at this moment. ${used}${left} ${memory}${letsIn} ${disk}`;
}

export const wordings: Wordings<Facts> = {
  "machine-share": ({ isSet, share, keptBack, cores, forWork }) =>
    `bionic: ${isSet ? "set. It" : "it"} keeps at most ${share} % of this machine busy and leaves ${counted(keptBack, "core")} to the person at it. Of ${counted(cores, "core")} that makes ${forWork} for work, in all its sessions together.`,
  "machine-share-not-set": ({ fault }) => `bionic: the share was not set, and it stays as it was: ${fault}.`,
  "machine-free": free,
};

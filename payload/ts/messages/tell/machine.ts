// What the tools on the machine say, beside what a rule says.
import { counted } from "../../core/text/count.ts";
import type { Wordings } from "../wording.ts";

/** `not-read`: the system did not say. */
type Measured = number | "not-read";
export type Facts = {
  /** `isSet`: this call set it. `forWork`: the cores the share leaves for work. */
  readonly "machine-share": { readonly isSet: boolean; readonly share: number; readonly keptBack: number; readonly cores: number; readonly forWork: number };
  readonly "machine-share-not-set": { readonly fault: string };
  readonly "machine-free": {
    readonly cores: number; readonly coresInUse: Measured; readonly coresPromised: number; readonly freeForWork: Measured;
    readonly memoryKb: number; readonly memoryUsedPercent: Measured; readonly share: number; readonly freeDiskKb: Measured;
  };
};

const GB = 1024 * 1024;
const inGb = (kb: number): string => `${Math.floor((10 * kb) / GB) / 10} GB`;
const NOT_KNOWN = "could not be read, and that is not taken for none";

function free({ cores, coresInUse, coresPromised, freeForWork, memoryKb, memoryUsedPercent, share, freeDiskKb }: Facts["machine-free"]): string {
  const used = coresInUse === "not-read" ? `How many of the ${counted(cores, "core")} are in use ${NOT_KNOWN}.` : `${coresInUse} of ${counted(cores, "core")} in use${coresPromised > 0 ? `, and ${coresPromised} more promised to work bionic let in` : ""}.`;
  const isOver = memoryUsedPercent !== "not-read" && memoryUsedPercent > share;
  const left = freeForWork === "not-read" || isOver ? "" : ` ${freeForWork} free for more work within bionic's share.`;
  const memory = memoryUsedPercent === "not-read" ? `How much of the ${inGb(memoryKb)} of memory is in use ${NOT_KNOWN}.` : `${memoryUsedPercent} % of ${inGb(memoryKb)} of memory in use${isOver ? `, which is over bionic's share of ${share} %, so no more work is let in` : ""}.`;
  const disk = freeDiskKb === "not-read" ? `How much room the disk has ${NOT_KNOWN}.` : `${inGb(freeDiskKb)} free on the project's disk.`;
  return `bionic: at this moment. ${used}${left} ${memory} ${disk}`;
}

export const wordings: Wordings<Facts> = {
  "machine-share": ({ isSet, share, keptBack, cores, forWork }) =>
    `bionic: ${isSet ? "set. It" : "it"} keeps at most ${share} % of this machine busy and leaves ${counted(keptBack, "core")} to the person at it. Of ${counted(cores, "core")} that makes ${forWork} for work, in all its sessions together.`,
  "machine-share-not-set": ({ fault }) => `bionic: the share was not set, and it stays as it was: ${fault}.`,
  "machine-free": free,
};

// What the code host answers whoever works on a run: as whom gh goes to it, how long it is waited for, and what is said where it gave
// no answer. Whatever goes out from here goes by gh's closed list of commands.
import type { RawText } from "../core/calls.ts";
import { maskCommand } from "../core/mask.ts";
import type { Result } from "../core/result.ts";
import { isBlank } from "../core/text/blanks.ts";
import { pathOf } from "../formats/format.ts";
import { ghFolder } from "../formats/home-store/gh-folder.ts";
import type { FaultOfHost } from "../messages/fault-of-host.ts";
import { askHost, type Gh, type GhCommand, type NotAnswered, type Repository, repositoryAt, tokenForPush } from "../system/gh.ts";
import { deadlineIn } from "../system/signals.ts";
import type { RunUnderWay } from "./run-read.ts";

/** The longest one command of gh's is waited for. It goes over the network. */
const ANSWER_MS = 60_000;

/** gh as the project's configuration has it go to the host: as the account named there, or as whoever is signed in. */
export function ghOf({ configuration: { values }, store }: Pick<RunUnderWay, "configuration" | "store">): Gh {
  const account = values["host-account"] ?? null;
  return { program: "gh", folder: pathOf(store.home, ghFolder, {}), account: account === null || isBlank(account) ? null : account };
}
export const askHostInTime = <Gives>(gh: Gh, command: GhCommand<Gives>): ReturnType<typeof askHost<Gives>> => askHost(gh, command, deadlineIn(ANSWER_MS));
export const tokenInTime = (gh: Gh, address: string): Promise<Result<RawText | null, NotAnswered>> => tokenForPush(gh, address, deadlineIn(ANSWER_MS));

/** The pull request that stands at an address, or null where that is the address of none. */
export function requestAt(address: string): { readonly repository: Repository; readonly number: number } | null {
  const [, of, number] = /^(.+)\/pull\/(\d+)\/?$/.exec(address) ?? [];
  const repository = of === undefined ? null : repositoryAt(of);
  return repository === null ? null : { repository, number: Number(number) };
}

/** Why it gave no answer, as a message says it. What gh prints may hold a secret. */
export function faultOfHost(error: NotAnswered): FaultOfHost {
  const { why } = error;
  const said = "said" in error ? maskCommand(error.said) : "place" in error ? error.place : "folder" in error ? error.folder : "host" in error ? error.host : "";
  return { why, said, account: "account" in error ? error.account : "" };
}

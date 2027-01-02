// What every tool that asks the code host says where gh did not answer.
/** Why gh gave no answer, and its own words, a place or an address. `account`: the one the project names, where it turns on that. */
export type FaultOfHost = { readonly why: string; readonly said: string; readonly account: string };

/** It begins no sentence and ends none. */
export const hostFaultInWords = ({ why, said, account }: FaultOfHost): string => {
  if (why === "refused") return `gh refused: ${said}`;
  if (why === "no-program") return "gh, the code host's command line tool, is not found among this machine's programs. Install it";
  if (why === "no-token") return `the project is to go to the code host as the account ${account}, and gh gave no token for it: ${said}. Sign that account in with gh's “auth login”, or take “host-account:” out of the project's configuration`;
  if (why === "not-the-accounts-host") return `the project is to go to the code host as the account ${account}, which has nothing to do with ${said === "" ? "the address its remote has" : said}`;
  if (why === "no-request") return `${said} is not the address of a pull request that gh could be asked about`;
  return `gh was not asked or did not answer: ${why}${said === "" ? "" : `, ${said}`}`;
};

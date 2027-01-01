// What the rules of `domain/permissions/` say.
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/permissions/rules.ts";
import type { Wordings } from "../wording.ts";

type Facts = FactsIn<typeof rules>;

const AGAIN = "Call it again.";
function withoutCaller({ because, fault }: Facts["no-tool-without-caller"]): string {
  switch (because) {
    case "not-told-of": return `bionic was not told of this call before it came, so who calls it is not known. ${AGAIN} If that is refused too, tell the user that the plugin's hooks do not run in this session.`;
    case "unread": return `what was kept of who calls it cannot be read. ${AGAIN}`;
    case "of-another-tool": return `what was kept under this call's id is of another tool. ${AGAIN}`;
    case "refused-before": return "this call was refused before it came. Do what that refusal says.";
    case "used-already": return `this call's id was used already, and a call is carried out once. ${AGAIN}`;
    case "not-kept": return `who calls it could not be kept (${fault}). Mend that, or tell the user of it, and call it again.`;
  }
}

export const wordings: Wordings<Facts> = {
  "no-tool-without-caller": (facts) => `bionic: ${facts.tool} did nothing, because ${withoutCaller(facts)}`,
};

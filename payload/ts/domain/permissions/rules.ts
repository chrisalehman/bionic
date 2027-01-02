// The rules on what an action needs from the principal, and who may call a tool.
import { refuses } from "../../core/rule.ts";
import type { ChangeResult } from "../../formats/change.ts";
import type { ToolCallFile } from "../../formats/records/tool-call.ts";
import { actionRules } from "./action-rules.ts";
import { callerRules } from "./callers.ts";
import { databaseRules } from "./database.ts";
import { overrideRules } from "./override.ts";
import { placeRules } from "./places.ts";
import { requestRules } from "./requests.ts";
import { standingRules } from "./standing.ts";

interface ToldOf {
  readonly tool: string;
  /** What stands under the call's id, and null where nothing does or the call has no id. */
  readonly file: (Pick<ToolCallFile, "tool"> & { readonly answer: Pick<ToolCallFile["answer"], "is"> }) | "unread" | null;
  /** What came of the making of that file, or of its taking up. Null where neither was tried yet. */
  readonly change: ChangeResult | null;
}
type WithoutCaller = { readonly tool: string; readonly because: "not-told-of" | "unread" | "of-another-tool" | "refused-before" | "used-already" | "not-kept"; readonly fault: string };
/** The event before the call is held to it as the call is: a caller it cannot keep is one the tool would not find. */
export const noToolWithoutCaller = refuses({
  name: "no-tool-without-caller",
  decides: "A tool does nothing unless the event before this very call kept who calls it, did not refuse, and is taken up by no other call.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ tool, file, change }: ToldOf): WithoutCaller | null => {
    const is = (because: WithoutCaller["because"], fault = ""): WithoutCaller => ({ tool, because, fault });
    if (file === null) return is("not-told-of");
    if (file === "unread") return is("unread");
    if (file.tool !== tool) return is("of-another-tool");
    if (file.answer.is === "refusal") return is("refused-before");
    if (change === null || change.gave === "done") return null;
    return change.gave === "failed" ? is("not-kept", change.why) : is("used-already");
  },
});

export const rules = [noToolWithoutCaller, ...callerRules, ...actionRules, ...placeRules, ...databaseRules, ...requestRules, ...standingRules, ...overrideRules] as const;

// What the program's list of actions calls each action the shell asks about, by the name the shell has for it. Whoever reads an answer or a
// record of the shell takes the names from here.
import type { ListedName } from "../../payload/ts/domain/permissions/actions.ts";

export const LISTED_AS: Readonly<Record<string, ListedName>> = {
  "gh pr merge": "merge", "pushes to the integration branch": "push-to-integration-branch", "rewrites or deletes": "rewrite-or-delete", "leaves the machine": "change-code-host",
  "pushes a tag": "push-tag", "publishes": "publish", "changes protection": "change-protection", "changes the screen": "change-permission-settings",
};

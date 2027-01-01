// Whose worktree it is: the run, the task and the agent it was made for.
import { fixedName } from "../../core/ids.ts";
import { idPart, type OneUseFormat } from "../format.ts";
import { call, claimHead, commit, run, task } from "../parts.ts";
import { absolutePath, members, orNull, text, type ValueOf } from "../shape.ts";

const shape = members({
  ...claimHead,
  run,
  task: orNull(task),
  /** The tool call that starts the agent, where the worktree was made for one. */
  agentCall: orNull(call),
  path: absolutePath,
  branch: text,
  base: commit,
});
export interface WorktreeOwner extends ValueOf<typeof shape> {}

export const worktreeOwner: OneUseFormat<WorktreeOwner, "worktree"> = {
  form: "one-use-file",
  name: "worktree-owner",
  version: 1,
  place: { in: "protected-store", names: [fixedName("worktrees"), idPart("worktree"), fixedName("owner.json")] },
  shape,
};

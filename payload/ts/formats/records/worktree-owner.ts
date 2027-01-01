// Whose worktree it is: the run, the task and the agent it is for. Each entry says all of it, and the last one counts: a worktree is
// given to another agent while it stands, and one that was removed is made again under its name.
import { fixedName } from "../../core/ids.ts";
import { idPart, type RecordFormat } from "../format.ts";
import { commit, entryHead, run, task } from "../parts.ts";
import { absolutePath, members, orNull, text, type ValueOf } from "../shape.ts";

const shape = members({
  ...entryHead,
  run,
  task: orNull(task),
  /** The name the agent is started by, and null where the worktree is for none. The agent starts after this, so no id of it is known. */
  agentName: orNull(text),
  path: absolutePath,
  branch: text,
  base: commit,
});
export interface WorktreeOwner extends ValueOf<typeof shape> {}

export const worktreeOwner: RecordFormat<WorktreeOwner, "worktree"> = {
  form: "record",
  name: "worktree-owner",
  version: 1,
  place: { in: "protected-store", names: [fixedName("worktrees"), idPart("worktree"), fixedName("owner.jsonl")] },
  shape,
};

// The handlers of worktree's tools.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const worktree = {
  worktree_create: NOT_BUILT,
  worktree_assign: NOT_BUILT,
  worktree_remove: NOT_BUILT,
} as const satisfies HandlersIn<"worktree">;

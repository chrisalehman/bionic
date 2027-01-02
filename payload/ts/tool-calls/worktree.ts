// The handlers of worktree's tools.
import { assignWorktree, createWorktree, removeWorktree } from "../operations/tools/worktree.ts";
import type { HandlersIn } from "./handler.ts";

export const worktree = {
  worktree_create: createWorktree,
  worktree_assign: assignWorktree,
  worktree_remove: removeWorktree,
} as const satisfies HandlersIn<"worktree">;

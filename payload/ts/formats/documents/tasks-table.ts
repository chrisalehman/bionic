// The table of a plan's tasks: its columns, and the closed words a person writes in its cells. Each list stands once, as a value, and
// the domain takes its types from it.

/** Its columns, each of which a person fills, by the names a table that was read gives them. */
export const TASK_COLUMNS = ["id", "step", "kind", "task", "deps", "size", "serves", "files", "artifact"] as const;

/** The kinds of task, by the word a person writes for each. */
export const KINDS = {
  build: "build",
  test: "test",
  verify: "verify",
  walk: "walk",
  review: "review",
  doc: "document",
  integrate: "integrate",
  close: "close-out",
  prototype: "prototype",
  correction: "correction",
} as const;

/** How complex a task may be said to be, in the word that follows `complexity:` in its cell. */
export const COMPLEXITIES = ["standard", "complex"] as const;

/** What a review may be dealt, in the words that follow ` · questions: ` in its task's cell. */
export const REVIEW_QUESTIONS = ["evidence", "adversarial", "structure"] as const;

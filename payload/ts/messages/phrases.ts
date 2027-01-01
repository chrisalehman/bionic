// The phrases that stand both on bionic's pages and in what the program says. The renderer of the pages puts one in where a template or
// a block has its name between two pairs of `@`. While the shell still says them, payload/scripts/lib/plan-read.sh and opinion.sh beside
// it each hold one a second time, and tests/developer-tools/render.test.ts fails where the two are not the same.

/** How a plan is changed: it follows the words that tell a reader to change it. */
export const PLAN_EDIT_HOW = "by any tool, the shell too; a plan out of shape is refused by name";

/** The question a second opinion on a design answers, and the one test of a judgment call in a run. */
export const FIRST_PRINCIPLES = "What is the most architecturally elegant solution to this problem, based on first principles? Answer it yourself first, then compare your answer with the proposed design. Object only if the proposal falls short in one of three named ways. It builds something that already exists: name the existing code by file and line. It patches a symptom, or mends the fault at the wrong layer: name the cause left in place. A simpler or more secure design does the same job: name that design, or the hole. If you cannot name it, the proposal passes.";

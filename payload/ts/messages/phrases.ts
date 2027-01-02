// The phrases that stand on more than one of bionic's pages, or on a page and in what the program says. The renderer of the pages puts
// one in where a template or a block has its name between two pairs of `@`. While the shell still says the first two,
// payload/scripts/lib/plan-read.sh and opinion.sh beside it each hold one a second time, and tests/developer-tools/render.test.ts fails
// where the two are not the same.
import { OLDEST_BUN } from "../core/version.ts";

/** How a plan is changed: it follows the words that tell a reader to change it. */
export const PLAN_EDIT_HOW = "by any tool, the shell too; a plan out of shape is refused by name";

/** The question a second opinion on a design answers, and the one test of a judgment call in a run. */
export const FIRST_PRINCIPLES = "What is the most architecturally elegant solution to this problem, based on first principles? Answer it yourself first, then compare your answer with the proposed design. Object only if the proposal falls short in one of three named ways. It builds something that already exists: name the existing code by file and line. It patches a symptom, or mends the fault at the wrong layer: name the cause left in place. A simpler or more secure design does the same job: name that design, or the hole. If you cannot name it, the proposal passes.";

/** What Claude passes on when the core is not there to say it. A core that did not start offers no tool, so only a page can. */
export const CORE_NOT_STARTED = `When Claude Code offers none of bionic's tools, bionic's core did not start: tell the principal so, and that Bun ${OLDEST_BUN} or later must be installed.`;

/** What Claude does with an answer of the principal's that was typed and not recorded. */
export const RECORDED_BY_ITS_TOOL = "Make the call of the tool that records the answer: it asks the principal at the approval prompt.";

/** Why no second opinion is given while no fresh agent can be asked for one. It stands in the sentence of the rule that tells of it. */
export const NOBODY_TO_ASK = "bionic cannot start the agent that would be asked yet.";

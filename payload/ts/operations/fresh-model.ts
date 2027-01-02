// Asking a fresh model for a second opinion. It has no part in the run: it is shown the question and, for a design or a finished change, the
// code it is about, and nothing of this session or of the run's notes. Whatever keeps an answer from coming is an answer of its own, so what
// waits for an opinion never fails by it.
import { type Id, named } from "../core/ids.ts";
import { maskCommand } from "../core/mask.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { answerRead } from "../domain/steps/opinion-answer.ts";
import type { AskForOpinion, CodeToRead, OpinionAnswer, OpinionQuestion } from "../domain/steps/opinions.ts";
import { faultInWords } from "../messages/fault-of-git.ts";
import { noAnswerInWords, questionInWords, type WhyNoAnswer } from "../messages/second-opinion.ts";
import { makeFolder, removeOwned } from "../system/files.ts";
import { askModel, type FreshModel, type LooksAt } from "../system/fresh-model.ts";
import { COMMANDS, type NotAnswered } from "../system/git.ts";
import { locate, scratchFolder, worktreesFolder } from "../system/owned.ts";
import { deadlineIn } from "../system/signals.ts";
import type { NoAnswer, NotRun } from "../system/start.ts";
import type { Working } from "./apply.ts";
import type { TakenCall } from "./caller.ts";
import { ask, askInTime, faultOfGit } from "./git-answers.ts";

/** The seconds one answer may take. A whole design took 98 at the longest of the trial's asks, so it is given twice that. */
export const ANSWER_SECONDS: { readonly [Of in OpinionQuestion["of"]]: number } = { call: 90, change: 90, design: 200 };

/** The one that asks for a call of a tool. */
export const askerWith = (model: FreshModel, { call, caller: { session }, over }: Pick<Working, "over"> & Pick<TakenCall, "call" | "caller">, seconds = ANSWER_SECONDS): AskForOpinion => async (question) => {
  const wait = seconds[question.of];
  const askIn = async (looksAt: LooksAt, folder: string): Promise<OpinionAnswer> => {
    const said = await askModel(model, questionInWords(question, model.asReported), { looksAt, folder, deadline: deadlineIn(wait * 1000, over) });
    if (!said.ok) return none(whyNot(said.error, model, wait));
    return answerRead(said.value) ?? none({ why: "unreadable" });
  };
  if (question.of === "call") return inAnEmptyFolder(session, named("opinion", call), (folder) => askIn("nothing", folder));
  return question.code === null ? none({ why: "no-commit" }) : overTheCode(question.code, named("worktree", `opinion-${call}`), (folder) => askIn("code", folder));
};

const none = (why: WhyNoAnswer): OpinionAnswer => ({ result: "no-answer", reason: noAnswerInWords(why), stands: null });
function whyNot(error: NotRun | NoAnswer, { program }: FreshModel, seconds: number): WhyNoAnswer {
  switch (error.why) {
    case "no-program": return { why: "no-program", program };
    case "deadline": return { why: "late", seconds };
    case "refused": return { why: "ended", program, code: error.code };
    case "not-understood": return { why: "unreadable" };
    case "in-the-project": return { why: "in-the-project", program, place: error.place };
    case "project-unread": return { why: "project-unread", program, place: error.place, code: error.code };
    case "no-folder": return { why: "no-folder" };
    case "not-started": return { why: "not-started", program, code: error.code };
    case "killed": return { why: "killed", program, signal: error.signal };
  }
}

// ---- where it is asked

type AskedIn = (folder: string) => Promise<OpinionAnswer>;

/** A decision is asked about in a folder that holds nothing, for the agent is to see no code. */
async function inAnEmptyFolder(session: TakenCall["caller"]["session"], name: Id<"opinion">, asked: AskedIn): Promise<OpinionAnswer> {
  const owner = scratchFolder(session);
  const at = owner.ok ? { owner: owner.value, names: [name] } : null;
  const folder = at === null ? null : await makeFolder(at);
  if (at === null || folder?.ok !== true) return none({ why: "no-folder" });
  try {
    return await asked(folder.value);
  } finally {
    await removeOwned(at);
  }
}

/** The folder of bionic's own in a project. An independent reader sees no notes of the run. */
const NOTES = ".bionic";

/** A design and a finished change are asked about in a worktree of their own, which goes once the answer is there. One that git does not take away stands among the project's worktrees. */
async function overTheCode({ project, commit }: CodeToRead, name: Id<"worktree">, asked: AskedIn): Promise<OpinionAnswer> {
  const notLaidOut = (error: NotAnswered): OpinionAnswer => none({ why: "code-not-laid-out", fault: faultInWords(faultOfGit(error)) });
  const owner = worktreesFolder(project);
  if (!owner.ok) return notLaidOut(owner.error);
  const at = { owner: owner.value, names: [name] };
  const place = locate(at);
  if (!place.ok) return notLaidOut(place.error);
  const shown = await withoutNotes(project, commit);
  if (!shown.ok) return notLaidOut(shown.error);
  const made = await askInTime(COMMANDS.addWorktree(project, { at, branch: null, commit: shown.value }));
  if (!made.ok) return notLaidOut(made.error);
  try {
    return await asked(place.value.path);
  } finally {
    await ask(COMMANDS.removeWorktree(project, { at }));
  }
}
/** The commit itself where it holds no notes, and one that holds all its other files where it does. */
async function withoutNotes(project: string, commit: CodeToRead["commit"]): Promise<Result<CodeToRead["commit"], NotAnswered>> {
  const top = await askInTime(COMMANDS.topOf(project, { commit }));
  if (!top.ok) return top;
  const listed = top.value.filter(({ name }) => name !== NOTES);
  if (listed.length === top.value.length) return succeeded(commit);
  const tree = await askInTime(COMMANDS.makeTree(project, { listed }));
  return tree.ok ? askInTime(COMMANDS.commitOfTree(project, { tree: tree.value, message: maskCommand({ raw: "code without notes" }) })) : failed(tree.error);
}

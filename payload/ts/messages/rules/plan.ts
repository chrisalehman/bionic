// What the rules of `domain/plan/` say.
import { INTENTS, OWED, SCALES } from "../../formats/documents/head.ts";
import { RIGORS } from "../../formats/documents/settings.ts";
import { TEST_TYPES } from "../../formats/documents/criteria-table.ts";
import { KINDS, REVIEW_QUESTIONS, TASK_COLUMNS } from "../../formats/documents/tasks-table.ts";
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/plan/rules.ts";
import type { PlanFault } from "../../domain/plan/types.ts";
import type { Wordings } from "../wording.ts";

const listed = (words: readonly string[]): string => words.join(", ");
/** One phrase for each thing that was found, from lists that run side by side. */
const each = (first: readonly string[], say: (one: string, at: (list: readonly string[]) => string) => string): string =>
  first.map((one, at) => say(one, (list) => list[at] ?? "")).join("; ");
const written = (words: string): string => (words === "" ? "nothing" : `“${words}”`);
const signed = (lines: number): string => (lines > 0 ? `+${lines}` : String(lines));

const REUSE_LINE = "reuse: searched '<pattern>' in <paths> · reused <site>";
const NO_REUSE_LINE = "reuse: searched '<pattern>' in <paths> · none fits: <why>";
const OWED_AGAIN = "Where work is owed again, write a new task into the plan and register it with `task add`.";
const FAULT_OF_A_ROW: Readonly<Record<string, (found: string) => string>> = {
  "missing": () => "says nothing",
  "not-understood": (found) => (found === "" ? "has more cells than the table has columns" : `says ${written(found)}`),
  "given-twice": () => "is the id of another row too",
  "names-nothing": (found) => `names ${written(found)}, which is no task of the plan`,
  "out-of-place": (found) => `deals the questions ${written(found)} to a task that is no review`,
} satisfies { readonly [Why in PlanFault["why"]]: (found: string) => string };
/** What each setting of a head that takes certain words may say. */
const WORDS_OF_SETTINGS: ReadonlyMap<string, string> = new Map([
  ["intent", listed(INTENTS)], ["rigor", listed(RIGORS)], ["scale", listed(SCALES)], ["review-cadence", "once"], ["walk", listed(OWED)], ["architecture", listed(OWED)],
  ["regression", "yes, no, end, or a number of landings up to 9999"],
]);

export const wordings: Wordings<FactsIn<typeof rules>> = {
  // ---- the document and its head
  "document-stands-in-its-folder": ({ file, folder, stands }) => (stands === "elsewhere"
    ? `bionic: ${file} is a document of a run, and it does not stand in this project's folder of documents, ${folder}. Write it there.`
    : `bionic: ${file} stands in another copy of the project's folder of documents, as a worktree has. The run reads the one of the main checkout alone: write the document under ${folder}.`),
  "plan-is-written-in-the-main-checkout": ({ file, worktree, main }) =>
    `bionic: the plan ${file} was to be written from the worktree ${worktree}. It would stand on that worktree's branch, where no session that reads the run sees it. Write it from the main checkout, ${main}.`,
  "document-has-content": ({ file }) => `bionic: ${file} was to be written with nothing in it, or by a change that does not fit what it holds, so it could not be judged. Write the whole document.`,
  "document-has-a-head": ({ file }) =>
    `bionic: ${file} begins with no head. Begin it with a line of three hyphens (---), one line for each setting (governing-skill:, intent:, rigor:, scale:, and what else its page asks for), and a second line of three hyphens.`,
  "head-has-its-settings": ({ file, missing }) => `bionic: the head of ${file} does not say: ${listed(missing)}. Add a line for each, \`<setting>: <value>\`. The values are settled when the run is configured.`,
  "head-is-understood": ({ file, settings, found }) =>
    `bionic: the head of ${file} has settings that are not understood. ${each(settings, (setting, at) => `\`${setting}:\` says ${written(at(found))} and takes ${WORDS_OF_SETTINGS.get(setting) ?? "another word"}`)}. Write one of the words each takes.`,
  "allowance-is-a-number": ({ settings, found }) =>
    `bionic: the plan states allowances that are no number. ${each(settings, (setting, at) => `\`${setting}:\` says ${written(at(found))}`)}. Each takes a whole number, 0 for none.`,
  "setting-choice-is-recorded": ({ settings, chosen, by, on }) =>
    `bionic: a line of the run's documents says that the principal chose a setting, and it is not the line of the newest choice in the run's record. ${each(settings, (setting, at) => {
      if (at(by) === "") return `${setting}: the record holds no choice of it`;
      const who = `by ${at(by)} on ${at(on)}`;
      return `${setting}: the record gives ${setting === "design-waived" ? `\`design-waived: ${who}\`` : setting === "design-interview" ? `\`design-interview: ${at(chosen)} ${who}\`` : `\`${setting}: ${at(chosen)}\` and \`${setting}-override: ${who}\``}`;
    })}. Write the line as the record has it, take out a line with no choice behind it, or record the principal's choice first.`,

  // ---- the goal and the requirements
  "document-has-a-goal": ({ section }) => `bionic: the document has no section \`## ${section}\`, so it was not put to the principal. Add the section, with one paragraph that says what the run is to reach.`,
  "document-opens-on-its-goal": ({ file, wrong }) => (wrong === "not-first"
    ? `bionic: the first section of ${file} is not \`## Goal\`. Put that section right after the title, with one paragraph that says what the run is to reach.`
    : `bionic: the section \`## Goal\` of ${file} says nothing. Write one paragraph under it that says what the run is to reach.`),
  "requirement-says-where-it-comes-from": ({ requirements }) => `bionic: these requirements do not say what they were asked by: ${listed(requirements)}. Add under each a line \`provenance: <what asked for it>\`.`,
  "requirement-names-its-issues": ({ requirements, wrong, found }) => `bionic: the issues of a requirement cannot be read. ${each(requirements, (requirement, at) => (at(wrong) === "place"
    ? `${requirement}: its line \`issues:\` is not directly after its line \`provenance:\``
    : `${requirement}: \`issues:\` says ${written(at(found))}`))}. Write \`issues: <number>, <number> in part\` directly after the line \`provenance:\`.`,
  "requirements-stand-under-themes": ({ file, wrong, of }) => `bionic: the requirements of ${file} do not stand under themes. ${{
    "under-none": `${of} stands under no section.`,
    "in-a-list": `${of} stands in a list named \`## Requirements\`, which is no theme.`,
    "no-sentence": `The theme “${of}” does not open on a sentence.`,
    "count": `It has ${of} of them.`,
  }[wrong]} Put them under three to six sections \`## <theme>\`, and open each with a sentence that says what the run is for in that respect.`,

  // ---- the design
  "decision-names-what-it-serves": ({ decisions }) => `bionic: these decisions of the design do not say their number and what they serve: ${decisions.map(written).join("; ")}. End each with \`(D<n>; REQ-<n>)\`.`,
  "record-names-its-decision": ({ records }) => `bionic: the design points to these decision records and does not say which decision each holds: ${listed(records)}. Add \`(D<n>)\` to the line of each.`,
  "design-has-its-table-of-tests": ({ scale }) =>
    `bionic: the design has no section \`## Test design\`, and ${scale === "" ? "it does not say its scale" : `a run of the scale ${scale} owes one`}. Add the section, with a table that has a row for each criterion.`,
  "row-names-its-criterion": ({ lines, found }) => `bionic: rows of the table of tests name no criterion. ${each(lines, (line, at) => `line ${line} says ${written(at(found))}`)}. Write the id of the criterion in the row's Criterion cell, or several with commas between.`,
  "criterion-names-its-test": ({ criteria, found }) =>
    `bionic: criteria name no test. ${each(criteria, (criterion, at) => `${criterion} says ${written(at(found))}`)}. Write \`<file> § <title>\` for a test that stands, \`<file> new § <title>\` for one still to be written, or the type human where a person checks it.`,
  "named-test-stands": ({ criteria, files, titles }) =>
    `bionic: the design says that these tests stand, and the project's committed files do not hold them. ${each(criteria, (criterion, at) => `${criterion}: ${at(files)} § ${at(titles)}`)}. Correct the file or the title, or write \`<file> new § <title>\` for a test that is still to be written.`,
  "design-is-stated": ({ file, wrong, pointer, leadsTo }) => `bionic: ${file} states no design. ${{
    "nowhere": "It has no section `## Design`, and its head names no file that has one.",
    "climbs": `Its head names ${pointer}, which goes up with "..".`,
    "absent": `Its head names ${pointer}, and no file is there${leadsTo === "" ? "" : ` (${leadsTo})`}.`,
    "without": `Its head names ${pointer}, and ${leadsTo} has no section \`## Design\`.`,
  }[wrong]} Add the section \`## Design\`, or name a file that has one with \`design: <path>\`. Only the principal may waive the design.`,
  "decision-records-are-there": ({ file, records, wrong, leadTo }) => `bionic: the head of ${file} names decision records that cannot be read. ${each(records, (record, at) => (at(wrong) === "climbs"
    ? `${record} goes up with ".."`
    : `${record} is not there${at(leadTo) === "" ? "" : ` (${at(leadTo)})`}`))}. Write each record at its path, or correct \`adrs:\`.`,
  "architecture-is-called": ({ missing }) =>
    `bionic: the plan does not say whether its design owes an architecture, or why. Add to its head: ${missing.map((setting) => (setting === "architecture" ? "`architecture: required`, or `architecture: exempt` for work too simple to need one" : `\`${setting}: <why>\``)).join("; ")}.`,
  "architecture-states-its-parts": ({ missing, hasSection }) => (hasSection
    ? `bionic: the architecture of the design does not state: ${listed(missing)}. Write for each \`- **<part>** — <what it is>\`, or \`none: <why>\` where it has none.`
    : `bionic: the plan owes an architecture, and the design has no section \`### Architecture\` that says something. Add it under \`## Design\`, with an entry for each of: ${listed(missing)}.`),

  // ---- the plan and its table of tasks
  "plan-holds-no-state": ({ file, sections, columns, settings }) => `bionic: ${file} holds what the run's record holds and a plan does not. ${[
    ...(sections.length === 0 ? [] : [`Sections: ${listed(sections)}.`]), ...(columns.length === 0 ? [] : [`Columns of the table of tasks: ${listed(columns)}.`]), ...(settings.length === 0 ? [] : [`Settings of the head: ${listed(settings)}.`]),
  ].join(" ")} Take each out. The columns of the table are: ${listed(TASK_COLUMNS)}.`,
  "plan-has-its-tasks": ({ missing }) => (missing === "section"
    ? "bionic: the plan has no section `## Tasks`. Add it, with the table of the tasks."
    : `bionic: the section \`## Tasks\` of the plan has no table, so no task can be added. Begin the table with a row of its columns: ${listed(TASK_COLUMNS)}.`),
  "tasks-table-has-its-columns": ({ columns }) => `bionic: the table of tasks is missing these columns: ${listed(columns)}. Its columns are: ${listed(TASK_COLUMNS)}.`,
  "task-row-fits-its-columns": ({ tasks }) => `bionic: the rows of these tasks have more cells than the table has columns: ${listed(tasks)}. A | inside a cell begins another cell: write it as \\|.`,
  "task-has-an-id-of-its-own": ({ tasks, wrong }) => `bionic: tasks have no id of their own. ${each(tasks, (task, at) => (at(wrong) === "twice" ? `${task} is the id of more than one task` : `${written(task)} is no id`))}. An id is T and a number, and each task has another.`,
  "task-has-a-step": ({ tasks, found }) => `bionic: tasks are of no step a task may have. ${each(tasks, (task, at) => `${task} says ${written(at(found))}`)}. The steps of a task are 3 to 9.`,
  "task-has-a-kind": ({ tasks, found }) => `bionic: tasks are of no kind there is. ${each(tasks, (task, at) => `${task} says ${written(at(found))}`)}. The kinds are: ${listed(Object.keys(KINDS))}.`,
  "questions-are-a-reviews": ({ tasks, found, wrong }) => `bionic: questions are dealt to tasks wrongly. ${each(tasks, (task, at) => (at(wrong) === "no-review"
    ? `${task} says ${written(at(found))}, and only a review is dealt questions`
    : `${task} says ${written(at(found))}, which is no list of questions`))}. The questions are ${listed(REVIEW_QUESTIONS)}: write each once, with a comma and no blank between.`,
  "task-waits-for-what-is-there": ({ tasks, found }) =>
    `bionic: tasks wait for what is not there. ${each(tasks, (task, at) => `${task} names ${written(at(found))}`)}. Name a task of the plan by its id, an approval as \`approval:<name>\`, or something outside the run as \`ext:<name>\`, with commas between.`,
  "correction-follows-the-merge": ({ tasks }) => `bionic: these corrections are not of the step after the merge: ${listed(tasks)}. Put each at step 8.`,
  "file-pattern-has-no-bracket": ({ tasks, found }) => `bionic: files are named with a bracket, which would stand for itself. ${each(tasks, (task, at) => `${task}: ${written(at(found))}`)}. The marks a name may have are * and ? alone.`,
  "criterion-names-a-task-of-the-plan": ({ criteria, found }) =>
    `bionic: criteria name tasks the plan does not have. ${each(criteria, (criterion, at) => `${criterion} names ${written(at(found))}`)}. Write the ids of tasks of the table with commas between, or 9 alone where the close of the run shows it.`,
  "tasks-keep-their-order": ({ tasks, are, of, is }) => `bionic: tasks are out of order. The tests come first, then the reviews, then the release. ${each(tasks, (task, at) => (at(are) === "test"
    ? `The test ${task} comes after the ${at(is)} ${at(of)}: put it at step 5, before ${at(of)}`
    : `The release ${task} comes before the ${at(is)} ${at(of)}: put it at step 7, after ${at(of)}`))}.`,
  "no-circle-of-waits": ({ circles }) => `bionic: tasks wait for each other in a circle, so none of them can ever start: ${circles.join("; ")}. Take out one wait of each circle.`,

  // ---- whether the plan can be carried out
  "plan-has-criteria": ({ section }) => `bionic: neither the plan nor its design has a criterion. Add the section \`## ${section}\` to the design, or to the plan, with a table that has a row for each.`,
  "criterion-says-how-it-is-tested": ({ criteria, wrong, found }) => `bionic: criteria do not say how they are tested. ${each(criteria, (criterion, at) => (at(wrong) === "type"
    ? `${criterion}: its type of test says ${written(at(found))}`
    : `${criterion}: its Fails when cell says nothing`))}. The types are ${listed(Object.keys(TEST_TYPES))}, and the Fails when cell says what fault would turn the test red.`,
  "walk-is-planned": ({ walk }) => `bionic: the plan says \`walk: ${walk}\` and has no task of the kind walk. Add the task, with the record of the walk as what it leaves, or let the principal choose \`walk: exempt\`.`,
  "wait-on-a-shared-file-says-why": ({ tasks, waitFor }) =>
    `bionic: tasks wait for a task that writes the same file, and do not say what they need from it. ${each(tasks, (task, at) => `${task} waits for ${at(waitFor)}`)}. Add \` · waits-row: <what it needs>\` to the task's words, or take out the wait.`,
  "files-are-paths": ({ tasks, found }) => `bionic: files of tasks are no paths. ${each(tasks, (task, at) => `${task}: ${written(at(found))}`)}. Name each file by its path, with commas between, and leave the cell empty where a task writes none.`,
  "task-says-what-it-reuses": ({ tasks }) => `bionic: these tasks do not say what was searched for before new code is written: ${listed(tasks)}. Write one line in the section of each, \`${REUSE_LINE}\` or \`${NO_REUSE_LINE}\`, with each part filled in.`,
  "task-names-its-records": ({ tasks, named, owed }) =>
    `bionic: tasks name too few records of what they will show. ${each(tasks, (task, at) => `${task} names ${at(named)} of ${at(owed)}`)}. Add to the files of each a path under record/ that ends in .md, and for a review one for each question it is to answer.`,
  "review-leaves-its-first-record": ({ tasks, found, first }) => `bionic: reviews are said to leave another file than their first record. ${each(tasks, (task, at) => `${task} says ${written(at(found))}: write ${at(first)}`)}.`,
  "review-is-one-roles": ({ tasks, questions, rigor, scale }) => (rigor === "" || scale === ""
    ? `bionic: no role reads for these reviews: ${listed(tasks)}. The plan deals no question, because its head does not say its ${rigor === "" ? "rigor" : "scale"}.`
    : `bionic: a review is done by one agent, and the questions of these go to two roles. ${each(tasks, (task, at) => `${task} is to answer ${at(questions)}`)}. At the rigor ${rigor} the auditor reads the evidence and the critic the rest: make a task for each role, and name its questions.`),
  "questions-end-the-task": ({ tasks }) => `bionic: the questions of these reviews are not the last words of the task: ${listed(tasks)}. Move \` · questions: …\` to the end.`,
  "growth-limit-is-stated": ({ limits }) => `bionic: the plan states how many lines it changes and not how far it may go over that. Add to its head: ${limits.map((limit) => `\`overrun-${limit}: <lines>\``).join(", ")}, with 0 for none.`,
  "tests-grow-with-a-reason": ({ tests, code }) => `bionic: the tests grow faster than the program: ${signed(tests)} lines against ${signed(code)}. Add \`tests-growth-reason: <why>\` to the head of the plan, or plan fewer.`,
  "fixes-are-forecast": ({ found }) => `bionic: the plan does not say how many fixes it expects${found === "" ? "" : `: its line says “${found}”`}. Add a whole number to its head, as \`fix-forecast: 3\`.`,

  // ---- a task that a call names, and dropping one
  "named-task-is-of-the-plan": ({ task, tasks }) => `bionic: the plan has no task ${task}, so nothing was done. ${tasks.length === 0 ? "It has no task at all." : `Its tasks are ${listed(tasks)}.`} Name one of the plan's. One that is still to be made is written into the plan first, and \`task add\` then registers it.`,
  "named-task-can-be-read": ({ task, columns, why, found }) =>
    `bionic: the plan's row of ${task} is not understood, so nothing was done. ${each(columns, (column, at) => `${column === "" ? "The row" : `\`${column}\``} ${FAULT_OF_A_ROW[at(why)]?.(at(found)) ?? at(why)}`)}. Mend the row and make this call again.`,
  "no-start-outside-the-approved-plan": ({ task, isApproved }) => (isApproved
    ? `bionic: ${task} was not started, because the plan that was approved does not have it. Register it with \`task add\`, and then start it.`
    : `bionic: ${task} was not started, because the principal has not approved the plan. Have it approved first.`),
  "no-start-of-landed-task": ({ task }) => `bionic: ${task} was not started, because its work has landed. ${OWED_AGAIN}`,
  "drop-follows-the-approved-plan": ({ task, step }) =>
    `bionic: ${task} was not dropped, because the run stands at step ${step} and its plan is not in force yet. Take the row of the task out of the plan by an edit.`,
  "no-drop-of-landed-task": ({ task }) =>
    `bionic: ${task} was not dropped, because its work has landed. ${OWED_AGAIN}`,
  "no-drop-of-task-at-work": ({ task, agents, waitsToLand }) => `bionic: ${task} was not dropped. ${[
    ...(agents.length === 0 ? [] : [`${listed(agents)} ${agents.length === 1 ? "works" : "work"} on it: ask for the stop with \`agent request-stop\`, and once the agent has stopped record that with \`agent confirm-stopped\`.`]),
    ...(waitsToLand ? ["It waits to land: take it out of the landing queue with `landing withdraw`."] : []),
  ].join(" ")} Then make this call again.`,
};

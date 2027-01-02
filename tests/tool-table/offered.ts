// The page that shows a person the table of tools, printed from the table: run by itself, this file prints it.
import { byBytes } from "../../payload/ts/core/text/order.ts";
import { MAY_CALL } from "../../payload/ts/messages/rules/permissions.ts";
import { formText } from "../../payload/ts/tool-calls/arguments.ts";
import { canDirect, type Line, PROJECT_COMMANDS, type ProjectCommand } from "../../payload/ts/tool-calls/line.ts";
import { COMMAND_NAMES, type Group, GROUPS, nameOf, spoken, TABLE, TOOL_NAMES, type ToolName } from "../../payload/ts/tool-calls/table.ts";

const groupOf = (name: ToolName): Group => nameOf(name).group;
/** The groups that have a tool, in the order of the table. */
export const GROUP_NAMES: readonly Group[] = [...new Set(TOOL_NAMES.map(groupOf))];
export const lineOf = (name: ToolName): Line => TABLE[name];
/** The tools whose lines are as is asked. */
export const toolsThat = (are: (line: Line) => boolean): readonly ToolName[] => TOOL_NAMES.filter((name) => are(lineOf(name)));

/** What the table adds up to. */
export const SUMS = {
  tools: TOOL_NAMES.length,
  groups: GROUP_NAMES.length,
  anyone: toolsThat(({ mayCall }) => mayCall === "anyone").length,
  anyoneReads: toolsThat(({ mayCall, onlyReads }) => mayCall === "anyone" && onlyReads).length,
  anyoneWrites: toolsThat(({ mayCall, onlyReads }) => mayCall === "anyone" && !onlyReads).length,
  orchestrator: toolsThat(({ mayCall }) => mayCall === "orchestrator").length,
  orchestratorOrOwnAgent: toolsThat(({ mayCall }) => mayCall === "orchestrator-or-own-agent").length,
  orchestratorOrAnyAgent: toolsThat(({ mayCall }) => mayCall === "orchestrator-or-any-agent").length,
  mainThread: toolsThat(({ mayCall }) => mayCall === "main-thread").length,
  canDirect: toolsThat(canDirect).length,
} as const;

/** A tool that only reads and is told no run: what it reads belongs to none. */
export const READS_OF_NO_RUN: readonly ToolName[] = toolsThat(({ onlyReads, forms }) => onlyReads && !forms.some((form) => Object.hasOwn(form, "run")));

const inCode = (words: string): string => `\`${words}\``;
const listed = (names: readonly ToolName[]): string => names.map((name) => inCode(spoken(name))).join(", ");
const cells = (...of: readonly string[]): string => `| ${of.map((one) => one.replaceAll("|", "\\|")).join(" | ")} |`;
const marked = (yes: boolean): string => (yes ? "yes" : "");

function groupOnPage(group: Group): readonly string[] {
  const names = TOOL_NAMES.filter((name) => groupOf(name) === group);
  return [
    `### ${group}`, "", `${GROUPS[group]}`, "",
    cells("Tool", "What it does", "Its arguments", "Who may call it", "Only reads", "Can record your direction"),
    cells("---", "---", "---", "---", "---", "---"),
    ...names.map((name) => {
      const { says, forms, mayCall, onlyReads } = lineOf(name);
      return cells(inCode(spoken(name)), says, forms.map((form) => formText(form)).map((one) => (one === "" ? "none" : inCode(one))).join("<br>or "), MAY_CALL[mayCall], marked(onlyReads), marked(canDirect(lineOf(name))));
    }),
    "",
  ];
}

/** What the arguments mean, each name once with all that the table says of it. */
function argumentsOnPage(): readonly string[] {
  const said = new Map<string, Set<string>>();
  for (const name of TOOL_NAMES) {
    for (const form of lineOf(name).forms) {
      for (const [argument, { says }] of Object.entries(form)) said.set(argument, (said.get(argument) ?? new Set()).add(says));
    }
  }
  return [cells("Argument", "What it means"), cells("---", "---"), ...[...said].sort(([a], [b]) => byBytes(a, b)).map(([argument, all]) => cells(inCode(argument), [...all].join("<br>")))];
}

const given = (command: ProjectCommand): readonly ToolName[] => toolsThat(({ gives }) => gives.includes(command));
const COMMANDS_ON_PAGE = PROJECT_COMMANDS.map((command) => `- ${COMMAND_NAMES[command]}: ${listed(given(command))}`);

/** What is the principal's to overrule, each with what was decided and what the other choice is. */
const TO_RULE: readonly string[] = [
  "**Four tools are named by \"rule\" and not by \"reply\".** `decision rule`, `standing rule`, `agent rule` and `agent rulings` were `decision reply`, `standing reply`, `agent reply` and `agent replies`. Our list of terms calls what you decide a ruling; a reply is only what you type to a question. `design-parts/commands-2.md` still has the old names.",
  "**`run resume` can record your direction.** The design's table did not mark it. The run's record requires your direction in the entry that names the run's orchestrator, and D116 says that entry is written when your direction to begin or resume the run is read. 2.16.0 resumed a run without asking you.",
  "**`standing withdraw` can record your direction.** The design's table did not mark it. The run's record requires your direction to withdraw a ruling and to withdraw a permission, and a ruling you withdraw may be one that forbids something. 2.16.0 asked you first and recorded your answer.",
  "**`criterion set-test` can record your direction.** The design's table did not mark it. The run's record requires your direction when the test that shows a criterion is changed. 2.16.0 did not ask you: it recorded the change as the orchestrator's, and the change counted once the evidence review confirmed it or you approved a design that had it. If you want that back, the entry must lose its direction before the tool is built.",
  "**`release publish` cannot record your direction.** The design's table marked it. The run's record has no entry of this tool that requires it, and D115 says the tool records none: it needs the approval of the release that is already recorded. 2.16.0 took the orchestrator's own command as your word and did not ask you.",
  `**The sum of the tools that can record your direction is ${SUMS.canDirect}, where the design's table came to 27.** It is worked out from the table, and a test holds each mark to the entries of the run's record. The four lines above are the only tools whose mark differs from the design's.`,
  "**`evidence add-inherited` takes one argument, `test`:** the test file that failed in the full test run. Claude runs it at the commit the plan starts from, through the shell tool, and this tool reads that run. bionic starts no test itself.",
  "**`landing submit` is the tool that prepares the merged tree** for the landing check. The command of the check is given by `task show`, because a tool that gives a command only reads.",
  "**`run log` takes what the old question took:** `last` for the newest entries, `kinds` for the kinds of entry, `lines` for a part of the record by its line numbers.",
  "**Two tools are loaded at once,** with their arguments, in every session: `session pending` and `report status`. They are the two the orchestrator needs before it knows what to ask for. Each of the others is known by its name and costs Claude one lookup the first time.",
  "**One tool gives each exact command of your project** (the list above). `release show` has a part for the release check, because `release check` itself writes an entry and a tool that gives a command only reads.",
  "**Seven of the tools that only read take no run,** because what they read belongs to no run. They are named under the sums.",
  "**Eight arguments have other names or words than the first job list gave,** so that one thing has one term: `action` and not `act` (`standing permit`), `manualActions` and not `manualActs` (`report landings`), `reviewer` and not `reader` (`review add`), `newApproach` and not `call` (`task add`), `landing-size` and not `size-room` (`approval raise`), `manual-action` and not `manual` (`run log`), `full-test-run` and not `regression` (`evidence add`, `evidence list`), and `earlier-failure` and not `inherited` (`evidence list`).",
  "**`run log` keeps the design's name,** though our list of terms calls what it shows the run's record and its entries. The other name would be `run entries`.",
];

export const PAGE: string = [
  "# The tools of bionic 3.0.0",
  "",
  "A tool is one thing Claude can call, by name, with arguments of a stated kind. In 3.0.0 the tools take the place of 2.16.0's shell scripts: whatever you, the orchestrator or an agent asks of bionic is asked through one of them. This page is printed by code from the table the program itself uses, so the two cannot differ. Only `setup version` is built so far; every other tool answers that it is not built yet. **No tool is built before you have seen this page.**",
  "",
  "## The sums",
  "",
  `- ${SUMS.tools} tools in ${SUMS.groups} groups.`,
  `- ${SUMS.anyone} may be called by anyone: ${SUMS.anyoneReads} of them only read, and ${SUMS.anyoneWrites} write, to no run.`,
  `- ${SUMS.orchestrator} may be called by ${MAY_CALL.orchestrator} alone, which is the main thread of the session that directs it.`,
  `- ${SUMS.orchestratorOrOwnAgent} may be called by ${MAY_CALL["orchestrator-or-own-agent"]}: ${listed(toolsThat(({ mayCall }) => mayCall === "orchestrator-or-own-agent"))}.`,
  `- ${SUMS.orchestratorOrAnyAgent} may be called by ${MAY_CALL["orchestrator-or-any-agent"]}: ${listed(toolsThat(({ mayCall }) => mayCall === "orchestrator-or-any-agent"))}.`,
  `- ${SUMS.mainThread} may be called by ${MAY_CALL["main-thread"]}: ${listed(toolsThat(({ mayCall }) => mayCall === "main-thread"))}. Two of them begin a run or take one up, and a session directs none until then. The third writes a handoff, which a session does with a run or without one.`,
  `- ${SUMS.canDirect} can record your direction: an approval, a ruling or an instruction under your name. A call of one of these that would put something under your name asks you at the permission prompt, each time. A call of the same tool that would not is the orchestrator's own and asks you nothing.`,
  `- ${SUMS.anyoneReads - READS_OF_NO_RUN.length} of the ${SUMS.anyoneReads} that only read take a run's name, which may be left out. ${READS_OF_NO_RUN.length} take none: ${listed(READS_OF_NO_RUN)}.`,
  "",
  "bionic starts no test itself. A tool gives the exact command, and Claude types it. Each command is given by one tool:",
  "",
  ...COMMANDS_ON_PAGE,
  "",
  "## For the principal to rule",
  "",
  "Each of these was decided so that the table could be drawn. Overrule any of them here, by its number.",
  "",
  ...TO_RULE.map((one, at) => `${at + 1}. ${one}`),
  "",
  "## The tools, group by group",
  "",
  "An argument in square brackets may be left out. What follows `=` are the only words an argument may have. `or` stands between two ways to call the same tool.",
  "",
  ...GROUP_NAMES.flatMap(groupOnPage),
  "## The arguments",
  "",
  ...argumentsOnPage(),
  "",
].join("\n");

if (import.meta.main) await Bun.write(Bun.stdout, PAGE);

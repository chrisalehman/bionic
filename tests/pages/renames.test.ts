// Every page is the release's page with the table of renames applied to it, and with the glossary's term in place of each word the
// glossary replaced. A place that is still as the release has it is listed, page by page, and fails nothing.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { isEventName } from "../../payload/ts/events/table.ts";
import { spoken, TOOL_NAMES } from "../../payload/ts/tool-calls/table.ts";
import { JOB_LIST, readJobs } from "../../tools/ts/job-list.ts";
import {
  differencesOf, lineAt, mentionsIn, NO_COMMAND, type Pages, pathNow, placesIn, readGlossary, readRenames, releasedPages, type Rename, renamed, RENAMES, standingPages, timesIn,
} from "../../tools/ts/renames.ts";
import { code, sources } from "../shape/sources.ts";
import { DIFFERENCES, namesDifference } from "../support/rule-cases.ts";

const RELEASED = releasedPages();

/** What is wrong between the pages of the release and those that stand, each with its page. */
function pageFaults(released: Pages, standing: Pages, renames: readonly Rename[]): readonly string[] {
  // A page that has not moved yet stands where the release has it.
  const stands = (path: string): string => (standing.has(pathNow(path, renames)) ? pathNow(path, renames) : path);
  const known = new Set([...released.keys()].map(stands));
  return [
    ...[...released].flatMap(([path, text]) => {
      const now = standing.get(stands(path));
      return now === undefined ? [`${path}: is a page of the release and stands nowhere`] : differencesOf(text, now, renames).map((fault) => `${stands(path)}:${fault}`);
    }),
    ...[...standing.keys()].filter((path) => !known.has(path)).map((path) => `${path}: is no page of the release`),
  ];
}
/** The files whose code names one of the tables in rules/. */
const readersOf = (table: string): readonly string[] =>
  [...sources("payload/ts", "tools/ts", "tests")].filter(([, text]) => code(text).includes(`"${["rules", `${table}.tsv`].join("/")}"`)).map(([path]) => path).sort();
/** What is wrong with what a line says its change follows from, and with the tools it puts in the page. */
function sourceFaults({ now, by }: Rename): readonly string[] {
  const named = new Set(mentionsIn(now).map(({ name }) => name));
  const found: string[] = [];
  const allowed = new Set<string>();
  for (const source of by) {
    const job = JOB_LIST.find(({ id }) => id === source);
    if (job?.kind === "tool") {
      const tools = TOOL_NAMES.filter((name) => job.by.includes(spoken(name)));
      if (!tools.some((name) => named.has(name))) found.push(`names no tool of ${source}`);
      for (const name of tools) allowed.add(name);
    } else if (job?.kind !== "event" && !isEventName(source) && !namesDifference(source)) {
      found.push(`follows from "${source}", which is no job of a tool or an event, no listed event and no entry of the record of differences`);
    }
  }
  return [...found, ...[...named].filter((name) => !allowed.has(name)).map((name) => `names the tool ${name}, which none of ${by.join(", ")} gives`)];
}
/**
 * Each place of a page that not exactly one line of the table covers, and each time a line stands in the page and covers no place. Only
 * an entry of the record of differences may change a sentence that runs nothing.
 */
function coverFaults(page: string, renames: readonly Rename[]): readonly string[] {
  const places = placesIn(page);
  const times = renames.flatMap(({ was, by }) => timesIn(page, was).map((time) => ({ ...time, was, by })));
  return [
    ...places.flatMap((place) => {
      const covers = times.filter(({ from, to }) => from <= place.from && place.to <= to);
      return covers.length === 1 ? [] : [`${place.line}: ${covers.length} lines of the table for ${place.text}`];
    }),
    ...times.filter(({ from, to, by }) => !by.some(namesDifference) && !places.some((place) => from <= place.from && place.to <= to)).map(({ from, was }) => `${lineAt(page, from)}: no place at ${was}`),
  ];
}
const coverOf = (pages: Pages, renames: readonly Rename[]): readonly string[] => [...pages].flatMap(([path, text]) => coverFaults(text, renames).map((fault) => `${path}:${fault}`));

describe("RENAMES", () => {
  test("every place where a page of the release has something of bionic's run has exactly one line of the table", () => {
    expect([...RELEASED.values()].flatMap(placesIn).length).toBeGreaterThan(200);
    expect(coverOf(RELEASED, RENAMES)).toEqual([]);
  });

  test("a line taken out of the table leaves its places open, and each line stands in a page of the release", () => {
    const pages = [...RELEASED.values()];
    for (const line of RENAMES) {
      const on = pages.filter((text) => text.includes(line.was));
      expect({ line: line.was, on: on.length }).not.toEqual({ line: line.was, on: 0 });
      const left = RENAMES.filter((one) => one !== line);
      // Only a sentence that names no command leaves no place open, and it is changed for an entry of the record of differences.
      const open = on.flatMap((text) => coverFaults(text, left)).length > 0;
      expect({ line: line.was, known: open || line.by.some(namesDifference) }).toEqual({ line: line.was, known: true });
    }
  });

  test("every line names a tool of its job, a listed event or an entry of the record of differences", () => {
    expect(RENAMES.flatMap((line) => sourceFaults(line).map((fault) => `${line.was}: ${fault}`))).toEqual([]);
  });

  test("nothing of bionic's is run in a page with the table applied, and applying it again changes nothing", () => {
    for (const [path, text] of RELEASED) {
      const now = renamed(text, RENAMES);
      expect({ path, places: placesIn(now).map((place) => `${place.line}: ${place.text}`) }).toEqual({ path, places: [] });
      expect(renamed(now, RENAMES)).toBe(now);
    }
  });

  test("what the finder passes over stands in a page of the release, each passage", () => {
    for (const passage of Object.keys(NO_COMMAND)) expect({ passage, stands: [...RELEASED.values()].some((text) => text.includes(passage)) }).toEqual({ passage, stands: true });
  });

  test("each page is the release's but for the table and the glossary, and the places not yet changed are listed", () => {
    const standing = standingPages();
    expect(standing.size).toBeGreaterThan(50);
    for (const [path, text] of standing) {
      const open = placesIn(text);
      if (open.length > 0) console.log(`not yet changed: ${path}: ${open.length}, at lines ${[...new Set(open.map(({ line }) => line))].join(", ")}`);
    }
    expect(pageFaults(RELEASED, standing, RENAMES)).toEqual([]);
  });

  test("the glossary gives each term with every form it replaced, the sense in brackets beside it and the names held outside, and has one reader", () => {
    expect(readGlossary([["tool", "One thing.", "verb, verbs; command, commands (of bionic's own, typed)", "x; y z"], ["page", "Markdown.", "-", "-"]])).toEqual([
      { term: "tool", replaced: ["verb", "verbs", "command", "commands"], senses: { command: "of bionic's own, typed", commands: "of bionic's own, typed" }, outside: ["x", "y z"] },
      { term: "page", replaced: [], senses: {}, outside: [] },
    ]);
    expect(readersOf("glossary")).toEqual(["tools/ts/renames.ts"]);
  });

  test("the job list gives each job with its forms and where each argument goes, and has one reader", () => {
    expect(readJobs([["J1", "a.sh <x> · b.sh", "It does.", "tool", "run end, run bind", "<x> > id, name[]; --y > -", "-"], ["X1", "c.sh", "Ends.", "dropped", "-", "-", "-"]])).toEqual([
      { id: "J1", forms: ["a.sh <x>", "b.sh"], kind: "tool", by: ["run end", "run bind"], arguments: [{ from: "<x>", to: ["id", "name[]"] }, { from: "--y", to: [] }] },
      { id: "X1", forms: ["c.sh"], kind: "dropped", by: [], arguments: [] },
    ]);
    expect(() => readJobs([["J1", "a.sh", "", "tool", "run end", "<x>", "-"]])).toThrow("J1 of the job list has an argument that goes nowhere: <x>");
    // The test of the shell's places reads the heading of the job list, and no row of it.
    expect(readersOf("jobs")).toEqual(["tests/shell-places.test.ts", "tools/ts/job-list.ts"]);
  });

  describe("what the comparison finds", () => {
    const row = (was: string, now: string, by = "J20"): Rename => ({ was, now, by: [by] });
    const TABLE = [row("`session-poker.sh end`", "`mcp__plugin_bionic_core__run_end`"), row("/bionic:sitrep", "/bionic:status", "difference 26")];
    const PAGE = "# Ending\n\nThe roster row is kept by the person. End a run by\n`session-poker.sh end`, and read it whole.\n\n- One.\n- Two.\n";
    const PATH = "agents-src/blocks/ending.md";
    const faults = (standing: string): readonly string[] => pageFaults(new Map([[PATH, PAGE]]), new Map([[PATH, standing]]), TABLE);

    test("nothing in a page that is as it was, in one that is changed by the table, and in one whose words are the glossary's", () => {
      expect(faults(PAGE)).toEqual([]);
      expect(faults(renamed(PAGE, TABLE))).toEqual([]);
      expect(faults("# Ending\n\nThe agent entry is kept by the principal.\nEnd a run by `mcp__plugin_bionic_core__run_end`, and read it whole.\n\n- One.\n- Two.\n")).toEqual([]);
    });

    test.each([
      ["a whole run", "a full test run"], ["two whole runs", "two full test runs"], ["the close", "the close-out"], ["the whole run", "the full test run"],
    ])("nothing where a term that ends on a small word stands whole: %s", (was, now) => {
      const page = (words: string): string => `# Ending\n\nNothing lands before ${words} is over.\n`;
      expect(differencesOf(page(was), page(now), TABLE)).toEqual([]);
      const last = now.split(/[ -]/).at(-1) ?? "";
      expect(differencesOf(page(was), page(now.replace(/(?<=^\w+ ).*$/, last)), TABLE)).toHaveLength(1);
      expect(differencesOf(page(was), page(`${now} ${last}`), TABLE)).toHaveLength(1);
    });

    // The words the glossary replaced in more than one sense, each sense with its term, and those that came after the first pages did.
    test.each([
      ["## Hooks", "## Guardrails"], ["the governing-skill hook refuses it", "the governing-skill guardrail refuses it"],
      ["## Hooks", "## Events"], ["every hook starts it", "every event starts it"],
      ["the blocked-on-user wall", "the blocked-on-principal turn-end rule"], ["two walls at a turn's end", "two turn-end rules at a turn's end"],
      ["the wall refuses the commit", "the guardrail refuses the commit"],
      ["the situation report is out", "the status report is out"], ["on the person's word", "on the principal's direction"], ["the user's word", "the principal's direction"],
      ["a born row", "a registered task"], ["it births each", "it registers each"], ["a refused birth", "a refused registration"], ["leaves the row unborn", "leaves the task unregistered"],
      ["at the birth of an agent", "at the start of an agent"], ["a row is born at its first commit", "a task is started at its first commit"],
    ])("nothing where a replaced word became the term of its sense: %s, %s", (was, now) => {
      const page = (words: string): string => `# Ending\n\n${words}\n`;
      expect(differencesOf(page(was), page(now), TABLE)).toEqual([]);
      // No term stands for a word of another.
      expect(differencesOf(page(was), page(now.replace(/Guardrail|guardrail|Event|event|rule|status|direction|regist|start/, "monitor")), TABLE)).toHaveLength(1);
    });

    test.each([
      ["a word changed", PAGE.replace("kept", "held")],
      ["a word taken out", PAGE.replace("read it whole", "read it")],
      ["a word put in", PAGE.replace("End a run", "Always end a run")],
      ["a mark taken out", PAGE.replace("whole.", "whole")],
      ["a paragraph put in", `${PAGE}\nAnd more.\n`],
      ["a paragraph taken out", PAGE.replace("\n\n- One.\n- Two.", "")],
      ["two paragraphs made one", PAGE.replace("whole.\n\n- One", "whole.\n- Ones")],
      ["a tool that the table does not give", PAGE.replace("`session-poker.sh end`", "`mcp__plugin_bionic_core__run_reopen`")],
      ["a replaced word that became the term of another", PAGE.replace("The roster row", "The worktree")],
      ["a small word of a term by itself", PAGE.replace("the person", "the")],
      ["a term where the release has an ordinary word", PAGE.replace("a run", "a task")],
    ])("%s", (_what, standing) => {
      expect(standing).not.toBe(PAGE);
      const found = faults(standing);
      expect(found).toHaveLength(1);
      expect(found[0]).toMatch(/^agents-src\/blocks\/ending\.md:\d+: differs at "/);
    });

    test("nothing in the list of tools a role's page gains, and a difference where such a line stands in the text", () => {
      const role = (front: string, text = ""): string => `---\nname: critic\n${front}---\n\n${PAGE}${text}`;
      const line = "tools: Read, mcp__plugin_bionic_core__run_show\n";
      expect(differencesOf(role(""), role(line), TABLE)).toEqual([]);
      expect(differencesOf(role(""), role("tools: Read\n"), TABLE)).toHaveLength(1);
      expect(differencesOf(role(""), role("", line), TABLE)).toHaveLength(1);
      expect(differencesOf(role(""), role(line + line), TABLE)).toHaveLength(1);
    });

    test("a page that is missing and a page the release does not have", () => {
      expect(pageFaults(new Map([[PATH, PAGE]]), new Map([["agents-src/blocks/new.md", PAGE]]), TABLE)).toEqual([
        `${PATH}: is a page of the release and stands nowhere`, "agents-src/blocks/new.md: is no page of the release",
      ]);
    });

    test("a skill whose slash name changed is read at its new folder, and at its old one until it has moved", () => {
      const released = new Map([["skills/sitrep/SKILL.md", PAGE]]);
      expect(pageFaults(released, new Map([["skills/sitrep/SKILL.md", PAGE]]), TABLE)).toEqual([]);
      expect(pageFaults(released, new Map([["skills/status/SKILL.md", PAGE]]), TABLE)).toEqual([]);
      expect(pageFaults(released, new Map([["skills/status/SKILL.md", PAGE.replace("One", "More")]]), TABLE)).toHaveLength(1);
      expect(pageFaults(released, new Map([["skills/state/SKILL.md", PAGE]]), TABLE)).toHaveLength(2);
    });

    test.each([
      ["a job with no tool of its own in the page", row("x", "the run ends"), "names no tool of J20"],
      ["a tool of another job", row("x", "`mcp__plugin_bionic_core__run_end` or `mcp__plugin_bionic_core__run_halt`"), "names the tool run_halt, which none of J20 gives"],
      ["a tool there is none of", row("x", "`mcp__plugin_bionic_core__run_ends`"), "names no tool of J20"],
      ["a job the core does unasked", row("x", "y", "J4"), "follows from \"J4\""],
      ["no such event", row("x", "y", "before-turn"), "follows from \"before-turn\""],
      ["no such entry", row("x", "y", `difference ${DIFFERENCES + 1}`), `follows from "difference ${DIFFERENCES + 1}"`],
      ["an entry before the first", row("x", "y", "difference 0"), "follows from \"difference 0\""],
    ])("a line that follows from nothing: %s", (_what, line, why) => {
      expect(sourceFaults(line).join("\n")).toContain(why);
    });

    test("a place under two lines of the table, and a line of a job that stands where nothing is run", () => {
      expect(coverFaults(PAGE, [...TABLE, row("by\n`session-poker.sh end`,", "by it,")])).toEqual(["4: 2 lines of the table for session-poker.sh end"]);
      expect(coverFaults(PAGE, [...TABLE, row("read it whole", "read it")])).toEqual(["4: no place at read it whole"]);
      expect(coverFaults(PAGE, [...TABLE, row("read it whole", "read it", "difference 20")])).toEqual([]);
      expect(coverFaults(PAGE, [...TABLE, { was: "read it whole", now: "call `mcp__plugin_bionic_core__run_end`", by: ["J20", "difference 20"] }])).toEqual([]);
    });

    test("a line with a column too few, one with none to change and one with no reason", () => {
      expect(readRenames([["a⏎b", "", "J1, difference 2"]])).toEqual([{ was: "a\nb", now: "", by: ["J1", "difference 2"] }]);
      for (const columns of [["a", "b"], ["", "b", "J1"], ["a", "b", ""], ["a", "b", "J1", "c"]]) expect(() => readRenames([columns])).toThrow("three columns");
    });
  });

  describe("what the finder finds", () => {
    test.each([
      ["a script by its path", "run `bash <plugin-root>/scripts/doctor.sh`"],
      ["a script outside a code span", "run hooks/session-poker.sh end"],
      ["a script in a code block", "```bash\nhooks/session-poker.sh\n```"],
      ["a script in a code block under an item of a list", "- So:\n\n  ```bash\n  hooks/session-poker.sh\n  ```"],
      ["a command alone on a line of a code block under an item of a list", "- So:\n\n  ```\n  reopen\n  ```"],
      ["a script in the front matter", "---\nallowed-tools: Bash(bash ${CLAUDE_PLUGIN_ROOT}/scripts/doctor.sh:*)\n---"],
      ["a shell started on a test file", "run sh tests/a.test.sh"],
      ["a command by itself", "call `reopen`"],
      ["a command with its words, over the end of a line", "call `finding-move\n  <record>`"],
      ["a command of two words outside a code span", "then release-check reads it"],
      ["a named question", "ask `reviews <head>`"],
      ["an option by itself", "with `--starter person`"],
      ["a function of a library", "ask `jit_check`"],
      ["a word to bionic before a command", "`BIONIC_EXPECT=red make test`"],
      ["the slash name that is gone", "type `/bionic:sitrep`"],
    ])("%s", (_what, page) => {
      expect(placesIn(page)).toHaveLength(1);
    });

    test.each([
      ["a test file's name", "`tests/a.test.sh` holds it"],
      ["a tool's call", "call `mcp__plugin_bionic_core__run_advance {\"steps\": [8]}`"],
      ["a setting of the project", "`release-check: <command>`"],
      ["a name a project's own command reads", "`BIONIC_CHECK_BASE` and `BIONIC_TEST_TIMING`"],
      ["a page in the plugin's folder", "read `<plugin-root>/skills/canonical-sdlc/SKILL.md`"],
      ["a word of a command in a sentence", "the run is at an end, and a task may start"],
      ["an option of another program", "`playwright-cli open --headed`"],
    ])("nothing at %s", (_what, page) => {
      expect(placesIn(`${page}\n\nEnd it by \`session-poker.sh end\`.`).map(({ text }) => text)).toEqual(["session-poker.sh end"]);
    });
  });
});

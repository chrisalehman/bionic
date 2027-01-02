// Every call of a tool that a page tells somebody to make is one the table of tools accepts, under the whole name Claude Code gives the
// tool, and nobody is told to reach bionic by a shell command. Each page is read as it stands and as the table of renames makes it, so
// that a call is held before a page has it. A command line that still stands in a page is listed, and fails nothing.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { readJson } from "../../payload/ts/claude-code/protocol.ts";
import { fitted, isObject } from "../../payload/ts/formats/shape.ts";
import type { Form } from "../../payload/ts/tool-calls/arguments.ts";
import { isToolName, readCall, spoken, TABLE, type ToolName } from "../../payload/ts/tool-calls/table.ts";
import { fragmentsIn, mentionsIn, OWN_NAME, placesIn, releasedPages, renamed, RENAMES, runsBionic, standingPages, writingFaults } from "../../tools/ts/renames.ts";
import { code, sources } from "../shape/sources.ts";

// ---- a call as a page writes it, filled in

/** What a reader puts for a name in <...>, where not every text will do. */
const SAMPLES: Readonly<Record<string, string>> = {
  n: "7", N: "7", k: "1", minutes: "7", id: "T7", address: "https://code.invalid/pull/7",
};
const ANY_TEXT = "x";
const sampleOf = (name: string): string => SAMPLES[name] ?? ANY_TEXT;
/** What a page writes as arguments, with each <...> filled in: once, or once for each word of each choice <a|b>. */
function filled(written: string): readonly string[] {
  const choice = /<([^<>|]+(?:\|[^<>|]+)+)>/.exec(written);
  if (choice !== null) return (choice[1] ?? "").split("|").flatMap((word) => filled(written.replaceAll(choice[0], word)));
  return [written.replace(/<([^<>]+)>/g, (_whole, name: string) => sampleOf(name))];
}
function parsed(written: string): Readonly<Record<string, unknown>> | null {
  const read = readJson(written);
  return read.ok && isObject(read.value) ? read.value : null;
}

/** What is wrong with the calls of a page, each with its line. */
function callFaults(page: string): readonly string[] {
  const mentions = mentionsIn(page);
  const ofCalls = mentions.flatMap(({ line, name, given }) => {
    if (!isToolName(name)) return [`${line}: there is no tool ${OWN_TOOL}${name}`];
    return (given === null ? [] : filled(given)).flatMap((one) => {
      const values = parsed(one);
      if (values === null) return [`${line}: the arguments of ${name} are no JSON: ${one}`];
      return readCall(name, values).ok ? [] : [`${line}: ${name} does not take ${one}`];
    });
  });
  const ofFragments = fragmentsIn(page).flatMap(({ line, of, written }) => filled(`{${written}}`).flatMap((one) => {
    const values = parsed(one);
    return values !== null && of !== null && isToolName(of) && takes(of, values) ? [] : [`${line}: the tool named last, ${of ?? "none"}, does not take ${written}`];
  }));
  return [...writingFaults(page), ...ofCalls, ...ofFragments];
}
/** Whether one form of a tool has each of the arguments and takes its value. */
const takes = (name: ToolName, values: Readonly<Record<string, unknown>>): boolean => {
  const forms: readonly Form[] = TABLE[name].forms;
  return forms.some((form) => Object.entries(values).every(([argument, value]) => Object.hasOwn(form, argument) && form[argument] !== undefined && fitted(form[argument].shape, value).ok));
};

/** The tools the table of renames puts in a page of the release. */
const expected = (page: string): number => RENAMES.filter(({ was, now }) => page.includes(was) && mentionsIn(now).length > 0).length;

/**
 * What a wording shows as a shell's command and nobody is told to run. Whoever gives a second opinion on a decision judges it in the form in
 * which the question was measured, and that form is a command of a shell.
 */
const SHOWN = [
  "its --cause argument is the problem, its --decided argument is what was decided, and its --belongs argument is where the change goes",
  "`ruling-call --cause ${asWord(question.cause)} --decided ${asWord(question.decided)} --belongs ${asWord(question.belongs)}`",
];

describe("CALLS", () => {
  const RELEASED = releasedPages();

  test("every call the table of renames puts in a page is accepted", () => {
    let calls = 0;
    for (const [path, text] of RELEASED) {
      const now = renamed(text, RENAMES);
      expect({ path, faults: callFaults(now) }).toEqual({ path, faults: [] });
      calls += mentionsIn(now).filter(({ given }) => given !== null).length;
    }
    expect(calls).toBeGreaterThan(100);
  });

  test("every call of a page as it stands is accepted", () => {
    for (const [path, text] of standingPages()) expect({ path, faults: callFaults(text) }).toEqual({ path, faults: [] });
  });

  test("a page yields a call wherever the table of renames expects one", () => {
    let pages = 0;
    for (const [path, text] of RELEASED) {
      if (expected(text) === 0) continue;
      pages += 1;
      expect({ path, enough: mentionsIn(renamed(text, RENAMES)).length >= expected(text) }).toEqual({ path, enough: true });
    }
    expect(pages).toBeGreaterThan(25);
  });

  test("no page with the table applied and no wording holds a command line that runs bionic, and the pages that still do are listed", () => {
    for (const [path, text] of RELEASED) expect({ path, runs: placesIn(renamed(text, RENAMES)).map((place) => place.text) }).toEqual({ path, runs: [] });
    const wordings = sources("payload/ts/messages");
    expect(wordings.size).toBeGreaterThan(20);
    for (const shown of SHOWN) expect([...wordings].filter(([, text]) => runsBionic(shown) && code(text).includes(shown)).map(([path]) => path)).toEqual(["payload/ts/messages/second-opinion.ts"]);
    for (const [path, text] of wordings) expect({ path, runs: runsBionic(SHOWN.reduce((rest, shown) => rest.replace(shown, ""), code(text))) }).toEqual({ path, runs: false });
    for (const [path, text] of standingPages()) {
      const open = placesIn(text).length;
      if (open > 0) console.log(`still holds a command line: ${path}: ${open}`);
    }
  });

  test("no wording names a tool that is none", () => {
    for (const [path, text] of sources("payload/ts/messages")) expect({ path, none: [...code(text).matchAll(OWN_NAME)].filter((one) => !isToolName(one[1] ?? "")) }).toEqual({ path, none: [] });
  });

  test("a tool is named as a page or a job says it in one place", () => {
    expect(["agent_stand-down", "run_end"].filter(isToolName).map(spoken)).toEqual(["agent stand-down", "run end"]);
    const built = /\$\{[^{}]*group[^{}]*\} \$\{[^{}]*job[^{}]*\}|\.replace(?:All)?\("_", " "\)/i;
    expect([...sources("payload/ts", "tools/ts", "tests")].filter(([, text]) => built.test(code(text))).map(([path]) => path)).toEqual(["payload/ts/tool-calls/table.ts"]);
  });

  describe("what the reading of a page finds", () => {
    const EXTEND = `${OWN_TOOL}agent_extend`;
    const GOOD = `Call \`${EXTEND} {"agent": "<name>", "why": "<why>"}\`, or \`${EXTEND}\` with \`"to": "90m"\`.`;

    test("nothing in a page whose calls are right", () => {
      expect(mentionsIn(GOOD)).toHaveLength(2);
      expect(callFaults(GOOD)).toEqual([]);
      expect(callFaults(`---\nallowed-tools: ${EXTEND}, ${OWN_TOOL}run_end\n---\n\n\`\`\`\nLands-by: ${OWN_TOOL}landing_submit {"task": "<id>"}  # last act\n\`\`\`\n`)).toEqual([]);
      expect(callFaults(`| a | \`${OWN_TOOL}evidence_check {"record": "<record>", "kind": "<evidence\\|structure>"}\` |`)).toEqual([]);
    });

    test.each([
      ["an argument misspelled", GOOD.replace("\"why\"", "\"whys\""), "agent_extend does not take"],
      ["an argument left out", GOOD.replace(", \"why\": \"<why>\"", ""), "agent_extend does not take"],
      ["a value of another kind", GOOD.replace("\"<why>\"", "7"), "agent_extend does not take"],
      ["one word of a choice that is none", `\`${OWN_TOOL}evidence_check {"record": "r", "kind": "<evidence|walk>"}\``, "evidence_check does not take"],
      ["an argument alone that is misspelled", GOOD.replace("\"to\"", "\"two\""), "the tool named last, agent_extend, does not take"],
      ["an argument alone whose value is wrong", GOOD.replace("\"90m\"", "\"soon\""), "the tool named last, agent_extend, does not take"],
      ["an argument alone of a tool named before the last", `${GOOD} By \`${OWN_TOOL}run_end\` with \`"to": "90m"\`.`, "the tool named last, run_end, does not take"],
      ["a tool there is none of", GOOD.replace("`, or `", "s`, or `").replaceAll("agent_extend", "agent_extends"), "there is no tool"],
      ["arguments that are no JSON", GOOD.replace("{\"agent\"", "{agent"), "are no JSON"],
      ["arguments as a command line has them", `\`${EXTEND} --agent x\``, "is not a whole name alone"],
      ["a whole name outside a code span", `Call ${EXTEND}.`, "stands outside a code span"],
      ["a whole name in the list of another key", `---\ndescription: ${EXTEND}\n---\n`, "stands outside a code span"],
      ["the short name", "`agent_extend {\"agent\": \"x\"}`", "by less than its whole name"],
      ["the name as people say it", "`agent extend`", "by less than its whole name"],
    ])("%s", (_what, page, why) => {
      expect(callFaults(page).join("\n")).toContain(why);
    });

    test.each([
      ["a script", "run session-poker.sh duty"],
      ["a command of two words", "then release-check reads it"],
      ["an option", "give it --starter person"],
      ["a command in a code span", "run \\`reopen <step>\\` first"],
      ["a command alone in a code span", "run \\`adopt\\` first"],
    ])("a command line in a wording: %s", (_what, source) => {
      expect(runsBionic(source)).toBe(true);
    });

    test.each([
      ["a kind of message", "`session notice` says it in full"],
      ["a word of a command in a sentence", "the run is at an end, so nobody can reopen it"],
      ["a setting in a code span", "write \\`walk: exempt\\`"],
      ["an option of another program", "git merge --no-ff"],
    ])("nothing in a wording at %s", (_what, source) => {
      expect(runsBionic(source)).toBe(false);
    });
  });
});

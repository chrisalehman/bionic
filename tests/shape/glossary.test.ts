// § GLOSSARY: one term for one thing, in the program, its names, its tables and its pages.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { existsSync, mkdirSync, mkdtempSync, realpathSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { releasedPages } from "../../tools/ts/renames.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { git } from "../support/host.ts";
import { faults, FOLDERS, read, type Reading } from "./glossary.ts";
import { readingFaults } from "./glossary-reading.ts";
import { beyondKnown } from "./known.ts";
import { plant, write } from "./program.ts";

describe("GLOSSARY", () => {
  const held = ((): (() => Promise<Reading>) => {
    let once: Promise<Reading> | undefined;
    return () => (once ??= read(ROOT));
  })();

  test("no replaced word stands in the program, its names, its tables and its pages", async () => {
    const { faults: found, waiting } = await held();
    if (waiting > 0) console.log(`GLOSSARY: ${waiting} lines of pages are still the release's, and are let pass until they are written anew.`);
    expect(beyondKnown("GLOSSARY", found)).toEqual([]);
    // A folder that went elsewhere would be held no longer, and nothing would say so.
    expect(FOLDERS.filter((folder) => !existsSync(join(ROOT, folder)))).toEqual([]);
  }, 60_000);

  test("each word that is let pass in another sense makes a name in it", async () => {
    expect((await held()).spare).toEqual([]);
    const { spare } = await read(plant({ "payload/ts/core/a.ts": "export type QuestionLine = string;\n" }));
    expect(spare).toContain("reply");
    expect(spare.filter((word) => word === "question" || word === "line")).toEqual([]);
  }, 60_000);

  const ONE: readonly (readonly [name: string, path: string, text: string, shown: readonly string[]])[] = [
    ["a type", "payload/ts/core/a1.ts", "export interface RosterEntry { readonly a: 1 }\n", ["1: \"roster\" is \"agent list\" here: RosterEntry"]],
    ["a type with a word of one sense", "payload/ts/core/a2.ts", "export type OneWriter = string;\n", ["1: \"writer\" is \"writing agent\" here: OneWriter"]],
    ["a type that is called by the word alone", "payload/ts/core/a3.ts", "export type Read = string;\nexport class Outcome {}\n", ["1: \"read\" is \"gather\" or \"result\" here: Read", "2: \"outcome\" is \"result\" here: Outcome"]],
    ["a name that only begins as one held outside", "payload/ts/core/a11.ts", "export const A = \"SubagentStopper\";\n", ["1: \"subagent\" is \"agent\" here: SubagentStopper"]],
    ["a value and a member", "payload/ts/core/a4.ts", "export const waitingDoors = { roster: 1 };\n", ["1: \"doors\" is \"tool\" or \"listed event\" here: waitingDoors", "1: \"roster\" is \"agent list\" here: roster"]],
    ["a sentence", "payload/ts/core/a5.ts", "export const A = \"The roster is gone.\";\n", ["1: \"roster\" is \"agent list\" here: roster"]],
    ["a comment, over the end of its line", "payload/ts/core/a6.ts", "// It waits for the repair\n// command of the start.\nexport const A = 1;\n", ["1: \"repair command\" is \"core\" here: repair command"]],
    ["a rule's name", "payload/ts/domain/a7.ts", "export const A = { name: \"one-writer-for-a-task\" };\n", ["1: \"writer\" is \"writing agent\" here: one-writer-for-a-task"]],
    ["a tool and its argument", "payload/ts/tool-calls/a8.ts", "export const A = { seat_list: { witness: 1 } };\n", ["1: \"seat\" is \"agent\" here: seat_list", "1: \"witness\" is \"monitor\" here: witness"]],
    ["a message", "payload/ts/messages/a9.ts", "export const A = { \"duty-left\": \"Something is left.\" };\n", ["1: \"duty\" is \"turn-end notice\" here: duty-left"]],
    ["a file", "payload/ts/domain/stand-in.ts", "export const A = 1;\n", [": \"stand-in\" is \"stub\" here: stand-in"]],
    ["a text, where one of its two lines lets it stand in no sense", "payload/ts/core/a10.ts", "export const A = \"its verdict\";\n", ["1: \"verdict\" is \"answer to an event\" or \"evidence\" here: verdict"]],
    ["a table's heading", "rules/a.tsv", "# What the sweeper\n# does.\na\tb\n", ["1: \"sweeper\" is \"cleanup\" here: sweeper"]],
    ["a table's line", "payload/ts/core/LIST.tsv", "# What is here.\na.ts\tthe roster\n", ["2: \"roster\" is \"agent list\" here: roster"]],
    // Put together, for the files that name the true list are counted as its readers.
    ["an argument in the list of jobs", ["rules", "jobs.tsv"].join("/"), "# The jobs.\nJ1\troster.sh <x>\tIt does.\ttool\tagent list\t<sitrep> > witness, id; <y> > note\t-\n", ["2: \"witness\" is \"monitor\" here: witness"]],
    ["a page", "agents-src/blocks/a.md", "One.\n\nRead the\nroster row.\n", ["4: \"roster row\" is \"agent entry\" here: roster row"]],
    ["a page's own name", "skills/sitrep/SKILL.md", "One.\n", [": \"sitrep\" is \"status report\" here: sitrep"]],
  ];
  const tree = ((): (() => Promise<readonly string[]>) => {
    let once: Promise<readonly string[]> | undefined;
    return () => (once ??= faults(plant(Object.fromEntries(ONE.map(([, path, text]) => [path, text])))));
  })();
  for (const [name, path, , shown] of ONE) {
    test(`a replaced word is found in ${name}`, async () => {
      const mine = (await tree()).filter((one) => one.startsWith(`${path}:`)).map((one) => one.slice(path.length + 1));
      expect(mine.toSorted()).toEqual(shown.map((one) => one.replace(/^:/, "")).toSorted());
    }, 60_000);
  }
  test("nothing else is found in them, and a folder is named once", async () => {
    expect((await tree()).filter((one) => !ONE.some(([, path]) => one.startsWith(`${path.replace(/\.ts$/, "")}`)))).toEqual([]);
    const two = { "payload/ts/domain/roster/a.ts": "export const A = 1;\n", "payload/ts/domain/roster/b.ts": "export const B = 1;\n" };
    expect(await faults(plant(two))).toEqual(["payload/ts/domain/roster: \"roster\" is \"agent list\" here: roster"]);
  }, 60_000);

  test("a word in another sense, a term with a replaced word in it and a name held outside are let pass", async () => {
    const program = `// The close-out lands on the base. The reader of a line of a file stands in for no one: two lines stand in the log.
export interface ReadOnlyRole { readonly command: string }
export type QuestionLine = "the reply";
export const A = { name: "test-that-takes-its-place" };
export const B = ["SubagentStop", "subagent_type", "BIONIC_FENCE_RUN", "specs/one.md", "verdict: reached", "| AC | verdict |", "hooks/hooks.json"];
export const C = "the agent list, a landing check and a step condition";
`;
    const tool = "export const A = { inputSchema: 1, close_out_gather: { command: 1 } };\n";
    const page = "Ask the person who uses this computer, and wait for the answer. The change holds.\n";
    expect(await read(plant({ "payload/ts/core/a.ts": program, "payload/ts/tool-calls/a.ts": tool, "skills/status/SKILL.md": page, "agents-src/blocks/command-words.md": page,
      "rules/renames.tsv": "# One.\nthe roster\tthe agent list\tJ1\n", "rules/other.tsv": "a\tb\tc\td\te\tx > witness\n" }))).toMatchObject({ faults: [], waiting: 0, unread: "the tree is in no repository" });
  }, 60_000);

  test("a word a project's own people write passes in the one file that reads it, and the leave goes with it", async () => {
    const path = "payload/ts/domain/plan/files.ts";
    expect(await faults(plant({ [path]: "export const A = /^(?:adrs|specs)$/;\n", "payload/ts/core/a.ts": "export const A = /^(?:adrs|specs)$/;\n" }))).toEqual(["payload/ts/core/a.ts:1: \"specs\" is \"design\" here: specs"]);
    expect(await faults(plant({ [path]: "export const A = [/^specs$/, \"roster\"];\n" }))).toEqual([`${path}:1: "roster" is "agent list" here: roster`]);
    expect(await faults(plant({ [path]: "export const A = 1;\n" }))).toEqual([`${path}: may have a replaced word, and has not: specs`]);
  }, 60_000);

  test("a page's line that is still the release's passes until version 3.0.0, and no longer", async () => {
    const [path, line] = [...releasedPages()].flatMap(([at, page]) => page.split("\n").filter((one) => /^[^`]*\broster\b[^`]*$/.test(one)).map((one) => [at, one] as const))[0] ?? ["", ""];
    expect(line).toContain("roster");
    const at = (version: string): string => plant({ "payload/ts/core/a.ts": "export const A = 1;\n", "payload/.claude-plugin/plugin.json": `{ "version": "${version}" }\n`, [path]: `${line}\nThe roster, in a line of its own.\n` });
    const before = await read(at("2.17.0"));
    expect(before.waiting).toBeGreaterThan(0);
    expect(before.faults).toEqual([`${path}:2: "roster" is "agent list" here: roster`]);
    const after = await read(at("3.0.0"));
    expect(after.waiting).toBe(0);
    expect(after.faults.some((one) => one.startsWith(`${path}:1: `))).toBe(true);
    expect(after.faults).toContain(`${path}:2: "roster" is "agent list" here: roster`);
  }, 60_000);

  describe("the named reader's reading", () => {
    test("is newer than every file it read, or there is none yet", async () => {
      const { faults: found, unread } = await held();
      if (unread !== null) console.log(`GLOSSARY: the files are held to no reading of the named reader's, as ${unread}.`);
      expect(found.filter((one) => one.endsWith("the named reader's reading"))).toEqual([]);
    }, 60_000);

    const commit = (root: string): string => {
      git(root, "add", "--all");
      git(root, "-c", "user.name=planted", "-c", "user.email=planted@example.invalid", "commit", "-q", "--no-verify", "-m", "planted");
      return git(root, "rev-parse", "HEAD");
    };
    const KEPT = ".bionic/docs/record/wave-1/glossary-reading.md";
    const FILES = ["a.ts", "b.ts"];
    const NEWER = "is newer than the named reader's reading";

    test("is held to what each file was, and a file read anew has a line of its own", () => {
      const root = join(realpathSync(mkdtempSync(join(tmpdir(), "reading-"))), "main");
      mkdirSync(root);
      expect(readingFaults(root, FILES)).toEqual({ none: "the tree is in no repository" });
      git(root, "init", "-q");
      write(root, { ".gitignore": ".bionic/\n", "a.ts": "1\n", "b.ts": "1\n" });
      const first = commit(root);
      expect(readingFaults(root, FILES)).toEqual({ none: "no reading is kept yet" });
      write(root, { [KEPT]: `# The reading\n\nread: ${first}\n` });
      expect(readingFaults(root, FILES)).toEqual({ faults: [] });

      // A change counts from when it is made, and a file git does not know yet was not read.
      write(root, { "b.ts": "2\n", "c.ts": "1\n" });
      expect(readingFaults(root, [...FILES, "c.ts"])).toEqual({ faults: [`b.ts: ${NEWER}`, `c.ts: ${NEWER}`] });
      const second = commit(root);
      expect(readingFaults(root, FILES)).toEqual({ faults: [`b.ts: ${NEWER}`] });
      write(root, { [KEPT]: `read: ${first}\nread: ${second} b.ts\n` });
      expect(readingFaults(root, FILES)).toEqual({ faults: [] });
      expect(readingFaults(root, [...FILES, "c.ts"])).toEqual({ faults: [`c.ts: ${NEWER}`] });

      // Another worktree of the same repository has its readings in the main checkout.
      const beside = join(root, "../beside");
      git(root, "worktree", "add", "-q", beside, first);
      expect(readingFaults(beside, FILES)).toEqual({ faults: [] });
    });

    test("that names no commit, or one that is not here, is no reading", () => {
      const root = realpathSync(mkdtempSync(join(tmpdir(), "reading-")));
      git(root, "init", "-q");
      write(root, { ".gitignore": ".bionic/\n", "a.ts": "1\n", [KEPT]: "Everything was read.\n" });
      commit(root);
      expect(readingFaults(root, ["a.ts"])).toEqual({ faults: [`${KEPT}: has no line that says what commit was read`, `a.ts: ${NEWER}`] });
      for (const name of ["HEAD", "0123456789012345678901234567890123456789"]) {
        write(root, { [KEPT]: `read: ${name}\n` });
        expect(readingFaults(root, ["a.ts"])).toEqual({ faults: [`${KEPT}: was made of a commit that is not here: ${name}`, `a.ts: ${NEWER}`] });
      }
    });
  });
});

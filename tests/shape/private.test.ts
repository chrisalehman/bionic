// § PRIVATE: what may stand in nothing that is published.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { mkdtempSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir, userInfo } from "node:os";
import { join } from "node:path";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { git } from "../support/host.ts";
import { faults, privateList } from "./private.ts";
import { write } from "./program.ts";

/** A repository with the settings given, and a private list of made-up names beside it. */
function repository(settings = true): string {
  const beside = realpathSync(mkdtempSync(join(tmpdir(), "private-")));
  const made = join(beside, "repository");
  write(beside, { "names.list": "# names of nobody\nMarvella Quandt\nproject heliotrope\n" });
  write(made, { "a.ts": "export const a = 1;\n", ...(settings ? { ".bionic/config.yaml": "scale: wave\nrelease-check: bash tests/lib/release-check.sh ../names.list\n" } : {}) });
  git(made, "init", "-q");
  writeFileSync(join(made, ".git/info/exclude"), ".bionic/\n");
  commit(made, "begun");
  return made;
}
function commit(made: string, message: string): void {
  git(made, "add", "--all");
  git(made, "-c", "user.name=planted", "-c", "user.email=planted@example.invalid", "commit", "-q", "--no-verify", "-m", message);
}

describe("PRIVATE", () => {
  // The scan reads all that was published since the last release, and builds a repository of its own to prove that it can find each entry.
  const LONG = 240_000;
  const list = privateList(ROOT);

  test(`nothing published holds a path of this machine${"at" in list ? " or a line of the private list" : `; no name was looked for, as ${list.none}`}`, async () => {
    expect(await faults(ROOT)).toEqual([]);
  }, LONG);

  const ENTRY = /^a line of the private list: entry=(\d+) at (?:blob [0-9a-f]{12} line \d+|commit [0-9a-f]{12} message(?: line \d+)?|path #\d+|path in commit [0-9a-f]{12} #\d+)$/;
  const entriesIn = (found: readonly string[]): readonly string[] => found.map((one) => ENTRY.exec(one)?.[1] ?? one);
  const planted: readonly (readonly [name: string, plant: (made: string) => void, entries: readonly string[]])[] = [
    ["a name in a file", (made) => { write(made, { "b.ts": "// asked for by marvella   quandt\n" }); commit(made, "more"); }, ["2"]],
    ["a name over the end of a line", (made) => { write(made, { "b.ts": "// asked for by Marvella\n// Quandt\n" }); commit(made, "more"); }, ["2"]],
    ["a name of a file", (made) => { write(made, { "project heliotrope.md": "\n" }); commit(made, "more"); }, ["3"]],
    ["a name in a message", (made) => { write(made, { "b.ts": "\n" }); commit(made, "for Project Heliotrope"); }, ["3"]],
    ["a name that was taken out again", (made) => { write(made, { "b.ts": "// Marvella Quandt\n" }); commit(made, "more"); write(made, { "b.ts": "\n" }); commit(made, "less"); }, ["2"]],
  ];
  for (const [name, plantIn, entries] of planted) {
    test(`${name} is found, and the name is not shown`, async () => {
      const made = repository();
      expect(await faults(made)).toEqual([]);
      plantIn(made);
      expect(entriesIn(await faults(made))).toEqual(entries);
    }, LONG);
  }

  test("the home of this machine's person is found in a file and in a message, with no list too", async () => {
    const made = repository(false);
    expect(privateList(made)).toEqual({ none: "the project has no settings that name a private list" });
    expect(await faults(made)).toEqual([]);
    write(made, { "b.ts": `// kept in ${userInfo().homedir}/notes\n`, "c.ts": "// kept in /Users/nobody-at-all/notes\n" });
    commit(made, `taken from ${userInfo().homedir}`);
    expect(await faults(made)).toEqual(["b.ts: a path of this machine", `commit ${git(made, "rev-parse", "--short", "HEAD")}: a path of this machine`]);
  }, LONG);

  test("where there is no list the reason is given, and a list that cannot be searched for is no pass", async () => {
    const made = repository();
    write(made, { ".bionic/config.yaml": "scale: wave\n" });
    expect(privateList(made)).toEqual({ none: "the project's release check is given no private list" });
    write(made, { ".bionic/config.yaml": "release-check: bash tests/lib/release-check.sh ../gone.list\n" });
    expect(privateList(made)).toEqual({ none: "the private list is not on this machine" });
    expect(await faults(made)).toEqual([]);
    write(made, { "../empty.list": "# nothing yet\n", ".bionic/config.yaml": "release-check: bash tests/lib/release-check.sh ../empty.list\n" });
    expect(() => faults(made)).toThrow("gave no answer");
  }, LONG);
});

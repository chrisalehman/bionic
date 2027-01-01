// § PRIVATE: what may stand in nothing that is published.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, mkdtempSync, readdirSync, realpathSync, symlinkSync, writeFileSync } from "node:fs";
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
/** What git does in the name of somebody made up. */
const as = (made: string, name: string, ...args: readonly string[]): string => git(made, "-c", `user.name=${name}`, "-c", "user.email=planted@example.invalid", ...args);
function commit(made: string, message: string, name = "planted"): void {
  git(made, "add", "--all");
  as(made, name, "commit", "-q", "--no-verify", "-m", message);
}

describe("PRIVATE", () => {
  // The scan reads all that was published since the last release, and builds a repository of its own to prove that it can find each entry.
  const LONG = 240_000;
  const list = privateList(ROOT);

  test(`nothing published holds a path of this machine${"at" in list ? " or a line of the private list" : "none" in list ? `; no name was looked for, as ${list.none}` : ""}`, async () => {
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

  /** A path of this machine, by what kind of place it was found at. */
  const placesIn = (found: readonly string[]): readonly string[] => found.map((one) => /^a path of this machine: at (blob|path in commit|path|commit(?= [0-9a-f]{12} message)|commit [0-9a-f]{12} (?:author|committer)|tag)\b/.exec(one)?.[1]?.replace(/ [0-9a-f]{12}/, "") ?? one);
  const SOMEBODYS = "/Users/planted-person";
  const KEPT = `kept in ${SOMEBODYS}/notes`;
  const atHome: readonly (readonly [name: string, plant: (made: string) => void, places: readonly string[]])[] = [
    ["in a file", (made) => { write(made, { "b.ts": `// ${KEPT}\n` }); commit(made, "more"); }, ["blob"]],
    ["in a file that was taken out again", (made) => { write(made, { "b.ts": `// ${KEPT}\n` }); commit(made, "more"); write(made, { "b.ts": "\n" }); commit(made, "less"); }, ["blob"]],
    ["in a file that is no text", (made) => { write(made, { "b.bin": `\0${SOMEBODYS}\0` }); commit(made, "more"); }, ["blob"]],
    ["in where a link leads", (made) => { symlinkSync(`${SOMEBODYS}/notes`, join(made, "notes")); commit(made, "more"); }, ["blob"]],
    ["in the name of a file", (made) => { write(made, { [`kept${SOMEBODYS}/b.ts`]: "\n" }); commit(made, "more"); }, ["path"]],
    ["in a message", (made) => { write(made, { "b.ts": "\n" }); commit(made, KEPT); }, ["commit"]],
    ["in the name of who made a commit", (made) => { write(made, { "b.ts": "\n" }); commit(made, "more", KEPT); }, ["commit author", "commit committer"]],
    ["in the message of a tag", (made) => { as(made, "planted", "tag", "-a", "v1", "-m", KEPT); }, ["tag"]],
  ];
  const listsHere = (): readonly string[] => readdirSync(tmpdir()).filter((name) => name.endsWith(".list")).sort();
  for (const [name, plantIn, places] of atHome) {
    test(`a path of this machine ${name} is found with no private list, and the list made for it does not stay`, async () => {
      const made = repository(false);
      const before = listsHere();
      expect(privateList(made)).toEqual({ none: "the project has no settings that name a private list" });
      expect(await faults(made, SOMEBODYS)).toEqual([]);
      plantIn(made);
      expect(placesIn(await faults(made, SOMEBODYS))).toEqual(places);
      expect(await faults(made, "/Users/nobody-at-all")).toEqual([]);
      expect(listsHere()).toEqual(before);
    }, LONG);
  }

  test("the path that is looked for is the home of who runs this, and a private list is searched beside it", async () => {
    const made = repository();
    write(made, { "b.ts": `// kept in ${userInfo().homedir}/notes\n`, "c.ts": "// Marvella Quandt\n" });
    commit(made, "more");
    const [home = "", name = "", ...more] = await faults(made);
    expect([placesIn([home]), entriesIn([name]), more]).toEqual([["blob"], ["2"], []]);
  }, LONG);

  test("a tree in no repository is searched whole, with its links and what is no text", async () => {
    const tree = realpathSync(mkdtempSync(join(tmpdir(), "loose-")));
    write(tree, { "a.ts": "export const a = 1;\n" });
    expect(await faults(tree, SOMEBODYS)).toEqual([]);
    writeFileSync(join(tree, "b.bin"), Buffer.concat([Buffer.from([0xff, 0xfe, 0x00]), Buffer.from(SOMEBODYS)]));
    symlinkSync(`${SOMEBODYS}/notes`, join(tree, "notes"));
    expect(placesIn(await faults(tree, SOMEBODYS))).toEqual(["blob", "blob"]);
  }, LONG);

  test("a repository that git cannot read is no pass", () => {
    const tree = realpathSync(mkdtempSync(join(tmpdir(), "broken-")));
    write(tree, { "a.ts": "export const a = 1;\n", ".git": "gitdir: /nowhere\n" });
    expect(() => faults(tree, SOMEBODYS)).toThrow("gave no answer");
  }, LONG);

  const SETTING = ".bionic/config.yaml: release-check";
  const RUN = "release-check: bash tests/lib/release-check.sh";
  test("no list passes only where the project has no release check", async () => {
    const made = repository();
    for (const settings of ["scale: wave\n", "release-check:\n"]) {
      write(made, { ".bionic/config.yaml": settings });
      expect(privateList(made)).toEqual({ none: "the project has no release check, which would name a private list" });
      expect(await faults(made)).toEqual([]);
    }
  }, LONG);

  const unread: readonly (readonly [name: string, settings: string, fault: string])[] = [
    ["a list that is missing", `${RUN} ../gone.list\n`, `${SETTING}: the private list it names is missing or cannot be read`],
    ["a folder in the list's place", `${RUN} ..\n`, `${SETTING}: the private list it names is missing or cannot be read`],
    ["a list that may not be read", `${RUN} ../closed.list\n`, `${SETTING}: the private list it names is missing or cannot be read`],
    ["a release check with no list", `${RUN}\n`, `${SETTING}: names no private list in the form \`bash tests/lib/release-check.sh <list>\``],
    ["a release check in another form", "release-check: make release-check LIST=../names.list\n", `${SETTING}: names no private list in the form \`bash tests/lib/release-check.sh <list>\``],
    ["two release checks", `${RUN} ../names.list\n${RUN} ../names.list\n`, `${SETTING}: is stated twice, or wrong`],
  ];
  for (const [name, settings, fault] of unread) {
    test(`${name} is a fault, and a path of this machine is looked for all the same`, async () => {
      const made = repository();
      write(made, { "../closed.list": "Marvella Quandt\n", ".bionic/config.yaml": settings });
      chmodSync(join(made, "../closed.list"), 0o000);
      expect(await faults(made)).toEqual([fault]);
      write(made, { "b.ts": `// kept in ${userInfo().homedir}/notes\n` });
      commit(made, "more");
      const [home = "", ...more] = await faults(made);
      expect([placesIn([home]), more]).toEqual([["blob"], [fault]]);
    }, LONG);
  }

  test("the settings are read as the program reads them, with a mark round the value", async () => {
    const made = repository();
    write(made, { "b.ts": "// Marvella Quandt\n", ".bionic/config.yaml": "# release-check: none\nrelease-check: \"bash tests/lib/release-check.sh ../names.list\"\n" });
    commit(made, "more");
    expect(entriesIn(await faults(made))).toEqual(["2"]);
  }, LONG);

  test("a list with nothing to look for is no pass", () => {
    const made = repository();
    write(made, { "../empty.list": "# nothing yet\n", ".bionic/config.yaml": `${RUN} ../empty.list\n` });
    expect(() => faults(made)).toThrow("gave no answer");
  }, LONG);
});

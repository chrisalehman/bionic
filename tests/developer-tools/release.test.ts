// § RELEASE: the check a version passes before it is published. Each thing it refuses is planted once, in a repository of its own.
import "../preload.ts";
import { describe, expect, setDefaultTimeout, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { randomUUID } from "node:crypto";
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readdirSync, realpathSync, unlinkSync, writeFileSync } from "node:fs";
import { tmpdir, userInfo } from "node:os";
import { dirname, join } from "node:path";
import { type Environment, entriesIn, NotSearched, rangeOf, search } from "../../tools/ts/name-scan.ts";
import { commonFolder } from "../../tools/ts/record.ts";
import { FINAL_BUILD } from "../../tools/ts/recorded.ts";
import { releaseCheck } from "../../tools/ts/release-check.ts";
import { onDisk, rendering, SUMS, sumsOf } from "../../tools/ts/render.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { write } from "../shape/program.ts";
import { git } from "../support/host.ts";

type Files = Readonly<Record<string, string>>;

const PLUGIN = "payload/.claude-plugin/plugin.json";
const AT = "0123456789abcdef0123456789abcdef01234567";
const figure = (name: string): string => `figure: ${name} · 2.12.0 10 · now 9`;
const FIGURES = ["run-seconds", "file-seconds", "files-over-300", "tests-characters", "alerts-answered", "fix-to-ready-seconds"].map(figure);
const entry = (version: string, how: { readonly opening?: string; readonly limits?: string; readonly numbers?: readonly string[] } = {}): string => [
  `## ${version} — 2027-01-02`, "", how.opening ?? "A door for cats. AC-1.2 is not met by the\nold door, and D4 is carried.", "",
  "### Known limits", "", how.limits ?? "- The old door sticks (AC-1.2, D4).", "",
  "### The landing numbers", "", ...how.numbers ?? [`\`landing-report --rows\` at ${AT} on 2027-01-02T03:04:05Z:`, "", "```", "T1 seconds=1", ...FIGURES, "```"], "", "D7 is carried, which is no word of the opening.", "",
].join("\n");
const changes = (...entries: readonly string[]): string => `# What changed\n\n${entries.join("")}`;
/** What a version holds that nothing is said of. */
const GOOD: Files = { [PLUGIN]: '{ "name": "planted", "version": "3.1.0" }\n', "CHANGELOG.md": changes(entry("3.1.0"), entry("3.0.0")), "a.md": "A page.\n" };

interface Version {
  readonly folder: string;
  readonly list: string;
}
/** What git does in the name of somebody made up, whom no settings of the repository name. */
const as = (folder: string, ...words: readonly string[]): string => git(folder, "-c", "user.name=planted", "-c", "user.email=planted@example.invalid", ...words);
function commit({ folder }: Version, files: Files, message = "more"): void {
  write(folder, files);
  git(folder, "add", "--all");
  as(folder, "commit", "-q", "--allow-empty", "--no-verify", "-m", message);
}
/** A version in a repository of its own, over the last release, with a private list of made-up names beside it. */
function version(files: Files = {}, released: Files = {}): Version {
  const beside = realpathSync(mkdtempSync(join(tmpdir(), "version-")));
  const made = { folder: join(beside, "repository"), list: join(beside, "names.list") };
  write(beside, { "names.list": "# names of nobody\nMarvella Quandt\n\nproject heliotrope\n" });
  write(made.folder, {});
  git(beside, "init", "-q", "--initial-branch=main", made.folder);
  commit(made, { [PLUGIN]: '{ "name": "planted", "version": "3.0.0" }\n', "CHANGELOG.md": changes(entry("3.0.0")), ...released }, "the last release");
  as(made.folder, "tag", "last");
  commit(made, { ...GOOD, ...files }, "the version");
  return made;
}
/** The environment of a check, in which the range begins at the last release if nothing else is said. */
const given = (named: Environment = {}): Environment => ({ ...process.env, BIONIC_CHECK_RELEASE: "last", BIONIC_CHECK_BASE: "last", ...named });
const checked = ({ folder, list }: Version, named?: Environment, ...words: readonly string[]): ReturnType<typeof releaseCheck> => releaseCheck(folder, [list, ...words], given(named));
/** What a check refuses, each without the words that are before every refusal, and the code it ends with. */
async function refusalsOf(one: Version, named?: Environment, ...words: readonly string[]): Promise<readonly [code: number, ...why: string[]]> {
  const { code, lines } = await checked(one, named, ...words);
  return [code, ...lines.flatMap((line) => (line.startsWith("release-check: ") ? line.slice("release-check: ".length) : line.startsWith("HIT ") ? line.replace(/\b[0-9a-f]{12}\b/, "<id>") : []))];
}
/** What the agents' scratch folder of this account holds, where the check makes the folder it starts the released one in. */
const SCRATCH = join(tmpdir(), `bionic-3-scratch-${userInfo().uid}`);
const inScratch = (): readonly string[] => (existsSync(SCRATCH) ? readdirSync(SCRATCH) : []);

// Each test starts git many times over, and the released check of the shell reads every shell file of three commits.
setDefaultTimeout(240_000);

describe("RELEASE", () => {
  test("this version passes, and the released check is asked of it while it holds shell, with no name to look for", async () => {
    // In a repository that reads the objects of this one, for the shell of macOS cannot run in a folder that cannot be written, as this one's is in the sandbox.
    const beside = realpathSync(mkdtempSync(join(tmpdir(), "version-")));
    const folder = join(beside, "repository");
    git(beside, "init", "-q", "--initial-branch=main", folder);
    write(folder, { ".git/objects/info/alternates": `${join(commonFolder(ROOT), "objects")}\n` });
    git(folder, "update-ref", "HEAD", git(ROOT, "rev-parse", "HEAD"));
    write(beside, { "names.list": `a name nobody has ${randomUUID()}\n` });
    const before = inScratch();
    const { code, lines } = await releaseCheck(folder, [join(beside, "names.list")], given({ BIONIC_CHECK_RELEASE: FINAL_BUILD, BIONIC_CHECK_BASE: "HEAD^" }));
    expect(lines.filter((line) => /^(?:release-check: |HIT |name-scan: )/.test(line))).toEqual([]);
    expect(code).toBe(0);
    const holdsShell = /^(?:hooks|payload\/scripts)\/.*\.sh$/m.test(git(folder, "ls-tree", "-r", "--name-only", "HEAD"));
    const ofSizes = holdsShell ? ["test-size: ", "tools-size: ", "size: executable ", "one-reader: ", "copies: ", "dead-tests: ", "starts: ", "words: ", "figures: "] : ["size: tests ", "size: tools ", "size: shipped "];
    for (const one of ["version: ", "render: every generated page ", "identity: ", ...ofSizes, "entries=1 hits=0 "]) expect(lines.filter((line) => line.startsWith(one))).toHaveLength(1);
    expect(lines.filter((line) => line.startsWith("entries="))).toHaveLength(1);
    expect(inScratch()).toEqual(before);
  });

  test("a version with nothing wrong passes, and each part says so", async () => {
    const { code, lines } = await checked(version());
    expect(lines.map((line) => line.replace(/\b[0-9a-f]{12,40}\b/g, "<id>"))).toEqual([
      "version: 3.1.0 in the list of changes and in the plugin", "render: <id> holds no agents-src", "identity: the project's own config holds none",
      "size: tests 0/0", "size: tools 0/0", "size: shipped 0/0", "entries=2 hits=0 objects=4 head=<id> base=<id>",
    ]);
    expect(code).toBe(0);
  });

  const changelog = (...how: Parameters<typeof entry> extends [unknown, ...infer Rest] ? Rest : never): Files => ({ "CHANGELOG.md": changes(entry("3.1.0", ...how), entry("3.0.0")) });
  const planted: readonly (readonly [name: string, files: Files, code: number, ...refusals: string[]])[] = [
    ["the two places that state the version differ", { [PLUGIN]: '{ "version": "3.0.0" }' }, 1, "version mismatch — CHANGELOG.md says 3.1.0, plugin.json says 3.0.0"],
    ["the plugin states no version", { [PLUGIN]: "{}" }, 2, `refused — no version in ${PLUGIN} at <head>`],
    ["the plugin's declaration cannot be read", { [PLUGIN]: "{" }, 2, `refused — no version in ${PLUGIN} at <head>`],
    ["the list of changes names no version", { "CHANGELOG.md": "# What changed\n" }, 2, "refused — no release heading in CHANGELOG.md at <head>"],
    ["the entry has no landing numbers", changelog({ numbers: [] }), 1, "3.1.0 holds no landing numbers; paste release-note", ...FIGURES.map((_, at) => `the landing numbers of 3.1.0 hold no figure ${FIGURES[at]?.split(" ")[1] ?? ""} beside 2.12.0's`)],
    ["two of the six figures are missing or not read", changelog({ numbers: [`\`landing-report --rows\` at ${AT} on 2027-01-02T03:04:05Z:`, "```", ...FIGURES.slice(1, 5), "figure: fix-to-ready-seconds · 2.12.0 10 · now -", "```", ...FIGURES] }), 1,
      "the landing numbers of 3.1.0 hold no figure run-seconds beside 2.12.0's", "the landing numbers of 3.1.0 hold no figure fix-to-ready-seconds beside 2.12.0's"],
    ["what the opening says is not met stands in no limit", changelog({ limits: "- The old door sticks (AC-1.20, D4).\n" }), 1, "the opening states AC-1.2; Known limits omit it"],
  ];
  for (const [name, files, code, ...refusals] of planted) {
    test(`refused: ${name}`, async () => {
      const made = version(files);
      const head = git(made.folder, "rev-parse", "HEAD");
      expect(await refusalsOf(made)).toEqual([code, ...refusals.map((one) => one.replace("<head>", head))]);
    });
  }

  test("an entry a range leaves as it was is not held to what it lacks, and the range is told", async () => {
    const made = version(changelog({ numbers: [] }));
    commit(made, { "b.md": "More.\n" });
    const { code, lines } = await checked(made, { BIONIC_CHECK_BASE: "HEAD^" });
    expect(code).toBe(0);
    expect(lines.filter((line) => line.startsWith("landing-numbers: "))).toEqual([
      "landing-numbers: note — 3.1.0 holds no landing numbers; paste release-note",
      "landing-numbers: 3.1.0 — this range leaves the entry as it was, so these are notes; a range that changes the entry refuses them",
    ]);
    expect(lines.filter((line) => line.startsWith("figures-stated: note — "))).toHaveLength(6);
    expect((await refusalsOf(made, { BIONIC_CHECK_BASE: undefined }))[0]).toBe(1);
  });

  test("refused: a page that is not the one its template gives, and templates that give none", async () => {
    const sources = Object.fromEntries(git(ROOT, "ls-files", "agents-src").split("\n").filter((path) => /\.(?:tmpl|md)$/.test(path)).map((path) => [path, onDisk(ROOT).read(path) ?? ""]));
    const disk = { ...onDisk(ROOT), read: (path: string) => (path === PLUGIN ? GOOD[PLUGIN] ?? null : onDisk(ROOT).read(path)) };
    const { pages, faults } = rendering(disk);
    expect(faults).toEqual([]);
    const made = version({ ...sources, ...Object.fromEntries(pages), [SUMS]: sumsOf(pages) });
    expect(await refusalsOf(made)).toEqual([0]);
    const [page = ""] = pages.keys();
    commit(made, { [page]: "Written by hand.\n" });
    const [code, ...why] = await refusalsOf(made);
    expect([code, why.length]).toEqual([1, 1]);
    expect(why[0]).toContain("a generated page differs from its render at ");
    expect(why[0]).toContain(page);
    const [template = ""] = Object.keys(sources).filter((path) => path.endsWith(".tmpl"));
    commit(made, { [template]: "<!-- BLOCK: no-such-block -->\n{{NO_SUCH}}\n" });
    const [unmade, ...unmadeWhy] = await refusalsOf(made);
    expect([unmade, unmadeWhy.length]).toEqual([2, 1]);
    expect(unmadeWhy[0]).toContain("cannot be rendered");
  });

  test("refused: a name of who commits in the project's own settings of git", async () => {
    const made = version();
    git(made.folder, "config", "user.name", "planted");
    expect(await refusalsOf(made)).toEqual([1, "the project's own git config holds user.name planted"]);
  });

  // ---- what is private

  const KEPT = "// asked for by marvella   QUANDT\n";
  const found: readonly (readonly [name: string, plant: (made: Version) => void, ...hits: string[]])[] = [
    ["a file", (made) => { commit(made, { "b.ts": `\n${KEPT}` }); }, "HIT entry=2 at blob <id> line 2"],
    ["a file, over the end of a line", (made) => { commit(made, { "b.ts": "/*\n * asked for by Marvella\n * Quandt\n */\n" }); }, "HIT entry=2 at blob <id> line 2"],
    ["a file that was taken out again", (made) => { commit(made, { "b.ts": KEPT }); commit(made, { "b.ts": "\n" }); }, "HIT entry=2 at blob <id> line 1"],
    ["a file's name", (made) => { commit(made, { "project heliotrope.md": "\n" }); }, "HIT entry=4 at path #4"],
    ["a message", (made) => { commit(made, {}, "Project Heliotrope and\n\nMarvella Quandt"); }, "HIT entry=2 at commit <id> message", "HIT entry=4 at commit <id> message"],
    ["the name of who made a commit", ({ folder }) => { git(folder, "-c", "user.name=Marvella Quandt", "-c", "user.email=a@example.invalid", "commit", "-q", "--allow-empty", "-m", "more"); }, "HIT entry=2 at commit <id> author", "HIT entry=2 at commit <id> committer"],
    ["a tag's name", ({ folder }) => { as(folder, "tag", "project\u00a0heliotrope/1"); }, "HIT entry=4 at tag <id>"],
    ["the message of a tag", ({ folder }) => { as(folder, "tag", "-a", "v9", "-m", "for project heliotrope"); }, "HIT entry=4 at tag <id>"],
  ];
  for (const [name, plant, ...hits] of found) {
    test(`refused: a line of the private list in ${name}, and the line is not shown`, async () => {
      const made = version();
      plant(made);
      expect(await refusalsOf(made)).toEqual([1, ...hits]);
      expect((await checked(made)).lines.join("\n").toLowerCase()).not.toMatch(/marvella|quandt|heliotrope/);
    });
  }

  const ofSymbols = (many: number): string => "#".repeat(many);
  const written: readonly (readonly [text: string, isFound: boolean])[] = [
    ["Marvella Quandt", true], ["xMARVELLA\u00a0\t quandtx", true], ["Marvella\nQuandt", true], ["Marvella\r\n\tQuandt", true], ["Marvella\u2028Quandt", true], ["marvella, \" \\\n  // quandt", true],
    [`Marvella ${ofSymbols(24)}\n${ofSymbols(24)} Quandt`, true], [`Marvella${ofSymbols(25)}\nQuandt`, false], [`Marvella\n${ofSymbols(25)}Quandt`, false],
    [`Marvella</a></b><c d="1">\n<e> <f>${ofSymbols(24)}<g>Quandt`, true], ["Marvella</a></b></c></d>\nQuandt", false], ["Marvella\n<a><b><c><d>Quandt", false],
    // What stands between `<` and `>` with no letter is a tag or symbols, whichever lets the entry be found.
    [`Marvella<${ofSymbols(30)}>\nQuandt`, true], [`Marvella<->${`<${ofSymbols(30)}>`.repeat(3)}\nQuandt`, true], [`Marvella${`<${ofSymbols(30)}>`.repeat(4)}\nQuandt`, false], [`Marvella<a>${`<${ofSymbols(30)}>`.repeat(3)}\nQuandt`, false],
    [`Marvella ${"<".repeat(24)}\nQuandt`, true], ["Marvella\n<Quandt>", true], ["Marvella\n<a Quandt>", false],
    ["Marvella\n\nQuandt", false], ["Marvella # Quandt", false], ["MarvellaQuandt", false], ["Marvella\na Quandt", false], ["Marvella and Quandt", false], ["Marvella Marvella Quandt", true], ["oooo bar", true],
    ["an der GROSSEN Straße ς", true], ["an der großen STRASSE Σ", true], ["an der grosen Strase σ", false],
  ];
  test("a name is found in every form it is written in, and two words that stand near each other are none", () => {
    const made = version(Object.fromEntries(written.map(([text], at) => [`forms/${String(at).padStart(2, "0")}`, text])));
    const entries = entriesIn("\ufeffMarvella   Quandt \n#Marvella\n\nan der großen Strasse σ\nooo bar");
    expect(entries.map(({ line, text }) => [line, text])).toEqual([[1, "Marvella   Quandt"], [4, "an der großen Strasse σ"], [5, "ooo bar"]]);
    const places = new Set(search(entries, rangeOf(made.folder, given())).hits.map(({ where }) => /^blob ([0-9a-f]{12}) line 1$/.exec(where)?.[1] ?? where));
    const blobs = git(made.folder, "ls-tree", "-r", "HEAD", "forms/").split("\n").map((line) => line.slice(12, 24));
    expect(written.filter((_, at) => places.has(blobs[at] ?? "")).map(([text]) => text)).toEqual(written.filter(([, isFound]) => isFound).map(([text]) => text));
  });

  /** What is told under a find: where its content came from, and how it is taken out. */
  const toldUnder = async (made: Version, named?: Environment): Promise<readonly string[]> => (await checked(made, named)).lines.filter((line) => line.startsWith("  "));
  const shortHead = ({ folder }: Version): string => git(folder, "rev-parse", "--short=12", "HEAD");
  const outOfHistory = (path: string, from: string, commit: string): string => `  fix: write the history again: git filter-branch --tree-filter '<take it out of ${path}>' -- ${from}`
    + " && git for-each-ref --format='delete %(refname)' refs/original | git update-ref --stdin && git reflog expire --expire=now --all && git gc --prune=now;"
    + ` the same for every other branch that holds ${commit} (git branch -a --contains ${commit}), then search again`;

  test("a find names the commit that brought it, and how it is taken out of the files or of the history", async () => {
    const made = version({}, { "a.md": `\n\n\n${KEPT}${KEPT}` });
    commit(made, { "b\t\"é.ts": `\n\n\n${KEPT}\n${KEPT}` });
    const [brought, name] = [shortHead(made), '"b\\011\\"\\303\\251.ts"'];
    expect((await refusalsOf(made)).slice(1)).toEqual(["HIT entry=2 at blob <id> line 4", "HIT entry=2 at blob <id> line 6"]);
    expect(await toldUnder(made)).toEqual([`  in commit ${brought} path ${name}`, `  fix: take it out of ${name}, commit, and search again`]);
    commit(made, { "b\t\"é.ts": "\n" });
    expect(await toldUnder(made)).toEqual([`  in commit ${brought} path ${name}`, outOfHistory(name, `${brought}^..main`, brought)]);
    git(made.folder, "checkout", "-q", "--detach");
    expect((await toldUnder(made))[1]).toBe(outOfHistory(name, `${brought}^..<branch>`, brought));
    expect((await toldUnder(made, { BIONIC_CHECK_BRANCH: "work/b" }))[1]).toBe(outOfHistory(name, `${brought}^..work/b`, brought));
    expect((await toldUnder(made, { BIONIC_CHECK_BRANCH: "project\u00a0heliotrope" }))[1]).toBe(outOfHistory(name, `${brought}^..<branch>`, brought));
  });

  test("a find in what the release has already, and in the first commit, is told by the head and by the whole branch", async () => {
    const made = version({}, { "old.ts": KEPT });
    expect(await toldUnder(made)).toEqual([`  in commit ${shortHead(made)} path old.ts`, "  fix: take it out of old.ts, commit, and search again"]);
    commit(made, { "old.ts": "\n" });
    expect(await refusalsOf(made)).toEqual([0]);
    const first = git(made.folder, "rev-parse", "--short=12", "last");
    git(made.folder, "tag", "-d", "last");
    expect(await toldUnder(made, { BIONIC_CHECK_BASE: undefined, BIONIC_CHECK_RELEASE: undefined })).toEqual([`  in commit ${first} path old.ts`, outOfHistory("old.ts", "main", first)]);
  });

  test("a path that holds an entry is told by its number, or withheld where the head has it no more", async () => {
    const made = version();
    commit(made, { "project heliotrope.ts": KEPT });
    const brought = shortHead(made);
    expect(await toldUnder(made)).toEqual([`  in commit ${brought} path #4`, "  fix: take it out of the path at #4, commit, and search again"]);
    git(made.folder, "mv", "project heliotrope.ts", "b.ts");
    commit(made, { "b.ts": "\n" });
    expect(await toldUnder(made)).toEqual([`  in commit ${brought} path withheld (it holds an entry)`, outOfHistory("the withheld path", `${brought}^..main`, brought)]);
  });

  test("with no base named the range begins at the newest tag before the head", () => {
    const { folder } = version();
    const [last, head] = ["last", "HEAD"].map((name) => git(folder, "rev-parse", name));
    as(folder, "tag", "-a", "here", "-m", "the head's own");
    expect(rangeOf(folder, {})).toEqual({ repository: folder, base: last ?? null, head: head ?? "", branch: "main" });
    git(folder, "tag", "-d", "last");
    expect(rangeOf(folder, {}).base).toBeNull();
    expect(() => rangeOf(folder, { BIONIC_CHECK_BASE: "none" })).toThrow(new NotSearched("the base names no commit"));
    expect(() => rangeOf(folder, { BIONIC_CHECK_HEAD: "none" })).toThrow(new NotSearched("the head names no commit"));
  });

  test("who made a commit is read as a name and an address, without the time beside them", () => {
    const { folder } = version();
    const count = (list: string): number => search(entriesIn(list), rangeOf(folder, given())).hits.filter(({ where }) => where.startsWith("commit ")).length;
    expect(["planted", "planted@example.invalid", "planted <planted", "planted@example.invalid> 1"].map(count)).toEqual([2, 2, 0, 0]);
  });

  test("what is searched is what a push would send: an object put in another's place is passed over, and one that is gone ends the search", async () => {
    const made = version({}, { "kept.ts": "export const kept = 1;\n" });
    commit(made, { "b.ts": KEPT });
    const held = git(made.folder, "rev-parse", "HEAD:b.ts");
    git(made.folder, "replace", held, git(made.folder, "rev-parse", "HEAD:a.md"));
    expect((await refusalsOf(made))[0]).toBe(1);
    const without = async (object: string): Promise<readonly unknown[]> => {
      unlinkSync(join(made.folder, ".git/objects", object.slice(0, 2), object.slice(2)));
      const { code, lines } = await checked(made);
      return [code, lines.at(-1)];
    };
    const before = git(made.folder, "rev-parse", "HEAD:kept.ts");
    expect(await without(before)).toEqual([2, `name-scan: the object ${before.slice(0, 12)} cannot be read whole`]);
    expect(await without(held)).toEqual([2, "name-scan: git rev-list gave no answer, so not all could be read"]);
  });

  test("an entry that is not found where it is known to stand ends the search", () => {
    const { folder } = version();
    const [entryGiven] = entriesIn("Marvella Quandt");
    if (entryGiven === undefined) throw new Error("no entry was read");
    expect(search([entryGiven], rangeOf(folder, {})).hits).toEqual([]);
    expect(() => search([{ ...entryGiven, words: ["marvella-quandt"] }], rangeOf(folder, {}))).toThrow(new NotSearched("the entry on line 1 of the list is not found where it stands in capitals, so the search would find nothing"));
  });

  const unread: readonly (readonly [name: string, words: (made: Version) => readonly string[], why: string])[] = [
    ["no list", () => [], "release-check: refused — usage: bun tools/ts/release-check.ts <private list> [--limits]"],
    ["a list with no name", () => [""], "release-check: refused — usage: bun tools/ts/release-check.ts <private list> [--limits]"],
    ["a word it does not know", ({ list }) => [list, "--count"], "release-check: refused — usage: bun tools/ts/release-check.ts <private list> [--limits]"],
    ["a list that is not there", ({ list }) => [`${list}.gone`], "name-scan: the list is missing or is no file"],
    ["a folder in the list's place", ({ list }) => [dirname(list)], "name-scan: the list is missing or is no file"],
    ["a list in a checkout", ({ folder }) => [join(folder, "a.md")], "name-scan: the list is inside a checkout of git: keep it outside every one"],
    ["a list that may not be read", ({ list }) => (chmodSync(list, 0o000), [list]), "name-scan: the list cannot be read"],
  ];
  for (const [name, words, why] of unread) {
    test(`not made, and no pass: ${name}`, async () => {
      const made = version();
      const { code, lines } = await releaseCheck(made.folder, words(made), given());
      expect([code, lines.at(-1)]).toEqual([2, why]);
    });
  }

  test("a refusal goes before a part that could not be made, in the code it ends with", async () => {
    const made = version({ [PLUGIN]: '{ "version": "3.0.0" }' });
    expect((await releaseCheck(made.folder, [`${made.list}.gone`], given())).code).toBe(1);
  });

  // ---- sizes, and the released check

  test("where the shell is gone, a version is held to the size of the last release, and its released check is not started", async () => {
    const released = { "tests/a.sh": "echo a\n", "tools/a.sh": "echo a\n", "set-up.sh": "echo a\n" };
    expect((await checked(version({ "tests/a.sh": "\techo a\r\n\v\f\n" }, released))).lines.filter((line) => line.startsWith("size: "))).toEqual(["size: tests 5/5", "size: tools 5/5", "size: shipped 5/5"]);
    const grown = version({ "tests/a.sh": "echo ab\n", "tools/b.sh": "b\n", "set-up.sh": "echo abc\n" }, released);
    const over = ["size: tests 6/5 · over 1", "size: tools 6/5 · over 1", "size: shipped 7/5 · over 2"];
    expect(await refusalsOf(grown)).toEqual([1, ...over]);
    expect(await refusalsOf(grown, {}, "--limits")).toEqual([1, ...over]);
    commit(grown, { "b.md": "more\n" });
    expect(await refusalsOf(grown, { BIONIC_CHECK_BASE: "HEAD^" })).toEqual([0]);
    commit(grown, { "tests/a.sh": "echo abc\n" });
    expect(await refusalsOf(grown, { BIONIC_CHECK_BASE: "HEAD^" })).toEqual([1, "size: tests 7/5 · over 2"]);
    expect((await refusalsOf(grown, { BIONIC_CHECK_RELEASE: "no-such-release" }))).toEqual([2, "refused — size cannot count the release named"]);
    expect((await checked(grown, { BIONIC_CHECK_RELEASE: undefined })).lines).toContain("size: tests 7 — no release named, so it is not held");
  });

  const SHELL: Files = {
    "hooks/a.sh": "#!/bin/bash\necho a\n", "payload/scripts/b.sh": "#!/bin/bash\necho b\n", "payload/scripts/lib/ceilings.sh": '# The starts.\nSC_CEILING="start=3"\n',
    "payload/scripts/lib/log.sh": '#!/bin/bash\nLOG_TYPES=" ready"\n', "tests/a.test.sh": "#!/bin/bash\necho a\n", "tools/c.sh": "#!/bin/bash\necho c\n",
  };
  test("refused: each thing the released check refuses in shell", async () => {
    const many = (count: number, line: (at: number) => string): string => Array.from({ length: count }, (_, at) => `${line(at)}\n`).join("");
    const copied = many(7, (at) => `echo "the same line, number ${at}"`);
    const made = version({
      "hooks/a.sh": `#!/bin/bash\necho a\n${copied}${many(3_000, (at) => `long_name_of_a_thing_${at}=1`)}${many(3_000, (at) => `# What is said of the thing ${at}, which is long.`)}`,
      "payload/scripts/b.sh": `#!/bin/bash\n${copied}echo "approve '<the person's words>'"\ngit rev-parse --git-common-dir\n`,
      "payload/scripts/lib/ceilings.sh": '# The starts.\nSC_CEILING="start=9"\n',
      "tests/a.test.sh": `#!/bin/bash\nnobody_calls_this() { :; }\n${many(3_000, (at) => `echo "the test of the thing ${at}, which is long"`)}`,
      "tools/c.sh": `#!/bin/bash\n${many(3_000, (at) => `echo "the tool of the thing ${at}, which is long"`)}`,
    }, SHELL);
    const [code, ...why] = await refusalsOf(made);
    expect(code).toBe(1);
    const expected = [
      /^test-size: \d+\/16 · over \d+/, /^tools-size: \d+\/16 · over \d+/, /^size: executable \d+\/80 · over \d+/, /^size: comment \d+\/11 · over \d+/, /^payload\/scripts\/lib\/ceilings\.sh states start 9, the release at last holds 3, /,
      /^one-reader-check: refused — git-home payload\/scripts\/b\.sh:10$/, /^copy: 7 lines at hooks\/a\.sh:3 also stand at payload\/scripts\/b\.sh:2 /, /^tests\/a\.test\.sh:2 defines nobody_calls_this, /, /^payload\/scripts\/b\.sh:9 has a place for the person's words; /,
    ];
    expect(why.length).toBe(expected.length);
    for (const [at, one] of expected.entries()) expect(why[at]).toMatch(one);
  });

  test("refused: what the released check holds of an entry by the record of its run, in the project's folder", async () => {
    const made = version({}, SHELL);
    const project = join(dirname(made.list), "project");
    write(project, { ".bionic/docs/plans/door.plan.md": "---\ncanonical_sdlc_version: 15\nrelease: 3.1.0\n---\n# The door\n" });
    git(project, "init", "-q");
    const [code, ...why] = await refusalsOf(made, { BIONIC_CHECK_PROJECT: project });
    expect([code, why.length]).toEqual([2, 1]);
    expect(why[0]).toMatch(/^refused — the head [0-9a-f]{12} holds no release-note verb/);
  });

  const ends: readonly (readonly [name: string, does: string, why: string])[] = [
    ["ends on the way", "echo begun; exit 7", "it ended with 7"], ["is killed", "kill -9 $$", "it ended with SIGKILL"], ["says nothing", "exit 0", "it ended with 0"],
  ];
  for (const [name, does, why] of ends) {
    test(`refused: a released check that ${name}`, async () => {
      const made = version({}, SHELL);
      // What bash runs before the script it is given.
      write(dirname(made.list), { "first.sh": `${does}\n` });
      expect(await refusalsOf(made, { BASH_ENV: join(dirname(made.list), "first.sh") }, "--limits")).toEqual([2, `refused — the released check did not run to its end: ${why}`]);
    });
  }

  const places: readonly (readonly [name: string, plant: (scratch: string) => void, why: string])[] = [
    ["a file", (scratch) => { writeFileSync(scratch, ""); }, "the released check has no folder to be started in: not-a-folder"],
    ["a folder that may not be written", (scratch) => { mkdirSync(scratch, { mode: 0o500 }); }, "the released check did not start: EACCES"],
  ];
  for (const [name, plant, why] of places) {
    test(`refused: a released check with ${name} where its folder would be made`, () => {
      const made = version({}, SHELL);
      const temp = join(dirname(made.list), "temp");
      mkdirSync(temp);
      plant(join(temp, `bionic-3-scratch-${userInfo().uid}`));
      const { status, stdout } = spawnSync(process.execPath, [join(ROOT, "tools/ts/release-check.ts"), made.list, "--limits"], { cwd: made.folder, env: given({ TMPDIR: temp }), encoding: "utf8" });
      expect(stdout).toStartWith(`release-check: refused — ${why}`);
      expect(status).toBe(2);
    });
  }

  test("the command prints what is found, and ends with its code", () => {
    const made = version({ [PLUGIN]: '{ "version": "3.0.0" }' });
    const ran = spawnSync(process.execPath, [join(ROOT, "tools/ts/release-check.ts"), made.list], { cwd: made.folder, env: given({ GIT_DIR: join(ROOT, ".git"), GIT_WORK_TREE: ROOT }), encoding: "utf8" });
    expect([ran.status, ran.stdout.split("\n")[0], ran.stderr]).toEqual([1, "release-check: version mismatch — CHANGELOG.md says 3.1.0, plugin.json says 3.0.0", ""]);
    const nowhere = spawnSync(process.execPath, [join(ROOT, "tools/ts/release-check.ts"), made.list], { cwd: dirname(made.folder), encoding: "utf8" });
    expect([nowhere.status, nowhere.stdout]).toEqual([2, "release-check: refused — this is no checkout of git\n"]);
  });
});

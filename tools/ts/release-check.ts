// The release check of this repository, which refuses a version that may not be published:
//   bun tools/ts/release-check.ts <private list> [--limits]
// It is started in the checkout it checks, and the environment names the commits: BIONIC_CHECK_HEAD and BIONIC_CHECK_BASE the range,
// BIONIC_CHECK_RELEASE the last release, BIONIC_CHECK_PROJECT the folder with the project's runs. Every part is asked each time. It ends
// with 0 where all pass, with 1 where one refuses, and with 2 where none refuses and one could not be made. `--limits` asks the parts on
// size alone, for a check that is read from an older commit than the one it checks.
// What is read is the commit and never the working files, by the code this file stands among: a version that changed its own check would
// pass by it.
import { spawnSync } from "node:child_process";
import { randomUUID } from "node:crypto";
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { CHANGELOG } from "../../payload/ts/domain/close-out/list-of-changes.ts";
import { textOf } from "../../payload/ts/formats/format.ts";
import { removeOwned } from "../../payload/ts/system/files.ts";
import { scratchFolder } from "../../payload/ts/system/owned.ts";
import { commitNamed, type Environment, filesOf, gitAnswer, isGiven, NotSearched, objectsOf, rangeOf, readPrivateList, search, summed } from "./name-scan.ts";
import { FINAL_BUILD, writeTree } from "./recorded.ts";
import { PLUGIN, rendering, statedVersion, SUMS, sumsOf, type Tree, wrongWith } from "./render.ts";

/** What a part found: it passes, it refuses, or it could not be made. */
interface Part {
  readonly code: 0 | 1 | 2;
  readonly lines: readonly string[];
}
const passes = (...lines: readonly string[]): Part => ({ code: 0, lines });
const refuses = (...why: readonly string[]): Part => ({ code: 1, lines: why.map((one) => `release-check: ${one}`) });
const cannot = (why: string): Part => ({ code: 2, lines: [`release-check: refused — ${why}`] });
/** A refusal goes before a part that could not be made, for it stands whatever that part would say. */
const codeOf = (parts: readonly Part[]): Part["code"] => (parts.some(({ code }) => code === 1) ? 1 : parts.some(({ code }) => code === 2) ? 2 : 0);

/** The checkout, and the commit in it that is checked. */
interface Checked {
  readonly repository: string;
  readonly head: string;
  /** The files of that commit. */
  readonly tree: Tree;
  readonly env: Environment;
}
/** The files of a commit, as the renderer reads a tree. */
function treeOf(repository: string, commit: string): Tree {
  const files = new Map(filesOf(repository, commit).map(({ path, blob }) => [path, blob]));
  return {
    read: (path) => {
      const id = files.get(path) ?? null;
      const [object] = id === null ? [] : objectsOf(repository, [id]);
      return object === undefined ? null : textOf(object.bytes);
    },
    names: (folder) => [...new Set([...files.keys()].filter((path) => path.startsWith(`${folder}/`)).map((path) => path.slice(folder.length + 1).split("/")[0] ?? ""))],
  };
}

// ---- the version and its entry

interface Entry {
  readonly version: string;
  /** Its lines, the heading first. */
  readonly lines: readonly string[];
}
/** The lines from a heading to the next of its rank or a higher one. */
function under(lines: readonly string[], opens: (line: string) => boolean, ends: RegExp): readonly string[] {
  const at = lines.findIndex(opens);
  if (at === -1) return [];
  const next = lines.findIndex((line, place) => place > at && ends.test(line));
  return lines.slice(at, next === -1 ? lines.length : next);
}
const entryOf = (changelog: string, version: string): Entry => ({ version, lines: under(changelog.split("\n"), (line) => line.startsWith(`## ${version} `), /^## /) });
/** A part of an entry, without its heading. */
const partOf = ({ lines }: Entry, heading: string): readonly string[] => under(lines, (line) => line.trimEnd() === `### ${heading}`, /^### /).slice(1);

function versionsAgree({ head, tree }: Checked): Part & { readonly version: string | null } {
  const version = /^## (\d[\d.]*\d)\s/m.exec(tree.read(CHANGELOG) ?? "")?.[1] ?? null;
  if (version === null) return { ...cannot(`no release heading in ${CHANGELOG} at ${head}`), version };
  const declared = statedVersion(tree);
  if (declared === null) return { ...cannot(`no version in ${PLUGIN} at ${head}`), version };
  return { ...(declared === version ? passes(`version: ${version} in the list of changes and in the plugin`) : refuses(`version mismatch — CHANGELOG.md says ${version}, plugin.json says ${declared}`)), version };
}

/** The figures a release states beside those of 2.12.0, from which they are measured. */
const FIGURES = ["run-seconds", "file-seconds", "files-over-300", "tests-characters", "alerts-answered", "fix-to-ready-seconds"] as const;
const RENDERED = /^`landing-report --rows` at [0-9a-f]{40} on \d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ:$/;
function landingNumbersStand(entry: Entry): Part {
  const part = partOf(entry, "The landing numbers");
  return part.some((line) => RENDERED.test(line)) ? passes() : refuses(`${entry.version} holds no landing numbers; paste release-note`);
}
function figuresStand(entry: Entry): Part {
  const part = partOf(entry, "The landing numbers");
  const fenced = under(part.slice(part.findIndex((line) => line.startsWith("`landing-report --rows` at "))), (line) => line.startsWith("```"), /^```/);
  const isStated = (name: string): boolean => fenced.some((line) => {
    const [, was = "-", now = "-"] = new RegExp(`^figure: ${RegExp.escape(name)} · 2\\.12\\.0 (.*?) · now (.*?)(?: · now .*)?$`).exec(line) ?? [];
    return ![was, now].some((value) => value === "" || value === "-");
  });
  const missing = FIGURES.filter((name) => !isStated(name));
  return missing.length === 0 ? passes() : refuses(...missing.map((name) => `the landing numbers of ${entry.version} hold no figure ${name} beside 2.12.0's`));
}

/** The sentences of a page: a paragraph, an item, a row or a heading is joined to one line first. */
function sentencesIn(lines: readonly string[]): readonly string[] {
  const blocks: string[][] = [[]];
  for (const line of lines) {
    if (/^[ \t]*$|^(?:- |\* |\||#|```)/.test(line)) blocks.push([]);
    blocks.at(-1)?.push(line.trim());
  }
  return blocks.flatMap((block) => block.filter((line) => line !== "").join(" ").split(". "));
}
/** The criteria and the decisions a text names. */
const named = (text: string): readonly string[] => text.match(/(?<![\w-])(?:AC-\d+\.\d+|D\d+)(?!\w)/g) ?? [];
function limitsAreKept(entry: Entry): Part {
  const [, ...after] = entry.lines;
  const end = after.findIndex((line) => /^(?:### |\||\*\*)/.test(line));
  const stated = new Set(sentencesIn(end === -1 ? after : after.slice(0, end)).filter((one) => /not met|carried/.test(one)).flatMap(named));
  const kept = new Set(partOf(entry, "Known limits").flatMap(named));
  const omitted = [...stated].filter((one) => !kept.has(one));
  return omitted.length === 0 ? passes() : refuses(...omitted.map((one) => `the opening states ${one}; Known limits omit it`));
}

/** An entry is held to these only by a range that changes it. Another range did not write it, and is told. */
const ENTRY_RULES: readonly { readonly name: string; readonly asks: (entry: Entry) => Part }[] = [
  { name: "landing-numbers", asks: landingNumbersStand }, { name: "figures-stated", asks: figuresStand }, { name: "figures", asks: limitsAreKept },
];
function entryStands({ repository, tree, env }: Checked, version: string): readonly Part[] {
  const entry = entryOf(tree.read(CHANGELOG) ?? "", version);
  const base = env["BIONIC_CHECK_BASE"];
  const before = isGiven(base) ? gitAnswer(repository, "show", `${base}:${CHANGELOG}`) : null;
  const isAsked = before === null || entryOf(before, version).lines.join("\n") !== entry.lines.join("\n");
  return ENTRY_RULES.map(({ name, asks }) => {
    const part = asks(entry);
    return isAsked || part.code !== 1 ? part : passes(...part.lines.map((line) => line.replace(/^release-check: /, `${name}: note — `)),
      `${name}: ${version} — this range leaves the entry as it was, so these are notes; a range that changes the entry refuses them`);
  });
}

// ---- the pages, and who commits

function pagesAreRendered({ head, tree }: Checked): Part {
  if (tree.names("agents-src").length === 0) return passes(`render: ${head} holds no agents-src`);
  const { pages, faults } = rendering(tree);
  if (faults.length > 0) return cannot(`the pages at ${head} cannot be rendered: ${faults.join("; ")}`);
  const wrong = wrongWith(new Map([...pages, [SUMS, sumsOf(pages)]]), tree);
  return wrong.length === 0 ? passes(`render: every generated page at ${head} matches its render`) : refuses(...wrong.map((one) => `a generated page differs from its render at ${head}: ${one}`));
}

/** A name in the project's own settings of git would stand in the commits of everyone who works there. */
function noIdentity({ repository }: Checked): Part {
  const held = gitAnswer(repository, "config", "--local", "--get-regexp", "^user\\.(name|email)$")?.trim() ?? "";
  return held === "" ? passes("identity: the project's own config holds none") : refuses(`the project's own git config holds ${held.replaceAll("\n", " ")}`);
}

// ---- size, where the shell is gone

/** Which files are counted. The last release's count of them is the most a version may have. */
const COUNTED = /\.sh$/;
const KINDS = [["tests", /^tests\//], ["tools", /^tools\//], ["shipped", /^(?!tests\/|tools\/)/]] as const;
/** The characters that are no white space, for each kind of file. */
function sizesAt(repository: string, commit: string): readonly number[] {
  const files = filesOf(repository, commit).filter(({ path }) => COUNTED.test(path));
  return KINDS.map(([, where]) => [...objectsOf(repository, files.flatMap(({ path, blob }) => (where.test(path) ? blob ?? [] : [])))]
    .reduce((all, { bytes }) => all + bytes.reduce((count, byte) => count + (byte === 32 || (byte >= 9 && byte <= 13) ? 0 : 1), 0), 0));
}
/** A version is no larger than the last release. What was over it before the range began is told by the release's own check, where the range begins at the release. */
function sizesHold({ repository, head, env }: Checked): readonly Part[] {
  const [release, base] = [env["BIONIC_CHECK_RELEASE"], env["BIONIC_CHECK_BASE"]].map((name) => (isGiven(name) ? commitNamed(repository, name) : undefined));
  const now = sizesAt(repository, head);
  if (release === undefined) return KINDS.map(([kind], at) => passes(`size: ${kind} ${now[at]} — no release named, so it is not held`));
  if (release === null) return [cannot("size cannot count the release named")];
  const most = sizesAt(repository, release);
  const before = base === undefined || base === null || base === release ? null : sizesAt(repository, base);
  return KINDS.map(([kind], at) => {
    const [size = 0, limit = 0, was] = [now[at], most[at], before?.[at]];
    const said = `size: ${kind} ${size}/${limit}`;
    return size <= limit || (was !== undefined && size <= was) ? passes(said) : refuses(`${said} · over ${size - limit}`);
  });
}

// ---- what the released shell checks

/**
 * While the version holds a file it reads, the released check of the shell is asked too: for what it holds of shell files, and for what it
 * holds of an entry by the record of a 2.x run. It ends here. These are the two folders of shell it names itself, for its words, its copies
 * and its verb that prints the landing numbers; of a version with none of them it can only say that they are gone. Shell that stands
 * elsewhere, in the tests or at the root, does not keep it, and is counted above.
 */
const holdsReleasedShell = ({ repository, head }: Checked): boolean => filesOf(repository, head).some(({ path }) => /^(?:hooks|payload\/scripts)\/.*\.sh$/.test(path));
/** The lines of it that say what is said here: that it has no renderer to ask, and that it was given nothing to look for. */
const SAID_HERE = /^(?:render: |entries=0$)/;
/** Starts it as git holds it at the released commit, in a folder of its own, and with an empty list: the private one is read here and nowhere else. */
async function releasedCheck({ repository, env }: Checked, words: readonly string[]): Promise<Part> {
  const place = scratchFolder(randomUUID());
  if (!place.ok) return cannot(`the released check has no folder to be started in: ${place.error.why}`);
  try {
    const [tree, list] = [join(place.value.path, "released"), join(place.value.path, "empty.list")];
    mkdirSync(place.value.path, { recursive: true });
    writeTree(FINAL_BUILD, tree);
    writeFileSync(list, "");
    const ran = spawnSync("/bin/bash", [join(tree, "tests/lib/release-check.sh"), list, ...words], { cwd: repository, env, encoding: "utf8", maxBuffer: 1 << 28 });
    const lines = `${ran.stdout}${ran.stderr}`.split("\n").filter((line) => line !== "" && !SAID_HERE.test(line));
    const { status } = ran;
    if ((status !== 0 && status !== 1 && status !== 2) || lines.length === 0) return { code: 2, lines: [...lines, ...cannot(`the released check did not run to its end: ${ran.error?.message ?? `it ended with ${status ?? ran.signal}`}`).lines] };
    return { code: status, lines };
  } catch (error) {
    return cannot(`the released check did not start: ${error instanceof Error ? error.message : String(error)}`);
  } finally {
    const gone = await removeOwned({ owner: place.value, names: [] });
    if (!gone.ok) console.error(`release-check: ${gone.error.path} was not removed: ${gone.error.why}`);
  }
}

// ---- the whole

/** Everything the range would publish, held to the private list. */
function nothingPrivate(folder: string, list: string, env: Environment): Part {
  try {
    const entries = readPrivateList(list);
    const range = rangeOf(folder, env);
    if (entries.length === 0) return passes("entries=0");
    const found = search(entries, range);
    return { code: found.hits.length === 0 ? 0 : 1, lines: [...found.told, summed(entries, found, range)] };
  } catch (error) {
    if (error instanceof NotSearched) return { code: 2, lines: [`name-scan: ${error.message}`] };
    throw error;
  }
}

const USAGE = "usage: bun tools/ts/release-check.ts <private list> [--limits]";
/** Makes the check in a folder, and gives what it prints and how it ends. */
export async function releaseCheck(folder: string, words: readonly string[], env: Environment): Promise<Part> {
  const [list, limits, ...more] = words;
  if (list === undefined || list === "" || more.length > 0 || (limits !== undefined && limits !== "--limits")) return cannot(USAGE);
  const { repository, head } = rangeOf(folder, env);
  const checked: Checked = { repository, head, tree: treeOf(repository, head), env };
  const size = async (): Promise<readonly Part[]> => (holdsReleasedShell(checked) ? [await releasedCheck(checked, words.slice(1))] : sizesHold(checked));
  const parts: Part[] = [];
  if (limits === undefined) {
    const { version, ...agree } = versionsAgree(checked);
    parts.push(agree, ...(version === null ? [] : entryStands(checked, version)), pagesAreRendered(checked), noIdentity(checked), ...await size(), nothingPrivate(folder, list, env));
  } else parts.push(...await size());
  // Both checks ask an entry for its parts, and say the same of one that is missing.
  return { code: codeOf(parts), lines: [...new Set(parts.flatMap(({ lines }) => lines))] };
}

if (import.meta.main) {
  const { code, lines } = await releaseCheck(process.cwd(), process.argv.slice(2), process.env).catch((error: unknown): Part => cannot(error instanceof Error ? error.message : String(error)));
  for (const line of lines) console.log(line);
  process.exitCode = code;
}

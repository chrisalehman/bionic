// Makes the recordings of the shell at the commit tools/record/COMMIT names, from its own old test files, and keeps them in
// the project's untracked .bionic/recordings/<commit>/:
//   bun tools/ts/record.ts [--width <n>] [--limit <seconds>] [--after <folder>] [<test file> …]
//                                                 every test file, or those named, <n> at once; after a making that was stopped
//                                                 or had a file fail, all it has whole is taken over and only the rest is run
//   bun tools/ts/record.ts put <folder>           copies what a run kept to .bionic/recordings/<commit>/
//   bun tools/ts/record.ts same <a> <b>           compares two recordings, apart from the fields cannot-repeat.tsv names
//   bun tools/ts/record.ts stand-ins <world> <second>   the stand-in programs of a world, <run>/r<nn>, its clock starting
//                                                 now at that second: for the judge, which replays under the same ones
// It records only inside the sandbox; tools/record/README.md says how it starts there and what a recording holds.
import { spawn, spawnSync } from "node:child_process";
import {
  appendFileSync, chmodSync, closeSync, copyFileSync, existsSync, linkSync, lutimesSync, mkdirSync, mkdtempSync, openSync, readdirSync, readFileSync,
  readlinkSync, symlinkSync, truncateSync, unlinkSync, writeFileSync,
} from "node:fs";
import { constants } from "node:os";
import { join } from "node:path";
import { setTimeout as sleep } from "node:timers/promises";
import { parseArgs } from "node:util";
import { inflateSync } from "node:zlib";
import { removeOwned } from "../../payload/ts/system/files.ts";
import { sandboxFolder } from "../../payload/ts/system/owned.ts";
import { namedCommit, run } from "./recorded.ts";
import { REFUSED, ROOT, whyNoTest } from "./sandbox.ts";

/** The pinned clock's start, 2027-01-15 17:00 UTC. It is later than the real time of a recording, which World.pm counts on. */
const CLOCK = 1800032400;
const AN_HOUR = 3600;
const PERL = "/usr/bin/perl";
const LOCALE = "C.UTF-8";
/** Only the system's and Homebrew's programs: what the person keeps in their home is not the shell's to answer with. */
const SYSTEM_PATH = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin";
const STAND_INS = ["date", "sleep", "touch", "stat", "mktemp", "random", "git", "cksum", "shasum", "sysctl", "memory_pressure", "iostat", "df", "diff", "node", "npm", "npx"];
const SUFFIX = ".test.sh";

/** What a making hands to the process of each of its worlds. */
interface Making {
  /** The repository whose tools/record is used. */
  readonly repository: string;
  readonly commit: string;
  /** The sandbox's folder for this run. */
  readonly run: string;
  /** Where the recordings are gathered. */
  readonly keep: string;
  /** How many seconds one test file may take. */
  readonly limit: number;
}

/** The end of the work with a code of its own. Any other error ends it with 2. */
class Stop extends Error {
  readonly code: number;
  constructor(code: number, why: string) {
    super(why);
    this.code = code;
  }
}
const say = (text: string): void => { process.stderr.write(`record: ${text}\n`); };
const git = (...words: readonly string[]): string => run("git", words).toString().trim();
const toolsOf = (repository: string): string => join(repository, "tools/record");
const perl = (repository: string, ...words: readonly string[]): Buffer => run(PERL, [`-I${toolsOf(repository)}`, ...words]);
/** The folder of git's own that all worktrees of a repository share. */
export const commonFolder = (repository: string): string => git("-C", repository, "rev-parse", "--path-format=absolute", "--git-common-dir");
/** Where a commit's recordings are kept: beside the folder all worktrees share, so that each worktree finds the same ones. */
export const recordingsOf = (repository: string, commit: string): string => join(commonFolder(repository), "../.bionic/recordings", commit);
const linesOf = (text: string): readonly string[] => text.split("\n").filter((line) => line !== "");
/** The rows of a list, without the lines that say what it is. */
export const rowsOf = (path: string): readonly (readonly string[])[] => linesOf(readFileSync(path, "utf8")).filter((line) => !line.startsWith("#")).map((line) => line.split("\t"));
const filesIn = (folder: string): readonly string[] => readdirSync(folder, { withFileTypes: true }).filter((one) => !one.isDirectory()).map((one) => one.name);

/** Does what the words say and gives the exit code. A repository other than this file's own has lists and a named commit of its own. */
export async function main(words: readonly string[], repository: string = ROOT): Promise<number> {
  const [word, first = "", second = "", third = ""] = words;
  const takes = (count: number, what: string): void => { if (words.length !== 1 + count) throw new Stop(2, `${String(word)} takes ${what}`); };
  try {
    switch (word) {
      case "put":
        takes(1, "the folder a run kept");
        return put(repository, first);
      case "same":
        takes(2, "two recordings");
        return finish(repository, "same", first, second, join(toolsOf(repository), "cannot-repeat.tsv"));
      case "stand-ins":
        takes(2, "a world and a second");
        standIns(repository, runFolder(), first, Number(second));
        return 0;
      case "world":
        return await record(JSON.parse(first) as Making, second, third);
      default:
        return await make(words, repository);
    }
  } catch (error) {
    say(error instanceof Error ? error.message : String(error));
    return error instanceof Stop ? error.code : 2;
  }
}

/** finish.pl, with what it says passed on as it is. */
function finish(repository: string, ...words: readonly string[]): number {
  const tools = toolsOf(repository);
  return spawnSync(PERL, [`-I${tools}`, join(tools, "finish.pl"), ...words], { stdio: "inherit" }).status ?? 2;
}

function put(repository: string, kept: string): number {
  const commit = namedCommit(repository);
  const named = join(kept, "commit");
  if (!existsSync(named) || readFileSync(named, "utf8").trim() !== commit) throw new Stop(1, `${kept} holds no finished recording of ${commit}`);
  // Everything leaves the kept folder by this function, and this process holds what the sandbox drops of its starter's environment.
  const spilled = heldBack(repository, commit, Object.entries(process.env).map(([name, value = ""]) => Buffer.from(`${name}=${value}`).toString("latin1")), textsIn(kept));
  if (spilled.length > 0) throw new Stop(1, `refused: nothing of ${kept} is copied, for it holds what this process was started with and environment.tsv does not list: ${spilled.join(", ")}`);
  const to = recordingsOf(repository, commit);
  for (const folder of ["calls", "output"]) mkdirSync(join(to, folder), { recursive: true });
  // The name of the commit goes last: a folder without it is a copy that did not end.
  writeFileSync(join(to, "commit"), "");
  for (const path of leaving(kept)) if (path !== "commit") copyFileSync(join(kept, path), join(to, path));
  // What may differ is said by the list of today, not by the one of the day it was made.
  copyFileSync(join(toolsOf(repository), "cannot-repeat.tsv"), join(to, "cannot-repeat.tsv"));
  const earlier = filesIn(join(to, "calls")).find((name) => !existsSync(join(kept, "calls", name)));
  if (earlier !== undefined) throw new Stop(1, `${join(to, "calls", earlier)} is of an earlier making; take it away and put again`);
  copyFileSync(named, join(to, "commit"));
  say(`the recordings are in ${to}`);
  return 0;
}

/** The files of a kept folder that are copied from it: all but the runner's logs. */
const leaving = (kept: string): readonly string[] => ["calls", "output", "."].flatMap((folder) => filesIn(join(kept, folder)).map((name) => join(folder, name)));
/** The text of all that is copied from a kept folder, each with its place. */
function* textsIn(kept: string): Generator<Text> {
  for (const path of leaving(kept)) {
    const bytes = readFileSync(join(kept, path));
    yield [path, bytes];
    if (path.startsWith("calls/")) for (const line of linesOf(bytes.toString())) yield [path, stringsIn(line)];
  }
  if (!existsSync(join(kept, "objects"))) return; // no call was recorded
  const store = readFileSync(join(kept, "objects"));
  let end = 0;
  for (const [id = "", from, length] of linesOf(readFileSync(join(kept, "objects.idx"), "utf8")).map((line) => line.split(" "))) {
    if (Number(from) !== end) break;
    end += Number(length);
    yield [`the content ${id}`, inflateSync(store.subarray(Number(from), end))];
  }
  if (end !== store.length) throw new Stop(1, `${kept}/objects holds something its index does not name, so it cannot be searched`);
}

// ---- a making

async function make(words: readonly string[], repository: string): Promise<number> {
  const { values, positionals: tests } = parseArgs({
    args: [...words], allowPositionals: true, options: { width: { type: "string", default: "4" }, limit: { type: "string", default: "2700" }, after: { type: "string" } },
  });
  const { width, limit, after } = values;
  const commit = namedCommit(repository);
  for (const test of tests) if (!test.endsWith(SUFFIX) || test.includes("/")) throw new Stop(2, `no test file, named without its folder: ${test}`);
  if (!/^[1-9]\d*$/.test(width) || !/^[1-9]\d*$/.test(limit)) throw new Stop(2, "a width and a limit are whole numbers");
  if (after !== undefined && !(existsSync(join(after, "ran.tsv")) && existsSync(join(after, "began")) && readFileSync(join(after, "began"), "utf8") === commit)) {
    throw new Stop(2, `no making of ${commit} to go on from: ${after}`);
  }

  const place = process.env["BIONIC_SANDBOX_KEEP"] ?? "";
  if (place === "") return await insideSandbox(words, repository);
  const folder = runFolder();
  const bare = await commitsRepository(folder, repository, commit);
  const inCommit = (path: string): string => git("-C", bare, "show", `${commit}:${path}`);
  const roster = linesOf(git("-C", bare, "ls-tree", "--name-only", `${commit}:tests/`)).filter((name) => name.endsWith(SUFFIX));
  for (const test of tests) if (!roster.includes(test)) throw new Stop(2, `no test file ${test} at ${commit}`);

  const keep = mkdtempSync(join(place, "recording."));
  for (const one of ["logs", "calls", "output"]) mkdirSync(join(keep, one));
  writeFileSync(join(keep, "began"), commit);
  // A test file is whole when its line in ran.tsv says it is recorded, for that line is written last.
  const table = join(keep, "ran.tsv");
  const whole = after === undefined ? [] : linesOf(readFileSync(join(after, "ran.tsv"), "utf8")).filter((line) => line.split("\t")[1] === "recorded");
  writeFileSync(table, whole.map((line) => `${line}\n`).join(""));
  const have = new Set(whole.map((line) => line.split("\t")[0] ?? ""));
  if (after !== undefined) {
    for (const file of ["objects", "objects.idx", "sums.tsv", "traced.tsv", "unended.tsv"]) if (existsSync(join(after, file))) copyFileSync(join(after, file), join(keep, file));
    // A making that was stopped may have left a content here that its index does not name yet.
    if (existsSync(join(keep, "objects"))) truncateSync(join(keep, "objects"), Math.max(0, ...linesOf(readFileSync(join(keep, "objects.idx"), "utf8")).map((line) => line.split(" ")).map(([, from, length]) => Number(from) + Number(length))));
    for (const name of have) for (const file of [`calls/${name}.jsonl`, `logs/${name}.log`, `output/${name}.txt`]) copyFileSync(join(after, file), join(keep, file));
  }

  // A test file's number is its place among all of them, so its paths are the same whichever others are run. The longest go first.
  const seconds = new Map(linesOf(inCommit("tests/timing.tsv")).map((line) => line.split("\t")).map(([name = "", took]) => [name, Number(took)]));
  const order = roster.map((test, at) => ({ test, name: nameOf(test), number: String(at + 1).padStart(2, "0"), seconds: seconds.get(test) ?? 0 }))
    .filter(({ test, name }) => (tests.length === 0 || tests.includes(test)) && !have.has(name))
    .sort((a, b) => a.seconds === b.seconds ? b.number.localeCompare(a.number) : b.seconds - a.seconds);
  say(`recording ${commit} from ${order.length} test files, ${width} at once`);

  // Each world has a process of its own: what one does holds the processor for long, and no other may be late for that. It has
  // a group of its own too, so a signal that stops the making does not take it before it has ended what it started.
  const making: Making = { repository, commit, run: folder, keep, limit: Number(limit) };
  const waiting = [...order];
  await Promise.all(Array.from({ length: Number(width) }, async () => {
    for (let next = waiting.shift(); next !== undefined; next = waiting.shift()) {
      const child = spawn(process.execPath, [import.meta.path, "world", JSON.stringify(making), next.number, next.test], { detached: true, stdio: ["ignore", "inherit", "inherit"] });
      await new Promise<void>((ended) => child.once("close", () => { ended(); }).once("error", () => { ended(); }));
    }
  }));
  const ran = new Map(rowsOf(table).map(([name = "", state = ""]) => [name, state]));
  for (const { name } of order) if (!ran.has(name)) appendFileSync(table, `${name}\tnot-recorded\t0\t0\tits world ended without a word\n`);

  const refused = [...ran].filter(([, state]) => state === "refused").map(([name]) => name);
  if (refused.length > 0) {
    say(`the making is refused for ${refused.join(", ")}, whose lines in ran.tsv say why; what is whole is in ${keep}, to go on from with --after`);
    return 1;
  }
  copyFileSync(join(toolsOf(repository), "cannot-repeat.tsv"), join(keep, "cannot-repeat.tsv"));
  writeFileSync(join(keep, "made-in"), `${fixedForm(folder)}\n${LOCALE}\n${readlinkSync("/etc/localtime").replace(/^.*\/zoneinfo\//, "")}\n`);
  // finish.pl counts the doors by these two, which are the commit's own and no part of what is kept.
  const [hooks, verbs] = [join(keep, "hooks.json"), join(keep, "verbs.sh")];
  writeFileSync(hooks, inCommit("hooks/hooks.json"));
  writeFileSync(verbs, inCommit("hooks/session-poker.sh"));
  const code = finish(repository, "doors", keep, join(toolsOf(repository), "unrecorded.tsv"), join(toolsOf(repository), "scripts.tsv"), tests.length === 0 ? "whole" : "");
  for (const one of [hooks, verbs, join(keep, ".lock")]) if (existsSync(one)) unlinkSync(one);
  writeFileSync(join(keep, "commit"), `${commit}\n`);
  say(`kept in ${keep}`);
  return code;
}
const nameOf = (test: string): string => test.slice(0, -SUFFIX.length);

/** Starts the same words again inside the sandbox, and puts what was kept there where the recordings stand. */
async function insideSandbox(words: readonly string[], repository: string): Promise<number> {
  const child = spawn(process.execPath, [join(ROOT, "tools/ts/sandbox.ts"), "bun", import.meta.path, ...words], { stdio: ["inherit", "inherit", "pipe"] });
  let said = "";
  child.stderr.on("data", (part: Buffer) => {
    process.stderr.write(part);
    said += part.toString();
  });
  const code = await new Promise<number>((ended, failed) => child.once("close", (status) => { ended(status ?? 1); }).once("error", failed));
  const kept = [...said.matchAll(/^record: kept in (.*)$/gm)].at(-1)?.[1];
  // A door that is neither recorded nor listed ends the run with 1, and what was recorded is put there all the same.
  if (kept !== undefined) put(repository, kept);
  return code;
}

/** The sandbox's folder for this run. A name in the environment proves nothing, so the sandbox itself is asked. */
function runFolder(): string {
  const why = whyNoTest();
  if (why !== undefined) throw new Stop(REFUSED, `nothing was recorded, for this is not inside the sandbox: ${why}`);
  return process.env["BIONIC_FENCE_RUN"] ?? "";
}
/** A path of the same length as the run's folder, the same for every run: see World.pm. */
function fixedForm(folder: string): string {
  const name = /^\/private\/var\/folders\/[^/]+\/[^/]+\/T\/bionic-fence\.([^/.]+)$/.exec(folder)?.[1] ?? "";
  const fixed = `/private/var/folders/00/${"0".repeat(30)}/T/bionic-fence.${"0".repeat(name.length)}`;
  if (fixed.length !== folder.length) throw new Stop(2, `the run's folder is not where macOS keeps temp folders: ${folder}`);
  return fixed;
}

/**
 * The commit's repository: one branch at the commit, its tags, and objects of its own. A world is a clone of it and sees no
 * branch of today. Borrowed objects would not do: the sandbox lets no world mark one as used, so git would store it again or
 * not by the clock, and git makes a commit's short name as long as the number of objects asks for.
 */
async function commitsRepository(folder: string, repository: string, commit: string): Promise<string> {
  const common = commonFolder(repository);
  if (spawnSync("git", ["-C", common, "cat-file", "-e", `${commit}^{commit}`]).status !== 0) throw new Stop(2, `this repository does not hold the commit ${commit}`);
  const bare = join(folder, "g");
  if (existsSync(bare)) {
    if (spawnSync("git", ["-C", bare, "rev-parse", "main"], { encoding: "utf8" }).stdout.trim() === commit) return bare;
    await remove(folder, "g");
  }
  git("init", "-q", "--bare", bare);
  const borrowed = join(bare, "objects/info/alternates");
  writeFileSync(borrowed, `${common}/objects\n`);
  run("git", ["-C", bare, "update-ref", "--stdin"], run("git", ["-C", common, "tag", "--merged", commit, "--format=create %(refname) %(objectname)"]));
  git("-C", bare, "update-ref", "refs/heads/main", commit);
  git("-C", bare, "symbolic-ref", "HEAD", "refs/heads/main");
  git("-C", bare, "repack", "-adq");
  unlinkSync(borrowed);
  run("/bin/chmod", ["-R", "a-w", bare]);
  return bare;
}
/** Removes a folder this file made in the run's own, and what was closed in it too. */
export async function remove(run: string, name: string): Promise<void> {
  const owner = sandboxFolder(run, name);
  if (owner.ok) spawnSync("/bin/chmod", ["-R", "u+rwX", owner.value.path]);
  const gone = owner.ok ? await removeOwned({ owner: owner.value, names: [] }) : owner;
  if (!gone.ok) throw new Stop(2, `${gone.error.path} was not removed: ${gone.error.why} ${gone.error.code ?? ""}`.trim());
}

// ---- one test file, in a world of its own

/** What ran.tsv says of a test file, or nothing where the making was stopped, so that the file is made again. */
type Ended = readonly [state: string, why: string];
/** However the making was stopped, the process of a world is then the system's own child. */
const isLeft = (): boolean => process.ppid === 1;

/** Runs one test file and keeps its recording, or says in ran.tsv why there is none. */
async function record(making: Making, number: string, test: string): Promise<number> {
  const began = Date.now();
  const name = nameOf(test);
  const world = join(making.run, `r${number}`);
  let ended: Ended | undefined;
  try {
    prepare(making, world, test);
    ended = await recordIn(making, world, test);
  } catch (error) {
    if (!isLeft()) ended = ["not-recorded", error instanceof Error ? error.message : String(error)];
  }
  if (ended === undefined) {
    endAll(world);
    await remove(making.run, `r${number}`);
    return 1;
  }
  const [state, why] = ended;
  const made = join(world, "o/calls");
  const calls = existsSync(made) ? callFiles(world).length : 0;
  const took = Math.round((Date.now() - began) / 1000);
  // A name of the run's own folder is no part of a reason, and a reason is one field of one line.
  appendFileSync(join(making.keep, "ran.tsv"), `${[name, state, calls, took, why.replaceAll(making.run, fixedForm(making.run)).replaceAll(/\s+/g, " ").trim()].join("\t")}\n`);
  say(`${name}: ${why === "" ? state : why}, ${calls} calls, ${took} s`);
  if (process.env["REC_KEEP_WORLD"] === undefined) await remove(making.run, `r${number}`);
  return 0;
}
const callFiles = (world: string): readonly string[] => readdirSync(join(world, "o/calls")).filter((one) => one.endsWith(".json")).map((one) => join(world, "o/calls", one));

/** The world before its test starts: the plugin with its doors tapped, the home, the temp folder and the stand-ins. */
function prepare(making: Making, world: string, test: string): void {
  const { repository } = making;
  const [plugin, home, temp] = [join(world, "p"), join(world, "h"), join(world, "t")];
  for (const folder of [temp, home, join(world, "o/gate/requests")]) mkdirSync(folder, { recursive: true });
  run("/usr/bin/env", [
    "GIT_COMMITTER_NAME=Recorder", "GIT_COMMITTER_EMAIL=recorder@example.invalid", `GIT_COMMITTER_DATE=${CLOCK - AN_HOUR}`, "git", "clone", "-q", "--shared", join(making.run, "g"), plugin,
  ]);
  writeFileSync(join(world, "o/commit"), making.commit);
  writeFileSync(join(world, "o/test"), nameOf(test));
  writeFileSync(join(home, ".gitconfig"), "[user]\n\tname = Recorder\n\temail = recorder@example.invalid\n[init]\n\tdefaultBranch = main\n");
  // A gate numbers on from its highest request, and a test's own gate begins at 1: this one starts high, so the two never meet.
  writeFileSync(join(world, "o/gate/requests/4711"), `key=before\nkind=work\nended=${CLOCK - AN_HOUR}\nrc=0\n`);
  const start = standIns(repository, making.run, world, CLOCK);
  const scripts = [["hooks", /\.sh$/], ["payload/scripts", /\.sh$/], ["tests", /\.(?:test|prelude)\.sh$/]] as const;
  const tap = `World::enter(shift);
    for my $f (@ARGV) {
      my $t = World::slurp($f); World::append("$World::W/o/shipped", $f =~ s{.*/}{}r . " " . sha1_hex($t) . "\\n");
      my $n = World::tapped($t, $f); next if $n eq $t;
      open my $h, ">:raw", $f or die "no $f: $!"; print $h $n; close $h or die;
    }`;
  perl(repository, "-MWorld", "-MDigest::SHA=sha1_hex", "-e", tap, world, ...scripts.flatMap(([folder, ending]) => readdirSync(join(plugin, folder)).filter((one) => ending.test(one)).map((one) => join(plugin, folder, one))));
  run(join(world, "b/git"), ["-C", plugin, "add", "-u"]); // the tapped scripts are what git has: the index is to say so
  // What was there before the clock starts is an hour old by it.
  for (const top of [plugin, home, temp]) for (const path of ["", ...readdirSync(top, { recursive: true, encoding: "utf8" })]) lutimesSync(join(top, path), start - AN_HOUR, start - AN_HOUR);
  // The first look reads every file of the world. It is made here, so that no door waits for it.
  perl(repository, "-MWorld", "-e", "World::enter(shift); World::folder($World::W, qw(t h p))", world);
}

/** Runs the test and gives the state of its recording, and the reason where there is one to give. */
async function recordIn(making: Making, world: string, test: string): Promise<Ended | undefined> {
  const { repository, keep } = making;
  const name = nameOf(test);
  const log = join(world, "o/log");
  const code = await runTest(making, world, test, log);
  const results = perl(repository, "-MWorld", "-e", 'World::enter(shift); print World::fixed(World::slurp("$World::W/o/output"))', world);
  // A recording made beside its call may still be writing. Then what names the world, or stands in it, is ended.
  for (let looks = 0; looks < 10 && readdirSync(join(world, "o/open")).length > 0; looks++) await sleep(500);
  endAll(world);
  if (isLeft()) return undefined;

  // Nothing of this world reaches the kept folder before the search of it has ended and found nothing.
  const said = readFileSync(log);
  const spilled = heldInWorld(making, world, [["the log", said], ["the output", results]]);
  if (spilled.length > 0) return ["refused", `refused: it holds what environment.tsv does not list: ${spilled.join(", ")}`];
  writeFileSync(join(keep, "logs", `${name}.log`), said);
  writeFileSync(join(keep, "output", `${name}.txt`), results);
  // A check that fails only because the file is recorded, by disturbed.tsv, leaves the recording whole.
  const checks = linesOf(results.toString());
  const fails = checks.filter((line) => line.startsWith("FAIL: ")).map((line) => line.slice("FAIL: ".length));
  const disturbed = rowsOf(join(toolsOf(repository), "disturbed.tsv")).filter(([of]) => of === name).map(([, pattern = ""]) => new RegExp(pattern));
  const passed = code === 0 && linesOf(said.toString()).includes("Gating: 1 passed, 0 failed");
  const ended = checks.some((line) => line.startsWith(`${test}: `) && / failed {2}sections=\d* setup=0$/.test(line));
  if (passed || (fails.length > 0 && ended && fails.every((fail) => disturbed.some((pattern) => pattern.test(fail))))) {
    perl(repository, join(toolsOf(repository), "finish.pl"), "world", world, keep, name);
    return ["recorded", fails.length === 0 ? "" : `recorded, though it fails ${fails.length} checks of disturbed.tsv`];
  }
  if (code === LATE) return ["not-recorded", `stopped at its limit of ${making.limit} s`];
  const reasons = linesOf(said.toString()).filter((line) => /^ *(?:FAIL|✗)|not ok|command not found/.test(line)).slice(0, 3).map((line) => line.slice(0, 200));
  return ["not-recorded", `failed: ${reasons.length === 0 ? `exit ${code}` : reasons.join("; ")}`];
}

/** Ends every process that names a world or stands in it. */
function endAll(world: string): void {
  spawnSync("/usr/bin/pkill", ["-KILL", "-f", `${world}/`]);
  let holder = "";
  for (const line of linesOf(spawnSync("/usr/sbin/lsof", ["-w", "-a", "-u", String(process.getuid?.()), "-d", "cwd", "-Fpn"], { encoding: "utf8", maxBuffer: 1 << 28 }).stdout)) {
    if (line.startsWith("p")) holder = line.slice(1);
    else if (`${line}/`.startsWith(`n${world}/`)) spawnSync("/bin/kill", ["-KILL", holder]);
  }
}

const LATE = 124;
/** Runs the shell's own runner on the one file, in an environment made from nothing, and gives its exit code. */
async function runTest(making: Making, world: string, test: string, log: string): Promise<number> {
  const user = process.env["USER"] ?? "";
  const temp = join(world, "t");
  const to = openSync(log, "w");
  const child = spawn("/bin/bash", ["tests/run.sh", "--only", test], {
    cwd: join(world, "p"), detached: true, stdio: ["ignore", to, to],
    env: {
      PATH: `${join(world, "b")}:${SYSTEM_PATH}`, HOME: join(world, "h"), TMPDIR: temp, TMPPREFIX: join(temp, "zsh"), USER: user, LOGNAME: user, SHELL: "/bin/zsh", TERM: "dumb",
      LANG: LOCALE, BIONIC_GATE_DIR: join(world, "o/gate"), CLAUDE_CODE_SESSION_ID: "00000000-0000-4000-8000-00000000c0de",
    },
  });
  // The runner writes what the test says to a file, and takes it away at its end. A second name for it keeps it.
  const look = setInterval(() => {
    for (const folder of readdirSync(temp)) {
      try {
        linkSync(join(temp, folder, `${test}.out`), join(world, "o/output"));
        clearInterval(look);
      } catch {
        // The runner has not made the file yet, or this folder is another's.
      }
    }
  }, 50);
  const end = (): void => {
    clearInterval(left);
    process.kill(-(child.pid ?? process.pid), "SIGKILL");
  };
  const left = setInterval(() => { if (isLeft()) end(); }, 1000);
  let late = false;
  const limit = setTimeout(() => {
    late = true;
    end();
  }, making.limit * 1000);
  try {
    return await new Promise<number>((ended, failed) => child.once("error", failed).once("exit", (code, signal) => {
      ended(late ? LATE : code ?? 128 + (signal === null ? 0 : constants.signals[signal]));
    }));
  } finally {
    clearInterval(look);
    clearInterval(left);
    clearTimeout(limit);
    closeSync(to);
  }
}

/** Where a text stands, and the text. */
type Text = readonly [where: string, text: Buffer];
/** A shorter value, such as a count or the number of a process, stands in any text by chance. */
const TELLING = 8;
/**
 * Of the variables given, each `<name>=<value>`, those that environment.tsv does not list and whose value stands all the same in
 * one of the texts: each as `<name> in <place>`, never with its value. A text in the commit's own files is no find: every
 * recording holds it with them, and anyone may read it there.
 */
function heldBack(repository: string, commit: string, variables: Iterable<string>, texts: Iterable<Text>): readonly string[] {
  const listed = new Set(rowsOf(join(toolsOf(repository), "environment.tsv")).map(([name]) => name));
  const wanted = [...new Set(variables)].map((one) => ({ name: one.slice(0, one.indexOf("=")), value: Buffer.from(one.slice(one.indexOf("=") + 1), "latin1") }))
    .filter(({ name, value }) => !listed.has(name) && value.length >= TELLING);
  let files: Buffer | undefined;
  const open = new Set<Buffer>();
  const found = new Map<string, string>();
  for (const [where, text] of texts) {
    for (const { name, value } of wanted) {
      if (found.has(name) || open.has(value) || !text.includes(value)) continue;
      files ??= run("git", ["-C", commonFolder(repository), "archive", "--format=tar", commit]);
      if (files.includes(value)) open.add(value);
      else found.set(name, where);
    }
  }
  return [...found].map(([name, where]) => `${name} in ${where}`).sort();
}
/** The same of what a world would keep, for the variables its calls held. A path in the run's own folder is no find: it is kept in its fixed form. */
function heldInWorld(making: Making, world: string, said: readonly Text[]): readonly string[] {
  const read = (name: string): Buffer => (existsSync(join(world, "o", name)) ? readFileSync(join(world, "o", name)) : Buffer.alloc(0));
  const own = making.run.replace(/^\/private/, "");
  const held = read("dropped").toString("latin1").split("\0").filter((one) => !one.includes(own));
  try {
    const calls = callFiles(world).map((path): Text => ["a call", stringsIn(readFileSync(path, "utf8"))]);
    return heldBack(making.repository, making.commit, held, [...said, ...calls, ...["objects", "node", "inner", "traced"].map((name): Text => [`the ${name}`, read(name)])]);
  } catch (error) {
    // An error may quote the text it met, and its words are kept in ran.tsv, so only its kind is given.
    throw new Error(`the search for what was dropped did not end: ${error instanceof Error ? error.name : "an error"}`);
  }
}
/** Every string in a text of JSON, a line each. */
function stringsIn(json: string): Buffer {
  const strings = (one: unknown): readonly string[] => (typeof one === "string" ? [one] : typeof one === "object" && one !== null ? Object.values(one).flatMap(strings) : []);
  return Buffer.from(strings(JSON.parse(json) as unknown).join("\n"));
}

// ---- the stand-ins

/** The stand-in programs of a world, what a tapped door sources, and the world's clock, which starts now at the pinned second named. It gives the real second. */
function standIns(repository: string, folder: string, world: string, pinned: number): number {
  const tools = toolsOf(repository);
  const [programs, own] = [join(world, "b"), join(world, "o")];
  for (const one of [join(programs, "real"), join(own, "calls"), join(own, "open")]) mkdirSync(one, { recursive: true });
  if (!existsSync(join(programs, "real/sleep"))) symlinkSync("/bin/sleep", join(programs, "real/sleep"));
  for (const name of STAND_INS) {
    writeFileSync(join(programs, name), `#!${PERL}\nBEGIN { unshift @INC, "${tools}" } @ARGV = ("${world}", "${name}", @ARGV); do "${tools}/standin.pl"; die $@ if $@;\n`);
    chmodSync(join(programs, name), 0o755);
  }
  writeFileSync(join(own, "git"), Bun.which("git") ?? "/usr/bin/git");
  writeFileSync(join(own, "clock"), "");
  writeFileSync(join(own, "attributes"), "* filter=rec\n");
  writeFileSync(join(own, "gitconfig"), "[init]\n\tdefaultBranch = main\n");
  const now = Math.floor(Date.now() / 1000);
  writeFileSync(join(own, "clock.start"), `${now}\n${pinned}\n${fixedForm(folder)}`);
  const test = existsSync(join(own, "test")) ? readFileSync(join(own, "test"), "utf8") : "";
  // A door sources this at its first line of code (World.pm). One inside a recorded call is only noted. The recorder starts a
  // door's bash a second time, so a door with a BASH_ENV, a trace or a test's line before the tap runs untapped, in o/traced.
  writeFileSync(join(own, "tap.sh"), `_rec_first() { local l; while IFS= read -r l; do l="\${l#"\${l%%[![:space:]]*}"}"; case "$l" in ''|'#'*) ;; *'/o/tap.sh; '*) return 0 ;; *) return 1 ;; esac; done < "$0"; }
if [ -n "\${REC_GO:-}" ]; then unset REC_GO; [ -z "\${REC_CODE:-}" ] || { _REC_CODE="$REC_CODE"; unset REC_CODE; exit() { local c="\${1:-$?}"; [ "$BASH_SUBSHELL" -gt 0 ] || printf '%s\\n' "$c" > "$_REC_CODE"; builtin exit "$c"; }; }
elif [ -n "\${REC_IN:-}" ]; then printf '%s\\t%s\\n' "$REC_IN" "\${0##*/} \${1:-}" >> '${own}/inner' 2>/dev/null
elif [ -n "\${BASH_ENV:-}" ] || case $- in *x*) ;; *) false ;; esac || ! _rec_first; then printf '%s\\t%s\\n' '${test}' "\${0##*/} \${1:-}" >> '${own}/traced' 2>/dev/null
else REC_PPID="$PPID" exec ${PERL} -I'${tools}' '${tools}/tap.pl' '${world}' "$BASH" "$0" "$@"; fi
unset -f _rec_first
`);
  return now;
}

if (import.meta.main) process.exit(await main(process.argv.slice(2)));

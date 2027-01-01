// Of a call's environment only the listed names are kept, and a making is refused when the value of another stands in it all the same.
import "../preload.ts";
import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { spawn, spawnSync } from "node:child_process";
import { appendFileSync, existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { calls, COMMIT, copy, holding, lines, RECORD, record, repository, start, TMP, unlock } from "./recordings.ts";

const LIST = join(RECORD, "environment.tsv");
/** A code host's token, a model's key, a cloud's key, the key of the notifications, and a name that nobody has heard of. */
const SECRETS = ["GH_TOKEN", "ANTHROPIC_API_KEY", "AWS_SECRET_ACCESS_KEY", "BIONIC_NTFY_TOPIC", "NOBODY_HEARD_OF_IT"] as const;
/** Each of them as whoever starts the recorder holds it. The old test files below hold them too, each with a value of their own. */
const OUTSIDE = Object.fromEntries(SECRETS.map((name) => [name, `held-outside-${name}`]));

// Small test files of the shell. None spells a value it holds, for the commit's own files are no secret: it puts each together.
const HEAD = `#!/bin/bash
set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
VERSION="$(cd "$(dirname "$0")/.." && pwd -P)/payload/scripts/version.sh"
value() { printf 'held-%s-%s' "$1" "$2"; }
for name in ${SECRETS.join(" ")}; do export "$name=$(value inside "$name")"; done
export BIONIC_NOTIFY="$(value by-a-listed name)"
section "one call of a door"
`;
// The quiet one also holds and prints what is no find: a count, a path in the run's own folder, and a text that the commit's own files hold.
const QUIET = `${HEAD}export A_COUNT=$((731000 + 913)) A_PATH="$VERSION" A_TEXT="payload/scripts/version.sh"
expect_contains "the version is said" "bionic" "$(bash "$VERSION")"
ok "these may stand here: $A_COUNT, $A_PATH and $A_TEXT"\nfinish\n`;
const TELLING = `${HEAD}expect_contains "the version is said" "bionic" "$(bash "$VERSION" "$NOBODY_HEARD_OF_IT")"
ok "the cloud's key is $(value inside AWS_SECRET_ACCESS_KEY)"\nfinish\n`;
// The sandbox drops what its starter holds, so this one stands for a script that finds such a value somewhere else.
const SPILLING = `${HEAD}expect_contains "the version is said" "bionic" "$(bash "$VERSION")"
ok "the cloud's key is $(value outside AWS_SECRET_ACCESS_KEY)"\nfinish\n`;
// Leaves a call that no reader of JSON can read, so the search of this world ends with an error.
const BREAKING = `${HEAD}expect_contains "the version is said" "bionic" "$(bash "$VERSION")"
ok "the topic is $(value inside BIONIC_NTFY_TOPIC)"
printf '{' > "$(cd "$(dirname "$0")/../.." && pwd -P)/o/calls/9999.json"\nfinish\n`;
const FILES = { "quiet.test.sh": QUIET, "telling.test.sh": TELLING, "spilling.test.sh": SPILLING, "breaking.test.sh": BREAKING };

/** A repository whose named commit is the final build with those test files beside its own. */
function planted(name: string): string {
  const repo = repository(name);
  const git = (words: readonly string[], input = ""): string => {
    const ran = spawnSync("git", ["-C", repo, ...words], { input, encoding: "utf8" });
    expect({ words, status: ran.status, err: ran.stderr }).toEqual({ words, status: 0, err: "" });
    return ran.stdout.trim();
  };
  git(["read-tree", COMMIT]);
  for (const [file, text] of Object.entries(FILES)) git(["update-index", "--add", "--cacheinfo", `100755,${git(["hash-object", "-w", "--stdin"], text)},tests/${file}`]);
  const commit = git(["-c", "user.name=a", "-c", "user.email=a@example.invalid", "commit-tree", "-m", "more test files", git(["write-tree"])]);
  writeFileSync(join(repo, "tools/record/COMMIT"), `${commit}\n`);
  return join(repo, "tools/record");
}
const names = (made: string, name: string): readonly string[] => [...new Set(calls(made, name).flatMap(({ line }) => Object.keys((JSON.parse(line) as { readonly env: Readonly<Record<string, string>> }).env)))].sort();

/** What a making keeps of its test files, each in a file of its own. */
const filesOf = (made: string): readonly string[] => ["calls", "output", "logs"].flatMap((folder) => readdirSync(join(made, folder)));
const linesOf = (text: string): readonly string[] => text.split("\n").filter((line) => line !== "");

afterAll(unlock);
describe("ENVIRONMENT", () => {
  const listed = (path: string = LIST): readonly string[] => lines(path).filter((line) => !line.startsWith("#")).map((line) => line.split("\t")[0] ?? "");
  let tools = "";
  const entry = (words: readonly string[]): string =>
    `import { main } from ${JSON.stringify(join(ROOT, "tools/ts/record.ts"))}; process.exit(await main(${JSON.stringify(words)}, ${JSON.stringify(dirname(dirname(tools)))}));`;
  beforeAll(() => { tools = planted("more"); });

  test("a call keeps the listed names and no other, and no file of the recording holds what another held", () => {
    const made = record("quiet", tools, ["quiet.test.sh"]);
    expect(calls(made, "quiet").map(({ door }) => door)).toEqual(["payload/scripts/version.sh"]);
    const kept = names(made, "quiet");
    for (const name of ["BIONIC_NOTIFY", "HOME", "PATH", "TMPDIR"]) expect(kept).toContain(name);
    expect(kept.filter((name) => !listed().includes(name))).toEqual([]);
    expect(holding(made, "held-by-a-listed-name")).toEqual(["calls/quiet.jsonl"]);
    expect(holding(made, "held-inside-")).toEqual([]);
    for (const name of [...SECRETS, "A_COUNT", "A_PATH", "A_TEXT"]) expect(holding(made, `"${name}"`)).toEqual([]);
    expect(holding(made, "these may stand here: 731913, ")).toContain("output/quiet.txt");
  }, 300_000);

  test("a name that is put on the list is kept, so it is the list that keeps the others out", () => {
    const list = join(tools, "environment.tsv");
    const before = readFileSync(list, "utf8");
    appendFileSync(list, "NOBODY_HEARD_OF_IT\ta reason\n");
    const made = record("one-more", tools, ["quiet.test.sh"]);
    writeFileSync(list, before);
    expect(names(made, "quiet")).toContain("NOBODY_HEARD_OF_IT");
    expect(holding(made, "held-inside-")).toEqual(["calls/quiet.jsonl"]);
  }, 300_000);

  test("a making is refused when a dropped value stands in an argument or in what a test printed, and it keeps none", () => {
    const keep = join(TMP, "telling");
    mkdirSync(keep);
    const heard = start(tools, ["telling.test.sh"], { BIONIC_SANDBOX_KEEP: keep });
    expect(heard.rc).toBe(1);
    expect(heard.err).toContain("the making is refused for telling");
    const made = join(keep, readdirSync(keep)[0] ?? "");
    const row = lines(join(made, "ran.tsv"))[0]?.split("\t") ?? [];
    expect(row.slice(0, 3)).toEqual(["telling", "refused", "1"]);
    expect(row[4]).toMatch(/: AWS_SECRET_ACCESS_KEY in the output, NOBODY_HEARD_OF_IT in a call$/);
    expect(holding(made, "held-inside-")).toEqual([]);
    expect(filesOf(made)).toEqual([]);
    expect(existsSync(join(made, "commit"))).toBe(false);
    const put = start(tools, ["put", made]);
    expect(put.err).toContain("holds no finished recording");
    expect(put.rc).toBe(1);
  }, 300_000);

  test("a world whose search ends with an error leaves no file of its own in the kept folder", () => {
    const made = record("breaking", tools, ["breaking.test.sh"]);
    expect(lines(join(made, "ran.tsv")).map((line) => line.split("\t").slice(0, 3))).toEqual([["breaking", "not-recorded", "2"]]);
    expect({ files: filesOf(made), held: holding(made, "held-inside-") }).toEqual({ files: [], held: [] });
    expect(holding(made, "the search for what was dropped did not end")).toEqual(["ran.tsv"]);
  }, 300_000);

  test("nothing leaves the kept folder while a value of whoever started the recorder stands in it", () => {
    // The start that README.md gives for a place where a guard has put the sandbox up, and then its second command.
    const ran = spawnSync(process.execPath, [join(ROOT, "tools/ts/sandbox.ts"), "bun", "-e", entry(["spilling.test.sh"])], { env: { ...process.env, ...OUTSIDE }, encoding: "utf8" });
    const made = /^record: kept in (.*)$/m.exec(ran.stderr)?.[1] ?? "";
    expect({ status: ran.status, made: existsSync(made), rows: lines(join(made, "ran.tsv")).map((line) => line.split("\t").slice(0, 3)) }).toEqual({ status: 0, made: true, rows: [["spilling", "recorded", "1"]] });
    expect(holding(made, "held-outside-AWS")).toContain("output/spilling.txt");

    const recordings = join(dirname(dirname(tools)), ".bionic/recordings");
    const refused = start(tools, ["put", made], OUTSIDE);
    expect(refused.err).toMatch(/refused: .*AWS_SECRET_ACCESS_KEY in output\/spilling\.txt/);
    expect(refused.err).not.toContain("held-outside-");
    expect({ rc: refused.rc, copied: existsSync(recordings) }).toEqual({ rc: 1, copied: false });
    // It is the starter's value that is looked for: who holds another is not refused, and the same folder is copied.
    expect(start(tools, ["put", made], { ...OUTSIDE, AWS_SECRET_ACCESS_KEY: "held-outside-by-nobody" }).rc).toBe(0);
    expect(readdirSync(recordings)).toEqual([readFileSync(join(tools, "COMMIT"), "utf8").trim()]);
  }, 300_000);

  test("what the store holds beside its index is not searched, so it is not copied, and a making that is gone on with leaves it out", () => {
    const made = record("whole-store", tools, ["quiet.test.sh"]);
    const stopped = copy("stopped-in-the-store", made);
    appendFileSync(join(stopped, "objects"), "the first part of a content");
    const refused = start(tools, ["put", stopped]);
    expect(refused.err).toContain("holds something its index does not name");
    expect(refused.rc).toBe(1);
    const gone = record("gone-on-from-the-store", tools, ["--after", stopped, "quiet.test.sh"]);
    expect(readFileSync(join(gone, "objects")).equals(readFileSync(join(made, "objects")))).toBe(true);
  }, 300_000);

  test("a making that is stopped leaves nothing running, and is gone on with", async () => {
    const keep = join(TMP, "stopped-outright");
    mkdirSync(keep);
    const run = process.env["BIONIC_FENCE_RUN"] ?? "";
    const worlds = (): readonly string[] => readdirSync(run).filter((name) => /^r\d+$/.test(name));
    const running = (): readonly string[] => linesOf(spawnSync("/usr/bin/pgrep", ["-f", `${run}/r[0-9]+/`], { encoding: "utf8" }).stdout);
    const until = async (is: () => boolean): Promise<boolean> => {
      for (let looks = 0; looks < 600 && !is(); looks++) await Bun.sleep(100);
      return is();
    };
    const making = spawn(process.execPath, ["-e", entry(["quiet.test.sh"])], { env: { ...process.env, BIONIC_SANDBOX_KEEP: keep }, stdio: "ignore" });
    expect(await until(() => running().length > 0)).toBe(true);
    making.kill("SIGKILL"); // what no process can answer, so it stands for every other way to stop one
    expect(await until(() => worlds().length === 0)).toBe(true);
    expect(running()).toEqual([]);
    const stopped = join(keep, readdirSync(keep)[0] ?? "");
    expect({ ran: lines(join(stopped, "ran.tsv")), files: filesOf(stopped) }).toEqual({ ran: [], files: [] });
    expect(calls(record("gone-on-with", tools, ["--after", stopped, "quiet.test.sh"]), "quiet").length).toBe(1);
  }, 300_000);

  test("the one command looks for its starter's values before it copies", () => {
    // Every recording holds the fixed form of the run's folder, and no file of the commit does.
    const heard = start(RECORD, ["log.test.sh"], { BIONIC_SANDBOX_KEEP: "", NOBODY_HEARD_OF_IT: `/var/folders/00/${"0".repeat(30)}/T/` });
    expect(heard.err).toContain("record: log: recorded, ");
    expect(heard.err).toMatch(/refused: .*NOBODY_HEARD_OF_IT in calls\/log\.jsonl/);
    expect(heard.rc).toBe(1);
  }, 300_000);

  test("each listed name has its reason, and none is a name that holds a secret", () => {
    const rows = lines(LIST).filter((line) => !line.startsWith("#")).map((line) => line.split("\t"));
    expect(rows.length).toBeGreaterThan(50);
    for (const [name = "", reason = "", more] of rows) expect({ name, form: /^[A-Z][A-Z0-9_]*$|^BASH_FUNC_\w+%%$/.test(name), reason: /\w+ \w+ \w+/.test(reason), more }).toEqual({ name, form: true, reason: true, more: undefined });
    expect(rows.map(([name]) => name)).toEqual([...new Set(rows.map(([name]) => name))]);
    expect(listed().filter((name) => /TOKEN|SECRET|PASS(?:WORD|WD)|API_KEY|TOPIC|CREDENTIAL/.test(name))).toEqual([]);
  });

  test("each name of bionic's or Claude Code's that the shell reads and its tests set is listed", () => {
    const found = (pattern: string, ...folders: readonly string[]): readonly string[] =>
      linesOf(spawnSync("git", ["-C", ROOT, "grep", "-hE", pattern, COMMIT, "--", ...folders], { encoding: "utf8", maxBuffer: 1 << 28 }).stdout).filter((line) => !/^\s*#/.test(line));
    const reads = new Set(found("[$][{](BIONIC|CLAUDE)", "hooks", "payload").flatMap((line) => [...line.matchAll(/\$\{((?:BIONIC|CLAUDE)[A-Z0-9_]*):?[-+?=]/g)].map((one) => one[1] ?? "")));
    const set = new Set(found("(BIONIC|CLAUDE)[A-Z0-9_]*=", "tests").flatMap((line) => [...line.matchAll(/\b((?:BIONIC|CLAUDE)[A-Z0-9_]*)=/g)].map((one) => one[1] ?? "")));
    const owed = [...reads].filter((name) => set.has(name)).sort();
    expect(owed).toContain("BIONIC_GATE_DIR");
    expect(owed.length).toBeGreaterThan(40);
    expect(owed.filter((name) => !listed().includes(name))).toEqual([]);
  });
});

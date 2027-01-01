// Of a call's environment only the listed names are kept, and a making is refused when the value of another stands in it all the same.
import "../preload.ts";
import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { appendFileSync, existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { calls, COMMIT, holding, lines, RECORD, record, repository, start, TMP, unlock } from "./recordings.ts";

const LIST = join(RECORD, "environment.tsv");
/** A code host's token, a model's key, a cloud's key, the key of the notifications, and a name that nobody has heard of. */
const SECRETS = ["GH_TOKEN", "ANTHROPIC_API_KEY", "AWS_SECRET_ACCESS_KEY", "BIONIC_NTFY_TOPIC", "NOBODY_HEARD_OF_IT"] as const;
/** Each of them as whoever starts the recorder holds it. The tests below hold them too, each with a value of their own. */
const OUTSIDE = Object.fromEntries(SECRETS.map((name) => [name, `held-outside-${name}`]));

// Two small test files of the shell. Neither spells a value it holds, for the commit's own files are no secret: it puts each together.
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
ok "the cloud's key is $(value outside AWS_SECRET_ACCESS_KEY)"\nfinish\n`;

/** A repository whose named commit is the final build with the two test files beside its own. */
function planted(name: string): string {
  const repo = repository(name);
  const git = (words: readonly string[], input = ""): string => {
    const ran = spawnSync("git", ["-C", repo, ...words], { input, encoding: "utf8" });
    expect({ words, status: ran.status, err: ran.stderr }).toEqual({ words, status: 0, err: "" });
    return ran.stdout.trim();
  };
  git(["read-tree", COMMIT]);
  for (const [file, text] of [["quiet.test.sh", QUIET], ["telling.test.sh", TELLING]] as const) git(["update-index", "--add", "--cacheinfo", `100755,${git(["hash-object", "-w", "--stdin"], text)},tests/${file}`]);
  const commit = git(["-c", "user.name=a", "-c", "user.email=a@example.invalid", "commit-tree", "-m", "two test files more", git(["write-tree"])]);
  writeFileSync(join(repo, "tools/record/COMMIT"), `${commit}\n`);
  return join(repo, "tools/record");
}
const names = (made: string, name: string): readonly string[] => [...new Set(calls(made, name).flatMap(({ line }) => Object.keys((JSON.parse(line) as { readonly env: Readonly<Record<string, string>> }).env)))].sort();

const linesOf = (text: string): readonly string[] => text.split("\n").filter((line) => line !== "");

afterAll(unlock);
describe("ENVIRONMENT", () => {
  const listed = (path: string = LIST): readonly string[] => lines(path).filter((line) => !line.startsWith("#")).map((line) => line.split("\t")[0] ?? "");
  let tools = "";
  beforeAll(() => { tools = planted("two-more"); });

  test("a call keeps the listed names and no other, and no file of the recording holds what another held", () => {
    const made = record("quiet", tools, ["quiet.test.sh"], OUTSIDE);
    expect(calls(made, "quiet").map(({ door }) => door)).toEqual(["payload/scripts/version.sh"]);
    const kept = names(made, "quiet");
    for (const name of ["BIONIC_NOTIFY", "HOME", "PATH", "TMPDIR"]) expect(kept).toContain(name);
    expect(kept.filter((name) => !listed().includes(name))).toEqual([]);
    expect(holding(made, "held-by-a-listed-name")).toEqual(["calls/quiet.jsonl"]);
    expect([...holding(made, "held-inside-"), ...holding(made, "held-outside-")]).toEqual([]);
    for (const name of [...SECRETS, "A_COUNT", "A_PATH", "A_TEXT"]) expect(holding(made, `"${name}"`)).toEqual([]);
    expect(holding(made, "these may stand here: 731913, ")).toContain("output/quiet.txt");
  }, 300_000);

  test("a name that is put on the list is kept, so it is the list that keeps the others out", () => {
    const list = join(tools, "environment.tsv");
    const before = readFileSync(list, "utf8");
    appendFileSync(list, "NOBODY_HEARD_OF_IT\ta reason\n");
    const made = record("one-more", tools, ["quiet.test.sh"], OUTSIDE);
    writeFileSync(list, before);
    expect(names(made, "quiet")).toContain("NOBODY_HEARD_OF_IT");
    expect(holding(made, "held-inside-")).toEqual(["calls/quiet.jsonl"]);
  }, 300_000);

  test("a making is refused when a dropped value stands in an argument or in what a test printed, and it keeps none", () => {
    const keep = join(TMP, "telling");
    mkdirSync(keep);
    const heard = start(tools, ["telling.test.sh"], { ...OUTSIDE, BIONIC_SANDBOX_KEEP: keep });
    expect(heard.rc).toBe(1);
    expect(heard.err).toContain("the making is refused for telling");
    const made = join(keep, readdirSync(keep)[0] ?? "");
    const row = lines(join(made, "ran.tsv"))[0]?.split("\t") ?? [];
    expect(row.slice(0, 3)).toEqual(["telling", "refused", "1"]);
    expect(row[4]).toContain("AWS_SECRET_ACCESS_KEY, NOBODY_HEARD_OF_IT");
    expect([...holding(made, "AWS_SECRET_ACCESS_KEY, NOBODY_HEARD_OF_IT")].sort()).toEqual(["logs/telling.log", "output/telling.txt", "ran.tsv"]);
    expect([...holding(made, "held-inside-"), ...holding(made, "held-outside-")]).toEqual([]);
    expect(existsSync(join(made, "commit"))).toBe(false);
    const put = start(tools, ["put", made]);
    expect(put.err).toContain("holds no finished recording");
    expect(put.rc).toBe(1);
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

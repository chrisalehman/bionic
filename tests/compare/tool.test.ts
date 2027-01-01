// The comparison itself, on made-up shell functions and their made-up twins: it is silent where the two answers are the same
// value, it speaks where they are not, and it refuses wherever the shell gave no answer that could be held to anything.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { existsSync, mkdtempSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, relative, resolve } from "node:path";
import { FINAL_BUILD, fileAt, filesAt, writeTree } from "../../tools/ts/recorded.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { type Comparison, comparison, differences, shellAnswers } from "./tool.ts";

interface Pair {
  readonly key: string;
  readonly value: string | undefined;
}
/** Of two lines of one key the shell takes the first; the fault takes the last. */
const pairs = (take: 0 | -1) => (text: string): Pair => {
  const value = text.split("\n").filter((line) => line.startsWith("a: ")).at(take);
  return { key: "a", value: value?.slice(3) };
};
const reading: Comparison<string, Pair> = {
  commit: FINAL_BUILD,
  load: [],
  ask: `first_of() { local line; while IFS= read -r line; do case $line in "$1: "*) echo "$1=\${line#*: }"; return ;; esac; done; return 1; }
    first_of a`,
  inputs: ["a: 1\n", "b: 2\na: 1 é\na: 3\n", "b: 2\n", ""],
  given: (text) => ({ input: text }),
  read: ({ out, rc }) => ({ key: "a", value: rc === 1 ? undefined : out.slice(2, -1) }),
  ours: pairs(0),
  fault: pairs(-1),
};
/** What a made-up shell text prints for one call. */
const printed = async (ask: string, given: ReturnType<Comparison<string, string>["given"]> = {}, more: Partial<Comparison<string, string>> = {}): Promise<string | undefined> =>
  (await shellAnswers({ commit: FINAL_BUILD, load: [], ask, inputs: ["one"], given: () => given, read: ({ out }) => out, ...more }))[0]?.value;
const values = <Value,>(answers: readonly { readonly value: Value }[]): readonly Value[] => answers.map(({ value }) => value);
/** One answer of the shell, as it stands beside the new code's. */
const answer = <Value,>(value: Value) => [{ of: "input 1 of 1", input: "the plan", value }];

describe("EQUAL", () => {
  test("a twin that is right is met with silence", async () => {
    expect(values(await shellAnswers(reading))).toEqual([{ key: "a", value: "1" }, { key: "a", value: "1 é" }, { key: "a", value: undefined }, { key: "a", value: undefined }]);
    expect(differences(await shellAnswers(reading), reading.ours)).toEqual([]);
  });

  test("the kept fault is told of, on the one input where the two part, with both values", async () => {
    const told = differences(await shellAnswers(reading), reading.fault);
    expect(told).toHaveLength(1);
    expect(told[0]).toContain("input 2 of 4");
    expect(told[0]).toMatch(/shell +.*"1 é"/);
    expect(told[0]).toMatch(/new code +.*"3"/);
  });

  test("a field that is not there is not the same as one that is undefined, and a list in another order is another value", () => {
    const one: { readonly a: number; readonly b?: string | undefined } = { a: 1 };
    expect(differences(answer(one), () => ({ a: 1 }))).toEqual([]);
    expect(differences(answer(one), () => ({ a: 1, b: undefined }))).toHaveLength(1);
    expect(differences(answer(["a", "b"]), () => ["b", "a"])).toHaveLength(1);
  });

  test("a long value is shown from shortly before the place where the two part", () => {
    const [told = ""] = differences(answer(`${"a".repeat(5000)}b`), () => `${"a".repeat(5000)}c`);
    expect(told).toContain("aab\"");
    expect(told).toContain("aac\"");
    expect(told.length).toBeLessThan(1500);
  });

  test("new code that throws is no answer, and so no difference either", () => {
    expect(() => differences(answer("a"), () => { throw new Error("not written"); })).toThrow("input 1 of 1: not written");
  });

  test("the two tests of a comparison fail: one where the new code is wrong, the other where the kept fault is none", () => {
    const folder = mkdtempSync(join(tmpdir(), "planted."));
    const ran = (ours: string, fault: string): readonly string[] => {
      const path = join(folder, "planted.test.ts");
      const say = (word: string): string => `() => ${JSON.stringify(word)}`;
      writeFileSync(path, `import ${JSON.stringify(join(ROOT, "tests/preload.ts"))};
import { comparison } from ${JSON.stringify(join(ROOT, "tests/compare/tool.ts"))};
comparison({ commit: ${JSON.stringify(FINAL_BUILD)}, load: [], ask: "echo a", inputs: [1], given: () => ({}), read: ({ out }) => out.trim(), ours: ${say(ours)}, fault: ${say(fault)} });
`);
      const { stderr } = spawnSync(process.execPath, ["test", path], { cwd: folder, encoding: "utf8" });
      return [...stderr.matchAll(/^\((pass|fail)\)/gm)].map(([, how = ""]) => how);
    };
    expect(ran("a", "b")).toEqual(["pass", "pass"]);
    expect(ran("b", "b")).toEqual(["fail", "pass"]);
    expect(ran("a", "a")).toEqual(["pass", "fail"]);
  }, 30_000);
});

/** The files and folders of the commit, with the one they stand in. */
const entries = 1 + new Set(filesAt(FINAL_BUILD).flatMap((path) => path.split("/").map((_, i, parts) => parts.slice(0, i + 1).join("/")))).size;

describe("CALLS", () => {
  test("a call has its arguments to the byte, its input and its files, in a folder of its own", async () => {
    const args = ["", "it's", "a\n\"$HOME\" `x` \\ *\n", "é", "\u0001\u007f\ufeff"];
    expect(await printed("printf '%s\\0' \"$@\"", { args })).toBe(args.map((one) => `${one}\0`).join(""));
    expect(await printed("printf %s \"$#\"")).toBe("0");
    expect(await printed("printf %s \"${#1}\"", { args: ["é"] })).toBe("1");
    expect(await printed("cat; cat sub/f; ls", { input: "\ufeffin|", files: { "sub/f": "file|" } })).toBe("\ufeffin|file|sub\n");
    expect(await printed("cat")).toBe("");
    const left = { inputs: ["a", "b"], given: (one: string) => ({ args: [one] }) };
    expect(values(await shellAnswers({ ...left, commit: FINAL_BUILD, load: [], ask: "X=\"$X$1\"; echo \"$X\" | tee -a f \"$HOME/f\" \"$TMPDIR/f\" > /dev/null; cat f \"$HOME/f\" \"$TMPDIR/f\"", read: ({ out }) => out }))).toEqual(["a\na\na\n", "b\nb\nb\n"]);
  });

  test("the reader is given both streams and the status, of a function that returns and of one that ends the shell", async () => {
    const read = ({ out, err, rc }: { readonly out: string; readonly err: string; readonly rc: number }): string => `${out}${err}${rc}`;
    expect(await printed("echo a; echo b >&2; return 3", {}, { read })).toBe("a\nb\n3");
    expect(await printed("echo a; echo b >&2; exit 4", {}, { read })).toBe("a\nb\n4");
  });

  test("nothing of the caller's environment is handed on", async () => {
    process.env["BIONIC_PLANTED"] = "x";
    try {
      expect(await printed("echo \"${PATH:+path} ${BIONIC_PLANTED:-none}\"")).toBe("path none\n");
    } finally {
      delete process.env["BIONIC_PLANTED"];
    }
  });

  test("the files it loads are those of the commit, with their sisters beside them, and a script is run from the same tree", async () => {
    const load = ["payload/scripts/lib/plan.sh"];
    expect(await printed("cat \"$(shopt -s extdebug; declare -F plan_scale | cut -d' ' -f3)\"", {}, { load })).toBe(fileAt(FINAL_BUILD, load[0] ?? ""));
    expect(await printed("declare -F bionic_need", {}, { load })).toBe("bionic_need\n");
    expect(await printed("bash \"$SHELL_TREE/hooks/stop.sh\" < /dev/null > /dev/null; cat \"$SHELL_TREE/payload/hooks/stop.sh\"")).toBe(fileAt(FINAL_BUILD, "hooks/stop.sh"));
  });

  test("every call reads one tree, and one that changes it gives no answer and leaves nothing to the calls after it", async () => {
    const tree = async (): Promise<string> => (await printed("printf %s \"$SHELL_TREE\"")) ?? "";
    for (const change of ["echo x >> hooks/stop.sh", "mkdir payload/scripts/new", "rm hooks/stop.sh", "touch -t 202001010000 hooks/stop.sh", "echo x > hooks/new; rm hooks/new"]) {
      const before = await tree();
      expect(await tree()).toBe(before);
      const told = await printed(`cd "$SHELL_TREE" && { ${change}; } && echo done`).then((said) => `an answer: ${String(said)}`, String);
      expect(told).toContain(`a call changed the shell's tree, which every call reads: ${before}`);
      expect(await tree()).not.toBe(before);
      expect(await printed("cd \"$SHELL_TREE\" && cat hooks/stop.sh; find . | wc -l")).toBe(`${fileAt(FINAL_BUILD, "hooks/stop.sh")}${String(entries).padStart(8)}\n`);
    }
  }, 30_000);
});

describe("TREE", () => {
  test("the tree holds every file of the commit and nothing of git, so it has no remote", () => {
    const tree = join(mkdtempSync(join(tmpdir(), "tree.")), "tree");
    writeTree(FINAL_BUILD, tree);
    const held = spawnSync("find", [".", "!", "-type", "d"], { cwd: tree, encoding: "utf8" }).stdout.trimEnd().split("\n").map((path) => path.slice(2));
    expect(held.sort()).toEqual([...filesAt(FINAL_BUILD)].sort());
    const remotes = (folder: string) => spawnSync("git", ["-C", folder, "remote"], { encoding: "utf8" });
    expect(remotes(ROOT).status).toBe(0);
    expect(remotes(tree).stderr).toContain("not a git repository");
  });
});

describe("REFUSED", () => {
  const refused = async (act: Promise<unknown>): Promise<string> => act.then(() => "it gave an answer", (error: unknown) => String(error));

  test("a commit the repository lacks", async () => {
    expect(await refused(shellAnswers({ ...reading, commit: "1".repeat(40) }))).toContain("1".repeat(40));
    expect(await refused(shellAnswers(reading))).toBe("it gave an answer");
  });

  test("a comparison with no input", async () => {
    expect(await refused(shellAnswers({ ...reading, inputs: [] }))).toContain("no input is given");
  });

  test("a shell file that is not in the commit, and a text bash cannot read", async () => {
    expect(await refused(printed("echo a", {}, { load: ["payload/scripts/lib/none.sh"] }))).toContain("lib/none.sh: No such file");
    expect(await refused(printed("if then"))).toContain("syntax error");
  });

  test("a function or a program the shell does not find, whatever became of its status", async () => {
    expect(await refused(printed("not_there"))).toContain("not_there: command not found");
    expect(await refused(printed("not_there; echo a"))).toContain("not_there: command not found");
    expect(await refused(printed("not_there 2> /dev/null"))).toContain("status 127");
  });

  test("a shell that does not come to its end; and what a call started ends with the shell, either way", async () => {
    const file = join(mkdtempSync(join(tmpdir(), "started.")), "pid");
    const lives = async (): Promise<string> => {
      const pid = Number(readFileSync(file, "utf8"));
      for (let i = 0; i < 100; i += 1) {
        if (spawnSync("ps", ["-o", "stat=", "-p", String(pid)], { encoding: "utf8" }).stdout.replace(/^Z.*/, "").trim() === "") return "ended";
        await Bun.sleep(50);
      }
      return "it runs on";
    };
    const start = "sleep 300 & echo \"$!\" > \"$1\"; kill -0 \"$!\" && echo started";
    expect(await refused(printed(`${start}; wait`, { args: [file] }, { limit: 1 }))).toContain("input 1 of 1, \"one\": the shell was ended after 1 s");
    expect(await lives()).toBe("ended");
    expect(await printed(start, { args: [file] })).toBe("started\n");
    expect(await lives()).toBe("ended");
  }, 30_000);

  test("a text the shell cannot be handed as it is", async () => {
    expect(await refused(printed("echo \"$1\"", { args: ["a\0b"] }))).toContain("a NUL");
    for (const given of [{ args: ["\udcff"] }, { input: "\udcff" }, { files: { f: "\udcff" } }]) expect(await refused(printed("echo a", given))).toContain("half of a character");
  });

  test("an answer that is not UTF-8", async () => {
    expect(await refused(printed("printf '\\377'"))).toContain("not UTF-8");
  });

  test("an answer the reader cannot read, by its input", async () => {
    expect(await refused(printed("echo a", {}, { read: () => { throw new Error("no such answer"); } }))).toContain("input 1 of 1, \"one\": no such answer");
  });
});

// What a comparison's own test file looks like, on functions of the shell itself.
describe("FIRST", () => {
  const scaleOf = (take: 0 | -1) => (plan: string): string | undefined => plan.split("---\n")[1]?.split("\n").filter((line) => line.startsWith("scale: ")).at(take)?.slice(7);
  comparison({
    commit: FINAL_BUILD,
    load: ["payload/scripts/lib/plan.sh", "payload/scripts/lib/plan-read.sh", "payload/scripts/lib/run.sh"],
    ask: "plan_scale a.plan.md",
    inputs: ["---\nscale: wave\n---\n", "---\nscale: wave\nscale: task\n---\n", "---\nintent: build\n---\nscale: epic\n"],
    given: (plan) => ({ files: { "a.plan.md": plan } }),
    read: ({ out }) => out.trimEnd() || undefined,
    ours: scaleOf(0),
    fault: scaleOf(-1),
  });
});

test("no module of the program or of the developer tools reads a test", () => {
  const read = (path: string): readonly string[] => [...readFileSync(path, "utf8").matchAll(/(?:from|import|import\() ?"(\.[^"]+)"/g)].map(([, to = ""]) => relative(ROOT, resolve(dirname(path), to)));
  expect(read(join(import.meta.dir, "tool.test.ts"))).toContain("tests/compare/tool.ts");
  const modules = ["payload/ts", "tools/ts"].map((folder) => readdirSync(join(ROOT, folder), { recursive: true, encoding: "utf8" }).filter((path) => path.endsWith(".ts")).map((path) => join(ROOT, folder, path)));
  for (const list of modules) expect(list.flatMap(read).length).toBeGreaterThan(list.length / 2);
  expect(modules.flat().filter((path) => read(path).some((to) => to.startsWith("tests/") && existsSync(join(ROOT, to))))).toEqual([]);
});

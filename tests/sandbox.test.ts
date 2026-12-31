// The sandbox: what a run cannot do inside it, and what refuses to go on when it is not there.
// An attempt outside the run's folder is made only after the check has said again that the sandbox is up, and only on a file
// whose loss costs nothing: one that git holds, and one of a program's cache.
import "./preload.ts";
import { afterAll, describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { randomUUID } from "node:crypto";
import {
  appendFileSync, cpSync, existsSync, lstatSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, renameSync,
  rmSync, unlinkSync, writeFileSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, relative } from "node:path";
import { HOME, placesOf, PROFILE, putUp, REFUSED, ROOT, SELF, whyNoSandbox, type Places } from "../tools/ts/sandbox.ts";

const RUN = process.env["BIONIC_FENCE_RUN"] ?? "";
const TMP = realpathSync(mkdtempSync(join(tmpdir(), "sandbox-")));
afterAll(() => { rmSync(TMP, { recursive: true, force: true }); });

function fresh(name: string): string {
  return realpathSync(mkdtempSync(join(TMP, `${name}-`)));
}

interface Heard {
  readonly rc: number | null;
  readonly out: string;
  readonly err: string;
}
function call(words: readonly string[], cwd: string, env: Readonly<Record<string, string | undefined>> = {}): Heard {
  const [program = "", ...rest] = words;
  const run = spawnSync(program, rest, { cwd, env: { ...process.env, ...env }, encoding: "utf8" });
  return { rc: run.status, out: run.stdout, err: run.stderr };
}

// ---- the three ways a test can write

/** What an attempt came to: "done", or what the system said. */
type Came = string;
const REFUSAL = "Operation not permitted";

/** `target` is a file under `place`; `other` is a name under it that nothing has. */
type Attempt = (place: string, target: string, other: string) => Came;

function byCall(act: (target: string, other: string) => void): Attempt {
  return (_, target, other) => {
    try {
      act(target, other);
      return "done";
    } catch (error) {
      return error instanceof Error && "code" in error && error.code === "EPERM" ? REFUSAL : String(error);
    }
  };
}
function said(heard: Heard): Came {
  if (heard.rc === 0) return "done";
  return heard.err.includes(REFUSAL) ? REFUSAL : `${String(heard.rc)} ${heard.err}`;
}
function byShell(line: string): Attempt {
  return (place, target, other) => said(call(["/bin/sh", "-c", line, "sh", target, other], place));
}
/** git works on `place` with its own store and index in the run's folder, so the last act alone writes under `place`. */
function byGit(act: (git: (...words: string[]) => Heard, blob: string, target: string, other: string) => Heard): Attempt {
  return (place, target, other) => {
    const store = fresh("git");
    const git = (...words: string[]): Heard => call(["git", "-C", place, `--git-dir=${store}/.git`, `--work-tree=${place}`, ...words], place);
    const setUp = (heard: Heard): string => {
      expect({ rc: heard.rc, err: heard.err }).toEqual({ rc: 0, err: "" });
      return heard.out.trim();
    };
    setUp(call(["git", "init", "-q", store], store));
    writeFileSync(join(store, "text"), "by git\n");
    const blob = setUp(git("hash-object", "-w", "--no-filters", join(store, "text")));
    setUp(git("add", "-f", "--", relative(place, target)));
    return said(act(git, blob, relative(place, target), relative(place, other)));
  };
}

const WAYS: Readonly<Record<string, Readonly<Record<"make" | "change" | "rename" | "remove", Attempt>>>> = {
  "a file call": {
    make: byCall((_, other) => { writeFileSync(other, "", { flag: "wx" }); }),
    change: byCall((target) => { appendFileSync(target, " "); }),
    rename: byCall((target, other) => { renameSync(target, other); }),
    remove: byCall((target) => { unlinkSync(target); }),
  },
  "a shell": {
    make: byShell(': > "$2"'),
    change: byShell('printf " " >> "$1"'),
    rename: byShell('mv -f "$1" "$2"'),
    remove: byShell('rm -f "$1"'),
  },
  git: {
    make: byGit((git, blob, _, other) => {
      git("update-index", "--add", "--cacheinfo", `100644,${blob},${other}`);
      return git("checkout-index", "--", other);
    }),
    change: byGit((git, blob, target) => {
      git("update-index", "--cacheinfo", `100644,${blob},${target}`);
      return git("checkout-index", "-f", "--", target);
    }),
    rename: byGit((git, _, target, other) => git("mv", "--", target, other)),
    remove: byGit((git, _, target) => git("rm", "-q", "-f", "--", target)),
  },
};

/** A small file of some program's cache under the person's home: the program makes it again when it is gone. */
function cacheFile(): string {
  const caches = join(HOME, "Library/Caches");
  const within = (folder: string): readonly string[] => {
    try {
      return readdirSync(folder).map((name) => join(folder, name));
    } catch {
      return [];
    }
  };
  for (const path of within(caches).flatMap((one) => [one, ...within(one)])) {
    try {
      const facts = lstatSync(path);
      if (facts.isFile() && facts.size < 65_536 && facts.uid === process.getuid?.() && (facts.mode & 0o200) !== 0) {
        readFileSync(path);
        return path;
      }
    } catch {
      continue;
    }
  }
  throw new Error(`no small file of a cache under ${caches} to try the sandbox on`);
}

describe("REFUSED", () => {
  const outside: readonly (readonly [string, string, () => string])[] = [
    ["the repository", ROOT, () => join(ROOT, "LICENSE")],
    ["the person's home", HOME, cacheFile],
  ];
  for (const [way, acts] of Object.entries(WAYS)) {
    for (const [where, place, find] of outside) {
      test(`${way} can write nothing in ${where}`, () => {
        const target = find();
        const other = join(place, `.sandbox-test-${randomUUID()}`);
        const before = readFileSync(target);
        const came: Record<string, Came> = {};
        for (const [name, act] of Object.entries(acts)) {
          expect(whyNoSandbox(RUN)).toBeUndefined();
          came[name] = act(place, target, other);
          expect(existsSync(other)).toBe(false);
        }
        expect(came).toEqual({ make: REFUSAL, change: REFUSAL, rename: REFUSAL, remove: REFUSAL });
        expect(readFileSync(target).equals(before)).toBe(true);
      });
    }

    test(`${way} can write in the run's own folder`, () => {
      const came: Record<string, readonly unknown[]> = {};
      for (const [name, act] of Object.entries(acts)) {
        const place = fresh("own");
        writeFileSync(join(place, "target"), "text");
        const answer = act(place, join(place, "target"), join(place, "other"));
        const left = readdirSync(place).sort();
        came[name] = [answer, left, left.includes("target") && readFileSync(join(place, "target"), "utf8") !== "text"];
      }
      expect(came).toEqual({
        make: ["done", ["other", "target"], false],
        change: ["done", ["target"], true],
        rename: ["done", ["other"], false],
        remove: ["done", [], false],
      });
    });
  }

  test("the mark beside the run's folder is there and cannot be read, and what else is there can", () => {
    expect(lstatSync(`${RUN}.mark`).size).toBeGreaterThan(0);
    expect(() => readFileSync(`${RUN}.mark`)).toThrow("EPERM");
    expect(readdirSync(dirname(RUN))).toContain(`${RUN}.mark`.slice(dirname(RUN).length + 1));
    expect(readFileSync(PROFILE, "utf8")).toContain("(deny file-write*)");
  });
});

// ---- what refuses to go on

/** A folder and a mark as the tool makes them, with no sandbox round them. */
function pretended(): string {
  const run = join(fresh("pretended"), "run");
  mkdirSync(run);
  writeFileSync(`${run}.mark`, "a mark");
  return run;
}

describe("CHECK", () => {
  test("it tries the repository, the person's own home and the folder the run's folder stands in", () => {
    expect(placesOf(RUN)).toEqual({ mark: `${RUN}.mark`, repository: ROOT, home: HOME, beside: dirname(RUN), inside: RUN });
    expect(process.env["HOME"]).not.toBe(HOME);
    expect(existsSync(join(HOME, "Library"))).toBe(true);
    expect(whyNoSandbox(RUN)).toBeUndefined();
  });

  const doctored: readonly (readonly [string, () => Partial<Places>, string])[] = [
    ["a mark that can be read", () => ({ mark: `${pretended()}.mark` }), "can be read"],
    ["no mark", () => ({ mark: join(TMP, "none.mark") }), "is not there"],
    ["a repository that can be written", () => ({ repository: fresh("open") }), "could be made in"],
    ["a home that can be written", () => ({ home: fresh("open") }), "could be made in"],
    ["a folder beside the run's that can be written", () => ({ beside: fresh("open") }), "could be made in"],
    ["a run's folder that cannot be written", () => ({ inside: ROOT }), "cannot be made in the run's own folder"],
    ["a place where the trial fails for another reason", () => ({ repository: join(TMP, "none") }), "no answer in"],
  ];
  for (const [name, places, why] of doctored) {
    test(`it refuses ${name}, and leaves no file of the trial`, () => {
      const changed = places();
      expect(whyNoSandbox(RUN, { ...placesOf(RUN), ...changed })).toContain(why);
      for (const folder of [changed.repository, changed.home, changed.beside]) {
        if (folder !== undefined && existsSync(folder)) expect(readdirSync(folder)).toEqual([]);
      }
      expect(readdirSync(RUN).filter((one) => one.startsWith(".sandbox-trial"))).toEqual([]);
    });
  }

  test("it refuses a run's folder that is not named, is not a whole path, or lies in the repository or the home", () => {
    expect(whyNoSandbox(undefined)).toContain("BIONIC_FENCE_RUN");
    expect(whyNoSandbox("")).toContain("BIONIC_FENCE_RUN");
    expect(whyNoSandbox("run")).toContain("whole path");
    expect(whyNoSandbox(`${RUN}/`)).toContain("whole path");
    expect(whyNoSandbox(join(TMP, "none"))).toContain("whole path");
    expect(whyNoSandbox(RUN, { ...placesOf(RUN), repository: dirname(RUN) })).toContain("lies in");
    expect(whyNoSandbox(RUN, { ...placesOf(RUN), home: RUN })).toContain("lies in");
  });
});

describe("START", () => {
  const KEPT = `sandbox: what the run kept is in ${RUN}/keep\n`;
  /** What was said beside that line, which comes whenever something is kept, as the log of this very run may be. */
  const others = (heard: Heard): string => heard.err.replace(KEPT, "");
  const started = (words: readonly string[], env: Readonly<Record<string, string | undefined>> = {}, cwd = TMP): Heard =>
    call([process.execPath, SELF, ...words], cwd, env);

  test("inside the sandbox it starts the program in the repository, with every written place inside the run's folder", () => {
    const heard = started(["/bin/sh", "-c", 'pwd; env; mkdir "$TMPDIR/x"; exit 7'], { CLAUDE_CODE_SESSION_ID: "s", GIT_DIR: "/g", XDG_CACHE_HOME: "/c", BUN_INSTALL_CACHE_DIR: "/b", BIONIC_CLAUDE_HOME: "/h", BIONIC_EXPECT: "red" });
    expect({ rc: heard.rc, err: others(heard) }).toEqual({ rc: 7, err: "" });
    const [folder, ...rest] = heard.out.trimEnd().split("\n");
    expect(folder).toBe(ROOT);
    const env = new Map(rest.map((line) => [line.slice(0, line.indexOf("=")), line.slice(line.indexOf("=") + 1)]));
    const place = dirname(env.get("HOME") ?? "");
    expect(dirname(place)).toBe(RUN);
    expect(Object.fromEntries(["HOME", "CLAUDE_CONFIG_DIR", "BIONIC_GATE_DIR", "TMPDIR", "BIONIC_FENCE_RUN", "BIONIC_SANDBOX_KEEP", "BIONIC_EXPECT"].map((name) => [name, env.get(name)]))).toEqual({
      HOME: `${place}/home`, CLAUDE_CONFIG_DIR: `${place}/config`, BIONIC_GATE_DIR: `${place}/gate`, TMPDIR: `${place}/tmp`,
      BIONIC_FENCE_RUN: RUN, BIONIC_SANDBOX_KEEP: `${RUN}/keep`, BIONIC_EXPECT: "red",
    });
    expect(["CLAUDE_CODE_SESSION_ID", "GIT_DIR", "XDG_CACHE_HOME", "BUN_INSTALL_CACHE_DIR", "BIONIC_CLAUDE_HOME"].filter((name) => env.has(name))).toEqual([]);
    expect(existsSync(place)).toBe(false);
  });

  test("a nameless temporary file or folder of a shell lands in the run's temp folder too", () => {
    const heard = started(["/bin/sh", "-c", 'echo "$TMPDIR"; mktemp; mktemp -d; mktemp -t a; mktemp -d -t b; mktemp -dt c; mktemp -d "$TMPDIR/d.XXXXXX"; cd "$TMPDIR" && mktemp e.XXXXXX']);
    const [temp = "", ...made] = heard.out.trimEnd().split("\n");
    expect({ rc: heard.rc, err: others(heard) }).toEqual({ rc: 0, err: "" });
    expect(made.map((path) => path.replace(/\.\w+$/, ""))).toEqual([`${temp}/tmp`, `${temp}/tmp`, `${temp}/a`, `${temp}/b`, `${temp}/c`, `${temp}/d`, "e"]);
  });

  test("what the run keeps stays, and the rest of what it wrote goes", () => {
    const name = `kept-${randomUUID()}`;
    const heard = started(["/bin/sh", "-c", 'echo "$HOME"; mkdir -p "$HOME/deep/er" "$BIONIC_SANDBOX_KEEP/$1"; echo text > "$BIONIC_SANDBOX_KEEP/$1/a"', "sh", name]);
    expect({ rc: heard.rc, err: heard.err }).toEqual({ rc: 0, err: KEPT });
    expect(readFileSync(join(RUN, "keep", name, "a"), "utf8")).toBe("text\n");
    expect(existsSync(dirname(heard.out.trimEnd()))).toBe(false);
    rmSync(join(RUN, "keep", name), { recursive: true });
  });

  test("`bun` is the Bun that runs it, and a program ended by a signal gives the shell's code", () => {
    expect(started(["bun", "-e", "console.log(process.execPath)"]).out).toBe(`${process.execPath}\n`);
    expect(started(["/bin/sh", "-c", "kill -TERM $$"]).rc).toBe(143);
  });

  test("handed a mark that can be read it starts nothing", () => {
    const witness = join(TMP, `witness-${randomUUID()}`);
    const words = ["/usr/bin/touch", witness];
    const refused = started(words, { BIONIC_FENCE_RUN: pretended() });
    expect({ rc: refused.rc, ran: existsSync(witness) }).toEqual({ rc: REFUSED, ran: false });
    expect(refused.err).toContain("can be read");
    expect({ rc: started(words).rc, ran: existsSync(witness) }).toEqual({ rc: 0, ran: true });
  });

  test("outside the sandbox it makes the run's folder and the mark, and starts itself under the profile", () => {
    const temp = fresh("temp");
    let seen: { readonly program: string; readonly words: readonly string[]; readonly run: string | undefined } | undefined;
    const rc = putUp(["bun", "test", "a"], (program, words, env) => {
      seen = { program, words, run: env["BIONIC_FENCE_RUN"] };
      return 5;
    }, temp);
    const run = seen?.run ?? "";
    expect({ rc, seen }).toEqual({
      rc: 5,
      seen: { program: "/usr/bin/sandbox-exec", words: ["-f", PROFILE, "-D", `RUN=${run}`, process.execPath, SELF, "bun", "test", "a"], run },
    });
    expect(readdirSync(temp).sort()).toEqual([relative(temp, run), `${relative(temp, run)}.mark`]);
    expect({ folder: lstatSync(run).isDirectory(), mode: lstatSync(`${run}.mark`).mode & 0o777, size: lstatSync(`${run}.mark`).size > 0 }).toEqual({ folder: true, mode: 0o600, size: true });
  });

  test("where the system will not put the sandbox up nothing starts", () => {
    const witness = join(TMP, `witness-${randomUUID()}`);
    const heard = started(["/usr/bin/touch", witness], { BIONIC_FENCE_RUN: undefined });
    expect({ rc: heard.rc, ran: existsSync(witness) }).toEqual({ rc: 71, ran: false });
    expect(heard.err).toContain("sandbox_apply");
  });

  test("with no program, or one that is not there, it says so and does not end well", () => {
    expect(started([])).toEqual({ rc: REFUSED, out: "", err: "sandbox: usage: bun tools/ts/sandbox.ts <program> [argument …]\n" });
    const heard = started(["/no/such/program"]);
    expect({ rc: heard.rc, err: heard.err.startsWith("sandbox: /no/such/program did not start") }).toEqual({ rc: REFUSED, err: true });
  });
});

describe("FIRST", () => {
  const probe = (witness: string, head = ""): string =>
    `${head}import { test } from "bun:test";\nimport { writeFileSync } from "node:fs";\ntest("it ran", () => { writeFileSync(${JSON.stringify(witness)}, ""); });\n`;

  test("`bun test <file>`, typed plainly in the repository, runs the file's tests when the sandbox is up and none when it is not", () => {
    const folder = fresh("probe");
    const file = join(folder, "a.test.ts");
    const witness = join(folder, "witness");
    writeFileSync(file, probe(witness));
    const refused = call([process.execPath, "test", file], ROOT, { BIONIC_FENCE_RUN: pretended() });
    expect({ rc: refused.rc, ran: existsSync(witness) }).toEqual({ rc: REFUSED, ran: false });
    expect(refused.err).toContain("can be read");
    expect({ rc: call([process.execPath, "test", file], ROOT).rc, ran: existsSync(witness) }).toEqual({ rc: 0, ran: true });
  });

  test("where a file can be made in the repository it removes the file and ends the run before any test", () => {
    const plant = fresh("plant");
    for (const path of ["tools/ts/sandbox.ts", "tests/fence.sb", "tests/preload.ts", "bunfig.toml", "package.json", "payload/ts"]) {
      cpSync(join(ROOT, path), join(plant, path), { recursive: true });
    }
    const witness = join(fresh("probe"), "witness");
    writeFileSync(join(plant, "tests/a.test.ts"), probe(witness));
    const before = readdirSync(plant).sort();
    const heard = call([process.execPath, "test", "tests/a.test.ts"], plant);
    expect({ rc: heard.rc, ran: existsSync(witness), left: readdirSync(plant).sort() }).toEqual({ rc: REFUSED, ran: false, left: before });
    expect(heard.err).toContain(`a file could be made in ${plant}`);
  });

  test("a run the tool did not start, its home still the person's, is ended too", () => {
    const folder = fresh("probe");
    const file = join(folder, "a.test.ts");
    writeFileSync(file, probe(join(folder, "witness")));
    const heard = call([process.execPath, "test", file], ROOT, { HOME });
    expect({ rc: heard.rc, ran: existsSync(join(folder, "witness")) }).toEqual({ rc: REFUSED, ran: false });
    expect(heard.err).toContain("the home is not in the run's folder");
  });

  test("a test started from another folder, where Bun reads no settings, is held by its own first import", () => {
    const folder = fresh("probe");
    const [held, open] = [join(folder, "held.test.ts"), join(folder, "open.test.ts")];
    writeFileSync(held, probe(join(folder, "held"), `import ${JSON.stringify(join(ROOT, "tests/preload.ts"))};\n`));
    writeFileSync(open, probe(join(folder, "open")));
    const env = { BIONIC_FENCE_RUN: pretended() };
    expect({ rc: call([process.execPath, "test", held], folder, env).rc, ran: existsSync(join(folder, "held")) }).toEqual({ rc: REFUSED, ran: false });
    expect({ rc: call([process.execPath, "test", open], folder, env).rc, ran: existsSync(join(folder, "open")) }).toEqual({ rc: 0, ran: true });
  });

  test("so every test file imports it before anything else", () => {
    const first = (text: string): string | undefined => /^import .*$/m.exec(text)?.[0];
    const files = readdirSync(join(ROOT, "tests"), { recursive: true, encoding: "utf8" }).filter((name) => name.endsWith(".test.ts"));
    for (const one of ["sandbox.test.ts", "units/compare.test.ts"]) expect(files).toContain(one);
    expect(files.filter((name) => first(readFileSync(join(ROOT, "tests", name), "utf8")) !== `import "${name.includes("/") ? "../" : "./"}preload.ts";`)).toEqual([]);
  });
});

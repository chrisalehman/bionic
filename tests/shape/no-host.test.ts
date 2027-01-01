// No test reaches a real code host. What a test cannot do is held by the environment tools/ts/sandbox.ts gives it; here the text of
// every test file and fixture is held to it too, and the two things that stand for a host and for gh are shown to work.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, statSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { ghStandIn, UNANSWERED } from "../support/gh-stand-in.ts";
import { codeHost, git } from "../support/host.ts";

type Kind = "host" | "remote" | "gh" | "home";
const WHY: Readonly<Record<Kind, string>> = {
  host: "names a host on the network: write one under .invalid, which no network has",
  remote: "takes a remote of its own: take the `bare` of tests/support/host.ts",
  gh: "starts the real gh: hand in the one of tests/support/gh-stand-in.ts",
  home: "gives a program the account's own home",
};

/** What may do one of these things, by its path or its folder's, and why. Nothing else may. */
const MAY: readonly (readonly [string, readonly Kind[], string])[] = [
  ["tests/shape/no-host.test.ts", ["host", "remote", "gh", "home"], "its planted cases are these very things"],
  ["tests/shape/private.test.ts", ["remote"], "it clones this repository to scan it, and the sandbox lets nothing be pushed there"],
  ["tests/fixtures/replay/", ["host"], "the documents of a past run, which no program reads for an address"],
  ["tests/slice/tool.test.ts", ["home"], "the one real session of Claude Code, which is signed in only in the account's own home"],
];

/** A call that only compares or looks up a name, or works out the environment of a program so named, and so starts nothing of that name. */
const COMPARES = /^(?:expect|to[A-Z]\w*|has|get|set|add|includes|indexOf|startsWith|endsWith|childEnvironment)$/;

/** What a file does that no test may. Words about these things are read as the things, but in a page, which starts nothing and sets nothing. */
function does(path: string, text: string): ReadonlySet<Kind> {
  const found = new Set<Kind>();
  const addresses = [...text.matchAll(/\b(?!file:)[a-z][a-z0-9+.-]*:\/\/(?:[^\s/@"'`]*@)?([^\s/:"'`)]*)/gi), ...text.matchAll(/\b[\w.-]+@(?!\d{4}-\d\d-\d\dT)([\w.-]+):[\w~/$]/g)];
  if (addresses.some(([, host = ""]) => !/^(?:(?:[\w-]+\.)*invalid|localhost|127\.0\.0\.1)$/.test(host))) found.add("host");
  if (path.endsWith(".md")) return found;

  const remotes = text.matchAll(/(?:\bremote["'`, ]+(?:add|set-url)\b|\bremote\.[^\s"'`]+\.(?:push)?url\b|\[remote |\binsteadof\b|["'`]clone["'`]\s*,|\bgit (?:-\S+ (?:[^-\s]\S* )?)*clone\b)([^\n]*(?:\n\s*url\b[^\n]*)?)/gi);
  if ([...remotes].some(([, target = ""]) => !/\bbare\b|\.invalid\b/.test(target))) found.add("remote");

  const first = [...text.matchAll(/(\w+)\(\s*\[?\s*(["'`])gh\2/g)].some(([, name = ""]) => !COMPARES.test(name));
  if (first || /\/bin\/gh\b|["'`]-\w*c["'`],\s*["'`](?:[^\n]*[\s;&|(])?gh |\$`(?:[^`]*[\s;&|(])?gh /.test(text)) found.add("gh");

  if (/\bHOME["']?\]?\s*[:=]\s*(?:HOME|userInfo\(\)\.homedir)\b/.test(text) || /\{(?:[^{}[\]()]*,)?\s*HOME\s*[,}]/.test(text.replace(/^import .*$/gm, ""))) found.add("home");
  return found;
}
const faults = (files: ReadonlyMap<string, string>): readonly string[] =>
  [...files].flatMap(([path, text]) => [...does(path, text)].filter((kind) => !MAY.some(([place, kinds]) => path.startsWith(place) && kinds.includes(kind))).map((kind) => `${path}: ${WHY[kind]}`));

/**
 * Every file of the tests of a tree, by its path. The old tests, which are shell, are left out: their
 * runner, tests/run.sh, keeps them from a host in the same ways, and they leave with the shell.
 */
function testFiles(root: string): ReadonlyMap<string, string> {
  const paths = readdirSync(join(root, "tests"), { recursive: true, encoding: "utf8" }).map((name) => `tests/${name}`).sort();
  return new Map(paths.filter((path) => !path.endsWith(".sh") && statSync(join(root, path)).isFile()).map((path) => [path, readFileSync(join(root, path), "utf8")]));
}

const fresh = (): string => realpathSync(mkdtempSync(join(tmpdir(), "no-host-")));

describe("NO-HOST", () => {
  test("no test file and no fixture names a host, a remote or a gh but the ones made for tests", () => {
    const files = testFiles(ROOT);
    for (const one of ["tests/sandbox.test.ts", "tests/support/host.ts", "tests/fixtures/installed-plugins-dup.json"]) expect([...files.keys()]).toContain(one);
    expect(faults(files)).toEqual([]);
    // What is let pass for a file that stands is something it does: a leave nobody uses is taken out.
    for (const [place, kinds] of MAY) {
      const there = [...files].filter(([path]) => path.startsWith(place)).map(([path, text]) => does(path, text));
      if (there.length > 0) expect({ place, kinds: kinds.filter((kind) => there.some((done) => done.has(kind))) }).toEqual({ place, kinds: [...kinds] });
    }
  });

  const planted: readonly (readonly [string, string, string, Kind])[] = [
    ["an address in a test file", "tests/a.test.ts", 'git(clone, "push", "https://codehost.example/a/b");\n', "host"],
    ["an address for ssh", "tests/a.test.ts", 'const to = "ssh://git@codehost.example:22/a";\n', "host"],
    ["an address as scp writes it", "tests/a/b.test.ts", 'const to = "git@codehost.example:a/b.git";\n', "host"],
    ["an address by its number", "tests/a.test.ts", 'const to = "git@10.0.0.7:a/b.git";\n', "host"],
    ["an address of another form", "tests/a.test.ts", 'const to = "git+ssh://codehost.example/a";\n', "host"],
    ["an address whose host is made while running", "tests/a.test.ts", "const to = `https://${host}/a`;\n", "host"],
    ["an address that only begins as the one that passes", "tests/a.test.ts", 'const to = "https://host.invalid.example/a";\n', "host"],
    ["an address behind a name that passes", "tests/a.test.ts", 'const to = "https://host.invalid@codehost.example/a";\n', "host"],
    ["an address in a fixture", "tests/fixtures/config", '[remote "origin"]\n\turl = https://codehost.example/a.git\n', "host"],
    ["an address in a page", "tests/walk/a.md", "push it to https://codehost.example/a\n", "host"],
    ["an address in a fixture of no known kind", "tests/fixtures/deep/er/answer", "see https://codehost.example/a\n", "host"],
    ["a remote in a folder", "tests/a.test.ts", 'git(clone, "remote", "add", "origin", join(ROOT, ".."));\n', "remote"],
    ["a remote set anew", "tests/a.test.ts", 'git(clone, "remote", "set-url", "origin", "/srv/a.git");\n', "remote"],
    ["a remote by its setting", "tests/a.test.ts", 'git(clone, "config", "remote.origin.url", "/srv/a.git");\n', "remote"],
    ["a remote by its push address", "tests/a.test.ts", 'git(clone, "config", "remote.origin.pushurl", "/srv/a.git");\n', "remote"],
    ["a remote behind another name", "tests/a.test.ts", 'git(clone, "config", "url./srv/.insteadOf", "a:");\n', "remote"],
    ["a remote in a line for a shell", "tests/a.test.ts", 'sh("git -C a remote add origin /srv/a.git");\n', "remote"],
    ["a remote in a fixture", "tests/fixtures/config", '[remote "origin"]\n\turl = /srv/a.git\n', "remote"],
    ["a clone of a folder", "tests/a.test.ts", 'git(place, "clone", "-q", ROOT, "here");\n', "remote"],
    ["a clone in a line for a shell", "tests/a.test.ts", 'sh("git -C a clone -q /srv/a.git");\n', "remote"],
    ["the real gh by its name", "tests/a.test.ts", 'spawnSync("gh", ["pr", "list"]);\n', "gh"],
    ["the real gh by a call whose name only holds that of one that starts nothing", "tests/a.test.ts", 'start_childEnvironment("gh", ["pr", "list"]);\n', "gh"],
    ["the real gh in a list", "tests/a.test.ts", 'Bun.spawn(["gh", "pr", "list"]);\n', "gh"],
    ["the real gh, looked for", "tests/a.test.ts", 'const gh = Bun.which("gh");\n', "gh"],
    ["the real gh by its path", "tests/a.test.ts", 'const gh = "/opt/homebrew/bin/gh";\n', "gh"],
    ["the real gh in a line for a shell", "tests/a.test.ts", 'spawnSync("/bin/sh", ["-c", "cd a && gh pr list"]);\n', "gh"],
    ["the real gh by Bun's shell", "tests/a.test.ts", "await Bun.$`gh pr list`;\n", "gh"],
    ["the account's home given to a program", "tests/a.test.ts", "start({ HOME: userInfo().homedir });\n", "home"],
    ["the account's home by the tool's name for it", "tests/a.test.ts", "start({ PATH, HOME });\n", "home"],
    ["another section of the slice with the account's home", "tests/slice/shell.test.ts", "start({ HOME: HOME });\n", "home"],
    ["the real session with a host", "tests/slice/tool.test.ts", 'const to = "https://codehost.example/a";\n', "host"],
  ];
  for (const [name, path, text, kind] of planted) {
    test(`it finds ${name}`, () => {
      const root = fresh();
      mkdirSync(dirname(join(root, path)), { recursive: true });
      writeFileSync(join(root, path), text);
      expect(faults(testFiles(root))).toContain(`${path}: ${WHY[kind]}`);
    });
  }

  test("it lets pass what a test may do", () => {
    const passes = [
      'import { HOME } from "../tools/ts/sandbox.ts";\nconst homes = [userInfo().homedir, HOME];\nstart({ HOME: home });\n',
      'expect(childEnvironment("gh", { PATH: "/bin" })).toEqual({ PATH: "/bin" });\n',
      'rule("gh pr merge 3 --merge");\nexpect(programs).toContain("gh");\nconst stand = ghStandIn([{ to: ["pr", "view"], out: "https://host.invalid/a/b/pull/3\\n" }]);\nspawnSync(stand.program, ["pr", "view"]);\n',
      'git(place, "clone", "-q", host.bare, "here");\ngit(here, "remote", "add", "second", bare);\nrule("git remote add origin https://host.invalid/a");\n',
      'const mail = "test@example.invalid";\nconst server = "http://localhost:3000/a";\nconst to = "git@host.invalid:a/b.git";\nconst here = "file:///a";\nconst stamp = "3ed8c0d2@2026-12-11T19:23:36Z";\n',
    ];
    expect(faults(new Map(passes.map((text, i) => [`tests/${i}.test.ts`, text])))).toEqual([]);
    expect(faults(new Map([["tests/a.md", "git clone it, then `git remote add`, and ask W/bin/gh\n"]]))).toEqual([]);
    expect(faults(new Map([["tests/slice/tool.test.ts", "start({ HOME: HOME });\n"]]))).toEqual([]);
  });
});

describe("HOST", () => {
  test("the code host is a bare repository under the run's folder, and the clone has no other remote", () => {
    const { bare, clone } = codeHost();
    expect(bare.startsWith(`${process.env["BIONIC_FENCE_RUN"] ?? "none"}/`)).toBe(true);
    expect(git(bare, "rev-parse", "--is-bare-repository")).toBe("true");
    expect(git(clone, "config", "--get-regexp", "^(remote\\..*url|url\\.)")).toBe(`remote.origin.url ${bare}`);
    expect(git(bare, "remote")).toBe("");

    git(clone, "commit", "-q", "--allow-empty", "-m", "a second commit");
    expect(git(bare, "rev-parse", "main")).toBe(git(clone, "rev-parse", "HEAD~1"));
    git(clone, "push", "-q", "origin", "main");
    expect(git(bare, "rev-parse", "main")).toBe(git(clone, "rev-parse", "HEAD"));
  });

  test("two hosts share nothing, and a command that fails ends the test with git's words", () => {
    const [one, two] = [codeHost(), codeHost()];
    git(one.clone, "push", "-q", "origin", "main:refs/heads/more");
    expect([git(one.bare, "branch", "--list", "more"), git(two.bare, "branch", "--list", "more")]).toEqual(["more", ""]);
    expect(() => git(one.clone, "push", "-q", "elsewhere", "main")).toThrow("'elsewhere' does not appear to be a git repository");
  });
});

describe("GH", () => {
  const ask = (program: string, folder: string, ...words: readonly string[]): { readonly rc: number | null; readonly out: string; readonly err: string } => {
    const ran = spawnSync(program, words, { cwd: folder, encoding: "utf8" });
    return { rc: ran.status, out: ran.stdout, err: ran.stderr };
  };

  test("the stand-in gives the first answer that fits, and keeps what it was asked and where", () => {
    const { program, asked } = ghStandIn([
      { to: ["pr", "view", "3"], out: '{"state":"MERGED"}\n' },
      { to: ["pr", "view"], err: "no pull requests found\n", code: 1 },
      { to: ["pr", "create"], out: "https://host.invalid/a/b/pull/4\n" },
    ]);
    const folder = fresh();
    expect(asked()).toEqual([]);
    const body = "two lines\nof 'text' and \"more\", --help é";
    expect(ask(program, folder, "pr", "view", "3", "--json", "state")).toEqual({ rc: 0, out: '{"state":"MERGED"}\n', err: "" });
    expect(ask(program, folder, "pr", "view", "5")).toEqual({ rc: 1, out: "", err: "no pull requests found\n" });
    expect(ask(program, "/", "pr", "create", "--body", body, "")).toEqual({ rc: 0, out: "https://host.invalid/a/b/pull/4\n", err: "" });
    expect(ask(program, folder, "release", "create")).toEqual({ rc: UNANSWERED, out: "", err: "gh stand-in: no answer for: release create\n" });
    expect(asked()).toEqual([
      { folder, words: ["pr", "view", "3", "--json", "state"] },
      { folder, words: ["pr", "view", "5"] },
      { folder: "/", words: ["pr", "create", "--body", body, ""] },
      { folder, words: ["release", "create"] },
    ]);
  });

  test("started inside a repository it runs the file-system monitor the repository names, and outside one it does not", () => {
    const { clone } = codeHost();
    const outside = fresh();
    const witness = join(outside, "witness");
    const monitor = join(outside, "monitor");
    writeFileSync(monitor, `#!/bin/sh\n: > '${witness}'\nexit 1\n`, { mode: 0o755 });
    git(clone, "config", "core.fsmonitor", monitor);
    const { program, asked } = ghStandIn([{ to: ["pr", "list"] }]);
    const empty = fresh();

    expect(ask(program, empty, "pr", "list").rc).toBe(0);
    expect({ ran: existsSync(witness), folder: asked().at(-1)?.folder }).toEqual({ ran: false, folder: empty });
    expect(ask(program, clone, "pr", "list").rc).toBe(0);
    expect({ ran: existsSync(witness), folder: asked().at(-1)?.folder }).toEqual({ ran: true, folder: clone });
  });

  test("where it finds no git it gives no answer, for it would show nothing of what git runs", () => {
    const { program } = ghStandIn([{ to: ["pr", "list"] }]);
    const ran = spawnSync(program, ["pr", "list"], { cwd: fresh(), env: { PATH: fresh() }, encoding: "utf8" });
    expect({ rc: ran.status, err: ran.stderr }).toEqual({ rc: UNANSWERED, err: "gh stand-in: no git to run for: pr list\n" });
  });
});

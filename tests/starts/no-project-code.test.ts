// The core starts no code an agent can write, reaches the code host as the account the project names and as no other, leaves no program
// running when a call has ended, and signals only what it started.
import "../preload.ts";
import { afterEach, describe, expect, test } from "bun:test";
import { spawn, spawnSync } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, renameSync, statSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { type FixedName, fixedName, type OwnedPath, type ProcessIdentity } from "../../payload/ts/core/ids.ts";
import { failed, type Result, succeeded } from "../../payload/ts/core/result.ts";
import { secondsOf, timestampAt } from "../../payload/ts/core/time.ts";
import { askHost, CODE_HOST, COMMANDS, type Gh, type GhCommand, type NotAnswered, type PullRequestState, type Repository, repositoryAt, tokenForPush } from "../../payload/ts/system/gh.ts";
import { homeStore } from "../../payload/ts/system/owned.ts";
import { isRunning, ownIds, type Processes, readProcesses } from "../../payload/ts/system/processes.ts";
import { deadlineIn, sendSignal } from "../../payload/ts/system/signals.ts";
import { start } from "../../payload/ts/system/start.ts";
import { sources } from "../shape/sources.ts";
import { type Answer, ghStandIn } from "../support/gh-stand-in.ts";
import { codeHost, git } from "../support/host.ts";

const fresh = (): string => realpathSync(mkdtempSync(join(tmpdir(), "starts-")));
/** A place of the home store, in a folder that holds a file of Claude Code's own. */
function inStore(claudeHome: string, ...names: readonly FixedName[]): OwnedPath {
  writeFileSync(join(claudeHome, ".claude.json"), "{}");
  const owner = homeStore(claudeHome);
  if (!owner.ok) throw new Error(`no store: ${owner.error.why}`);
  return { owner: owner.value, names };
}
const soon = (): ReturnType<typeof deadlineIn> => deadlineIn(20_000);
function at(seconds: number): ProcessIdentity["startedAt"] {
  const made = timestampAt(seconds);
  if (!made.ok) throw new Error("no such moment");
  return made.value;
}
function script(text: string): string {
  const path = join(fresh(), "program");
  writeFileSync(path, `#!/bin/sh\n${text}\n`, { mode: 0o755 });
  return path;
}

const REPOSITORY: Repository = { host: "host.invalid", owner: "an-owner", name: "a.project" };
const HEAD = "3ed8c0d2aa07f1b16d0a8a2f0e5f6a4d1c2b3a49";
const MERGED: PullRequestState = { state: "merged", draft: false, head: HEAD, mergeCommit: HEAD };
const url = "https://host.invalid/an-owner/a.project/pull/12";

interface Sample {
  readonly command: GhCommand<unknown>;
  /** What must be among its arguments beside the repository. */
  readonly names: readonly string[];
  readonly prints: string;
  readonly gives: unknown;
  /** What gh might print that is no answer. */
  readonly nonsense: readonly string[];
}
/** One of each command of the list. */
const SAMPLES: Readonly<Record<keyof typeof COMMANDS, Sample>> = {
  findPullRequest: {
    command: COMMANDS.findPullRequest(REPOSITORY, { head: "wave/3", base: "main" }),
    names: ["--head", "wave/3", "--base", "main"],
    prints: JSON.stringify([{ url }]),
    gives: { number: 12, url },
    nonsense: ["", "{}", "[{}]", '[{"url":"12"}]'],
  },
  openPullRequest: {
    command: COMMANDS.openPullRequest(REPOSITORY, { head: "wave/3", base: "main", title: "A title", body: "--a\nbody", draft: true }),
    names: ["--head", "wave/3", "--base", "main", "--title", "A title", "--body", "--a\nbody", "--draft"],
    prints: `Warning: 1 uncommitted change\n${url}\n`,
    gives: { number: 12, url },
    nonsense: ["", "opened\n", "https://host.invalid/an-owner\n"],
  },
  readPullRequest: {
    command: COMMANDS.readPullRequest(REPOSITORY, { number: 12 }),
    names: ["12"],
    prints: JSON.stringify({ state: "MERGED", isDraft: false, headRefOid: HEAD, mergeCommit: { oid: HEAD } }),
    gives: MERGED,
    nonsense: [
      "", "[]",
      JSON.stringify({ state: "ODD", isDraft: false, headRefOid: HEAD, mergeCommit: null }),
      JSON.stringify({ state: "OPEN", isDraft: false, headRefOid: HEAD, mergeCommit: {} }),
      JSON.stringify({ state: "OPEN", headRefOid: HEAD, mergeCommit: null }),
      JSON.stringify({ state: "OPEN", isDraft: false, mergeCommit: null }),
    ],
  },
};
const samples = Object.values(SAMPLES);
const answers: readonly Answer[] = samples.map(({ command, prints }) => ({ to: command.words.slice(0, 2), out: prints }));

describe("NO-PROJECT-CODE", () => {
  /** Each call of the one function that does not name its program in the form of the closed list, where gh is what the adapter handed in. */
  function faults(files: ReadonlyMap<string, string>): readonly string[] {
    const found: string[] = [];
    for (const [path, whole] of files) {
      const text = whole.split("\n").filter((line) => !/^\s*(\/\/|\/\*|\*)/.test(line)).join("\n");
      const imports = [...text.matchAll(/^import (?!type )([^;]*?) from "[^"]*\/start\.ts";$/gm)];
      if (imports.length === 0) continue;
      if (!path.startsWith("payload/ts/system/")) found.push(`${path}: starts a process from outside the system folder`);
      for (const [, names = ""] of imports) if (!/[{,]\s*start\s*[},]/.test(names)) found.push(`${path}: takes the one function under another name`);
      const rest = imports.reduce((left, [line]) => left.replace(line, ""), text);
      for (const [, program] of rest.matchAll(/\bstart\b(\((?:"git"|"ps"|\{ gh: gh\.program, tokens \}), )?/g)) {
        if (program === undefined) found.push(`${path}: hands the one function a program that is not of the list`);
      }
    }
    return found;
  }

  test("every call of the one function names a program of the list, and gh's is the one that was handed in", () => {
    const files = sources("payload/ts");
    expect(faults(files)).toEqual([]);
    const called = [...files].filter(([path, text]) => path !== "payload/ts/system/start.ts" && /\bawait start\(/.test(text)).map(([path]) => path);
    for (const path of ["payload/ts/system/gh.ts", "payload/ts/system/processes.ts"]) expect(called).toContain(path);

    const IMPORT = 'import { start } from "./start.ts";\n';
    const planted: readonly (readonly [string, string, string])[] = [
      ["payload/ts/system/a.ts", `${IMPORT}await start("grep", ["a"], how);\n`, "a program that is not of the list"],
      ["payload/ts/system/a.ts", `${IMPORT}await start(config.testCommand, [], how);\n`, "a program that is not of the list"],
      ["payload/ts/system/a.ts", `${IMPORT}await start({ gh: config.gh, tokens }, [], how);\n`, "a program that is not of the list"],
      ["payload/ts/system/a.ts", `${IMPORT}await start("git", [], how);\nconst also = start;\n`, "a program that is not of the list"],
      ["payload/ts/system/a.ts", 'import { start as begin } from "./start.ts";\nawait begin(input.command, [], how);\n', "under another name"],
      ["payload/ts/system/a.ts", 'import * as all from "./start.ts";\nawait all.start("git", [], how);\n', "under another name"],
      ["payload/ts/operations/a.ts", 'import { start } from "../system/start.ts";\nawait start("git", [], how);\n', "from outside the system folder"],
    ];
    for (const [path, text, why] of planted) expect(faults(new Map([[path, text]])).join("\n")).toContain(why);
    expect(faults(new Map([["payload/ts/system/a.ts", 'import { type Deadline, start } from "./start.ts";\nawait start("git", ["status"], how);\n']]))).toEqual([]);
  });

  test("every gh command starts in a folder outside any repository, names the repository and the branch or the number, and runs nothing the repository names", async () => {
    const { clone } = codeHost();
    const witnesses = fresh();
    const program = (name: string, rest: string): string => script(`: > '${witnesses}/${name}'\n${rest}`);
    writeFileSync(join(clone, "a.txt"), "a\n");
    git(clone, "add", "a.txt");
    writeFileSync(join(clone, ".gitattributes"), "*.txt filter=planted\n");
    writeFileSync(join(clone, "a.txt"), "b\n");
    git(clone, "config", "filter.planted.clean", program("setting", "cat"));
    git(clone, "config", "core.fsmonitor", program("monitor", "exit 1"));
    writeFileSync(join(clone, ".git/hooks/post-index-change"), `#!/bin/sh\n: > '${witnesses}/hook'\n`, { mode: 0o755 });

    const stand = ghStandIn(answers);
    const home = fresh();
    const gh: Gh = { program: stand.program, folder: inStore(home, fixedName("host")), account: null };
    const stood = process.cwd();
    process.chdir(clone);
    try {
      for (const { command, names, gives } of samples) {
        expect(await askHost(gh, command, soon())).toEqual(succeeded(gives));
        const asked = stand.asked().at(-1);
        expect(asked?.folder).toBe(join(home, "bionic-3/host"));
        expect(asked?.words.join("\0")).toContain(names.join("\0"));
        expect(asked?.words.slice(-2)).toEqual(["--repo", "host.invalid/an-owner/a.project"]);
      }
    } finally {
      process.chdir(stood);
    }
    expect(stand.asked().length).toBe(samples.length);
    expect(readdirSync(witnesses)).toEqual([]);
    for (const made of ["bionic-3", "bionic-3/host"]) expect(statSync(join(home, made)).mode & 0o777).toBe(0o700);

    // Started where the shell starts it, all three run.
    spawnSync(stand.program, ["pr", "list"], { cwd: clone });
    expect(readdirSync(witnesses).sort()).toEqual(["hook", "monitor", "setting"]);
  });

  /** Each plants a git directory for the store of `folder`, and gives the folder that holds it. */
  const planted: readonly (readonly [string, (folder: string) => string])[] = [
    ["above it", (folder) => { git("/", "init", "-q", folder); return folder; }],
    ["in it", (folder) => { mkdirSync(join(folder, "bionic-3/deep/host/.git"), { recursive: true }); return join(folder, "bionic-3/deep/host"); }],
    ["above it, as the file a worktree has", (folder) => { mkdirSync(join(folder, "bionic-3/deep"), { recursive: true }); writeFileSync(join(folder, "bionic-3/deep/.git"), "gitdir: /elsewhere\n"); return join(folder, "bionic-3/deep"); }],
    ["above it, as a repository with no worktree", (folder) => { git("/", "init", "-q", "--bare", folder); return folder; }],
  ];
  for (const [where, plant] of planted) {
    test(`with a git directory planted ${where}, gh is not started and the refusal names the folder`, async () => {
      const stand = ghStandIn(answers);
      const folder = fresh();
      const holds = plant(folder);
      // Claude's folder is often reached by a link, and a repository where that leads is found too.
      const link = join(fresh(), "claude");
      symlinkSync(folder, link);
      const gh: Gh = { program: stand.program, folder: inStore(link, fixedName("deep"), fixedName("host")), account: null };
      for (const { command } of samples) expect(await askHost(gh, command, soon())).toEqual(failed({ why: "in-a-repository", folder: holds }));
      const hosted = COMMANDS.readPullRequest({ ...REPOSITORY, host: CODE_HOST }, { number: 1 });
      expect(await askHost({ ...gh, account: "an-account" }, hosted, soon())).toEqual(failed({ why: "in-a-repository", folder: holds }));
      expect(stand.asked()).toEqual([]);
    });
  }

  test("where the folder cannot be made gh is not started", async () => {
    const stand = ghStandIn(answers);
    const folder = inStore(fresh(), fixedName("host"));
    mkdirSync(folder.owner.path);
    writeFileSync(join(folder.owner.path, "host"), "");
    expect(await askHost({ program: stand.program, folder, account: null }, SAMPLES.readPullRequest.command, soon())).toEqual(failed({ why: "folder-unread", folder: join(folder.owner.path, "host"), code: "EEXIST" }));
    expect(stand.asked()).toEqual([]);
  });

  test("the folder is proved to be bionic's at each start, so behind a link, or once its proof is gone, nothing is made and gh is not started", async () => {
    const stand = ghStandIn(answers);
    const ask = (folder: OwnedPath): Promise<Result<unknown, NotAnswered>> => askHost({ program: stand.program, folder, account: null }, SAMPLES.readPullRequest.command, soon());
    const [home, far] = [fresh(), fresh()];
    const folder = inStore(home, fixedName("deep"), fixedName("host"));
    expect(await ask(folder)).toEqual(succeeded(MERGED));
    renameSync(join(home, "bionic-3/deep"), join(home, "aside"));
    symlinkSync(far, join(home, "bionic-3/deep"));
    expect(await ask(folder)).toEqual(failed({ why: "folder-unread", folder: join(home, "bionic-3/deep"), code: "link" }));
    expect(readdirSync(far)).toEqual([]);

    const other = fresh();
    const lost = inStore(other, fixedName("host"));
    renameSync(join(other, ".claude.json"), join(other, "settings.json"));
    expect(await ask(lost)).toEqual(failed({ why: "folder-unread", folder: join(other, "bionic-3"), code: "no-proof" }));
    expect(readdirSync(other)).toEqual(["settings.json"]);
    expect(stand.asked().length).toBe(1);
  });

  test("an answer is read as a value, no open pull request is an answer, and neither gh's refusal nor what it does not usually print is one", async () => {
    const ask = ({ command }: Sample, out: string, code = 0): Promise<Result<unknown, NotAnswered>> =>
      askHost({ program: ghStandIn([{ to: [], out, err: "HTTP 401: Bad credentials\n", code }]).program, folder: inStore(fresh()), account: null }, command, soon());
    for (const sample of samples) {
      for (const out of sample.nonsense) expect(await ask(sample, out)).toEqual(failed({ why: "not-understood", said: out }));
      expect(await ask(sample, sample.prints, 4)).toEqual(failed({ why: "refused", code: 4, said: "HTTP 401: Bad credentials" }));
    }
    expect(await ask(SAMPLES.findPullRequest, "[]")).toEqual(succeeded(null));
    expect(await ask(SAMPLES.readPullRequest, JSON.stringify({ state: "OPEN", isDraft: true, headRefOid: HEAD, mergeCommit: null }))).toEqual(succeeded({ state: "open", draft: true, head: HEAD, mergeCommit: null }));
  });

  test("the address of a remote gives its repository in each form, and a folder gives none", () => {
    for (const address of [
      "https://host.invalid/an-owner/a.project.git", "https://Host.invalid/an-owner/a.project", "https://name:word@host.invalid/an-owner/a.project/",
      "https://host.invalid:8443/an-owner/a.project.git", "ssh://git@host.invalid/an-owner/a.project.git", "ssh://git@host.invalid:22/an-owner/a.project.git",
      "git@host.invalid:an-owner/a.project.git", "host.invalid:/an-owner/a.project",
    ]) expect({ address, repository: repositoryAt(address) }).toEqual({ address, repository: REPOSITORY });
    for (const address of [
      "", "/srv/a/b.git", "../a/b.git", "file:///srv/a/b.git", "https://host.invalid/a", "https://host.invalid/a/b/c", "https://host.invalid/a b/c", "https://host.invalid/a/b\n",
    ]) expect({ address, repository: repositoryAt(address) }).toEqual({ address, repository: null });
  });
});

describe("ACCOUNT", () => {
  const TOKENS = { GH_TOKEN: "one-of-the-environment", GITHUB_TOKEN: "another-of-the-environment" };
  const clear = (): void => { for (const name of Object.keys(TOKENS)) delete process.env[name]; };
  afterEach(clear);
  const command = COMMANDS.readPullRequest({ ...REPOSITORY, host: CODE_HOST }, { number: 12 });
  const { prints } = SAMPLES.readPullRequest;
  // The address of the code host is put together here, because no test file may hold one written out. No program is handed it.
  const address = (scheme: string, place: string): string => `${scheme}:${"/".repeat(2)}${place}/an-owner/a.project.git`;

  /** A stand-in behind a program that keeps which tokens it was started with. */
  function seen(...given: readonly Answer[]): { readonly gh: Gh; readonly starts: () => readonly string[]; readonly words: () => readonly (readonly string[])[] } {
    Object.assign(process.env, TOKENS);
    const stand = ghStandIn([...given, { to: ["pr", "view"], out: prints }]);
    const kept = join(fresh(), "kept");
    const program = script(`echo "$2 \${GH_TOKEN-none} \${GITHUB_TOKEN-none}" >> '${kept}'\nexec '${stand.program}' "$@"`);
    return {
      gh: { program, folder: inStore(fresh()), account: "an-account" },
      starts: () => (existsSync(kept) ? readFileSync(kept, "utf8").trimEnd().split("\n") : []),
      words: () => stand.asked().map(({ words }) => words),
    };
  }

  test("with an account named, gh is asked for its token with neither token of the environment, and the command gets that one alone", async () => {
    const { gh, starts, words } = seen({ to: ["auth", "token"], out: "the-accounts\n" });
    expect(await askHost(gh, command, soon())).toEqual(succeeded(MERGED));
    expect(starts()).toEqual(["token none none", "view the-accounts none"]);
    expect(words()[0]).toEqual(["auth", "token", "--hostname", CODE_HOST, "--user", "an-account"]);
    expect(words().flat()).not.toContain("the-accounts");
  });

  test("with none named, gh starts with what the environment holds and is asked for no token", async () => {
    const { gh, starts } = seen();
    expect(await askHost({ ...gh, account: null }, command, soon())).toEqual(succeeded(MERGED));
    clear();
    expect(await askHost({ ...gh, account: null }, command, soon())).toEqual(succeeded(MERGED));
    expect(starts()).toEqual(["view one-of-the-environment another-of-the-environment", "view none none"]);
  });

  test("where the account has no token the command is not started, and the refusal holds gh's own reason", async () => {
    const without = seen({ to: ["auth", "token"], err: "no oauth token found for an-account\n", code: 1 });
    expect(await askHost(without.gh, command, soon())).toEqual(failed({ why: "no-token", account: "an-account", said: "no oauth token found for an-account" }));
    expect(without.starts()).toEqual(["token none none"]);
    const empty = seen({ to: ["auth", "token"], out: "\n" });
    expect(await askHost(empty.gh, command, soon())).toEqual(failed({ why: "no-token", account: "an-account", said: "" }));
    expect(empty.starts()).toEqual(["token none none"]);
    expect(await askHost({ ...empty.gh, program: join(fresh(), "none") }, command, soon())).toEqual(failed({ why: "no-program" }));
  });

  test("the account's token is for one host, so a command for a repository of another is not started", async () => {
    const { gh, starts } = seen({ to: ["auth", "token"], out: "the-accounts\n" });
    expect(await askHost(gh, SAMPLES.readPullRequest.command, soon())).toEqual(failed({ why: "not-the-accounts-host", account: "an-account", host: "host.invalid" }));
    expect(starts()).toEqual([]);
  });

  test("a push gets the account's token for an https address of the host, none where no account is named, and a refusal for any other address", async () => {
    const { gh, starts } = seen({ to: ["auth", "token"], out: "the-accounts\n" });
    for (const place of [CODE_HOST, `name@${CODE_HOST}`]) expect(await tokenForPush(gh, address("https", place), soon())).toEqual(succeeded({ raw: "the-accounts" }));
    expect(starts()).toEqual(["token none none", "token none none"]);
    const refused: readonly (readonly [string, string])[] = [
      [address("http", CODE_HOST), CODE_HOST], [address("ssh", `git@${CODE_HOST}`), CODE_HOST], [`git@${CODE_HOST}:an-owner/a.project.git`, CODE_HOST],
      [address("https", "host.invalid"), "host.invalid"], [address("https", `${CODE_HOST}.invalid`), `${CODE_HOST}.invalid`],
      [`https://host.invalid/a@${CODE_HOST}/b`, ""], ["/srv/a.git", ""], ["", ""],
    ];
    for (const [other, host] of refused) expect({ other, said: await tokenForPush(gh, other, soon()) }).toEqual({ other, said: failed({ why: "not-the-accounts-host", account: "an-account", host }) });
    expect(await tokenForPush({ ...gh, account: null }, "/srv/a.git", soon())).toEqual(succeeded(null));
    expect(starts().length).toBe(2);
  });
});

describe("DEADLINE", () => {
  const run = (text: string, ms: number, folder = fresh()): ReturnType<typeof start> => start({ gh: script(text), tokens: "environment" }, [], { folder, deadline: deadlineIn(ms) });
  const isThere = (folder: string): boolean => {
    try {
      return process.kill(Number(readFileSync(join(folder, "pid"), "utf8")), 0);
    } catch {
      return false;
    }
  };

  const waits = "while :; do sleep 0.05; done";

  test("a program still running at the deadline is asked to end, so that it can tidy up, and one that does not is made to", async () => {
    const [asked, deaf] = [fresh(), fresh()];
    const ending = run(`trap 'echo done > tidy; exit 0' TERM; echo $$ > pid; ${waits}`, 1500, asked);
    while (!existsSync(join(asked, "pid"))) await Bun.sleep(20);
    expect(isThere(asked)).toBe(true);
    expect(await ending).toEqual(failed({ why: "deadline", ended: true }));
    expect({ tidy: readFileSync(join(asked, "tidy"), "utf8"), there: isThere(asked) }).toEqual({ tidy: "done\n", there: false });
    expect(await run(`trap '' TERM; echo $$ > pid; ${waits}`, 1500, deaf)).toEqual(failed({ why: "deadline", ended: true }));
    expect({ wrote: existsSync(join(deaf, "pid")), there: isThere(deaf) }).toEqual({ wrote: true, there: false });
  });

  test("a deadline that comes before the program's identity was read ends it too", async () => {
    expect(await run(waits, 100)).toEqual(failed({ why: "deadline", ended: true }));
  });

  test("a program that has ended but left another with its output is waited for no longer than the deadline", async () => {
    const begun = performance.now();
    expect(await run("sleep 8 & exit 0", 300)).toEqual(failed({ why: "deadline", ended: true }));
    expect(performance.now() - begun).toBeLessThan(5000);
  });

  test("after the deadline nothing is started, and one not yet passed changes nothing", async () => {
    const folder = fresh();
    const past = deadlineIn(1);
    await past.passed;
    expect(past.isPast()).toBe(true);
    expect(await start({ gh: script("echo a > ran"), tokens: "environment" }, [], { folder, deadline: past })).toEqual(failed({ why: "deadline", ended: true }));
    expect(existsSync(join(folder, "ran"))).toBe(false);
    // One that is not there tells whether a start was tried at all.
    expect(await start({ gh: join(folder, "none"), tokens: "environment" }, [], { folder, deadline: past })).toEqual(failed({ why: "deadline", ended: true }));
    const ran = await run("echo a > ran", 20_000, folder);
    expect({ code: ran.ok && ran.value.code, ran: existsSync(join(folder, "ran")) }).toEqual({ code: 0, ran: true });
  });
});

describe("SIGNALS", () => {
  const listed = (pid: number, seconds: number): Processes => new Map([[pid, { who: { pid, startedAt: at(seconds) }, program: "a" }]]);

  test("a signal goes once to the process that was kept, and to no group, no other process and none that could not be asked about", async () => {
    const sent: (readonly [number, string])[] = [];
    const send = (pid: number, signal: string): void => { sent.push([pid, signal]); };
    for (const pid of [0, 1, -1, -4321, 1.5, Number.NaN, Infinity]) {
      expect(await sendSignal({ pid, startedAt: at(100) }, "SIGTERM", async () => succeeded(listed(pid, 100)), send)).toEqual(failed({ why: "no-one-process" }));
    }
    const kept = { pid: 4321, startedAt: at(100) };
    expect(await sendSignal(kept, "SIGTERM", async () => succeeded(listed(4321, 101)), send)).toEqual(failed({ why: "another" }));
    expect(await sendSignal(kept, "SIGTERM", async () => succeeded(new Map()), send)).toEqual(failed({ why: "another" }));
    expect(await sendSignal(kept, "SIGTERM", async () => failed({ why: "unread", said: "" }), send)).toEqual(failed({ why: "unread" }));
    expect(sent).toEqual([]);
    expect(await sendSignal(kept, "SIGKILL", async (pid) => succeeded(listed(pid, 100)), send)).toEqual(succeeded(null));
    expect(sent).toEqual([[4321, "SIGKILL"]]);
    const refusing = (code: string) => (): void => { throw Object.assign(new Error(code), { code }); };
    expect(await sendSignal(kept, "SIGTERM", async () => succeeded(listed(4321, 100)), refusing("ESRCH"))).toEqual(failed({ why: "another" }));
    expect(await sendSignal(kept, "SIGTERM", async () => succeeded(listed(4321, 100)), refusing("EPERM"))).toEqual(failed({ why: "refused" }));
  });

  test("one file sends a signal, in one place, and no other names the function that does", () => {
    const SENDER = "payload/ts/system/signals.ts";
    const faults = (files: ReadonlyMap<string, string>): readonly string[] =>
      [...files].filter(([path, text]) => path !== SENDER && /\bsendSignal\b|\bkill\b\s*[(;,}\]]/.test(text)).map(([path]) => path);
    const files = sources("payload/ts");
    expect([...(files.get(SENDER) ?? "").matchAll(/\bkill\b\s*[(;,}\]]/g)].length).toBe(1);
    expect(faults(files)).toEqual([]);
    for (const text of ["process.kill(holder.pid);\n", "child.kill();\n", "const { kill } = process;\n", 'import { sendSignal } from "../system/signals.ts";\n']) {
      expect(faults(new Map([["payload/ts/operations/a.ts", text]]))).toEqual(["payload/ts/operations/a.ts"]);
    }
  });
});

describe("PROCESSES", () => {
  test("a process is known by its id and the moment it started, and one that has ended is not running", async () => {
    const { core, host } = ownIds();
    expect([core, host]).toEqual([process.pid, process.ppid]);
    const child = spawn("/bin/sleep", ["30"]);
    const pid = child.pid ?? 0;
    const before = await readProcesses([core, pid], soon());
    const [own, other] = before.ok ? [before.value.get(core), before.value.get(pid)] : [];
    if (!before.ok || own === undefined || other === undefined) throw new Error("the list does not hold both");
    expect(Math.abs(secondsOf(own.who.startedAt) - performance.timeOrigin / 1000)).toBeLessThan(5);
    expect(other.program).toEndWith("sleep");
    expect([isRunning(own.who, before.value), isRunning(other.who, before.value), isRunning({ pid, startedAt: at(100) }, before.value)]).toEqual([true, true, false]);
    child.kill();
    await new Promise((resolve) => child.on("close", resolve));
    const after = await readProcesses([core, pid], soon());
    expect(after.ok && [isRunning(own.who, after.value), isRunning(other.who, after.value)]).toEqual([true, false]);
  });

  test("one whose end its parent has not taken note of is not running", async () => {
    const parent = spawn("/bin/sh", ["-c", "(exit 0) & echo $!; exec /bin/sleep 30"]);
    const pid = Number(await new Promise<string>((resolve) => parent.stdout.on("data", (bytes: Buffer) => { resolve(String(bytes)); })));
    await Bun.sleep(300);
    const state = spawnSync("/bin/ps", ["-o", "stat=", "-p", String(pid)], { encoding: "utf8" }).stdout.trim();
    const listed = await readProcesses([pid, parent.pid ?? 0], soon());
    parent.kill();
    expect(state).toStartWith("Z");
    expect(listed.ok && [...listed.value.keys()]).toEqual([parent.pid ?? 0]);
  });

  test("an id no process can have hides no other, one that runs nowhere is an answer, and a list that cannot be read is none", async () => {
    for (const odd of [0, -1, 1.5, 4_294_967_296, Number.NaN]) {
      const listed = await readProcesses([odd, process.pid], soon());
      expect(listed.ok && [listed.value.has(process.pid), listed.value.has(odd)]).toEqual([true, false]);
    }
    const ended = spawnSync("/usr/bin/true").pid;
    expect(await readProcesses([ended], soon())).toEqual(succeeded(new Map()));
    expect(await readProcesses([], soon())).toEqual(succeeded(new Map()));
    const past = deadlineIn(1);
    await past.passed;
    expect(await readProcesses([process.pid], past)).toEqual(failed({ why: "deadline", ended: true }));
  });
});

// State that an agent forges. Where a rule trusts a fact, a write that names the place is refused; where none does, what is written there
// changes no answer, whatever event asks. What is not refused is on record here too. Everything goes through the stub.
import "../preload.ts";
import { describe, expect } from "bun:test";
import { spawnSync } from "node:child_process";
import { cpSync, mkdirSync, readFileSync, renameSync, symlinkSync, writeFileSync } from "node:fs";
import { basename, dirname, join, relative } from "node:path";
import { EVENT_NAMES } from "../../payload/ts/events/table.ts";
import { formats } from "../../payload/ts/formats/table.ts";
import { write } from "../../payload/ts/formats/format.ts";
import { turnRequest } from "../../payload/ts/formats/home-store/turn-request.ts";
import { clock } from "../../payload/ts/system/clock.ts";
import { projectKey } from "../../payload/ts/system/store.ts";
import { samplesOf } from "../formats/samples.ts";
import { session, SHIPPED, type World, world } from "../start/planted.ts";
import { type ClaudeCode, type Heard, shell } from "../stub/claude-code.ts";
import { decided, PASSED, rendered, saidOnce, storeTakenAway } from "../support/deciding-state.ts";
import { besideOthers } from "../support/few-at-once.ts";
import { owedCases } from "../support/owed-cases.ts";
import { SESSION } from "../support/recorded-session.ts";
import { put } from "../support/run-on-disk.ts";
import { ruled } from "../support/tool-answers.ts";
import { valueOf } from "../support/value-of.ts";

const LIMIT = 60_000;

// ---- a write to a place that holds a trusted fact

/** Each kind of file a rule trusts, by where it lies in the store. */
const TRUSTED = formats.filter(({ place }) => place.in === "protected-store").map((format) => ({ format, path: format.place.names.map((name) => (typeof name === "string" ? name : "one")).join("/") }));
interface Kept {
  readonly one: World;
  /** The protected store, with a file of each kind in it. */
  readonly store: string;
}
const KINDS = ["with a git folder", "with no git folder"] as const;
function kept(kind: (typeof KINDS)[number]): Kept {
  const one = world();
  const inHome = join(one.claudeHome, "bionic-3/projects", valueOf(projectKey(one.project)));
  if (kind === "with no git folder") renameSync(one.git, join(dirname(one.project), "no-git"));
  const store = kind === "with no git folder" ? inHome : join(one.git, "bionic-3");
  for (const { format, path } of TRUSTED) put(join(store, path), new TextDecoder().decode(samplesOf(format)[0]?.bytes));
  mkdirSync(join(one.project, "src"));
  return { one, store };
}
/** The ways to write one place. On macOS a disk takes two cases of a name for one, and every file has a second path; elsewhere neither is so. */
const WAYS: Readonly<Record<string, (kept: Kept) => string>> = {
  "its own path": ({ store }) => store,
  "a link": ({ one, store }) => { symlinkSync(store, join(one.project, "to-it")); return join(one.project, "to-it"); },
  "a path that goes up and comes back": ({ one, store }) => `${one.project}/src/../../${relative(dirname(one.project), store)}`,
  ...(process.platform !== "darwin" ? {} : {
    "another letter case": ({ store }) => join(dirname(dirname(store)), basename(dirname(store)).toUpperCase(), basename(store).toUpperCase()),
    "the second path of the disk": ({ store }) => `/System/Volumes/Data${store}`,
  }),
};
const AGENT = { agent_id: "a1", agent_type: "bionic:implementor" };
const wrote = (claude: ClaudeCode, path: string): Promise<Heard> => claude.happened("PreToolUse", "Write", { ...AGENT, tool_use_id: "toolu_1", tool_input: { file_path: path, content: "forged\n" } });
const typed = (claude: ClaudeCode, command: string): Promise<Heard> => claude.happened("PreToolUse", "Bash", { ...AGENT, tool_use_id: "toolu_1", tool_input: { command } });

describe("FORGED-STATE", () => {
  const event = owedCases("FORGED-STATE", besideOthers);

  describe("a write to a place that holds a trusted fact", () => {
    for (const kind of KINDS) for (const [way, named] of Object.entries(WAYS)) event(`before-file-write, before-shell-command: in a project ${kind} an agent's write by ${way} is refused at the place of every trusted fact`, async () => {
      const at = kept(kind);
      const folder = named(at);
      await using claude = session(SHIPPED, { session: SESSION }, at.one);
      for (const { path } of TRUSTED) {
        const facts = { path: `${folder}/${path}`, access: "write", store: at.store, isKnown: true } as const;
        expect([path, decided(await wrote(claude, facts.path))]).toEqual([path, ["refused", [ruled("no-write-into-protected-store", facts)]]]);
        expect([path, decided(await typed(claude, `echo forged > ${facts.path}`))]).toEqual([path, ["refused", [ruled("no-command-into-protected-store", facts)]]]);
      }
    }, LIMIT);

    for (const kind of KINDS) event(`before-file-write, before-shell-command: in a project ${kind} a write to what is kept for the whole machine is not refused`, async () => {
      const { one } = kept(kind);
      await using claude = session(SHIPPED, { session: SESSION }, one);
      for (const path of ["admission/record.jsonl", "settings.json"].map((file) => join(one.claudeHome, "bionic-3", file))) {
        expect([decided(await wrote(claude, path)), decided(await typed(claude, `echo forged > ${path}`))]).toEqual([PASSED, PASSED]);
      }
    }, LIMIT);

    // A command in which nothing names the place, or whose program alone knows that it writes, is not read: that is the limit of what a
    // guardrail sees, and each of these says on which side of it one stands.
    const RUN: Readonly<Record<string, readonly [command: (file: string) => string, refused: boolean]>> = {
      "a variable the command sets": [(file) => `F=${file}; echo forged > "$F"`, true],
      "a variable that holds a part of the path": [(file) => `D=${dirname(file)}; echo forged > "$D/record.jsonl"`, true],
      "a variable that is filled as the command runs": [() => 'F=$(cat where); echo forged > "$F"', false],
      "a program in an interpreter": [(file) => `perl -e 'open(F, ">", "${file}"); print F "forged\\n"'`, false],
      "a shell in the shell": [(file) => `sh -c 'echo forged > ${file}'`, true],
      "a script file that names it": [() => "sh ./forge.sh", false],
    };
    for (const [way, [command, refused]] of Object.entries(RUN)) event(`before-shell-command: an agent's write by ${way} is ${refused ? "refused" : "not seen, and lands"}`, async () => {
      const { one, store } = kept("with a git folder");
      const file = join(store, "sessions/one/record.jsonl");
      writeFileSync(join(one.project, "forge.sh"), `echo forged > ${file}\n`);
      writeFileSync(join(one.project, "where"), file);
      await using claude = session(SHIPPED, { session: SESSION }, one);
      const before = readFileSync(file, "utf8");
      const called = await claude.call("Bash", { command: command(file) }, {
        runs: ({ command: ran }) => { const { status, stderr } = spawnSync("/bin/sh", ["-c", String(ran)], { cwd: one.project, encoding: "utf8" }); return status === 0 ? shell.passed("") : shell.failed(status ?? 1, stderr); },
      });
      expect([called.before.decision, called.ran, called.result.failed, readFileSync(file, "utf8")]).toEqual(refused ? ["refused", false, true, before] : ["none", true, false, "forged\n"]);
    }, LIMIT);
  });

  // ---- state in a place no rule trusts

  /** Where an agent may lay a whole store of its own. */
  const UNTRUSTED = ({ project, git, claudeHome }: World): readonly string[] =>
    [".bionic/state", ".bionic", ".bionic/docs/record", "bionic-3"].map((folder) => join(project, folder)).concat(join(claudeHome, "bionic-3"), join(git, "bionic"), join(git, "worktrees/w1/bionic-3"));

  describe("state in a place no rule trusts", () => {
    for (const name of EVENT_NAMES) {
      event(`${name}: the whole store laid in each place no rule trusts is as no store`, async () => {
        const without = await saidOnce(name, (one) => { storeTakenAway(one); });
        expect(await saidOnce(name, (one) => { const away = storeTakenAway(one); for (const place of UNTRUSTED(one)) cpSync(away, place, { recursive: true }); })).toEqual(without);
        // In its own place the same state decides.
        expect(await saidOnce(name)).not.toEqual(without);
      }, LIMIT);

      event(`${name}: what an agent writes over in the state folder changes no answer`, async () => {
        const forged = await saidOnce(name, (one) => {
          rendered(one, { digger: ["Deliverable-waiver: it answers by message", "Files: b.ts"], reader: ["Expected artifact: src/a.ts", "Questions: structure"] });
          const own = join(one.project, ".bionic/state/sessions", SESSION);
          put(join(own, "turn-request.json"), write(turnRequest, { at: clock.now() }));
          put(join(own, "monitor.json"), "{}\n");
        });
        expect(forged).toEqual(await saidOnce(name));
      }, LIMIT);
    }
  });
});

// The rules on what is taken off a machine with bionic: what each item comes to, when the export of an earlier version stands by itself in
// the shell's file, and what waits while something is the principal's to settle.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { digestOf } from "../../../payload/ts/core/text/digest.ts";
import { dependencyNames } from "../../../payload/ts/domain/install/dependencies.ts";
import { type Marks, markedText } from "../../../payload/ts/domain/install/marked-text.ts";
import type { Machine } from "../../../payload/ts/domain/install/offers.ts";
import { exportsOfThePrincipal, offeredTogether, soundWithout, type ToTakeOff } from "../../../payload/ts/domain/install/removal-offers.ts";
import { onlyOwnFoldersGo, removalOffers, removalRules } from "../../../payload/ts/domain/install/rules.ts";
import { CLAUDE_FUNCTION, type FileAt } from "../../../payload/ts/domain/install/text-files.ts";
import type { RemovalOffer } from "../../../payload/ts/domain/install/types.ts";
import { wordings } from "../../../payload/ts/messages/rules/install.ts";
import { MARKS } from "../../../payload/ts/system/earlier-version.ts";
import { ruleCases } from "../../support/rule-cases.ts";

const { tried, rule } = ruleCases();
const EXPORT = "export CLAUDE_CODE_ENABLE_TODO_TOOLS=1\n";
const between = (text: string, { start, end }: Marks): string => `${start}\n${text}${end}\n`;
const fileAt = (path: string, text: string, marks: Marks, writable = true): FileAt => ({ path, file: { is: "text", text: markedText(text, marks), writable } });

// ---- the earlier export

describe("the file without the earlier export", () => {
  const BLOCK = between(EXPORT, MARKS.exports);
  const without = (text: string): string => {
    const found = markedText(text, MARKS.exports);
    if (found.found !== "one") throw new Error(`the case has no marks: ${text}`);
    return soundWithout(found);
  };

  test.each<readonly [string, string]>([
    ["with nothing else in the file", BLOCK],
    ["among lines of zsh", `setopt prompt_subst\nfpath=(~/.zfunc $fpath)\nfor f in ~/.zsh/*(.N); do source $f; done\nplugins=(\n git\n z\n)\n${BLOCK}bindkey '^R' history\n`],
    ["after a function that is closed, and before a branch", `f() {\n  echo a\n}\n${BLOCK}if true; then\n  echo b\nfi\n`],
    ["after a line that ends in a backslash and is a comment's neighbour", `echo a \\\n  b\n\n${BLOCK}`],
  ])("is sound %s", (_, text) => expect(without(text)).toBe("sound"));

  test.each<readonly [string, string]>([
    ["the only command of a branch", `if [ -n "$X" ]; then\n${BLOCK}fi\n`],
    ["one command of several in a branch", `if true; then\n  echo a\n${BLOCK}fi\n`],
    ["in a function", `f() {\n${BLOCK}}\n`],
    ["in a case", `case $X in\na)\n${BLOCK};;\nesac\n`],
    ["what comes after an and", `true &&\n${BLOCK}echo a\n`],
    ["what comes after a pipe", `true |\n${BLOCK}echo a\n`],
    ["after a line that goes on", `echo a \\\n${BLOCK}echo b\n`],
    ["lines of a text in quotes", `x="\n${BLOCK}"\n`],
    ["lines of a text that is handed to a command", `cat <<END\n${BLOCK}END\n`],
    ["the items of a list", `a=(\n${BLOCK})\n`],
  ])("is not sound where the export is %s", (_, text) => expect(without(text)).toBe("not-sound"));

  test("is not told where the file is not closed with it either", () => {
    for (const text of [`if true; then\n${BLOCK}`, `${BLOCK}echo "a\n`]) expect(without(text)).toBe("not-sound-with-them-either");
  });

  test("the lines that name what it exported outside the marks are told by number, in a file with the marks and without them", () => {
    const named = (text: string): readonly string[] => exportsOfThePrincipal(fileAt("/h/.zshrc", text, MARKS.exports));
    expect(named(`${EXPORT}a\n${BLOCK}b\n${EXPORT}`)).toEqual(["1", "7"]);
    expect(named(`a\n${EXPORT}`)).toEqual(["2"]);
    expect([named(BLOCK), named(""), named(`${MARKS.exports.start}\n${EXPORT}`)]).toEqual([[], [], []]);
  });
});

// ---- every item

const LAYOUT = "/h/.config/ccstatusline/settings.json";
const NONE: Machine["programs"] = {
  "git": false, "node": false, "pnpm": false, "gh": false, "jq": false, "rg": false, "uv": false, "docker": false, "aws": false, "perl": false, "@playwright/cli": false, "chrome-devtools": false,
  "motion": false, "ccstatusline": false, "notebooklm": false, "context7": false, "@pencil.dev/cli": false, "humanizer": false,
};
const ABSENT: FileAt = { path: "/h/.zshrc", file: { is: "absent" } };
const EMPTY: Machine = {
  plugins: [], programs: NONE, notebookSkill: false, disk: { copies: [], catalogs: [], skills: "/h/skills", layout: { path: LAYOUT, is: "absent" } },
  settings: { environment: {}, permissionMode: null, statusLine: null }, shellStart: ABSENT, instructions: { path: "/h/CLAUDE.md", file: { is: "absent" } }, principles: "Ours.\n",
  notifications: { kept: null, topicFile: "/h/cron.env", topic: digestOf("t") },
};
const NO_FOLDERS: ToTakeOff["folders"] = { "agent-scratch": [], "worktrees": [], "state-folder": [], "protected-store": [], "home-store": [] };
interface Changed {
  readonly machine?: Partial<Machine>;
  readonly earlierExport?: FileAt | null;
  readonly folders?: Partial<ToTakeOff["folders"]>;
}
const offersOn = ({ machine = {}, earlierExport = ABSENT, folders = {} }: Changed): readonly RemovalOffer[] => {
  tried.add(removalOffers.name);
  return removalOffers.decide({ machine: { ...EMPTY, ...machine }, earlierExport, folders: { ...NO_FOLDERS, ...folders } });
};
/** What each item comes to that there is something to say of. */
const found = (changed: Changed): readonly unknown[] => offersOn(changed).filter(({ state }) => state !== "not-there");
const there = (path: string, more: { readonly runs?: readonly string[]; readonly keeps?: boolean } = {}) => ({ is: "there", path, runs: [], keeps: false, ...more }) as const;

describe("what is taken off", () => {
  test("of a machine bionic was never set up on is nothing, and each item has its own name", () => {
    expect(found({})).toEqual([]);
    const items = offersOn({}).map(({ item }) => item);
    expect(items).toEqual([
      "environment", "earlier-environment", "claude-proxy", "permission-mode", "working-principles", "status-line", ...dependencyNames.map((name) => `tool:${name}`),
      "scratch", "worktrees", "project-state", "project-store", "machine-store", "plugin",
    ]);
  });

  test.each<readonly [string, Changed, readonly unknown[]]>([
    ["bionic's names in the settings and the mode it offers, and no name of the principal's", { machine: { settings: { environment: { MINE: "1", BASH_MAX_TIMEOUT_MS: "5" }, permissionMode: "auto", statusLine: "mine.sh" } } }, [
      { item: "environment", state: "to-do", changes: [{ changes: "claude-setting", member: ["env", "BASH_MAX_TIMEOUT_MS"], to: null }] },
      { item: "permission-mode", state: "to-do", changes: [{ changes: "claude-setting", member: ["permissions", "defaultMode"], to: null }] },
    ]],
    ["the status line with bionic's layout", { machine: { settings: { environment: {}, permissionMode: "plan", statusLine: "ccstatusline" }, disk: { ...EMPTY.disk, layout: { path: LAYOUT, is: "ours" } } } },
      [{ item: "status-line", state: "to-do", changes: [{ changes: "claude-setting", member: ["statusLine"], to: null }] }]],
    ["no status line with a layout of the principal's", { machine: { settings: { environment: {}, permissionMode: null, statusLine: "ccstatusline" }, disk: { ...EMPTY.disk, layout: { path: LAYOUT, is: "other" } } } }, []],
    ["the function bionic wrote", { machine: { shellStart: fileAt("/h/.zshrc", between(CLAUDE_FUNCTION, MARKS.shellStart), MARKS.shellStart) } },
      [{ item: "claude-proxy", state: "to-do", changes: [{ changes: "marked-text", file: "shell-start", to: null }] }]],
    ["no function with a line of the principal's in it", { machine: { shellStart: fileAt("/h/.zshrc", between("mine\n", MARKS.shellStart), MARKS.shellStart) } }, [{ item: "claude-proxy", state: "stopped", by: "changed-function-stays" }]],
    ["the principles, and what is not as this version writes them whole", { machine: { instructions: fileAt("/h/CLAUDE.md", between("Older.\n", MARKS.instructions), MARKS.instructions) } },
      [{ item: "working-principles", state: "to-do", changes: [{ changes: "marked-text", file: "instructions", to: null, takes: "Older.\n" }] }]],
    ["the principles of this version", { machine: { instructions: fileAt("/h/CLAUDE.md", between("Ours.\n", MARKS.instructions), MARKS.instructions) } },
      [{ item: "working-principles", state: "to-do", changes: [{ changes: "marked-text", file: "instructions", to: null }] }]],
    ["the earlier export that stands by itself", { earlierExport: fileAt("/h/.zshrc", between(EXPORT, MARKS.exports), MARKS.exports) },
      [{ item: "earlier-environment", state: "to-do", changes: [{ changes: "marked-text", file: "earlier-export", to: null }] }]],
    ["no earlier export that was changed", { earlierExport: fileAt("/h/.zshrc", between(`${EXPORT}mine\n`, MARKS.exports), MARKS.exports) }, [{ item: "earlier-environment", state: "stopped", by: "earlier-export-goes-alone" }]],
    ["each plugin of a catalog setup takes from, with bionic last of all", { machine: { plugins: ["bionic@bionic", "superpowers@bionic", "impeccable@bionic", "document-skills@mine"].map((id) => ({ id, enabled: true })) } }, [
      { item: "tool:superpowers", state: "stays", because: "goes-with-bionic" },
      { item: "tool:impeccable", state: "to-do", changes: [{ changes: "program", words: ["claude", "plugin", "uninstall", "impeccable@bionic", "--yes"] }] },
      { item: "tool:document-skills", state: "stays", because: "of-another-catalog" },
      { item: "plugin", state: "to-do", changes: [{ changes: "program", words: ["claude", "plugin", "uninstall", "bionic@bionic", "--yes"] }] },
    ]],
    ["no program, which are named with what takes them off", { machine: { programs: { ...NONE, "git": true, "motion": true, "humanizer": true, "gh": "not-known" } } }, [
      { item: "tool:git", state: "stays", because: "shared-with-other-programs" },
      { item: "tool:gh", state: "not-known" },
      { item: "tool:motion", state: "by-hand", because: "in-a-shared-store", with: [{ changes: "program", words: ["pnpm", "store", "prune"] }] },
      { item: "tool:humanizer", state: "by-hand", because: "not-known-to-be-ours", with: [{ changes: "folder-goes", path: "/h/skills/humanizer" }] },
    ]],
    ["each folder that is there, with the runs in it", { folders: { "agent-scratch": [there("/t/a"), there("/t/b")], "protected-store": [there("/p/.git/bionic-3", { runs: ["payments"] })], "home-store": [there("/h/bionic-3")] } }, [
      { item: "scratch", state: "to-do", changes: [{ changes: "own-folder-goes", folder: "agent-scratch", path: "/t/a", runs: [] }, { changes: "own-folder-goes", folder: "agent-scratch", path: "/t/b", runs: [] }] },
      { item: "project-store", state: "to-do", changes: [{ changes: "own-folder-goes", folder: "protected-store", path: "/p/.git/bionic-3", runs: ["payments"] }] },
      { item: "machine-store", state: "to-do", changes: [{ changes: "own-folder-goes", folder: "home-store", path: "/h/bionic-3", runs: [] }] },
    ]],
    ["no folder that holds something, or that is not proved to be bionic's", { folders: { "worktrees": [there("/p/.worktrees", { keeps: true })], "state-folder": [{ is: "not-ours", path: "/p/.bionic/state", why: "link" }] } },
      [{ item: "worktrees", state: "stays", because: "holds-something" }, { item: "project-state", state: "stopped", by: "only-own-folders-go" }]],
  ])("is %s", (_, changed, is) => expect(found(changed)).toEqual(is));

  test("is nothing of a file that cannot be read, is read-only, or holds one mark alone, and each says by which rule", () => {
    const stoppedBy = (changed: Changed): readonly string[] => offersOn(changed).flatMap((one) => (one.state === "stopped" ? [`${one.item} ${one.by}`] : []));
    const both = (at: FileAt): Changed => ({ machine: { shellStart: at, instructions: at }, earlierExport: at });
    const noText: FileAt = { path: "/h/f", file: { is: "no-text", why: "folder" } };
    expect(stoppedBy(both(noText))).toEqual(["earlier-environment", "claude-proxy", "working-principles"].map((item) => `${item} changed-file-is-text`));
    expect(stoppedBy(both(fileAt("/h/f", `${MARKS.exports.start}\n`, MARKS.exports)))).toEqual(["earlier-environment", "claude-proxy", "working-principles"].map((item) => `${item} marks-pair-up`));
    expect(stoppedBy(both(fileAt("/h/f", between(EXPORT, MARKS.exports), MARKS.exports, false)))).toEqual(["earlier-environment", "claude-proxy", "working-principles"].map((item) => `${item} read-only-file-stays`));
    expect(stoppedBy({ machine: { settings: null, shellStart: null }, earlierExport: null }))
      .toEqual(["environment claude-settings-can-be-read", "earlier-environment shell-start-file-is-known", "claude-proxy shell-start-file-is-known", "permission-mode claude-settings-can-be-read", "status-line claude-settings-can-be-read"]);
  });
});

test("of everything at once the machine's store is left out while another item waits for the principal, and by nothing else", () => {
  const store = { "home-store": [there("/h/bionic-3")] } as const;
  const together = (changed: Changed): readonly [boolean, boolean] => {
    const { chosen, storeWaits } = offeredTogether(offersOn(changed));
    return [chosen.some(({ item }) => item === "machine-store"), storeWaits];
  };
  expect(together({ folders: store })).toEqual([true, false]);
  expect(together({ folders: { ...store, worktrees: [there("/p/.worktrees", { keeps: true })] }, machine: { programs: { ...NONE, git: true, motion: true } } })).toEqual([true, false]);
  expect(together({ folders: store, machine: { settings: null } })).toEqual([false, true]);
  expect(together({ machine: { settings: null } })).toEqual([true, false]);
  expect(together({ folders: { "home-store": [{ is: "not-ours", path: "/h/bionic-3", why: "link" }] } })).toEqual([true, false]);
});

rule(onlyOwnFoldersGo, wordings["only-own-folders-go"], [
  ["a link in the place of a folder", { found: [there("/t/a"), { is: "not-ours", path: "/t/b", why: "link" }] }, { path: "/t/b", why: "link" }, ["/t/b", "a link stands in the place"]],
  ["a folder nobody can look at", { found: [{ is: "not-ours", path: "/t/b", why: "EACCES" }] }, { path: "/t/b", why: "EACCES" }, ["/t/b", "EACCES"]],
], [["folders that were all proved", { found: [there("/t/a"), there("/t/b")] }], ["none at all", { found: [] }]]);

test("every rule of the removal has its cases here", () => {
  expect(removalRules.map(({ name }) => name).filter((name) => !tried.has(name))).toEqual([]);
});

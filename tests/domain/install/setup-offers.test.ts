// The rules on what setup offers on a machine and on the text it writes into two files of the principal's: for each a case it speaks
// on and one it lets pass, what every state of a machine is offered, and the places of the shell these rules carry.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { digestOf } from "../../../payload/ts/core/text/digest.ts";
import { dependencyNames, type InstalledPlugin, isPlugin, type OnDisk, type ToRemove } from "../../../payload/ts/domain/install/dependencies.ts";
import { linesOf, markedText, withOurs, withoutOurs } from "../../../payload/ts/domain/install/marked-text.ts";
import { type ClaudeSettings, digestOfTopicAndWord, ENVIRONMENT, type Machine } from "../../../payload/ts/domain/install/offers.ts";
import { rules, setupRules } from "../../../payload/ts/domain/install/rules.ts";
import { machineChangeIsAsked } from "../../../payload/ts/domain/install/shown.ts";
import { CLAUDE_FUNCTION, type NoText, type TextFile } from "../../../payload/ts/domain/install/text-files.ts";
import type { Hindrance, MarkedText, SetupChange, SetupOffer } from "../../../payload/ts/domain/install/types.ts";
import { wordings } from "../../../payload/ts/messages/rules/install.ts";
import { faultsIn, placesOf, ruleCases, WRONG_CARRIERS } from "../../support/rule-cases.ts";
import { some } from "../../support/seeded.ts";

const [
  setupOffers, setupItemIsKnown,
  pluginListCanBeRead, missingPluginComesBackWithBionic, copiesOfOthersAreNotChosenBetween,
  changedFileIsText, marksPairUp, readOnlyFileStays, changedFunctionStays, earlierExportGoesAlone, fileIsAsItWasShown,
  shellStartFile, shellStartFileIsKnown, claudeSettingsCanBeRead, settingsTakenOut,
  notificationsHaveATopic, typedWordIsTheOneSent,
  toolTakenOff,
] = rules;
const { tried, rule } = ruleCases();

const START = "<!-- start -->";
const END = "<!-- end -->";
const MARKS = { start: START, end: END };
const textOf = (...lines: readonly string[]): string => lines.map((line) => `${line}\n`).join("");
const fileOf = (text: string, writable = true): TextFile => ({ is: "text", text: markedText(text, MARKS), writable });
const marked = (ours: string): string => `${textOf("theirs", START)}${ours}${textOf(END, "theirs too")}`;

// ---- the marked text

describe("the lines between two marks", () => {
  test("are found with what stands above and below them, and the line of the first mark out of place is told where they are not clear", () => {
    const found: readonly (readonly [string, MarkedText])[] = [
      ["", { found: "none", text: "" }],
      [textOf("a", ` ${START}`, `${END} `, `${START}\r`), { found: "none", text: textOf("a", ` ${START}`, `${END} `, `${START}\r`) }],
      [textOf("a", START, "x", "y", END, "b"), { found: "one", before: "a\n", ours: "x\ny\n", after: "\nb\n" }],
      [`${START}\n${END}`, { found: "one", before: "", ours: "", after: "" }],
      [textOf("a", START, "x"), { found: "not-clear", line: 2 }],
      [textOf("a", "b", END), { found: "not-clear", line: 3 }],
      [textOf(END, START), { found: "not-clear", line: 1 }],
      [textOf(START, START, END), { found: "not-clear", line: 2 }],
      [textOf(START, END, END), { found: "not-clear", line: 3 }],
      [textOf(START, END, "a", START, END), { found: "not-clear", line: 4 }],
    ];
    expect(found.map(([text]) => [text, markedText(text, MARKS)])).toEqual(found.map(([text, is]) => [text, is]));
  });

  const LINES = [START, END, START, END, "", "", "a", "```", ` ${START}`, `${END}\r`] as const;
  const texts = some(4901, 4000, (pick, below) => Array.from({ length: below(7) }, () => pick(LINES)).join("\n") + pick(["", "\n"]));
  test("are clear only where the marks stand once each and in their order, or not at all, and the parts make the text again", () => {
    const seen = new Set<string>();
    for (const text of texts) {
      const is = markedText(text, MARKS);
      const marks = text.split("\n").filter((line) => line === START || line === END).join(" ");
      seen.add(is.found);
      expect([text, is.found]).toEqual([text, marks === "" ? "none" : marks === `${START} ${END}` ? "one" : "not-clear"]);
      if (is.found === "one") expect(`${is.before}${START}\n${is.ours}${END}${is.after}`).toBe(text);
    }
    expect([...seen].toSorted()).toEqual(["none", "not-clear", "one"]);
  });

  test("are written where they stand or at the end, once, and every other line stays as it was", () => {
    for (const text of texts) {
      const is = markedText(text, MARKS);
      if (is.found === "not-clear") continue;
      const written = withOurs(is, MARKS, "new\n");
      const again = markedText(written, MARKS);
      if (again.found !== "one") throw new Error(`no marks after writing: ${JSON.stringify(written)}`);
      expect(again.ours).toBe("new\n");
      expect(withOurs(again, MARKS, "new\n")).toBe(written);
      expect([again.before, again.after]).toEqual(is.found === "one" ? [is.before, is.after] : [text === "" || text.endsWith("\n") ? text : `${text}\n`, "\n"]);
      expect(withoutOurs(again, "theirs")).toBe(is.found === "one" ? is.before + is.after.slice(1) : again.before);
    }
  });

  test("go with the one empty line above them where bionic wrote it, and with no other", () => {
    const without = (text: string, above: "ours" | "theirs"): string => {
      const is = markedText(text, MARKS);
      return is.found === "one" ? withoutOurs(is, above) : "not one";
    };
    expect([without(textOf("a", "", "", START, END, "", "b"), "ours"), without(textOf("a", "", START, END, "b"), "theirs"), without(textOf("", START, END), "ours"), without(textOf("a", START, END), "ours")])
      .toEqual([textOf("a", "", "", "b"), textOf("a", "", "b"), "", "a\n"]);
  });

  test("are counted from the first line of the file, with the marks", () => {
    const is = markedText(textOf("a", "b", START, "x", END), MARKS);
    expect(is.found === "one" && linesOf(is)).toEqual({ from: 3, to: 5 });
  });
});

// ---- the principal's text files

const AT = "/h/.zshrc";
const WHYS = ["link-to-nothing", "link-to-a-folder", "folder", "no-regular-file", "no-permission", "not-text"] as const satisfies readonly NoText[];
rule(changedFileIsText, wordings["changed-file-is-text"],
  WHYS.map((why) => [`a path with ${why}`, { path: AT, file: { is: "no-text", why } }, { path: AT, why }, [AT]] as const),
  [["a file that is not there", { path: AT, file: { is: "absent" } }], ["a file of text", { path: AT, file: fileOf("a\n") }]]);
test("each reason a file is no text is told in words of its own", () => {
  expect(new Set(WHYS.map((why) => wordings["changed-file-is-text"]({ path: AT, why }))).size).toBe(WHYS.length);
});

rule(marksPairUp, wordings["marks-pair-up"], [
  ["a mark with no other", { path: AT, file: fileOf(textOf("a", START)) }, { path: AT, line: 2 }, [`line 2 of ${AT}`]],
  ["the marks in the wrong order", { path: AT, file: fileOf(textOf(END, START)) }, { path: AT, line: 1 }, ["line 1"]],
  ["two pairs", { path: AT, file: fileOf(textOf(START, END, START, END)) }, { path: AT, line: 3 }, ["line 3"]],
], [["one pair", { path: AT, file: fileOf(marked("")) }], ["no marks", { path: AT, file: fileOf("a\n") }], ["a file that is not there", { path: AT, file: { is: "absent" } }]]);

rule(readOnlyFileStays, wordings["read-only-file-stays"],
  [["a file that may not be written", { path: AT, file: fileOf("a\n", false) }, { path: AT }, [`chmod u+w ${AT}`]]],
  [["one that may", { path: AT, file: fileOf("a\n") }], ["one that is not there", { path: AT, file: { is: "absent" } }]]);

const PLACES = { settings: "/h/.claude/settings.json", pluginList: "/h/.claude/plugins/installed_plugins.json", shellStart: AT, instructions: "/h/.claude/CLAUDE.md" };
const asked = (...changes: readonly SetupChange[]): Parameters<typeof machineChangeIsAsked.decide>[0] => ({ item: "all", changes, places: PLACES });
const SETTING: SetupChange = { changes: "claude-setting", member: ["env", "A"], to: "1" };
const FETCHED: SetupChange = { changes: "program", words: ["brew", "install", "jq"] };
const NOTHING_TYPED = { item: "all", command: "", more: false } as const;
rule(machineChangeIsAsked, wordings["machine-change-is-asked"], [
  ["for a setting put in and one taken out", asked(SETTING, { changes: "claude-setting", member: ["env", "B"], to: null }),
    { ...NOTHING_TYPED, kinds: ["setting", "setting-out"], places: [PLACES.settings, PLACES.settings], names: ["env.A", "env.B"], values: ["1", ""] }, [PLACES.settings, "env.A", "env.B"]],
  ["for text written into the file of the shell, whole, and text taken out of the instructions", asked({ changes: "marked-text", file: "shell-start", to: "one\ntwo\n" }, { changes: "marked-text", file: "instructions", to: null }),
    { ...NOTHING_TYPED, kinds: ["text", "text-out"], places: [AT, PLACES.instructions], names: ["", ""], values: ["one\ntwo\n", ""] }, [AT, PLACES.instructions, "one\n    two"]],
  ["for a plugin and for a folder that goes", asked({ changes: "plugin-list", plugin: "a@b", copy: "/h/copy" }, { changes: "folder-goes", path: "/h/old" }),
    { ...NOTHING_TYPED, kinds: ["plugin", "folder-goes"], places: [PLACES.pluginList, "/h/old"], names: ["a@b", ""], values: ["/h/copy", ""] }, ["a@b", "/h/copy", "/h/old"]],
  ["for a layout where there is none and over the principal's", asked({ changes: "status-line-layout", path: "/h/new", over: false }, { changes: "status-line-layout", path: "/h/theirs", over: true }),
    { ...NOTHING_TYPED, kinds: ["layout-new", "layout-over"], places: ["/h/new", "/h/theirs"], names: ["", ""], values: ["", ""] }, ["/h/new", "/h/theirs"]],
  ["for notifications", asked({ changes: "notifications", topicFile: "/h/cron.env", topicName: "TOPIC", titlePrefix: "mine" }),
    { ...NOTHING_TYPED, kinds: ["notification"], places: ["/h/cron.env"], names: ["TOPIC"], values: ["mine"] }, ["/h/cron.env", "TOPIC", "mine"]],
  ["for a command alone", asked(FETCHED), { ...NOTHING_TYPED, command: "brew install jq", kinds: [], places: [], names: [], values: [] }, ["brew install jq"]],
  ["for a command, and writes nothing that rests on it yet", asked(FETCHED, SETTING), { ...NOTHING_TYPED, command: "brew install jq", more: true, kinds: [], places: [], names: [], values: [] }, ["brew install jq"]],
], [["nothing to change", asked()]]);

const EARLIER = [
  'claude() { command claude --dangerously-skip-permissions "$@"; }\n',
  'claude() { command claude --allow-dangerously-skip-permissions "$@"; }\n',
  'unalias claude 2>/dev/null || true\nclaude() { command claude --allow-dangerously-skip-permissions "$@"; }\n',
] as const;
const ADDED = CLAUDE_FUNCTION.replace("  command claude", "  export MINE=1\n  command claude");
const functionAt = (ours: string, to: "write" | "take-out", writable = true): Parameters<typeof changedFunctionStays.decide>[0] => ({ path: AT, file: fileOf(marked(ours), writable), to });
rule(changedFunctionStays, wordings["changed-function-stays"], [
  ["to write over a function of the principal's", functionAt("claude() { mine; }\n", "write"), { path: AT, from: 2, to: 4 }, [`lines 2 to 4 of ${AT}`]],
  ["to write over one with a line of it missing", functionAt(CLAUDE_FUNCTION.replace("claude() {\n", ""), "write"), { path: AT, from: 2, to: 9 }, ["lines 2 to 9"]],
  ["to write over one with its lines in another order", functionAt(textOf(...CLAUDE_FUNCTION.trimEnd().split("\n").toReversed()), "write"), { path: AT, from: 2, to: 10 }, []],
  ["to write over an earlier one with a line added", functionAt(`${EARLIER[1]}export MINE=1\n`, "write"), { path: AT, from: 2, to: 5 }, []],
  ["to take out a function of the principal's", functionAt("claude() { mine; }\n", "take-out"), { path: AT, from: 2, to: 4 }, []],
  ["to take out bionic's with a line of the principal's in it", functionAt(ADDED, "take-out"), { path: AT, from: 2, to: 11 }, []],
], [
  ["bionic's own, written again", functionAt(CLAUDE_FUNCTION, "write")],
  ["bionic's own with a line added, which needs no writing", functionAt(ADDED, "write")],
  ["bionic's own, taken out", functionAt(CLAUDE_FUNCTION, "take-out")],
  ["marks with nothing between them, written", functionAt("", "write")],
  ["marks with nothing between them, taken out", functionAt("", "take-out")],
  ...EARLIER.flatMap((ours, n) => (["write", "take-out"] as const).map((to) => [`what version ${n + 1} before this wrote, to ${to}`, functionAt(ours, to)] as const)),
  ["a file with no marks", { path: AT, file: fileOf("claude() { mine; }\n"), to: "write" }],
  ["a file whose marks do not pair up, which another rule refuses", { path: AT, file: fileOf(textOf(START, "mine")), to: "write" }],
]);

const exportAt = (ours: string, without: Parameters<typeof earlierExportGoesAlone.decide>[0]["without"]): Parameters<typeof earlierExportGoesAlone.decide>[0] => {
  const text = markedText(marked(ours), MARKS);
  if (text.found !== "one") throw new Error("the case has no marks");
  return { path: AT, text, without };
};
const EXPORT = "export CLAUDE_CODE_ENABLE_TODO_TOOLS=1\n";
rule(earlierExportGoesAlone, wordings["earlier-export-goes-alone"], [
  ["lines with one of the principal's added", exportAt(`${EXPORT}export MINE=1\n`, "sound"), { path: AT, from: 2, to: 5, why: "changed" }, [`lines 2 to 5 of ${AT}`]],
  ["marks with nothing between them", exportAt("", "sound"), { path: AT, from: 2, to: 3, why: "changed" }, []],
  ["lines the rest of the file is not sound without", exportAt(EXPORT, "not-sound"), { path: AT, from: 2, to: 4, why: "not-sound" }, ["no longer be read"]],
  ["lines of a file that is not sound with them either", exportAt(EXPORT, "not-sound-with-them-either"), { path: AT, from: 2, to: 4, why: "not-sound-with-them-either" }, ["cannot be read as it is"]],
  ["lines of a file no shell was asked about", exportAt(EXPORT, "not-asked"), { path: AT, from: 2, to: 4, why: "not-asked" }, ["could not be asked"]],
], [["the lines as they were written, where the rest is sound", exportAt(EXPORT, "sound")]]);

rule(fileIsAsItWasShown, wordings["file-is-as-it-was-shown"],
  [["a file that changed after it was shown", { path: AT, shown: digestOf("a\n"), now: digestOf("b\n") }, { path: AT }, [AT, "again"]]],
  [["a file that did not", { path: AT, shown: digestOf("a\n"), now: digestOf("a\n") }]]);

const SHELLS = [["/bin/zsh", ".zshrc"], ["/opt/homebrew/bin/bash", ".bashrc"], ["/usr/bin/fish", null], ["/bin/sh", null], ["zsh", null], ["", null], [null, null], ["/bin/constructor", null], ["/bin/zsh ", null]] as const;
tried.add(shellStartFile.name);
test("the start file is zsh's or bash's, by the last part of the shell's path, and no other", () => {
  expect(SHELLS.map(([shell]) => [shell, shellStartFile.decide(shell)])).toEqual(SHELLS.map(([shell, file]) => [shell, file]));
});
rule(shellStartFileIsKnown, wordings["shell-start-file-is-known"],
  SHELLS.filter(([, file]) => file === null).map(([shell]) => [`the shell ${JSON.stringify(shell)}`, { shell }, { shell: shell ?? "" }, [shell === null || shell === "" ? "SHELL" : shell]] as const),
  SHELLS.filter(([, file]) => file !== null).map(([shell]) => [`${shell ?? ""}`, { shell }] as const));

// ---- the plugins

const on = (...ids: readonly string[]): readonly InstalledPlugin[] => ids.map((id) => ({ id, enabled: true }));
const OURS = on("bionic@bionic", "superpowers@bionic", "agent-skills@bionic", "impeccable@bionic", "document-skills@anthropic-agent-skills", "example-skills@anthropic-agent-skills");

rule(pluginListCanBeRead, wordings["plugin-list-can-be-read"],
  [["a change that stands on a list nobody read", { item: "tool:impeccable", plugins: null }, { item: "tool:impeccable" }, ["tool:impeccable", "claude plugin list"]]],
  [["a list with nothing on it", { item: "tool:impeccable", plugins: [] }], ["a list", { item: "tool:impeccable", plugins: OURS }]]);

rule(missingPluginComesBackWithBionic, wordings["missing-plugin-comes-back-with-bionic"], [
  ["a plugin that is not on the list", { plugin: "superpowers", plugins: on("agent-skills@bionic") }, { plugin: "superpowers", bionic: "bionic@bionic" }, ["superpowers", "claude plugin install bionic@bionic"]],
  ["one whose name only begins that of another", { plugin: "superpowers", plugins: on("superpowers-more@bionic") }, { plugin: "superpowers", bionic: "bionic@bionic" }, []],
], [
  ["one that is there and switched off", { plugin: "superpowers", plugins: [{ id: "superpowers@bionic", enabled: false }] }],
  ["one of another catalog, which serves as well", { plugin: "superpowers", plugins: on("superpowers@elsewhere") }],
]);

rule(copiesOfOthersAreNotChosenBetween, wordings["copies-of-others-are-not-chosen-between"], [
  ["two copies of which none is of bionic's catalog", { plugin: "x", ids: ["x@a", "x@b"] }, { plugin: "x", ids: ["x@a", "x@b"] }, ["x@a", "x@b", "claude plugin uninstall"]],
  ["an id that would be more than an id to a shell", { plugin: "x", ids: ["x@bionic", "x@b; true"] }, { plugin: "x", ids: ["x@bionic", "x@b; true"] }, []],
  ["an id that would be an option", { plugin: "-x", ids: ["-x@b", "-x@bionic"] }, { plugin: "-x", ids: ["-x@b", "-x@bionic"] }, []],
], [["two copies of which one is bionic's own", { plugin: "x", ids: ["x@a", "x@bionic"] }]]);

// ---- Claude Code's settings and the notifications

const SETTINGS: ClaudeSettings = { environment: ENVIRONMENT, permissionMode: "auto", statusLine: "ccstatusline" };
rule(claudeSettingsCanBeRead, wordings["claude-settings-can-be-read"],
  [["settings that cannot be read", { path: "/h/settings.json", read: false }, { path: "/h/settings.json" }, ["/h/settings.json"]]],
  [["settings that can", { path: "/h/settings.json", read: true }]]);

const taken = (environment: Readonly<Record<string, string>>, permissionMode: string | null): readonly (readonly [string, unknown])[] =>
  settingsTakenOut.decide({ environment, permissionMode, statusLine: null }).map((change) => (change.changes === "claude-setting" ? [change.member.join("."), change.to] : [change.changes, ""]));
tried.add(settingsTakenOut.name);
test("bionic's four names go whatever they hold, the permission mode only while it is the one setup offers, and nothing else does", () => {
  expect(taken({ ...ENVIRONMENT, BASH_MAX_TIMEOUT_MS: "9", CLAUDE_CODE_DISABLE_AUTO_MEMORY: "", MINE: "1" }, "auto")).toEqual([
    ["env.CLAUDE_CODE_ENABLE_TODO_TOOLS", null], ["env.BASH_MAX_TIMEOUT_MS", null], ["env.CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS", null], ["permissions.defaultMode", null],
  ]);
  expect([taken({}, "plan"), taken({}, null)]).toEqual([[], []]);
});

const TOPIC_AT = { topicFile: "/h/cron.env", topicName: "MY_TOPIC" };
rule(notificationsHaveATopic, wordings["notifications-have-a-topic"],
  [["a file that holds no topic", { ...TOPIC_AT, topic: null }, TOPIC_AT, ["/h/cron.env", "MY_TOPIC"]]],
  [["one that does", { ...TOPIC_AT, topic: digestOf("t") }]]);

const typed = (word: string, topic = "t"): Parameters<typeof typedWordIsTheOneSent.decide>[0] => ({ topicName: "MY_TOPIC", topic, asked: digestOfTopicAndWord("t", "harbor"), typed: word });
rule(typedWordIsTheOneSent, wordings["typed-word-is-the-one-sent"], [
  ["another word", typed("harbour"), { topicName: "MY_TOPIC" }, ["MY_TOPIC"]],
  ["no word", typed(""), { topicName: "MY_TOPIC" }, []],
  ["the word once the topic is another", typed("harbor", "u"), { topicName: "MY_TOPIC" }, []],
], [["the word", typed("harbor")], ["the word as a phone writes it", typed(" Harbor ")]]);
test("a topic and a word are told apart wherever one ends and the other begins", () => {
  expect(digestOfTopicAndWord("ab", "c")).not.toBe(digestOfTopicAndWord("a", "bc"));
});

// ---- what setup offers

const DISK: OnDisk = { copies: [], catalogs: ["bionic", "anthropic-agent-skills"], skills: "/h/skills", layout: { path: "/h/layout.json", is: "ours" } };
const PRINCIPLES = "Be plain.\n";
/** A machine with everything setup puts there. */
const READY: Machine = {
  plugins: OURS,
  programs: {
    "git": true, "node": true, "pnpm": true, "gh": true, "jq": true, "rg": true, "uv": true, "docker": true, "aws": true, "perl": true, "@playwright/cli": true, "chrome-devtools": true,
    "motion": true, "ccstatusline": true, "notebooklm": true, "context7": true, "@pencil.dev/cli": true, "humanizer": true,
  },
  notebookSkill: true,
  disk: DISK,
  settings: SETTINGS,
  shellStart: { path: AT, file: fileOf(marked(CLAUDE_FUNCTION)) },
  instructions: { path: "/h/CLAUDE.md", file: fileOf(marked(PRINCIPLES)) },
  principles: PRINCIPLES,
  notifications: { kept: { topicFile: "/h/cron.env", topicName: "MY_TOPIC", titlePrefix: "mine", reader: { is: "confirmed", topic: digestOf("t") } }, topicFile: "/h/cron.env", topic: digestOf("t") },
};
const program = (...words: readonly string[]): SetupChange => ({ changes: "program", words });
const setting = (member: string, to: string | boolean | null): SetupChange => ({ changes: "claude-setting", member: member.split("/"), to });

/** What is offered that is not done. */
const notDone = (changed: Partial<Machine>): readonly SetupOffer[] => setupOffers.decide({ ...READY, ...changed }).filter(({ state }) => state !== "done");
const states = (changed: Partial<Machine>): readonly string[] => notDone(changed).map((offer) => `${offer.item} ${offer.state === "stopped" ? offer.by : offer.state}`);
const changesOf = (changed: Partial<Machine>, item: string): readonly SetupChange[] | string => {
  const offer = setupOffers.decide({ ...READY, ...changed }).find((one) => one.item === item);
  return offer === undefined ? "no such item" : offer.state === "to-do" || offer.state === "not-known" ? offer.changes : offer.state;
};
const programs = (changed: Partial<Machine["programs"]>): Partial<Machine> => ({ programs: { ...READY.programs, ...changed } });
const disk = (changed: Partial<OnDisk>): OnDisk => ({ ...DISK, ...changed });

const TOOLS = { basic: ["git", "node", "pnpm", "gh", "jq", "rg", "uv", "docker", "aws", "perl"], extra: dependencyNames.slice(12) };
const AFTER_TOOLS = ["environment", "claude-proxy", "permission-mode", "working-principles", "notify"];

describe("setup-offers", () => {
  tried.add(setupOffers.name);
  const items = (machine: Machine): readonly string[] => setupOffers.decide(machine).map((offer) => `${offer.item} ${offer.class} ${offer.state}`);

  test("offers nothing on a machine that has all of it, and names every item in its order with its class", () => {
    expect(items(READY)).toEqual([
      "dependency:superpowers core done", "dependency:agent-skills core done",
      ...TOOLS.basic.map((name) => `tool:${name} basic done`), ...TOOLS.extra.map((name) => `tool:${name} extra done`),
      "environment basic done", "claude-proxy extra done", "permission-mode extra done", "working-principles extra done", "notify extra done",
    ]);
    expect(TOOLS.extra).toHaveLength(11);
  });

  test("offers all of it on a machine with nothing", () => {
    const nothing = Object.fromEntries(Object.keys(READY.programs).map((name) => [name, false]));
    expect(states({
      plugins: [], programs: { ...READY.programs, ...nothing }, notebookSkill: false, settings: { environment: {}, permissionMode: null, statusLine: null },
      disk: disk({ catalogs: [], layout: { path: "/h/layout.json", is: "absent" } }), shellStart: { path: AT, file: { is: "absent" } }, instructions: { path: "/h/CLAUDE.md", file: { is: "absent" } },
      notifications: { kept: null, topicFile: "/h/cron.env", topic: digestOf("t") },
    })).toEqual([
      "dependency:superpowers missing-plugin-comes-back-with-bionic", "dependency:agent-skills missing-plugin-comes-back-with-bionic",
      ...[...TOOLS.basic, ...TOOLS.extra].map((name) => `tool:${name} to-do`), ...AFTER_TOOLS.map((item) => `${item} to-do`),
    ]);
  });

  test("what is not known to be there is offered as that, and never as done or as missing", () => {
    const plugins = TOOLS.extra.filter((name) => isPlugin(name));
    expect(states({ plugins: null })).toEqual(["dependency:superpowers plugin-list-can-be-read", "dependency:agent-skills plugin-list-can-be-read", ...plugins.map((name) => `tool:${name} not-known`)]);
    for (const name of Object.keys(READY.programs)) {
      if (name === "ccstatusline") continue;
      expect(states(programs({ [name]: "not-known" }))).toEqual([`tool:${name} not-known`]);
      expect(states(programs({ [name]: false }))).toEqual([`tool:${name} to-do`]);
    }
  });

  test("a plugin bionic declares is switched on where it is off, by the id it stands under", () => {
    const plugins = OURS.map((one) => (one.id === "superpowers@bionic" ? { id: "superpowers@elsewhere", enabled: false } : one));
    expect(states({ plugins })).toEqual(["dependency:superpowers to-do"]);
    expect(changesOf({ plugins }, "dependency:superpowers")).toEqual([program("claude", "plugin", "enable", "superpowers@elsewhere")]);
  });

  test("of a plugin that is there twice the copy of another catalog is uninstalled, and the choice between others is the principal's", () => {
    const plugins = [...OURS, ...on("zeta@b", "superpowers@other", "superpowers@another", "zeta@a", "@none", "@nothing")];
    expect(states({ plugins })).toEqual(["duplicate:superpowers to-do", "duplicate:zeta copies-of-others-are-not-chosen-between"]);
    expect(changesOf({ plugins }, "duplicate:superpowers")).toEqual([program("claude", "plugin", "uninstall", "superpowers@another"), program("claude", "plugin", "uninstall", "superpowers@other")]);
  });

  test("of two copies the one that stays is the one that is switched on, whichever stands first on the list", () => {
    const copies = (...of: readonly (readonly [catalog: string, enabled: boolean])[]): Partial<Machine> =>
      ({ plugins: [...OURS.filter(({ id }) => id !== "superpowers@bionic"), ...of.map(([catalog, enabled]) => ({ id: `superpowers@${catalog}`, enabled }))] });
    const removed = program("claude", "plugin", "uninstall", "superpowers@other");
    for (const [other, ours, needed] of [
      [false, true, "done"], [true, false, [program("claude", "plugin", "enable", "superpowers@bionic")]],
      [true, true, "done"], [false, false, [program("claude", "plugin", "enable", "superpowers@bionic")]],
    ] as const) {
      for (const listed of [copies(["other", other], ["bionic", ours]), copies(["bionic", ours], ["other", other])]) {
        expect([other, ours, changesOf(listed, "duplicate:superpowers"), changesOf(listed, "dependency:superpowers")]).toEqual([other, ours, [removed], needed]);
      }
    }
    // With none of bionic's own among them one that is on serves, and the choice which one goes stays the principal's.
    for (const listed of [copies(["a", false], ["b", true]), copies(["b", true], ["a", false])]) {
      expect(states(listed)).toEqual(["duplicate:superpowers copies-of-others-are-not-chosen-between"]);
    }
    expect(changesOf(copies(["a", false], ["b", false]), "dependency:superpowers")).toEqual([program("claude", "plugin", "enable", "superpowers@a")]);
  });

  test("each program is installed by the command of where it comes from", () => {
    const missing = (name: string): readonly SetupChange[] | string => changesOf(programs({ [name]: false }), `tool:${name}`);
    const words = (name: string): string => {
      const changes = missing(name);
      return typeof changes === "string" ? changes : changes.map((change) => (change.changes === "program" ? change.words.join(" ") : change.changes)).join(" && ");
    };
    expect(Object.fromEntries(Object.keys(READY.programs).filter((name) => name !== "humanizer" && name !== "ccstatusline").map((name) => [name, words(name)]))).toEqual({
      "git": "brew install git --quiet", "node": "brew install node --quiet", "pnpm": "brew install pnpm --quiet", "gh": "brew install gh --quiet", "jq": "brew install jq --quiet",
      "rg": "brew install ripgrep --quiet", "uv": "brew install uv --quiet", "docker": "brew install docker --quiet", "aws": "brew install awscli --quiet", "perl": "brew install perl --quiet",
      "@playwright/cli": "npm install -g @playwright/cli --silent", "@pencil.dev/cli": "npm install -g @pencil.dev/cli --silent",
      "chrome-devtools": "claude mcp add chrome-devtools -s user -- npx -y chrome-devtools-mcp@latest", "context7": "claude mcp add context7 -s user -- npx -y @upstash/context7-mcp@latest",
      "motion": "pnpm store add motion@latest", "notebooklm": "uv tool install notebooklm-py --quiet && notebooklm skill install",
    });
    const [starts, does, depth, one, from, to, ...more] = words("humanizer").split(" ");
    expect([starts, [does, depth, one, to, ...more].join(" ")]).toEqual(["git", "clone --depth 1 /h/skills/humanizer"]);
    expect(from).toMatch(/^https:\S+\/blader\/humanizer\.git$/);
  });

  test("a program with a skill of its own is there only with the skill", () => {
    expect([states({ notebookSkill: false }), states({ ...programs({ notebooklm: "not-known" }), notebookSkill: false })]).toEqual([["tool:notebooklm to-do"], ["tool:notebooklm not-known"]]);
  });

  test("a plugin is installed from its catalog, which is added first unless it is known to be there", () => {
    const plugins = on("bionic@bionic", "superpowers@bionic", "agent-skills@bionic");
    const install = (id: string): SetupChange => program("claude", "plugin", "install", id, "--scope", "user", "--yes");
    const add = program("claude", "plugin", "marketplace", "add", "anthropics/skills");
    expect(changesOf({ plugins, disk: disk({ catalogs: [] }) }, "tool:impeccable")).toEqual([install("impeccable@bionic")]);
    expect(changesOf({ plugins }, "tool:example-skills")).toEqual([install("example-skills@anthropic-agent-skills")]);
    for (const catalogs of [[], null]) expect(changesOf({ plugins, disk: disk({ catalogs }) }, "tool:example-skills")).toEqual([add, install("example-skills@anthropic-agent-skills")]);
  });

  test("a plugin that fell off the list is put back from the whole copy on the disk, or the newest, and only where the list was read", () => {
    const id = "impeccable@bionic";
    const copy = (folder: string, declares: string | null, of = id): OnDisk["copies"][number] => ({ id: of, path: `/c/${folder}`, folder, declares });
    const plugins = OURS.filter((one) => one.id !== id);
    const back = (path: string): readonly SetupChange[] => [{ changes: "plugin-list", plugin: id, copy: path }, setting(`enabledPlugins/${id}`, true)];
    expect(changesOf({ plugins, disk: disk({ copies: [copy("9", null), copy("3", "2"), copy("2", "2"), copy("1", "1")] }) }, "tool:impeccable")).toEqual(back("/c/2"));
    expect(changesOf({ plugins, disk: disk({ copies: [copy("9", null), copy("3", "2")] }) }, "tool:impeccable")).toEqual(back("/c/9"));
    const fetched = [program("claude", "plugin", "install", id, "--scope", "user", "--yes")];
    expect(changesOf({ plugins, disk: disk({ copies: [copy("1", "1", "impeccable@elsewhere")] }) }, "tool:impeccable")).toEqual(fetched);
    expect(changesOf({ plugins: null, disk: disk({ copies: [copy("1", "1")] }) }, "tool:impeccable")).toEqual(fetched);
  });

  test("the status line is there only with its program, its command and its layout, and all three are put right", () => {
    const line = (statusLine: string | null): Partial<Machine> => ({ settings: { ...SETTINGS, statusLine } });
    const layout = (is: OnDisk["layout"]["is"]): Partial<Machine> => ({ disk: disk({ layout: { path: "/h/layout.json", is } }) });
    const right = [setting("statusLine/type", "command"), setting("statusLine/command", "ccstatusline")];
    const fetched = program("npm", "install", "-g", "ccstatusline", "--silent");
    for (const missing of [false, "not-known"] as const) expect(changesOf({ ...programs({ ccstatusline: missing }), ...line(null) }, "tool:ccstatusline")).toEqual([fetched, ...right]);
    expect(changesOf(programs({ ccstatusline: false }), "tool:ccstatusline")).toEqual([fetched, ...right]);
    for (const broken of [line(null), line("mine.sh"), line("npx ccstatusline")]) expect(changesOf(broken, "tool:ccstatusline")).toEqual(right);
    expect(changesOf(layout("absent"), "tool:ccstatusline")).toEqual([...right, { changes: "status-line-layout", path: "/h/layout.json", over: false }]);
    expect(changesOf(layout("other"), "tool:ccstatusline")).toEqual([...right, { changes: "status-line-layout", path: "/h/layout.json", over: true }]);
    expect(changesOf(line("/opt/bin/ccstatusline --x"), "tool:ccstatusline")).toBe("done");
    expect([states(programs({ ccstatusline: "not-known" })), states({ ...programs({ ccstatusline: "not-known" }), ...line(null) })]).toEqual([[], ["tool:ccstatusline to-do"]]);
  });

  test("of Claude Code's settings only what differs is set, and nothing where they cannot be read", () => {
    const settings = { ...SETTINGS, environment: { ...ENVIRONMENT, BASH_MAX_TIMEOUT_MS: "60000", CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS: "" }, permissionMode: "plan" };
    expect(states({ settings })).toEqual(["environment to-do", "permission-mode to-do"]);
    expect(changesOf({ settings }, "environment")).toEqual([setting("env/BASH_MAX_TIMEOUT_MS", "1800000"), setting("env/CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS", "1")]);
    expect(changesOf({ settings }, "permission-mode")).toEqual([setting("permissions/defaultMode", "auto")]);
    expect(states({ settings: null })).toEqual(["tool:ccstatusline to-do", "environment claude-settings-can-be-read", "permission-mode claude-settings-can-be-read"]);
  });

  const ABSENT: TextFile = { is: "absent" };
  const LOCKED = fileOf("a\n", false);
  const UNPAIRED = fileOf(textOf(START));
  const A_FOLDER: TextFile = { is: "no-text", why: "folder" };
  test("the function is written where there is none or an earlier one, and left where it is right or cannot be touched", () => {
    const on = (file: TextFile): string => states({ shellStart: { path: AT, file } })[0] ?? "done";
    expect([ABSENT, fileOf("a\n"), fileOf(marked(EARLIER[0])), fileOf(marked(ADDED)), fileOf(marked(CLAUDE_FUNCTION), false), fileOf(marked("mine\n"), false), LOCKED, UNPAIRED, A_FOLDER].map(on)).toEqual([
      "claude-proxy to-do", "claude-proxy to-do", "claude-proxy to-do", "done", "done", "claude-proxy changed-function-stays", "claude-proxy read-only-file-stays", "claude-proxy marks-pair-up", "claude-proxy changed-file-is-text",
    ]);
    expect(states({ shellStart: null })).toEqual(["claude-proxy shell-start-file-is-known"]);
    expect(changesOf({ shellStart: { path: AT, file: ABSENT } }, "claude-proxy")).toEqual([{ changes: "marked-text", file: "shell-start", to: CLAUDE_FUNCTION }]);
  });

  test("the working principles are written wherever they are not as this version ships them", () => {
    const on = (file: TextFile): string => states({ instructions: { path: "/h/CLAUDE.md", file } })[0] ?? "done";
    expect([ABSENT, fileOf(PRINCIPLES), fileOf(marked("Be plain!\n")), fileOf(marked("")), fileOf(marked(PRINCIPLES), false), LOCKED, UNPAIRED, A_FOLDER].map(on)).toEqual([
      "working-principles to-do", "working-principles to-do", "working-principles to-do", "working-principles to-do", "done", "working-principles read-only-file-stays", "working-principles marks-pair-up", "working-principles changed-file-is-text",
    ]);
    expect(changesOf({ instructions: { path: "/h/CLAUDE.md", file: ABSENT } }, "working-principles")).toEqual([{ changes: "marked-text", file: "instructions", to: PRINCIPLES }]);
  });

  test("notifications are done only once a person showed they read this very topic", () => {
    const kept = READY.notifications.kept;
    if (kept === null) throw new Error("the case keeps none");
    const notifications = (changed: Partial<Machine["notifications"]>): Partial<Machine> => ({ notifications: { ...READY.notifications, ...changed } });
    const own = [{ changes: "notifications", topicFile: "/h/cron.env", topicName: "MY_TOPIC", titlePrefix: "mine" }] as const;
    expect(changesOf(notifications({ kept: { ...kept, reader: { is: "asked", topicAndWord: digestOf("t") } } }), "notify")).toEqual(own);
    expect(changesOf(notifications({ topic: digestOf("u") }), "notify")).toEqual(own);
    expect(changesOf(notifications({ kept: null, topicFile: "/h/other.env" }), "notify")).toEqual([{ changes: "notifications", topicFile: "/h/other.env", topicName: "BIONIC_NTFY_TOPIC", titlePrefix: "bionic" }]);
    expect(states(notifications({ topic: null }))).toEqual(["notify notifications-have-a-topic"]);
  });
});

// ---- what stops an offer is refused by the rule it names

describe("an offer that is stopped", () => {
  type Ask = (machine: Machine, item: string) => unknown;
  const fileFor = ({ shellStart, instructions }: Machine, item: string): NonNullable<Machine["shellStart"]> => (item === "claude-proxy" && shellStart !== null ? shellStart : instructions);
  const named = (item: string): string => item.slice(item.indexOf(":") + 1);
  const REFUSES: Readonly<Record<Hindrance, Ask>> = {
    "changed-file-is-text": (machine, item) => changedFileIsText.decide(fileFor(machine, item)),
    "marks-pair-up": (machine, item) => marksPairUp.decide(fileFor(machine, item)),
    "read-only-file-stays": (machine, item) => readOnlyFileStays.decide(fileFor(machine, item)),
    "changed-function-stays": (machine, item) => changedFunctionStays.decide({ ...fileFor(machine, item), to: "write" }),
    "shell-start-file-is-known": ({ shellStart }) => shellStart === null || null,
    "claude-settings-can-be-read": ({ settings }) => claudeSettingsCanBeRead.decide({ path: "/h/settings.json", read: settings !== null }),
    "plugin-list-can-be-read": ({ plugins }, item) => pluginListCanBeRead.decide({ item, plugins }),
    "missing-plugin-comes-back-with-bionic": ({ plugins }, item) => missingPluginComesBackWithBionic.decide({ plugin: named(item), plugins: plugins ?? [] }),
    "copies-of-others-are-not-chosen-between": ({ plugins }, item) => copiesOfOthersAreNotChosenBetween.decide({ plugin: named(item), ids: (plugins ?? []).map(({ id }) => id).filter((id) => id.startsWith(`${named(item)}@`)) }),
    "notifications-have-a-topic": ({ notifications: { topicFile, topic } }) => notificationsHaveATopic.decide({ topicFile, topicName: "MY_TOPIC", topic }),
  };
  const BODIES = ["", "a\n", ...[CLAUDE_FUNCTION, ADDED, EARLIER[0], "mine\n", PRINCIPLES, ""].map(marked), textOf(START), textOf(END, START)];
  const machines = some(4902, 1500, (pick): Machine => {
    const file = (): TextFile => pick([{ is: "absent" }, { is: "no-text", why: pick(WHYS) }, fileOf(pick(BODIES)), fileOf(pick(BODIES)), fileOf(pick(BODIES), false)] as const);
    const ids = ["superpowers@bionic", "superpowers@a", "superpowers@b", "agent-skills@bionic", "agent-skills@a", "x@bionic", "x@a", "x@b"].filter(() => pick([true, false]));
    return {
      ...READY, plugins: pick([null, ids, ids, ids].map((list) => list && list.map((id) => ({ id, enabled: pick([true, false]) })))), settings: pick([null, SETTINGS]),
      shellStart: pick([null, { path: AT, file: file() }, { path: AT, file: file() }]), instructions: { path: "/h/CLAUDE.md", file: file() }, notifications: { ...READY.notifications, topic: pick([null, digestOf("t"), digestOf("u")]) },
    };
  });

  test("is refused by that rule, and one that is offered by none that could stop it", () => {
    const seen = new Set<string>();
    const STOPS: Readonly<Record<string, readonly Hindrance[]>> = {
      "claude-proxy": ["shell-start-file-is-known", "changed-file-is-text", "marks-pair-up", "read-only-file-stays", "changed-function-stays"],
      "working-principles": ["changed-file-is-text", "marks-pair-up", "read-only-file-stays"],
      "environment": ["claude-settings-can-be-read"], "permission-mode": ["claude-settings-can-be-read"], "notify": ["notifications-have-a-topic"],
      "dependency:superpowers": ["plugin-list-can-be-read", "missing-plugin-comes-back-with-bionic"], "duplicate:superpowers": ["copies-of-others-are-not-chosen-between"],
    };
    for (const machine of machines) {
      for (const offer of setupOffers.decide(machine)) {
        if (offer.state === "stopped") {
          seen.add(offer.by);
          expect([offer, REFUSES[offer.by](machine, offer.item) !== null]).toEqual([offer, true]);
        } else if (offer.state !== "done") {
          for (const by of STOPS[offer.item] ?? []) expect([offer.item, by, REFUSES[by](machine, offer.item)]).toEqual([offer.item, by, null]);
        }
      }
    }
    expect([...seen].toSorted()).toEqual(Object.keys(REFUSES).toSorted());
  });
});

rule(setupItemIsKnown, wordings["setup-item-is-known"], [
  ["setup of an item no machine has", { for: "setup", item: "tool:nothing", items: ["tool:git", "notify"] }, { job: "setup", item: "tool:nothing", items: ["tool:git", "notify"] }, ["tool:nothing", "tool:git", "notify"]],
  ["removal of an item that is only setup's", { for: "removal", item: "notify:x", items: ["notify"] }, { job: "removal", item: "notify:x", items: ["notify"] }, ["notify:x"]],
], [["an item that is there", { for: "setup", item: "tool:git", items: ["tool:git"] }]]);

// ---- taking bionic off

describe("tool-taken-off", () => {
  tried.add(toolTakenOff.name);
  const ITS: Omit<ToRemove, "name"> = { plugins: OURS, there: true, byBionic: true, statusLine: "ccstatusline", disk: { skills: "/h/skills", layoutFolder: "/h/ccstatusline" } };
  const is = (name: ToRemove["name"], changed: Partial<ToRemove> = {}): unknown => toolTakenOff.decide({ ...ITS, ...changed, name });
  const offered = (...changes: readonly SetupChange[]): unknown => ({ is: "offered", changes });
  const goes = (path: string): SetupChange => ({ changes: "folder-goes", path });

  test("offers what bionic put there, by what takes it off", () => {
    expect(is("impeccable")).toEqual(offered(program("claude", "plugin", "uninstall", "impeccable@bionic", "--yes")));
    expect(is("example-skills")).toEqual(offered(program("claude", "plugin", "uninstall", "example-skills@anthropic-agent-skills", "--yes")));
    expect(is("@playwright/cli")).toEqual(offered(program("npm", "uninstall", "-g", "@playwright/cli")));
    expect(is("context7")).toEqual(offered(program("claude", "mcp", "remove", "context7", "-s", "user")));
    expect(is("humanizer")).toEqual(offered(goes("/h/skills/humanizer")));
    expect(is("notebooklm")).toEqual(offered(program("uv", "tool", "uninstall", "notebooklm-py"), goes("/h/skills/notebooklm")));
    expect(is("ccstatusline")).toEqual(offered(program("npm", "uninstall", "-g", "ccstatusline"), setting("statusLine", null), goes("/h/ccstatusline")));
  });

  test("leaves a status line that another program draws", () => {
    for (const statusLine of ["mine.sh", null]) expect(is("ccstatusline", { statusLine })).toEqual(offered(program("npm", "uninstall", "-g", "ccstatusline"), goes("/h/ccstatusline")));
  });

  test("only names what takes a program off that bionic is not shown to have put there, and what clears a store others use", () => {
    expect(is("@playwright/cli", { byBionic: false })).toEqual({ is: "left-to-the-principal", because: "not-known-to-be-ours", with: [program("npm", "uninstall", "-g", "@playwright/cli")] });
    for (const byBionic of [true, false]) expect(is("motion", { byBionic })).toEqual({ is: "left-to-the-principal", because: "in-a-shared-store", with: [program("pnpm", "store", "prune")] });
  });

  test("keeps what other programs share, what goes with bionic and what came from another catalog", () => {
    for (const name of TOOLS.basic) for (const byBionic of [true, false]) expect(is(dependencyNames.find((one) => one === name) ?? "motion", { byBionic })).toEqual({ is: "stays", because: "shared-with-other-programs" });
    expect([is("superpowers"), is("agent-skills")]).toEqual([{ is: "stays", because: "goes-with-bionic" }, { is: "stays", because: "goes-with-bionic" }]);
    expect(is("impeccable", { plugins: on("impeccable@elsewhere") })).toEqual({ is: "stays", because: "of-another-catalog" });
  });

  test("nothing is done of what is not there, nor of what could not be looked at", () => {
    for (const name of dependencyNames) {
      expect([name, is(name, { plugins: [], there: false })]).toEqual([name, { is: "not-there" }]);
      expect([name, is(name, { plugins: null, there: "not-known" })]).toEqual([name, { is: "not-known" }]);
    }
  });
});

// ---- the places of the shell

describe("the places of the shell", () => {
  const files = ["deps.sh", "env.sh", "jit.sh", "markers.sh", "detect.sh"].map((name) => `payload/scripts/lib/${name}`).concat("payload/scripts/remove.sh", "payload/scripts/setup.sh", "wsl-setup.sh");
  const places = placesOf("install").filter(({ file }) => files.includes(file));

  test("each place of setup, of the removal and of their two text files is carried", () => {
    expect(new Set(places.map(({ file }) => file)).size).toBe(files.length);
    expect(faultsIn(places, rules)).toEqual([]);
  });

  test("a place with nothing in its last column, or with what says nothing, is found", () => {
    const [first] = places;
    if (first === undefined) throw new Error("no place");
    expect(WRONG_CARRIERS.map((carriedBy) => faultsIn([{ ...first, carriedBy }], rules).length)).toEqual(WRONG_CARRIERS.map(() => 1));
  });
});

test("every rule of the module has its cases here", () => {
  expect(setupRules.map(({ name }) => name).filter((name) => !tried.has(name))).toEqual([]);
});

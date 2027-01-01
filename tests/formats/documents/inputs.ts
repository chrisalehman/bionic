// What the reading of a person's documents and of the configuration is compared on: every one the released tests hold, and then as many
// made from the forms a line takes. The made ones are the same on every run.
import { FINAL_BUILD, fileAt, run } from "../../../tools/ts/recorded.ts";

/** Numbers that are the same on every run: no test draws by chance. */
function drawn(seed: number): (below: number) => number {
  let state = seed;
  return (below) => {
    state = (Math.imul(state, 1_103_515_245) + 12_345) >>> 0;
    return (state >>> 8) % below;
  };
}
/** Draws one of several. */
function chooser(seed: number): { readonly below: (limit: number) => number; readonly one: <T>(from: readonly T[]) => T } {
  const below = drawn(seed);
  return {
    below,
    one(from) {
      const [found] = from.slice(below(from.length));
      if (found === undefined) throw new Error("nothing to draw from");
      return found;
    },
  };
}
const many = <T>(count: number, make: (at: number) => T): readonly T[] => Array.from({ length: count }, (_, at) => make(at));
const held = (found: readonly string[], atLeast: number): readonly string[] => {
  const each = [...new Set(found)];
  if (each.length < atLeast) throw new Error(`the released tests hold ${each.length} of these, and ${atLeast} were expected`);
  return each;
};

/** The released test files with a line the pattern of git takes. */
const testsWith = (pattern: string): readonly { readonly path: string; readonly text: string }[] =>
  run("git", ["grep", "-lE", pattern, FINAL_BUILD, "--", "tests"]).toString().trimEnd().split("\n").map((named) => named.slice(FINAL_BUILD.length + 1)).map((path) => ({ path, text: fileAt(FINAL_BUILD, path) }));

// ---- documents

const HERE_DOCUMENT = /<<-?[ ]*(['"]?)(\w+)\1[^\n]*\n([\s\S]*?\n)\2\n/g;
const collectedDocuments = held(testsWith("^---$").flatMap(({ path, text }) =>
  path.endsWith(".md") ? [text] : [...text.matchAll(HERE_DOCUMENT)].map(([, , , body = ""]) => body).filter((body) => body.startsWith("---\n"))), 30);

const WORDS = [
  "build", "bugfix", "incident-response", "built", "Build", "single", "double", "triple", "task", "wave", "epic", "waves", "once", "twice", "required", "exempt", "no", "yes", "end", "10", "010", "0", "9999", "10000", "-1",
  "", "", "a b", "a: b", "it's", "#", "---", "x \\| y", "véhicule",
];
const KEYS = ["intent", "intent", "rigor", "rigor", "scale", "scale", "walk", "architecture", "regression", "review-cadence", "mode", "seed", "goals", "two words", "#remark", "", "- item"];
const BODY = [
  "## Tasks", "## Tasks", "## Tasks", "## tasks of it", "##\tTasks \t", "## Tasks:", "## TASKS", "### Tasks", "# Tasks", "  ## Tasks", "#Tasks", "## Test design", "## Eval design", "## Goal", "### T1: Dig", "## T1. More", "# T10", "## ",
  "```", "  ```sh", "text", "text | with a bar", "", "", " \t", "  # remark", "#nothing",
  "| id | step | Size |", "| id | step | Size |", "| Id | Eval type | eval |", "  |id|what it is", "| Criterion | Test type | Test |", "| step | id | id |",
  "|---|---|---|", "| :-: | --- |", "| T1 | 3 | 4 |", "| T2 | a \\| b | |", "| T3 | 1 | 2 | 3 | 4 |", "  | T4 | x", "|  | 1 | 2 |", "||", "| AC-1.1 | unit | `a` |", "|T5|\\||", "| T6 | c\td | e |  ",
];
function madeDocument(at: number): string {
  const { below, one } = chooser(at * 7919 + 3);
  const mark = (): string => one(["", "", "", "", "\"", "'"]);
  const setting = (): string => `${one(["", "", "", " ", "\t"])}${one(KEYS)}${one(["", "", " "])}:${one([" ", " ", "", "\t "])}${mark()}${one(WORDS)}${mark()}${one(["", "", "  "])}`;
  const headed = [one(["---", "---", "---", "---", "---", "--- ", ""]), ...many(below(12), () => one([setting, setting, setting, setting, () => "no setting", () => ""])()), ...(below(8) === 0 ? [] : ["---"])];
  const lines = [...headed, ...many(below(40), () => one(BODY))];
  const end = one(["\n", "\n", "\n", "\r\n", "\r"]);
  return lines.join(end) + one([end, end, end, "", end + end]);
}
export const documents: readonly string[] = [...collectedDocuments, "", "\n", "---", "---\n---\n", "\ufeff---\nintent: build\n---\n", ...many(250, madeDocument)];

// ---- configurations

/** What a configuration may say, by its key: what the setting takes, and what it does not. */
const STATED: Readonly<Record<string, readonly string[]>> = {
  "archive-on-close": ["true", "false", "no"], "archive-root": ["../old", "/tmp/a b"], "decision-line": ["120", "0", "080", "x", "12 "], "docs-tracked": ["docs"], "heavy-commands": ["make all, npm test", ",, a ,b,", "x"],
  "host-account": ["someone"], "landing-command": ["bun run check", "a: b # c", "it's", "\"a\" b"], "landing-fail": ["^not ok"], "notify-repeat": ["30m", "10m 1h 5m", "30m soon", "0s", "1h30m"],
  "permission-answers": ["false", "true", "off"], "permission-screen": ["off", "on", "Off"], "pr-draft": ["true", "false", "yes", "True"], "pr-template": ["~/a.md"], prose: ["notes/, TODO.md", " , a ,", "x"],
  regression: ["yes", "no", "end", "5", "05", "never"], "regression-command": ["bash ci/all.sh"], "release-check": ["bash a.sh b"], "release-check-files": ["a.sh  b/*.sh", "a"], "release-limits": ["bash c.sh"],
  "screen-commands": ["fly deploy | public | Deploy the site?", "a|paid|Pay?;b c | permanent | Go | on? ; ;", "a | loud | Go?; b | public | Go?", "x deploy", "| public | Go?; c | public |", "a\tb | protection | Is it\tso?", "a | public | x ; d | Public | y"],
  "size-files": ["*.sh *.py"], "test-command": ["bash t.sh"], "test-files": ["tests/*.test.sh t/*.ts", "x"], "generated a/b.md": ["make b", "b: c"], "generated c d": ["make d"],
  "poker-interval": ["5m", "90s", "soon", "20", "1h 30m"], "watch-interval": ["10m", "0s", "\"5m\"", "later"], "farm-out-mode": ["off", "advisory", "block", "Off", "\"off\""], "farm-out-short-ms": ["0", "5999", "6000", "007000", "90000", "1234567890", "1s"],
  "rigor-minimum": ["single", "double", "extreme", "\"double\""], "no-such": ["a"], "rigor-floor": ["double"],
};
const QUOTED_SETTING = /'([a-z][a-z -]*:[^'\n]*)'/g;
const collectedConfigurations = held(testsWith("config\\.yaml").flatMap(({ path, text }) =>
  path.endsWith(".yaml") ? [text] : [...text.matchAll(QUOTED_SETTING)].map(([, one = ""]) => one.replaceAll("\\n", "\n").replaceAll("\\r", "\r").replaceAll("%s", "some words")).filter((one) => Object.hasOwn(STATED, one.split(":")[0] ?? ""))), 60);

function madeConfiguration(at: number): string {
  const { below, one } = chooser(at * 6007 + 11);
  const mark = (): string => one(["", "", "", "", "", "\"", "'"]);
  const setting = (): string => {
    const key = one(Object.keys(STATED));
    return `${one(["", "", "", "", "  ", "\t"])}${key}${one(["", "", "", "", " "])}:${one([" ", " ", " ", "", "\t", "  "])}${mark()}${one([...(STATED[key] ?? []), ...(below(6) === 0 ? [""] : [])])}${mark()}${one(["", "", "", "", " ", "\r"])}`;
  };
  return many(4 + below(36), () => one([setting, setting, setting, setting, setting, () => "# test-command: a remark", () => "", () => "- no setting", () => "test-command and more: x"])()).join("\n") + one(["\n", "\n", ""]);
}
export const configurations: readonly string[] = [...collectedConfigurations, "", ...many(160, madeConfiguration)];

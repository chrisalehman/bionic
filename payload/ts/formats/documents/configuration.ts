// The project's configuration, `.bionic/config.yaml`: a setting a line, which a person writes and bionic only reads. Nothing is assumed
// here where a setting is not stated or is stated wrong: what then holds is for a rule to say.
import { failed, type Result, succeeded } from "../../core/result.ts";
import { trimmed } from "../../core/text/blanks.ts";
import { type Contents, type DamagedFile, textOf, type ValueRead } from "../format.ts";
import {
  anyWords, blanks, digits, type Kind, listBetween, oneWordOf, regression, RIGORS, settled, type SettingFault, spanOfTime, spansOfTime, type Stated, trueOrFalse, type ValuesOf,
} from "./settings.ts";

/** Why an action asks the principal. */
export const ACTION_CLASSES = ["permanent", "paid", "public", "protection"] as const;
/** A command of the project's own that asks the principal before it runs: `<command> | <class> | <question>`. */
export interface AskedCommand {
  readonly command: string;
  readonly class: (typeof ACTION_CLASSES)[number];
  readonly question: string;
}
const ASKED = /^ *([^|]*[^| ]) *\| *([a-z]+) *\| *(.*[^ ])/;
/** With `;` between. One that is stated wrong is named by its command, and the others stand all the same. A `|` in a question is asked as a tab, and at its ends as nothing. */
const askedCommands: Kind<readonly AskedCommand[]> = (words) => {
  const value: AskedCommand[] = [];
  const wrong: string[] = [];
  for (const stated of words.replaceAll("\t", " ").split(";").filter((one) => /[^ ]/.test(one))) {
    const [, command, word = "", question] = ASKED.exec(stated) ?? [];
    const named = oneWordOf(ACTION_CLASSES)(word).value;
    if (command !== undefined && named !== null && question !== undefined) value.push({ command, class: named, question: question.replaceAll("|", "\t").replace(/^\t+|\t+$/g, "") });
    else wrong.push(trimmed(stated.replace(/\|.*$/, "")));
  }
  return { value, wrong };
};

/** One quotation mark on each side of the value is no part of it. */
const quoted = {
  "archive-on-close": trueOrFalse,
  "archive-root": anyWords,
  "decision-line": digits(/^[1-9][0-9]*$/),
  "docs-tracked": anyWords,
  "heavy-commands": listBetween(","),
  "host-account": anyWords,
  "landing-command": anyWords,
  "landing-fail": anyWords,
  "notify-repeat": spansOfTime,
  "permission-answers": trueOrFalse,
  "permission-screen": oneWordOf(["off", "on"]),
  "pr-draft": trueOrFalse,
  "pr-template": anyWords,
  prose: listBetween(","),
  regression,
  "regression-command": anyWords,
  "release-check": anyWords,
  "release-check-files": listBetween(blanks),
  "release-limits": anyWords,
  "screen-commands": askedCommands,
  "size-files": listBetween(blanks),
  "test-command": anyWords,
  "test-files": listBetween(blanks),
} as const;
/** A quotation mark is a part of the value. */
const bare = { "poker-interval": spanOfTime, "watch-interval": spanOfTime } as const;
/** As the last, and the line begins with the key and its colon. With a blank before either it states nothing. */
const atTheStart = {
  "farm-out-mode": oneWordOf(["block", "advisory", "off"]),
  "farm-out-short-ms": digits(/^[0-9]{1,9}$/),
  "rigor-minimum": oneWordOf(RIGORS),
} as const;

/** Every setting of the configuration but those of generated files, whose keys hold a path. */
export const configurationSettings = { ...quoted, ...bare, ...atTheStart } as const;
export type ConfigurationValues = ValuesOf<typeof configurationSettings>;

/** A file a command makes, which is made again and never merged: `generated <path>: <command>`. */
export interface GeneratedFile {
  readonly line: number;
  readonly file: string;
  readonly command: string;
}
const GENERATED = /^generated (?=[^ \t])/;

/** `no-setting`: a line that is not empty and no remark, and states nothing. `unknown`: bionic has no such setting. */
export type ConfigurationFault = SettingFault | { readonly line: number; readonly how: "no-setting" } | { readonly line: number; readonly how: "unknown" | "not-at-the-start"; readonly key: string };
export interface Configuration {
  readonly values: ConfigurationValues;
  readonly generated: readonly GeneratedFile[];
  /** In the order of their lines. */
  readonly faults: readonly ConfigurationFault[];
}

/** What a line states, or what is wrong with it; null where it is empty or a remark. */
function statedBy(text: string, line: number): Stated | Exclude<ConfigurationFault, SettingFault> | null {
  if (/^(#|$)/.test(trimmed(text))) return null;
  const colon = text.indexOf(":");
  const [key, value] = [trimmed(text.slice(0, Math.max(colon, 0))), text.slice(colon + 1)];
  if (key === "") return { line, how: "no-setting" };
  // The last mark counts only where nothing stands behind it, not even a blank.
  if (Object.hasOwn(quoted, key) || GENERATED.test(key)) return { line, key, words: trimmed(value.replace(/^[ \t\v\f\r]*["']?/, "").replace(/["']$/, "")) };
  if (!Object.hasOwn(configurationSettings, key)) return { line, how: "unknown", key };
  return Object.hasOwn(atTheStart, key) && !text.startsWith(`${key}:`) ? { line, how: "not-at-the-start", key } : { line, key, words: trimmed(value.replaceAll("\r", "")) };
}

/** Reads the configuration. Its one error beside the system's own is that its bytes are no text. */
export function readConfiguration<E>(contents: Contents<E>): Result<ValueRead<Configuration>, E | DamagedFile> {
  if (!contents.ok) return contents;
  if (contents.value === null) return succeeded({ found: false });
  const text = textOf(contents.value);
  if (text === null) return failed({ why: "damaged", format: "configuration", how: "not-text" });

  const stated: Stated[] = [];
  const faults: ConfigurationFault[] = [];
  for (const [at, one] of text.split("\n").entries()) {
    const said = statedBy(one, at + 1);
    if (said !== null && "words" in said) stated.push(said);
    else if (said !== null) faults.push(said);
  }
  const files = stated.filter(({ key }) => GENERATED.test(key));
  const commands = settled(Object.fromEntries(files.map(({ key }) => [key, anyWords])), files);
  const generated = Object.entries(commands.values).flatMap(([key, command]) => {
    const line = files.find((one) => one.key === key)?.line;
    return command === null || line === undefined ? [] : [{ line, file: key.replace(GENERATED, ""), command }];
  });
  const { values, faults: ofSettings } = settled(configurationSettings, stated.filter((one) => !files.includes(one)));
  faults.push(...ofSettings, ...commands.faults);
  return succeeded({ found: true, value: { values, generated, faults: faults.toSorted((a, b) => a.line - b.line) } });
}

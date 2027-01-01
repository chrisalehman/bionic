// What a shell is given to run by its own words: a text, what it reads on its input, or a script.
import { isListed, type Options, optionsIn } from "./options.ts";
import { SHELL_OPTIONS, type ShellOptions } from "./programs.ts";
import type { Argument } from "./types.ts";

/** A text a shell is handed: what stands in a word behind so many of its letters. */
export interface ShellText {
  readonly word: Argument;
  readonly skipped: number;
}

/** What a shell is given to run by its words. It is nothing where the shell is asked for its version, or told to run nothing. */
export interface ShellWords {
  readonly texts: readonly ShellText[];
  /** It runs what it reads on its input. */
  readonly input: boolean;
  /** The file it runs, and the words behind that, which are the file's own. */
  readonly script: { readonly file: Argument; readonly words: readonly Argument[] } | null;
  /**
   * A word with which it may run something else: an option nobody knows, or the script itself, which may turn out to be no word, or a
   * text. What the shell would run then stands here beside the script.
   */
  readonly doubt: Argument | null;
}

const NOTHING: ShellWords = { texts: [], input: false, script: null, doubt: null };

/** Whether a word may turn out to be no word: each of a list, and one without quotes that is filled in from end to end. */
const mayBeNone = ({ word: { text, holds } }: Argument): boolean =>
  /^"\$(?:@|\{\w+\[@\]\})"$/.test(text) || (holds.length > 0 && holds.every(({ by }) => /^[$`]/.test(by)) && holds.reduce((length, { from, to }) => length + to - from, 0) === text.length);

/** Whether an option lets the shell run what it reads. Undefined for one that has no say in it. */
function letsRun(name: string, value: string, isOn: boolean): boolean | undefined {
  const setting = name === "-n" ? "noexec" : name === "-o" ? value : name.startsWith("--") ? name : "";
  const [found, no] = /^(no)?exec(?:ute)?$/.exec(setting.replaceAll(/[-_]/g, "").toLowerCase()) ?? [];
  return found === undefined ? undefined : (no === undefined) === isOn;
}

/** The one reader of a shell's words. Undefined where a program of this name is no shell. */
export function shellWords(name: string, words: readonly Argument[]): ShellWords | undefined {
  const shell = SHELL_OPTIONS.get(name);
  return shell === undefined ? undefined : toldToRun(shell, words);
}

function toldToRun(shell: ShellOptions, words: readonly Argument[]): ShellWords {
  const known: Options = { ...shell, alone: `${shell.alone} ${shell.asks}` };
  const texts: ShellText[] = [];
  let doubt: Argument | null = null;
  let [at, ended, runs, input] = [0, false, true, false];
  /** Where the text stands that it runs in the place of a script: in the value of an option, or in the first word behind them all. */
  let text: "none" | "value" | "behind" = "none";
  for (let one = words[at]; !ended && one !== undefined && /^[-+]/.test(one.word.read.text); one = words[at]) {
    at += 1;
    const value = one.is === "given" ? one.value : "";
    ended = value === "-" || value === "--";
    if (ended) continue;
    const sign = value.slice(0, 1);
    const read = one.is === "unread" ? undefined : optionsIn(value, known) ?? (shell.byName === true && /^--[\w-]+$/.test(value) ? { options: [{ name: value, attached: null }], words: 1 } : undefined);
    if (read === undefined) {
      doubt ??= one;
      continue;
    }
    const values = words.slice(at, at + read.words - 1);
    at += read.words - 1;
    for (const { name, attached } of read.options) {
      if (isListed(shell.asks, name)) return NOTHING;
      const takes = isListed(`${shell.takes} ${shell.next ?? ""}`, name);
      const next = takes && attached === null ? values.shift() : undefined;
      const signed = `${sign}${name.slice(1)}`;
      const isText = isListed(shell.text, signed);
      if (isText) text = takes ? "value" : "behind";
      if ((isText && takes) || isListed(shell.before ?? "", name)) {
        if (attached !== null) texts.push({ word: one, skipped: value.length - attached.length });
        else if (next !== undefined) texts.push({ word: next, skipped: 0 });
      }
      input ||= isListed(shell.input, signed);
      ended ||= isListed(shell.ends ?? "", name);
      runs = letsRun(name, attached ?? (next?.is === "given" ? next.value : ""), sign === "-") ?? runs;
    }
  }
  const [file, ...behind] = words.slice(at);
  if (!runs) return { ...NOTHING, doubt };
  // Beside a text one shell reads its input too, where it is told to. One that wants a text and is given none refuses to start.
  if (text !== "none") return { texts: text === "behind" && file !== undefined ? [...texts, { word: file, skipped: 0 }] : texts, input, script: null, doubt };
  if (input || file === undefined) return { texts, input: true, script: null, doubt };
  const script = { file, words: behind };
  if (mayBeNone(file)) return { texts: ended ? texts : [...texts, ...toldToRun(shell, behind).texts], input: true, script, doubt: file };
  if (shell.orText === true && file.is === "given" && /[^\w./~@%=:,+-]/.test(file.value)) return { texts: [...texts, { word: file, skipped: 0 }], input: false, script, doubt: file };
  return { texts, input: false, script, doubt };
}

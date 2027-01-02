// A command's text is read as the shell reads it. The shell has five readings of one text, and each is laid beside the one reading the
// new code makes: the words of each simple command, where commands run, the files they touch, what kind each is, and what git is told to
// send and to take in. The two differ in places that are known. None is made to agree: each difference is told by the cause that makes
// it, and how many inputs show that cause is counted here, so that one more or one fewer is a failure.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import type { Word } from "../../payload/ts/core/command-words.ts";
import { byBytes } from "../../payload/ts/core/text/order.ts";
import { readCommand } from "../../payload/ts/domain/shell-command/command-text.ts";
import { filesTouched } from "../../payload/ts/domain/shell-command/files-touched.ts";
import { commitsIn, gitCommandsIn, pushOf } from "../../payload/ts/domain/shell-command/git-commands.ts";
import { kindsIn } from "../../payload/ts/domain/shell-command/kinds.ts";
import type { CommandKind, FileDoubt, ParsedCommand, PushedReference, RunCommand } from "../../payload/ts/domain/shell-command/types.ts";
import { commandsRun, doer } from "../../payload/ts/domain/shell-command/where.ts";
import { fileAt, filesAt, FINAL_BUILD } from "../../tools/ts/recorded.ts";
import { some } from "../support/seeded.ts";
import { shellAnswers } from "./tool.ts";

// ---- the commands

/** What a collected text opens on, where it is a command and no sentence. */
const PROGRAMS = new RegExp(String.raw`^(?:\w+=\S* )*\W*(?:[\w./]*\/)?(?:${[
  "git cd pushd popd rm rmdir unlink mv cp ln tee touch mkdir sed find cat ls head tail grep wc echo printf bash sh zsh eval source env sudo nohup time timeout xargs exec command for while until if case",
  "npm pnpm yarn npx bun bunx uv uvx pip pytest vitest jest cargo go make docker brew tsc eslint playwright next test true false export set ssh python3? run\\.sh [\\w-]+\\.test\\.sh",
].join(" ").replaceAll(" ", "|")})\b`, "i");

/** A program for `awk`, which opens as a command may. */
const AWK = /\bNF\b|\b(?:index|substr|split|sub)\(|printf "[^"]*",|\{ (?:next|print) \}/;

/** Every command the tests of the shell hand to something, a folder in the place of each variable of a test. */
function collected(): readonly string[] {
  const found = new Set<string>();
  for (const path of filesAt(FINAL_BUILD).filter((one) => /^tests\/[^/]*\.test\.sh$/.test(one))) {
    const names = new Map<string, string>();
    const textOf = ({ read: { text, places }, holds }: Word): string | undefined => {
      let [out, at] = ["", 0];
      for (const held of holds) {
        const from = places.findIndex((place) => place >= held.from);
        const to = places.findLastIndex((place) => place < held.to) + 1;
        const name = /^\$\{?([A-Za-z_]\w*)\}?$/.exec(text.slice(from, to))?.[1];
        if (name === undefined) return undefined;
        out += text.slice(at, from) + (names.get(name) ?? `/w/${name.toLowerCase()}`);
        at = to;
      }
      return out + text.slice(at);
    };
    const words: Word[] = [];
    for (const { command } of commandsRun(readCommand({ raw: fileAt(FINAL_BUILD, path) }), { folder: "/w", variables: {} }).commands) {
      for (const { name, value, whole } of command.assignments) {
        const text = whole ? textOf(value.word) : undefined;
        if (text !== undefined && !names.has(name)) names.set(name, text);
        words.push(value.word);
      }
      words.push(...command.arguments.map(({ word }) => word));
    }
    for (const word of words) {
      const text = textOf(word);
      if (text !== undefined && /\s/.test(text) && text.length <= 600 && PROGRAMS.test(text) && !AWK.test(text)) found.add(text);
    }
  }
  return [...found];
}

/** Commands put together from the pieces that matter to one of the five readings. */
const PIECES = [
  "git ", "git -C /x ", "push ", "push -f ", "commit -m a ", "commit -am a ", "add b ", "origin ", "+m ", ":n ", "rm -rf ", "a ", "'b c' ", "/d ", "> e ", "2>&1 ", "< f ", "cd /x ", "cd y ", "&& ", "|| ", "; ", "| ", "& ", "( ", ") ", "{ ", "; } ",
  "$V ", "$(git push) ", "env A=1 ", "sudo ", "xargs ", "bash -c 'git push' ", "sh ", "tests/run.sh ", "--only a.test.sh ", "a.test.sh ", "npx tsc ", "npm ci ", "pytest ", "cp a ", "mv ", "sed -i s/a/b/ ", "if ", "then ", "fi ", "echo ", "tee ", "\n",
];
const BROKEN = some(33, 300, (pick, below) => Array.from({ length: 2 + below(8) }, () => pick(PIECES)).join("").trimEnd());

/** Whole commands, in every order and with every mark between two. */
const WHOLE = [
  "rm a", "rm -rf a /b", "rm -- -d", "rmdir -p a/b", "unlink a", "mv a b /c", "mv -t /c a", "cp a b", "cp -R -t /c a", "ln -s /a b", "ln -s /a/b", "tee -a a", "touch -t 1 a", "mkdir -pm 700 a/b", "sed -i '' s/a/b/ c", "sed -i.bak -e s/a/b/ c", "sed -n 5,10p a", "sed 's/a/b/w c' d",
  "find a -name b -delete", "find a -exec rm {} ';'", "find -L a", "cat a", "head -n 5 a", "tail -5 a", "wc -l a", "ls -R a", "grep -rn a b", "grep -e a b", "echo a > b", "echo a >> /b 2>&1", "a 2> b", "> a", "cat < a", "echo a > $B", "rm $B", "rm /a/*", "rm ~/a", "date +%s", "date -s 1",
  "cd /x", "cd y", "cd ..", "cd y/../z", "cd", "cd -", "cd $B", "pushd /x", "popd", "(cd /x)", "D=/v", "rm $D/a", "cd $D", "exit 1", "true",
  "git status", "git -C /x log", "git diff --no-index a b", "git add a b", "git -C y add -A", "git commit -m a", "git commit -am a", "git commit -m a -- b c", "git commit -p", "git push", "git push -f origin a", "git push origin +a b:c", "git push origin :a", "git push -d origin a", "git push --tags origin",
  "git push --all", "git push -n origin a", "git push origin HEAD:refs/heads/a", "git push --forc origin a", "git push --force-w origin a", "git push origin $B", "git push -o a origin b", "GIT_DIR=/a git log", "git -c a=b status", "/usr/bin/git push", "sudo git push origin a", "echo a | xargs git push",
  "tests/run.sh", "bash tests/run.sh --only a.test.sh", "bash run.sh", "./a.test.sh", "bash -n a.test.sh", "tests/run.sh --list", "pytest a", "npx vitest", "npm test", "npm run build", "npm run lint", "npm ci", "pnpm add a", "cargo clippy", "go build", "make", "make clean", "make test", "tsc -p a", "tsc --version", "playwright test",
  "next dev", "docker build .", "env A=1 pytest", "timeout 5 make check", "bash -c 'rm a'", "sh -c 'cd /x && git push'", "eval rm a", "python3 a.py", "bash a.sh",
] as const;
const MARKS = [" && ", " && ", "; ", "; ", " || ", " | ", "\n", " & "] as const;
const DRAWN = some(34, 700, (pick, below) => Array.from({ length: 1 + below(4) }, (_, at) => `${at === 0 ? "" : pick(MARKS)}${pick(WHOLE)}`).join(""));

/** What a shell is fed by another name of its input, or with a whole group, and programs in front that are handed a text or write a file. */
const FED = [
  "echo 'git push' | cat /dev/stdin | sh", "echo 'git push' | cat -u | sh", "echo 'git push' | sed -n p /dev/stdin | sh", "echo 'git push' | sh /dev/fd/0", "sh /dev/fd/3 3<<< 'git push'",
  "echo 'git push' | bash +eo pipefail", "bash -oc pipefail 'git push'", "echo 'git push' | bash -C", "bash +c 'git push'", "fish -d 3 -c 'rm a'", "bash -oe pipefail tests/run.sh",
  "echo ls | { sh; } <<< 'git push'", "echo ls | sh <<< 'git push'", "(sh) <<< 'rm a'", "while sh; do true; done <<< 'git push'",
  "script -qc 'git push' /dev/null", "script /dev/null git push", "script -q a -c 'rm b'", "eval -- git push", "timeout .5 git push",
  "/usr/bin/time -o a ls b", "time -ao a ls b", "env -C /x rm a > b", "env -P /a ls b",
] as const;

const INPUTS: readonly string[] = [...new Set([...collected(), ...WHOLE, ...FED, ...DRAWN, ...BROKEN])];

/** What the shell is asked of one text: each of its readings, under its name. */
const ASK = `
  part() { printf '\\035%s\\n' "$1"; }
  HOME=/h
  part words; words="$(git_argv_expand "$1")"; printf '%s\\n' "$words"
  part effects; cmd_effects "$1" /w reads
  part place-suite; case "$1" in *.sh*|*test*|*check*) cmd_place "$1" /w suite || echo "$?" ;; *) echo 3 ;; esac
  part place-git; case "$1" in *[gG][iI][tT]*) cmd_place "$1" /w git || echo "$?" ;; *) echo 3 ;; esac
  part kinds; cmd_class_lines "$1"
  part pushes; case "$1" in *push*) while IFS= read -r line; do
    { [ -n "$line" ] && git_argv_parse "$line" && git_push_targets; } || continue
    printf '%s\\036%s\\036%s\\n' "$GIT_REMOTE" "$GIT_FORCE$GIT_DELETE$GIT_TAGS$GIT_DRY" "$GIT_REFSPECS"
  done <<< "$words" ;; esac
  part stages; case "$1" in *commit*) git_commit_stage "$1" ;; esac`;
const LOAD = ["payload/scripts/lib/cmd-class.sh", "payload/scripts/lib/git-argv.sh", "payload/scripts/lib/placement.sh"];

// ---- the five readings, each in one form for both

type Answer = "words" | "files" | "places" | "kinds" | "git";
type Answers = Readonly<Record<Answer, readonly string[]>>;
const FAR = "moving";
const byParts = (said: string): ReadonlyMap<string, readonly string[]> => new Map(said.split("\x1d").slice(1).map((part) => {
  const [name = "", ...lines] = part.split("\n");
  return [name, lines.filter((line) => line !== "")];
}));
const fileLines = (lines: readonly string[]): readonly string[] => [...new Set(lines)].toSorted(byBytes);

/** The words around the commands of a compound, which the shell leaves among those of a command and the new code does not. */
const RESERVED = /^(?:(?:if|then|elif|else|fi|while|until|do|done|esac|!|\{|\})(?:·|$))+/;

/** What the shell said of one text. */
function shells(said: string): Answers {
  const parts = byParts(said);
  const part = (name: string): readonly string[] => parts.get(name) ?? [];
  const place = (name: string): string => ({ 1: FAR, 2: FAR, 3: "none" })[part(name).at(-1) ?? ""] ?? part(name)[0] ?? "";
  return {
    words: part("words").filter((line) => !line.startsWith("\x1e")).map((line) => line.replaceAll("\x1f", "·").replace(RESERVED, "")).filter((line) => line !== ""),
    files: fileLines(part("effects").map((line) => (line.startsWith("?") ? "?" : line.replace("\t", " ")))),
    places: [`tests ${place("place-suite")}`, `git ${place("place-git")}`],
    // A command of several lines is printed as it is, and its first line alone names a kind.
    kinds: part("kinds").filter((line) => line.includes("\t")).map((line) => line.split("\t")[0] ?? "").filter((kind) => !/^(?:none|not-suite)$/.test(kind)),
    git: [
      ...part("pushes").map((line) => {
        const [remote, bits, references = ""] = line.split("\x1e");
        return `push ${remote} ${bits} ${references.split("\x1f").join(" ")}`;
      }),
      ...part("stages").map((line) => line.replace(/^(?:-C\x1f[^\x1f]*\x1f)*/, "").replaceAll("\x1f", "·")),
    ],
  };
}

/** What the new code says of it, with the kinds that count. */
function saidOf(parsed: ParsedCommand, counts: (kind: CommandKind) => boolean = () => true): Answers {
  const run = commandsRun(parsed, { folder: "/w", variables: { HOME: "/h" } });
  const { accesses, doubts } = filesTouched(run);
  const kinds = kindsIn(run, { "test-command": null, "heavy-commands": null }).filter(({ kind }) => counts(kind));
  const place = (one: RunCommand | undefined): string => (one === undefined ? "none" : one.where.meant ?? FAR);
  return {
    words: wordsOf(parsed),
    files: fileLines([...accesses.map(({ access, path, whole }) => `${{ write: "W", delete: "D", read: whole ? "RR" : "R" }[access]} ${path}`), ...(doubts.length > 0 ? ["?"] : [])]),
    places: [`tests ${place(kinds.find(({ kind }) => kind.endsWith("test-run"))?.command)}`, `git ${place(run.commands.find(({ command }) => doer(command).name === "git"))}`],
    kinds: kinds.map(({ kind }) => (kind.endsWith("test-run") ? "suite" : kind)),
    git: [
      ...gitCommandsIn(run).flatMap((one) => pushOf(one) ?? []).map(({ remote, references, more, dryRun }) => {
        const any = (holds: (one: PushedReference) => boolean): string => (references.some(holds) ? "1" : "0");
        const named = references.flatMap(({ kind, from, name }) => (kind === "every-branch" ? ["*:refs/heads/*"] : kind === "configured" || kind === "every-tag" ? [] : [`${from ?? ""}:${{ named: "", branch: "refs/heads/", tag: "refs/tags/" }[kind]}${name}`]));
        return `push ${remote ?? ""} ${any(({ does }) => does === "rewrite")}${any(({ does }) => does === "delete")}${any(({ kind }) => kind === "every-tag")}${dryRun ? 1 : 0} ${[...named, ...(more ? [":a ref bionic cannot name"] : [])].join(" ")}`;
      }),
      ...commitsIn(run).flatMap(({ stages }) => stages).map(({ takes }) => ["add", ...(takes === "tracked" ? ["-u"] : takes.map(({ word }) => word.read.text))].join("·")),
    ],
  };
}
function wordsOf({ commands }: ParsedCommand): readonly string[] {
  return commands.flatMap((one) => {
    if (one.is === "unread") return [];
    const given = [...one.prefixes.flatMap((prefix) => [prefix.program, ...prefix.arguments]), ...(one.program === null ? [] : [one.program]), ...one.arguments];
    const words = [...one.assignments.map(({ name, value, whole }) => ({ from: value.from, text: `${name}${whole ? "" : "+"}=${value.word.read.text}` })), ...given.map(({ from, word }) => ({ from, text: word.read.text }))]
      .toSorted((a, b) => a.from - b.from).map(({ text }) => text);
    return [...one.substituted.flatMap(wordsOf), ...(words.length === 0 ? [] : [words.join("·")]), ...(one.runs === null ? [] : wordsOf(one.runs))];
  });
}

// ---- why the two differ

/** What one difference is looked at by. */
interface Differing {
  readonly text: string;
  readonly shell: readonly string[];
  readonly own: readonly string[];
  /** What the new code says of the same text read otherwise, or with some kinds left out. */
  readonly again: (parsed: ParsedCommand, counts?: (kind: CommandKind) => boolean) => readonly string[];
}
/**
 * One cause. It is the cause of a difference where the two are the same once it is taken away: what it takes away is taken from both,
 * and nothing else is.
 */
interface Cause {
  readonly name: string;
  readonly of: Answer;
  /** How many of the inputs show it. */
  readonly shown: number;
  readonly without: (one: Differing) => Pick<Differing, "shell" | "own">;
}
const both = (change: (lines: readonly string[], one: Differing) => readonly string[]) => (one: Differing): Pick<Differing, "shell" | "own"> => ({ shell: change(one.shell, one), own: change(one.own, one) });
const SAME = { shell: [], own: [] } as const;
const where = (holds: (one: Differing) => boolean) => (one: Differing): Pick<Differing, "shell" | "own"> => (holds(one) ? SAME : one);

const unreadIn = ({ commands }: ParsedCommand): boolean => commands.some((one) => one.is === "unread" || one.substituted.some(unreadIn) || (one.runs !== null && unreadIn(one.runs)));
const isUnread = ({ text }: Differing): boolean => unreadIn(readCommand({ raw: text }));
const doubted = (lines: readonly string[]): boolean => lines.includes("?");
const sure = (lines: readonly string[]): readonly string[] => lines.filter((line) => line !== "?");
/** A text with what stands in its words, and what it hands to a shell, left unread. */
const flat = ({ commands, comments }: ParsedCommand): ParsedCommand => ({ comments, commands: commands.map((one) => (one.is === "unread" ? one : { ...one, substituted: [], runs: null })) });
/** A text with what `find` runs left unread. */
const withoutFind = ({ commands, comments }: ParsedCommand): ParsedCommand =>
  ({ comments, commands: commands.map((one) => (one.is === "unread" || one.runs === null ? one : { ...one, runs: doer(one).name === "find" ? null : withoutFind(one.runs) })) });
const flatly = ({ text, shell, again }: Differing): Pick<Differing, "shell" | "own"> => ({ shell, own: again(flat(readCommand({ raw: text }))) });

/** Why the new code is in doubt of a text. */
const whys = ({ text }: Differing): ReadonlySet<FileDoubt["why"]> => new Set(filesTouched(commandsRun(readCommand({ raw: text }), { folder: "/w", variables: { HOME: "/h" } })).doubts.map(({ why }) => why));
const only = (why: FileDoubt["why"]) => where((one) => !doubted(one.shell) && whys(one).has(why) && whys(one).isSubsetOf(new Set(["folder-not-known", "does-more"])) && Bun.deepEquals(one.shell, sure(one.own)));
const certainly = ({ text, shell, again }: Differing): Pick<Differing, "shell" | "own"> => ({ shell, own: again(readCommand({ raw: text }), (kind) => kind !== "perhaps-test-run") });

const NOT_READ = "no shell reads the whole of the text, and each of the two guesses on";
const INNER = "the shell does not look into a word, or into a text that is handed to a shell";
const PERHAPS = "a script whose name only the shell knows is perhaps a test, and the shell says it is none";
const PLUS = "the shell does not know the options of a shell that begin with a `+`";
const PARTED = "the shell parts a word at the end of a line where a `\\` takes that end away";
const MISSED = "the shell misses what runs, by another name of an input, by what a whole group reads, or behind words of a program it does not know";
/** The new code says all the shell says, and more: a line that names no command, or an option for one, is what the shell says where it missed one. */
const isMissed = where(({ text, shell, own }) => FED.some((one) => one === text) && own.length >= shell.length && shell.every((line) => own.includes(line) || / none$|^--·/.test(line)));
const LONE = "the shell takes a `-` or a `+` that stands alone for the script a shell is given";
const ITS_OPTIONS = "the shell takes the value of a shell's own option for the script or the text, or a word for its script where the shell reads none";
const isOptions = where(({ text }) => /(?:^|\| )bash (?:-o[a-z]|\+c|-s|-C)/.test(text));
const isLone = where(({ text }) => /^bash [-+] /.test(text));
const isPlus = where(({ text }) => /\bbash \+\w/.test(text));

const CAUSES: readonly Cause[] = [
  { of: "words", name: "the shell drops a backslash in double quotes that stands for itself", shown: 40, without: both((lines) => lines.map((line) => line.replaceAll("\\", ""))) },
  { of: "words", name: "the shell leaves the patterns of a `case` out", shown: 12, without: both((lines) => lines.map((line) => line.replace(/^case·.*$/s, "case"))) },
  { of: "words", name: "the shell parts the words of an array, and takes their quotes", shown: 1, without: both((lines) => lines.map((line) => (/^\w+\+?=\(/.test(line) ? line.replaceAll(/["· ]/g, "") : line))) },
  { of: "words", name: "the shell parts a `${ }` at a blank in it", shown: 1, without: both((lines) => lines.map((line) => line.replaceAll(/\$\{[^}]*\}/g, (held) => held.replaceAll("·", " ")))) },
  { of: "words", name: "the shell leaves what feeds a command behind one whose name begins with k", shown: 3, without: ({ shell, own }) => ({ shell: shell.map((line) => (line.startsWith("k") ? line.replace(/\x1e.*$/s, "") : line)), own }) },
  { of: "words", name: "the shell puts a blank for the character it keeps words apart by", shown: 2, without: both((lines) => lines.map((line) => line.replaceAll("\x1f", " "))) },
  { of: "words", name: "the shell loses what follows a here-document that opens a bracket", shown: 1, without: where(({ text, shell, own }) => /(?<!<)<<(?!<)/.test(text) && shell.length < own.length && shell.every((line, at) => line === own[at])) },
  { of: "words", name: "the shell leaves out what `find` runs", shown: 11, without: ({ text, shell, again }) => ({ shell, own: again(withoutFind(readCommand({ raw: text }))) }) },
  { of: "words", name: NOT_READ, shown: 29, without: where(isUnread) },
  { of: "words", name: MISSED, shown: 13, without: isMissed },
  { of: "words", name: ITS_OPTIONS, shown: 2, without: isOptions },

  { of: "files", name: "the shell takes the value of an option for a path, where the option stands in one word with others", shown: 17, without: ({ text, shell, own }) => ({ shell: text.includes("mkdir -pm 700") ? shell.filter((line) => line !== "W /w/700") : shell, own }) },
  { of: "files", name: ITS_OPTIONS, shown: 1, without: isOptions },
  { of: "files", name: "the new code names an option that stands behind a file too, for some programs take it for one", shown: 8, without: both((lines) => lines.filter((line) => !/^\w+ \/w\/-/.test(line))) },
  { of: "files", name: "both doubt, and the new code names what is sure beside it", shown: 175, without: where(({ shell, own }) => doubted(shell) && doubted(own) && sure(shell).every((line) => own.includes(line))) },
  { of: "files", name: "the shell doubts what the new code reads", shown: 28, without: where(({ shell, own }) => doubted(shell) && !doubted(own) && sure(shell).every((line) => own.includes(line))) },
  { of: "files", name: "no shell reads the whole of the text, and the new code alone doubts it", shown: 24, without: where((one) => isUnread(one) && !doubted(one.shell) && doubted(one.own) && one.shell.every((line) => one.own.includes(line))) },
  { of: "files", name: "the new code alone doubts a `cd` with two words", shown: 10, without: only("folder-not-known") },
  { of: "files", name: "the new code alone doubts an option the program does not have", shown: 3, without: only("does-more") },
  { of: "files", name: "the shell takes a program named `then` for the word of an `if`", shown: 1, without: where(({ text, own }) => /^env A=1 then /.test(text) && doubted(own)) },

  { of: "files", name: "the new code knows no folder where a way out was taken for certain", shown: 2, without: where(({ text, own }) => /(?:^|[;\n] ?)exit 1(?:\n| \|\| |; )/.test(text) && doubted(own)) },

  { of: "places", name: INNER, shown: 83, without: flatly },
  { of: "places", name: "the shell gives up on a move the new code follows", shown: 31, without: ({ shell, own }) => ({ shell, own: own.map((line, at) => (/ moving$/.test(shell[at] ?? "") && / \//.test(line) ? shell[at] ?? "" : line)) }) },
  { of: "places", name: PERHAPS, shown: 4, without: certainly },
  { of: "places", name: PLUS, shown: 1, without: isPlus },
  { of: "places", name: LONE, shown: 2, without: isLone },
  { of: "places", name: MISSED, shown: 3, without: isMissed },
  { of: "places", name: ITS_OPTIONS, shown: 2, without: isOptions },

  { of: "places", name: "the new code knows no folder where a way out was taken for certain", shown: 1, without: where(({ text, own }) => /(?:^|[;\n] ?)exit 1(?:\n| \|\| |; )/.test(text) && own.some((line) => line.endsWith(FAR))) },

  { of: "kinds", name: INNER, shown: 4, without: flatly },
  { of: "kinds", name: "of a text that is handed to a shell the shell names one kind alone", shown: 1, without: where(({ text, shell, own }) => /\bbash -c /.test(text) && shell.length === 1 && shell.every((kind) => own.includes(kind))) },
  { of: "kinds", name: PERHAPS, shown: 4, without: certainly },
  { of: "kinds", name: LONE, shown: 2, without: isLone },
  { of: "kinds", name: ITS_OPTIONS, shown: 3, without: isOptions },
  { of: "kinds", name: PLUS, shown: 1, without: isPlus },
  { of: "kinds", name: "the shell takes `run.sh` for the runner of the tests in any folder, once one was changed", shown: 1, without: where(({ text, own }) => /\|\| bash run\.sh/.test(text) && !own.includes("suite")) },
  { of: "kinds", name: NOT_READ, shown: 1, without: where(isUnread) },

  { of: "git", name: PARTED, shown: 1, without: where(({ text }) => text.includes("\\\n")) },
  { of: "git", name: "the shell gives a remote only the shell knows as it was typed", shown: 1, without: both((lines) => lines.map((line) => line.replace(/^push \$\w+ /, "push  "))) },
  { of: "git", name: "the shell gives a reference only the shell knows as it was typed, beside the one it cannot name", shown: 20, without: ({ shell, own }) => ({ shell: shell.map((line) => line.replace(/ (\$\w+):\1 /, " ")), own }) },
  { of: "git", name: NOT_READ, shown: 1, without: where(isUnread) },
  { of: "git", name: "the shell does not know a command of git's that is typed in another case", shown: 1, without: where(({ text, shell }) => /\bgit PUSH\b/.test(text) && shell.length === 0) },
  { of: "git", name: MISSED, shown: 12, without: isMissed },
];

/** The fewest causes that, taken away one after the other, leave the two the same. Undefined where no one and no two of them do. */
function causesOf(answer: Answer, one: Differing): readonly string[] | undefined {
  const own = CAUSES.filter(({ of }) => of === answer);
  const ways = [...own.map((cause) => [cause]), ...own.flatMap((first, at) => own.slice(at + 1).map((second) => [first, second]))];
  return ways.find((way) => {
    const left = way.reduce<Differing>((at, { without }) => ({ ...at, ...without(at) }), one);
    return Bun.deepEquals(left.shell, left.own);
  })?.map(({ name }) => name);
}
// ---- the comparison

/** The new code with one fault for each answer, of a kind that could be made in it. */
const FAULTS: Readonly<Record<Answer, (right: readonly string[]) => readonly string[]>> = {
  words: (lines) => lines.map((line) => line.replace(/·-[^·]*/, "")),
  files: (lines) => lines.filter((line) => !line.startsWith("D ")),
  places: (lines) => lines.map((line) => line.replace(/ \/.*$/, " /w")),
  kinds: (lines) => lines.filter((kind) => kind !== "check"),
  git: (lines) => lines.map((line) => line.replace(/^(push \S*) 1/, "$1 0")),
};

/** What is left of the differences of one answer when those with a known cause are taken out, and how often each cause was met. */
function sorted(said: readonly (readonly [text: string, shell: Answers])[], answer: Answer, heard: (own: readonly string[]) => readonly string[]): { readonly unknown: readonly string[]; readonly met: Readonly<Record<string, number>> } {
  const unknown: string[] = [];
  const met = Object.fromEntries(CAUSES.filter(({ of }) => of === answer).map(({ name }) => [name, 0]));
  for (const [text, { [answer]: shell }] of said) {
    const again: Differing["again"] = (parsed, counts) => heard(saidOf(parsed, counts)[answer]);
    const own = again(readCommand({ raw: text }));
    if (Bun.deepEquals(shell, own)) continue;
    const causes = causesOf(answer, { text, shell, own, again });
    if (causes === undefined) unknown.push(`${JSON.stringify(text)}\n  shell    ${shell.join(" | ")}\n  new code ${own.join(" | ")}`);
    for (const name of causes ?? []) met[name] = (met[name] ?? 0) + 1;
  }
  return { unknown, met };
}

describe("COMMAND", () => {
  /** Several shells side by side, since each input has one started for every reading. */
  const SHELLS = 6;
  const WAIT = 360_000;
  let asked: Promise<readonly (readonly [string, Answers])[]> | undefined;
  const ask = async (): Promise<readonly (readonly [string, Answers])[]> => {
    const size = Math.ceil(INPUTS.length / SHELLS);
    const answers = await Promise.all(Array.from({ length: SHELLS }, (_, at) => shellAnswers({ commit: FINAL_BUILD, load: LOAD, ask: ASK, inputs: INPUTS.slice(at * size, (at + 1) * size), given: (text) => ({ args: [text] }), read: ({ out }) => shells(out) })));
    return answers.flat().map(({ input, value }) => [input, value]);
  };
  const shell = (): Promise<readonly (readonly [string, Answers])[]> => (asked ??= ask());

  test("the commands of the shell's tests are there, and the shell has much to say of them", async () => {
    const said = await shell();
    const told = (answer: Answer, holds: RegExp): number => said.filter(([, answers]) => answers[answer].some((line) => holds.test(line))).length;
    expect({
      collected: collected().length, words: told("words", /./), deletes: told("files", /^D /), writes: told("files", /^W /), reads: told("files", /^RR? /), doubts: told("files", /^\?/),
      places: told("places", / \//), tests: told("kinds", /^suite$/), heavy: told("kinds", /^(?:browser|compile|check)$/), pushes: told("git", /^push /), stages: told("git", /^add/),
    }).toEqual({ collected: 1396, words: 2251, deletes: 165, writes: 333, reads: 326, doubts: 1919, places: 711, tests: 298, heavy: 98, pushes: 287, stages: 39 });
  }, WAIT);
  const TITLES = {
    words: "the words of each simple command", files: "the files the commands touch", places: "where the first test and the first command of git's run", kinds: "the kind of each command", git: "what a push sends and what a commit takes in",
  } as const satisfies Readonly<Record<Answer, string>>;
  for (const answer of ["words", "files", "places", "kinds", "git"] as const) {
    test(`${TITLES[answer]}: every difference has a cause that is known, and as many inputs show it as is said`, async () => {
      const { unknown, met } = sorted(await shell(), answer, (own) => own);
      expect(unknown.join("\n")).toBe("");
      expect(met).toEqual(Object.fromEntries(CAUSES.filter(({ of }) => of === answer).map(({ name, shown }) => [name, shown])));
    }, WAIT);
    test(`${TITLES[answer]}: the fault kept beside it is told of`, async () => {
      expect(sorted(await shell(), answer, FAULTS[answer]).unknown).not.toEqual([]);
    }, WAIT);
  }
});

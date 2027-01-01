// The list of the shell's refusals, questions and tellings, held to the shell itself: the places are found again in the final
// build, and must be the lines of its files. The finder is held to small pieces of shell written out here.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { FINAL_BUILD } from "../tools/ts/recorded.ts";
import { ROOT } from "../tools/ts/sandbox.ts";
import { MODULES } from "../tools/ts/modules.ts";
import { type List, type Lists, LISTS, readLists } from "../tools/ts/place-lists.ts";
import { commandsOf, deal, findPlaces, lineOf, type Place, placesIn } from "../tools/ts/shell-places.ts";

/** The places of one planted file, each as `<line> <function> <kind> <what it says>`. */
const placesOf = (text: string, file = "hooks/planted.sh"): readonly string[] =>
  placesIn([commandsOf(file, text)]).map(({ line, fn, kind, said }) => `${line} ${fn === "" ? "-" : fn} ${kind} ${said}`);

describe("COMMANDS", () => {
  const read = (text: string): readonly string[] => commandsOf("planted.sh", text).map(({ line, fn, words }) => `${line} ${fn} ${words.join(" ¦ ")}`);

  test("each command is read with its line, its function and its words as they are written", () => {
    expect(read(`first a 'b c' "d $e"\nf() {\n  second && third; }\nfourth # not this\n`)).toEqual([
      `1  first ¦ a ¦ 'b c' ¦ "d $e"`, "3 f second", "3 f third", "4  fourth",
    ]);
  });
  test("a command in a substitution, an arm of a case, a subshell and a loop is a command; what is between quotes is not", () => {
    expect(read(`case "$x" in\n  a|b) one ;;\n  (*) two ;;\nesac\n( three )\nfor i in $(four); do five "$(six \`seven\`)"; done\n[[ $x = "eight nine" ]] || echo 'ten; eleven'\n`)).toEqual([
      "2  one", "3  two", "5  three", "6  four", "6  five ¦ \"$(six `seven`)\"", "6  six ¦ `seven`", "6  seven", "7  echo ¦ 'ten; eleven'",
    ]);
  });
  test("a here-document and what a loop is handed are among the words of the command that reads them", () => {
    expect(read(`cat >&2 <<EOF\nfirst line\nsecond $(made) line\nEOF\nwhile read -r line; do use "$line"; done <<< "$given"\nlast\n`)).toEqual([
      "1  cat ¦ first line\nsecond $(made) line\n", "3  made", '5  read ¦ -r ¦ line ¦ "$given"', '5  use ¦ "$line"', "6  last",
    ]);
  });
  test("a text that does not end is refused with its line", () => {
    expect(() => read(`one\ntwo "three\n`)).toThrow("planted.sh:3: no end to the quoted text");
  });
});

describe("FOUND", () => {
  test("a call of a refusing, an asking and a telling function is a place, and a list of names that goes into one is none", () => {
    expect(placesOf(`KINDS="build review release doc"\nwall() {\n  fold_block exit2 push "main is protected" "push it yourself" ""\n}\nfold_ask "Push this tag?"\nfold_context "this command belongs in a subagent"\ndie "$1 is none of $KINDS"\n`)).toEqual([
      `3 wall refuses fold_block exit2 push "main is protected" "push it yourself" ""`,
      `5 - asks fold_ask "Push this tag?"`,
      `6 - tells fold_context "this command belongs in a subagent"`,
      `7 - refuses die "$1 is none of $KINDS"`,
    ]);
  });
  test("a sentence that goes into a refusal by a variable, by a function's output or by an argument is a place", () => {
    expect(placesOf([
      `why="the branch is protected here"`, `other="the branch is free to take"`, `die "$why"`, `use "$other"`,
      `reason() { printf 'the row is not in the table'; }`, `free() { printf 'the row is in the table'; }`, `die "$(reason)"`, `use "$(free)"`,
      `no() { die "$1"; }`, `no "a task names no file" "it is not the first word"`, `yes "a task names one file"`, "",
    ].join("\n"))).toEqual([
      `1 - refuses why="the branch is protected here"`, `3 - refuses die "$why"`, `5 reason refuses printf 'the row is not in the table'`,
      `7 - refuses die "$(reason)"`, `9 no refuses die "$1"`, `10 - refuses no "a task names no file" "it is not the first word"`,
    ]);
  });
  test("a printed sentence is a refusal by its own word or by the failure straight after it", () => {
    expect(placesOf(`echo "close: refused, the run is open" >&2\nprintf '%s\\n' "the file is not here"; exit 2\necho "the file is here now"; exit 0\n[ -f a ] && echo "the file was made" || exit 1\nsay "REFUSED reason=no-tree"\nsay "READY reason=a-tree"\n`)).toEqual([
      `1 - refuses echo "close: refused, the run is open"`, `2 - refuses printf '%s\\n' "the file is not here"`, `5 - refuses say "REFUSED reason=no-tree"`,
    ]);
  });
  test("in a program of awk each line with a sentence of its own is a place, and the program is none", () => {
    expect(placesOf(`die "$(awk -v n=1 '\n  function bad(m) { print m }\n  $1 == "row" { kept["kind of row"] = 1 }\n  $2 == "" { bad("row " $1 " names no file") }\n  END { print n }' "$plan")"\n`)).toEqual([
      `1 - refuses die "$(awk -v n=1 '\n  function bad(m) { print m }\n  $1 == "row" { kept["kind of row"] = 1 }\n  $2 == "" { bad("row " $1 " names no file") }\n  END { print n }' "$plan")"`,
      `3 - refuses $1 == "row" { kept["kind of row"] = 1 }`,
      `4 - refuses $2 == "" { bad("row " $1 " names no file") }`,
    ]);
  });
  test("a quote in a regular expression of awk begins no text, wherever the expression stands", () => {
    const lines = [`/^"/ { bad("no quote may begin a row") }`, `$1 !~ /\\/"/ { bad("a row names no folder") }`, `match($1, /["]/) && !/"$/ { bad("the last quote is not there") }`];
    expect(placesOf(`die "$(awk '\n  ${lines.join("\n  ")}\n  { print }' "$plan")"\n`).slice(1)).toEqual(lines.map((line, at) => `${at + 2} - refuses ${line}`));
  });
  test("a table of questions gives a place a row", () => {
    expect(placesOf(`ACTS='merge\tkept\tMerge this pull request?\ntag\tkept\tPut this tag on the host?\nlist\tfree\t-\nshow\tfree\t-\nlook\tfree\t-'\nwhile read -r a b question; do :; done <<< "$ACTS"\nfold_ask "$question"\n`)).toEqual([
      `1 - asks ACTS='merge\tkept\tMerge this pull request?`, `2 - asks tag\tkept\tPut this tag on the host?`, `7 - asks fold_ask "$question"`,
    ]);
  });
  test("what a hook hands to Claude as context is told, and what the session's first hook prints is such a hand", () => {
    const text = `printf 'bionic: this session works on %s\\n' "$plan"\njq -n --arg c "$said" '{hookSpecificOutput: {additionalContext: $c}}'\n`;
    const jq = `2 - tells jq -n --arg c "$said" '{hookSpecificOutput: {additionalContext: $c}}'`;
    expect(placesOf(text, "hooks/session-start.sh")).toEqual([`1 - tells printf 'bionic: this session works on %s\\n' "$plan"`, jq]);
    expect(placesOf(text)).toEqual([jq]);
  });
  test("an answer that denies is a refusal and one that allows is not; values given together are one sentence, as are the same words twice on a line", () => {
    expect(placesOf(`_pa_finish deny-fix "the path is outside" "write it inside"\n_pa_finish allow "every effect is inside"\nFACT="the plan has no goal"\nFIX="write a goal in it"\ndie "$FACT" "$FIX"\n[ -n "$1" ] || usage; [ -n "$2" ] || usage\n`)).toEqual([
      `1 - refuses _pa_finish deny-fix "the path is outside" "write it inside"`, `3 - refuses FACT="the plan has no goal"\nFIX="write a goal in it"`,
      `5 - refuses die "$FACT" "$FIX"`, "6 - refuses usage",
    ]);
  });
});

describe("DEALT", () => {
  const found = findPlaces();
  const lists = readLists();
  /** The files with the lines of one of them changed. */
  const changed = (list: List, lines: (was: readonly string[]) => readonly string[]): Lists => new Map([...lists, [list, lines(lists.get(list) ?? [])]]);
  const [line = ""] = lists.get("permissions") ?? [];
  const at = (one: string): string => one.split("\t").slice(0, 5).join("\t");

  test("the places found again in the final build are the lines of the files, each in one file, and none waits for its module", () => {
    expect(readdirSync(join(ROOT, "rules/shell-places")).sort()).toEqual(LISTS.map((list) => `${list}.tsv`).sort());
    expect(deal(found, lists)).toEqual(lists);
    expect(lists.get("unplaced")).toEqual([]);
    expect(MODULES.filter((module) => lists.get(module)?.length === 0)).toEqual([]);
    expect(new Set(found.map(({ kind }) => kind))).toEqual(new Set(["refuses", "asks", "tells"]));
  });
  test("it finds a place taken out of a file, one that stands in two, one of another line and one the shell does not have", () => {
    const out = changed("permissions", (was) => was.slice(1));
    expect(deal(found, out).get("unplaced")).toEqual([`${at(line)}\t`]);
    for (const wrong of [
      out,
      changed("plan", (was) => [line, ...was]),
      changed("permissions", ([, ...rest]) => [line.replace(/\t\d+\t/, "\t1\t"), ...rest]),
      changed("permissions", ([, ...rest]) => [line.replace(/\t[0-9a-f]{12}\t/, "\t000000000000\t"), ...rest]),
      changed("permissions", (was) => [...was, line.replace(/\t[0-9a-f]{12}\t/, "\t000000000000\t")]),
    ]) expect(deal(found, wrong)).not.toEqual(wrong);
  });
  test("what carries a place, written into its last column, stays with it when its line moves", () => {
    const place: Place = { file: "hooks/a.sh", line: 5, fn: "f", kind: "refuses", said: 'die "the same words"' };
    const only = (lines: readonly (readonly [List, readonly string[]])[]): Lists => new Map([...LISTS.map((list) => [list, []] as const), ...lines]);
    const was = only([["plan", [`${lineOf({ ...place, line: 9 })}\tplan-has-a-goal`]], ["run", [`${lineOf(place)}\tno-rule a usage error`]]]);
    expect(deal([place, { ...place, line: 9 }], was)).toEqual(was);
    expect(deal([{ ...place, line: 7 }, { ...place, line: 11, said: "other words" }], was)).toEqual(only([
      ["plan", [`${lineOf({ ...place, line: 7 })}\tplan-has-a-goal`]], ["unplaced", [`${lineOf({ ...place, line: 11, said: "other words" })}\t`]],
    ]));
  });
  test("it finds in the real shell a sentence of each way a sentence reaches a person or Claude", () => {
    const has = (file: string, kind: Place["kind"], words: string): boolean => found.some((one) => one.file.endsWith(file) && one.kind === kind && one.said.includes(words));
    const known: readonly (readonly [string, Place["kind"], string])[] = [
      ["lib/walls.sh", "refuses", "this is a force push"], // the refusing function itself
      ["lib/plan-read.sh", "refuses", "the artifact has no ## Goal section"], // a line of awk, read in a loop, kept in a variable
      ["lib/units.sh", "refuses", "names no row in the table"], // a line of awk inside an assignment
      ["lib/cmd-class.sh", "refuses", "a quote inside a parameter expansion"], // after a regular expression of awk that holds one quote
      ["lib/write-gate.sh", "refuses", "this artifact declares no governing skill"], // variables of another file's refusal
      ["lib/dispatch.sh", "refuses", "the prompt names no brief file of row"], // an argument of a wrapper
      ["lib/context.sh", "refuses", "the wall ran out of time before it judged"], // the late answer
      ["lib/grant.sh", "refuses", "the answer could not be written to the answer log"], // the denial of a permission request
      ["scripts/spawn-worktree.sh", "refuses", "REFUSED reason=no-scratch"], // the shell's word alone
      ["lib/acts.sh", "asks", "Put this tag on the code host, where everyone sees it?"], // a row of the table of questions
      ["hooks/session-start.sh", "tells", "this session is not bound to it"], // the printed context
      ["hooks/poker/tick.sh", "tells", "tick_owe LANDED"], // an action due
    ];
    expect(known.filter((one) => !has(...one))).toEqual([]);
    expect(has("lib/acts.sh", "asks", "a question no one wrote")).toBe(false);
  });
});

// A table's heading tells its reader which build its words were read from, so it names the one tools/record/COMMIT holds.
describe("NAMED", () => {
  const short = FINAL_BUILD.slice(0, 9);
  const headed = (text: string): string | undefined => /\bat commit\s+`?([0-9a-f]{9})\b/.exec(text)?.[1];

  test("each table that names the shell's commit in its heading names the final build", () => {
    for (const table of ["rules/differences.md", "rules/jobs.tsv"]) {
      const text = readFileSync(join(ROOT, table), "utf8");
      expect({ table, commit: headed(text) }).toEqual({ table, commit: short });
      expect(headed(text.replace(short, "000000000"))).toBe("000000000");
    }
  });
});

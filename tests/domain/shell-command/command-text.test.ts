// The reader of a command's text: what it says of each form a command can have, and that what it cannot read is never an empty command.
// What a command is read as is shown in a short form of its own, so that a whole command is one line of a table.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import type { Compound } from "../../../payload/ts/core/command-words.ts";
import { readCommand } from "../../../payload/ts/domain/shell-command/command-text.ts";
import type { Argument, ParsedCommand, ShellCommand, Unread } from "../../../payload/ts/domain/shell-command/types.ts";
import { rules } from "../../../payload/ts/domain/shell-command/rules.ts";
import { some } from "../../support/seeded.ts";

const ENDS = { line: "", and: " &&", or: " ||", pipe: " |", background: " &" } as const;
const MARKS = { read: "<", write: ">", append: ">>", "here-text": "<<", "join-descriptor": ">&" } as const;

/** A word that is given as it stands, in quotes where it holds a blank; one the shell fills in after a `?`, as it was typed. */
const argument = (one: Argument): string => (one.is === "unread" ? `?${one.word.text}` : /^[^\s"?]+$/.test(one.value) ? one.value : JSON.stringify(one.value));
const unread = (text: string, { from, to, why }: Unread): string => `{${why}: ${text.slice(from, to)}}`;

function command(text: string, one: ShellCommand): string {
  const words = [
    ...one.assignments.map(({ name, value }) => `${name}=${argument(value)}`),
    ...one.prefixes.map(({ program, arguments: own }) => `[${[program, ...own].map(argument).join(" ")}]`),
    ...[...(one.program === null ? [] : [one.program]), ...one.arguments].map(argument),
    ...one.redirections.map(({ descriptor, does, target }) => `${descriptor ?? ""}${MARKS[does]}${argument(target)}`),
    ...one.substituted.map((inner) => `$(${shown(text, inner)})`),
    ...(one.runs === null ? [] : [`runs(${shown(text, one.runs)})`]),
  ];
  return `${one.negated ? "NOT " : ""}${words.join(" ")}${ENDS[one.end]}`;
}

/** All that was read of a text, a command or a place that was not read after another. */
const shown = (text: string, { commands }: ParsedCommand): string => commands.map((one) => (one.is === "unread" ? unread(text, one) : command(text, one))).join(" ; ");
const read = (raw: string): ParsedCommand => readCommand({ raw });
const said = (raw: string): string => shown(raw, read(raw));

type Cases = readonly (readonly [what: string, text: string, read: string])[];
const holds = (cases: Cases): void => {
  test.each(cases)("%s", (_, text, expected) => {
    expect(said(text)).toBe(expected);
  });
};

describe("the commands of a text, in their order", () => {
  holds([
    ["one command and its words", "git commit -m 'a b'", "git commit -m \"a b\""],
    ["each mark that ends one", "a; b && c || d | e |& f & g\nh", "a ; b && ; c || ; d | ; e | ; f & ; g ; h"],
    ["a mark with no blank round it", "a;b&&c", "a ; b && ; c"],
    ["a command that goes on after the mark, past a comment", "a && # why\n\n b", "a && ; b"],
    ["a line that goes on", "a \\\n  b", "a b"],
    ["a `\\` with nothing after it", "a\\; b\\", "a; b"],
    ["an empty text", "", ""],
    ["a text of blanks and lines", " \n\t\n", ""],
    ["a `!` before a command", "! a b && c", "NOT a b && ; c"],
    ["a carriage return, which is a character like another", "ls a\r", "ls \"a\\r\""],
  ]);

  test("each has its place in the text", () => {
    const text = " a 'b' && c > d # e";
    expect(read(text).commands.map(({ from, to }) => text.slice(from, to).trim())).toEqual(["a 'b'", "c > d"]);
  });
});

describe("the words a command is given", () => {
  holds([
    ["quotes of each kind, and quotes side by side", "a 'b c' \"d \\\" e\" f\\ g h'i'\"j\" ''", "a \"b c\" \"d \\\" e\" \"f g\" hij \"\""],
    ["what single quotes keep the shell from filling in", "a '$b' '`c`' '*' \\$d \\~ \"\\$e\" '{f,g}'", "a $b `c` * $d ~ $e {f,g}"],
    ["a variable", "a $b \"$c\" ${d} \"${e:-f}\" $1 $? \"$@\"", "a ?$b ?\"$c\" ?${d} ?\"${e:-f}\" ?$1 ?$? ?\"$@\""],
    ["a pattern of file names", "rm *.txt a?c [ab]c @(a|b)", "rm ?*.txt ?a?c ?[ab]c ?@(a|b)"],
    ["a list in braces", "rm {a,b} c{1..3}", "rm ?{a,b} ?c{1..3}"],
    ["braces that are no list, and brackets that are no pattern", "git diff HEAD@{1} {} [ a", "git diff HEAD@{1} {} [ a"],
    ["a home folder, where the shell knows one", "cd ~ ~/a ~me/b a~b \"~/c\"", "cd ?~ ?~/a ?~me/b a~b ~/c"],
    ["a sum", "a $((1 + 2)) $[3]", "a ?$((1 + 2)) ?$[3]"],
    ["a `$` that is none of these", "a $ b$ \"$\"", "a $ b$ $"],
    ["quotes whose characters are written by name or number", "a $'b\\tc\\'d' $'\\x41\\102\\u0043\\U44\\cA'", "a \"b\\tc'd\" ABCD\u0001"],
    ["quotes with a `$` before them", "a $\"b c\"", "a \"b c\""],
    ["a `#` in a word, which begins no comment", "a b#c 'd' #e", "a b#c d"],
    ["the folder a shell has in a home's place, in an assignment", "PATH=~/a:~/b c", "PATH=?~/a:~/b c"],
    ["an array", "a=(b \"c d\") e=()", "a=?(b \"c d\") e=?()"],
  ]);

  test("a word with a part the shell fills in says where, and with what", () => {
    const [one] = read("rm \"$HOME\"/a-*").commands;
    const word = one?.is === "command" ? one.arguments[0]?.word : undefined;
    expect(word?.holds.map(({ by, from, to, read: inner }) => [by, from, to, inner.text])).toEqual([["$", 4, 9, "HOME"], ["*", 13, 14, "*"]]);
    expect(word?.read.text).toBe("$HOME/a-*");
    const [sum] = read("((a > 1))").commands;
    expect(sum?.is === "command" ? sum.arguments[0]?.word.holds.map((held) => held.read.text) : undefined).toEqual(["a > 1"]);
  });
});

describe("assignments", () => {
  holds([
    ["before a command", "A=1 B='c d' e f=g", "A=1 B=\"c d\" e f=g"],
    ["alone", "A=1", "A=1"],
    ["of a command's output", "A=$(b c)", "A=?$(b c) $(b c)"],
    ["added to, and of one member", "A+=b C[1]=d e", "A=b C=d e"],
    ["in quotes, which is none", "'A=1' b", "A=1 b"],
    ["after `env`", "env -i A=1 B=2 c", "A=1 B=2 [env -i] c"],
  ]);
});

describe("redirections", () => {
  holds([
    ["of each kind", "a <b >c >>d 2>e >|f <>g &>h &>>i", "a <b >c >>d 2>e >f >g >h >>i"],
    ["one descriptor to another, and one that is closed", "a 2>&1 <&3 >&- 2>&4-", "a 2>&1 >&3 >&- 2>&4-"],
    ["both outputs, in the older form", "a >& b", "a >b"],
    ["between the words, and before the program", ">a b c<d e", "b c e >a <d"],
    ["a target the shell fills in", "a > \"$b/c\" >&$d", "a >?\"$b/c\" >?$d"],
    ["of no command", "> a", ">a"],
    ["of a whole group, which is a command of its own", "{ a; b; } > c; d", "a ; b ; >c ; d"],
    ["a number that stands apart is a word", "a 2 > b", "a 2 >b"],
    ["with no target, which the shell refuses", "a > ; b", "a ; {not-understood: > } ; b"],
  ]);
});

describe("here-documents", () => {
  holds([
    ["a text, and the command after it", "cat <<END | a\nb; c\nEND\nd", "cat <<\"b; c\\n\" | ; a ; d"],
    ["one the shell fills in", "cat <<END\n$a \\$b $(c d)\nEND", "cat <<?$a \\$b $(c d)\n $(c d)"],
    ["one in quotes, which it does not", "cat <<'END'\n$a $(c d)\nEND", "cat <<\"$a $(c d)\\n\""],
    ["with its tabs taken off", "cat <<-END\n\ta\n\tEND\nb", "cat <<\"a\\n\" ; b"],
    ["two in one line, in their order", "a <<X 3<<Y\n1\nX\n2\nY\nb", "a <<\"1\\n\" 3<<\"2\\n\" ; b"],
    ["with no end, which is all that follows", "cat <<END\na\nb", "cat <<\"a\\nb\""],
    ["a line that goes on, which is no end", "cat <<END\na\\\nEND\nEND\nb", "cat <<\"aEND\\n\" ; b"],
    ["whose lines never come", "cat <<END", "cat <<END ; {never-closed: cat <<END}"],
    ["inside a command whose output is taken", "a \"$(cat <<END\nit's ) \"b\nEND\n)\" c", "a ?\"$(cat <<END\nit's ) \"b\nEND\n)\" c $(cat <<\"it's ) \\\"b\\n\")"],
    ["a text in one word", "cat <<< 'a b'", "cat <<\"a b\""],
    ["of no command", "<<END\na\nEND", "<<\"a\\n\""],
  ]);
});

describe("comments", () => {
  test("a comment is a comment and no command", () => {
    const text = "a # don't; git push\nb; # c\n#d\ne f#g";
    expect(said(text)).toBe("a ; b ; e f#g");
    expect(read(text).comments.map(({ from, to }) => text.slice(from, to))).toEqual(["# don't; git push", "# c", "#d"]);
  });
  holds([
    ["inside a command whose output is taken", "a $(b # )'\n c)", "a ?$(b # )'\n c) $(b ; c)"],
    ["what stands on the line before it is read whole", "git push # --dry-run", "git push"],
  ]);
});

describe("commands that stand in a word", () => {
  holds([
    ["in each form", "a $(b) `c` <(d) >(e)", "a ?$(b) ?`c` ?<(d) ?>(e) $(b) $(c) $(d) $(e)"],
    ["in double quotes", "a \"b $(c \"d e\") `f \\\"g h\\\"`\"", "a ?\"b $(c \"d e\") `f \\\"g h\\\"`\" $(c \"d e\") $(f \"g h\")"],
    ["in each other", "a $(b $(c; d) `e \\`f\\``)", "a ?$(b $(c; d) `e \\`f\\``) $(b ?$(c; d) ?`e \\`f\\`` $(c ; d) $(e ?`f` $(f)))"],
    ["in a variable's other value, a sum, an array and a pattern", "a ${b:-$(c)} $((1 + $(d))) $[$(e)]; f=($(g)); h @(i|$(j))", "a ?${b:-$(c)} ?$((1 + $(d))) ?$[$(e)] $(c) $(d) $(e) ; f=?($(g)) $(g) ; h ?@(i|$(j)) $(j)"],
    ["in a redirection's target", "a > $(b)", "a >?$(b) $(b)"],
    ["with brackets and quotes of their own", "a $( (b ')'; c) ) d", "a ?$( (b ')'; c) ) d $(b ) ; c)"],
    ["with a `case`, whose `)` closes nothing", "a $(case b in c) d;; esac) e", "a ?$(case b in c) d;; esac) e $(case b c ; d)"],
    ["a bracket in a bracket, which is no sum", "a $((b); c)", "a ?$((b); c) $(b ; c)"],
  ]);
});

describe("groups, branches, loops and functions", () => {
  holds([
    ["a group of each kind", "(a; b) && { c; }; d", "a ; b ; c ; d"],
    ["a branch", "if a; then b; elif c; then d; else e; fi; f", "a ; b ; c ; d ; e ; f"],
    ["a loop over words", "for x in a $(b); do c \"$x\"; done", "for x in a ?$(b) $(b) ; c ?\"$x\""],
    ["a loop over a sum", "for ((i = 0; i < $(a); i++)); do b; done; c", "for ?((i = 0; i < $(a); i++)) $(a) ; b ; c"],
    ["a loop over a test, with what it reads", "while read -r a; do b; done < c; until d; do e; done", "read -r a ; b ; <c ; d ; e"],
    ["a case, its patterns beside its word", "case $a in b|'c d') e;; (f) g ;& *) h;;& $(i)) ;; esac; j", "case ?$a b \"c d\" f ?* ?$(i) $(i) ; e ; g ; h ; j"],
    ["a case whose last arm has no end", "case a in b) c\nesac\nd", "case a b ; c ; d"],
    ["a test", "[[ -f a && b < c || $d =~ ^(e|f)$ ]] && g; [[ h ]]; i", "[[ -f a && b < c || ?$d =~ ^(e|f)$ ]] && ; g ; [[ h ]] ; i"],
    ["a sum as a command", "((a > 1)) && b", "(( ?((a > 1)) && ; b"],
    ["the shell's words where they are words like others", "echo if then { } done [[ ; 'if' a", "echo if then { } done [[ ; if a"],
    ["a group that is timed", "time { a; }; time (b); time c", "a ; b ; [time] c"],
    ["a function, whose name may hide a program", "ls() { rm a; }; ls", "{not-understood: ls()} ; rm a ; ls"],
    ["a function in the other form", "function f { a; }\nfunction g() (b)\nc", "{not-understood: function f} ; a ; {not-understood: function g()} ; b ; c"],
    ["a loop as the body of a function", "f() for x in a; do b; done; c", "{not-understood: f()} ; for x in a ; b ; c"],
  ]);

  /** The kinds a command stands in, the outermost first, each with what ends it. */
  const inside = (one: Compound | null): readonly string[] => (one === null ? [] : [...inside(one.inside), `${one.kind}${ENDS[one.end]}`]);
  test.each([
    ["(a; { b; } | c) && d", { a: ["subshell &&"], b: ["subshell &&", "group |"], c: ["subshell &&"], d: [] }],
    ["if a; then while b; do c; done & fi; d", { a: ["branch"], b: ["branch", "loop &"], c: ["branch", "loop &"], d: [] }],
    ["f() { a; }; b() c; d", { a: ["function", "group"], c: ["function"], d: [] }],
    ["case x in y) a;; z) (b);; esac || c", { case: [], a: ["case ||"], b: ["case ||", "subshell"], c: [] }],
    ["for x in y; do a; done; { b; } > c; d", { for: [], a: ["loop"], b: ["group"], "": [], d: [] }],
  ] as const)("what each command of `%s` stands in", (text, expected) => {
    const found = read(text).commands.flatMap((one) => (one.is === "command" ? [[one.program === null ? "" : argument(one.program), inside(one.inside)] as const] : []));
    expect(Object.fromEntries(found)).toEqual(expected);
  });

  test("a group of each kind keeps the redirections that stand behind it", () => {
    for (const [text, marks] of [["{ a; } <b >c", ["<b", ">c"]], ["(a) <<< b && c", ["<<<b"]], ["for x in y; do a; done 3<<E\nb\nE", ["<<b\n"]], ["{ a; }; b <c", []], ["a <b; { c; }", []]] as const) {
      const group = read(text).commands.flatMap((one) => (one.is === "command" && one.inside !== null ? [one.inside] : []))[0];
      expect([text, group?.redirections.map(({ mark, target }) => `${mark}${target.read.text}`)]).toEqual([text, [...marks]]);
    }
  });

  test("two commands of one group stand in the same one, and two groups are two", () => {
    const places = read("(a; b); (c)").commands.map((one) => (one.is === "command" ? one.inside : null));
    expect(places[0]).toBe(places[1] ?? null);
    expect(places[2]).not.toBe(places[0]);
  });
});

describe("the programs that start another", () => {
  holds([
    ["each in front of the next, with its own arguments", "sudo -u me -E nice -n 5 timeout -k 1 30s env A=1 git push", "A=1 [sudo -u me -E] [nice -n 5] [timeout -k 1 30s] [env] git push"],
    ["an option with its value in one word", "sudo -ume --user=me nice -5 a", "[sudo -ume --user=me] [nice -5] a"],
    ["options in one word", "sudo -nEu me a", "[sudo -nEu me] a"],
    ["the end of its options", "env -- a -b", "[env --] a -b"],
    ["by a path, and in capitals", "/usr/bin/env SUDO a", "[/usr/bin/env] [SUDO] a"],
    ["with no program after it, which is the program itself", "env; sudo -n; nohup > a", "env ; sudo -n runs({known-only-when-run: sudo}) ; nohup >a"],
    ["a runner of packages", "npx --package p playwright test; uv tool run a; bundle exec rake; python3 -m pytest b; npm run c", "[npx --package p] playwright test ; [uv tool run] a ; [bundle exec] rake ; [python3 -m] pytest b ; npm run c"],
    ["a lock, with its file", "flock -w 5 a.lock b c; lockf -k d e", "[flock -w 5 a.lock] b c ; [lockf -k d] e"],
    ["an option nobody knows among others in one word", "sudo -n@ a", "{not-understood: -n@} ; [sudo -n@] a"],
    ["an option nobody knows, after which the program may be another", "sudo --frob a b", "{not-understood: --frob} ; [sudo --frob] a b"],
    ["xargs, whose program is given more words as it runs", "a | xargs -n 1 rm -f", "a | ; {known-only-when-run: xargs} ; [xargs -n 1] rm -f"],
    ["xargs, which puts them in the place of a word", "a | xargs -I% git push % b/%; a | xargs -I % b %; a | xargs -i b {}", "a | ; [xargs -I%] git push ?% ?b/% ; a | ; [xargs -I %] b ?% ; a | ; [xargs -i] b ?{}"],
  ]);
});

describe("the commands a program starts itself", () => {
  holds([
    ["a text for a shell", "bash -c 'git push; a' b", "bash -c \"git push; a\" b runs(git push ; a)"],
    ["behind options and a program in front", "sudo /bin/sh -e -o pipefail -xc \"a && b\"", "[sudo] /bin/sh -e -o pipefail -xc \"a && b\" runs(a && ; b)"],
    ["a text in a text", "sh -c \"bash -c 'a b'\"", "sh -c \"bash -c 'a b'\" runs(bash -c \"a b\" runs(a b))"],
    ["a third text in a text, which is not read", "sh -c \"sh -c 'sh -c a'\"", "sh -c \"sh -c 'sh -c a'\" runs(sh -c \"sh -c a\" runs(sh -c a runs({not-understood: a})))"],
    ["a text with a part the shell fills in, which may be a command", "bash -c \"a $b\"", "bash -c ?\"a $b\" runs({known-only-when-run: \"a $b\"} ; a ?$b)"],
    ["a text that is all a variable", "bash -c \"$a\"", "bash -c ?\"$a\" runs({known-only-when-run: \"$a\"} ; ?$a)"],
    ["a text another command prints", "bash -c \"$(echo git push)\"", "bash -c ?\"$(echo git push)\" $(echo git push) runs(git push)"],
    ["a text that is in part what another prints, and one that two commands print", "bash -c \"$(echo a) b\"; bash -c \"$(echo a; b)\"", "bash -c ?\"$(echo a) b\" $(echo a) runs({known-only-when-run: \"$(echo a) b\"} ; ?$(echo a) b $(echo a)) ; bash -c ?\"$(echo a; b)\" $(echo a ; b) runs({known-only-when-run: \"$(echo a; b)\"})"],
    ["behind options that take the next word", "bash +o posix --rcfile a -eo pipefail -c b", "bash +o posix --rcfile a -eo pipefail -c b runs(b)"],
    ["a shell in the lines a shell reads, whose own are not known", "sh <<< sh", "sh <<sh runs(sh runs({known-only-when-run: sh}))"],
    ["a pipe into a group, and one out of a group", "echo a | { sh; }; echo a | (b; sh); bash -c '(a) | b; sh' <<< d", "echo a | ; sh runs(a) ; echo a | ; b ; sh runs({known-only-when-run: sh}) ; bash -c \"(a) | b; sh\" <<d runs(a ; b ; sh runs({known-only-when-run: sh}))"],
    ["a text a command prints that is not known", "bash -c \"$(a)\"", "bash -c ?\"$(a)\" $(a) runs({known-only-when-run: \"$(a)\"})"],
    ["eval, which joins its words", "eval git 'push; a'", "eval git \"push; a\" runs(git push ; a)"],
    ["a here-document for a shell", "bash <<'END'\n# a\ngit push\nEND", "bash <<\"# a\\ngit push\\n\" runs(git push)"],
    ["a here-document for a shell that is given words", "bash -s a <<END\nb $c\nEND", "bash -s a <<?b $c\n runs({known-only-when-run: b $c\n} ; b ?$c)"],
    ["a text in one word for a shell", "sh <<< 'a b'", "sh <<\"a b\" runs(a b)"],
    ["what a command prints into a shell", "echo 'git push' | sh; printf '%s\\n' a | sh; cat <<END | sh\nb\nEND", "echo \"git push\" | ; sh runs(git push) ; printf %s\\n a | ; sh runs(a) ; cat <<\"b\\n\" | ; sh runs(b)"],
    ["what goes through `cat` into a shell, and a format with more than words in it", "echo a | cat | cat - | sh; printf 'git %s\\n' push pull | sh; printf '%d' 1 | sh; echo 'a\\nb' | sh", "echo a | ; cat | ; cat - | ; sh runs(a) ; printf \"git %s\\\\n\" push pull | ; sh runs(git push ; git pull) ; printf %d 1 | ; sh runs({known-only-when-run: '%d'} ; %d ; 1) ; echo a\\nb | ; sh runs({known-only-when-run: 'a\\nb'} ; anb)"],
    ["a file's lines, which are a script like another", "cat a | sh; sed -n 1,5p a | sh; cat a - | sh; source <(cat a)", "cat a | ; sh ; sed -n 1,5p a | ; sh ; cat a - | ; sh runs({known-only-when-run: sh}) ; source ?<(cat a) $(cat a)"],
    ["what the program a text runs reads from outside it", "bash -c 'a; sh' <<< b; echo c | env -S sh; bash -c 'a | b; sh' <<< d", "bash -c \"a; sh\" <<b runs(a ; sh runs(b)) ; echo c | ; env -S sh runs(sh runs(c)) ; bash -c \"a | b; sh\" <<d runs(a | ; b ; sh runs({known-only-when-run: sh}))"],
    ["what is not known of a shell's input", "a | sh; sh < b; echo $c | sh; (echo d; echo e) | sh; sh", "a | ; sh runs({known-only-when-run: sh}) ; sh <b runs({known-only-when-run: sh}) ; echo ?$c | ; sh runs({known-only-when-run: $c} ; ?$c) ; echo d ; echo e ; sh runs({known-only-when-run: sh}) ; sh runs({known-only-when-run: sh})"],
    ["a shell that reads what a command prints", "bash <(echo a); source <(b); bash < <(echo c)", "bash ?<(echo a) $(echo a) runs(a) ; source ?<(b) $(b) runs({known-only-when-run: <(b)}) ; bash <?<(echo c) $(echo c) runs(c)"],
    ["a script, which is a file like another", "bash a.sh b; source ./c; bash --version; bash /dev/stdin <<END\nd\nEND", "bash a.sh b ; source ./c ; bash --version ; bash /dev/stdin <<\"d\\n\" runs(d)"],
    ["another machine", "ssh -p 22 me@host 'cd a && git push' b; ssh host; ssh host bash <<END\nc\nEND", "ssh -p 22 me@host \"cd a && git push\" b runs(cd a && ; git push b) ; ssh host runs({known-only-when-run: ssh}) ; ssh host bash <<\"c\\n\" runs(bash runs(c))"],
    ["a text env splits", "env -S 'git push' a", "env -S \"git push\" a runs(git push a)"],
    ["a text env splits that stands in its option's word, and an option of another program", "env -iS'a b' c; env --split-string='a b'; env a -S b", "env \"-iSa b\" c runs(a b c) ; env \"--split-string=a b\" runs(a b) ; [env] a -S b"],
    ["a text for a shell behind a lock", "flock a.lock -c 'b c'; flock a.lock b -c c", "flock a.lock -c \"b c\" runs(b c) ; [flock a.lock] b -c c"],
    ["what find runs", "find . -name a -exec chmod 600 {} + -o -execdir sh -c 'b' \\;", "find . -name a -exec chmod 600 {} + -o -execdir sh -c b ; runs(chmod 600 ?{} ; sh -c b runs(b))"],
    ["a program that runs the lines it is given", "at now <<END\na\nEND", "at now <<\"a\\n\" runs(a)"],
  ]);

  const PUSH = "echo \"git push\" |";
  const PUSHES = "runs(git push)";
  /** The head of a function, which is no command. */
  const F = "{not-understood: f()}";
  const IN_DOUBT = "runs({known-only-when-run: sh})";
  describe("a word that names what a program reads", () => {
    holds([
      ["by the name of a device, handed on by `cat`", "echo 'git push' | cat /dev/stdin | sh; echo 'git push' | cat /dev/fd/0 | sh", `${PUSH} ; cat /dev/stdin | ; sh ${PUSHES} ; ${PUSH} ; cat /dev/fd/0 | ; sh ${PUSHES}`],
      ["by no word, with an option that changes nothing", "echo 'git push' | cat -u | sh", `${PUSH} ; cat -u | ; sh ${PUSHES}`],
      ["by no word, with an option that changes the lines", "echo a | cat -n | sh", `echo a | ; cat -n | ; sh ${IN_DOUBT}`],
      ["beside a file, and beside itself", "echo a | cat b /dev/stdin | sh; echo a | cat - /dev/fd/0 | sh", `echo a | ; cat b /dev/stdin | ; sh ${IN_DOUBT} ; echo a | ; cat - /dev/fd/0 | ; sh ${IN_DOUBT}`],
      ["by a path that may lead there", "echo a | cat //dev/./stdin | sh; echo a | cat /DEV/stdin | sh; cd /dev/fd; echo a | cat 0 | sh", `echo a | ; cat //dev/./stdin | ; sh ${IN_DOUBT} ; echo a | ; cat /DEV/stdin | ; sh ${IN_DOUBT} ; cd /dev/fd ; echo a | ; cat 0 | ; sh ${IN_DOUBT}`],
      ["by another number, which has a text of its own or none that is known", "echo a | cat /dev/fd/3 3<<< 'git push' | sh; sh /dev/fd/3 3<<< 'git push'; echo a | sh /dev/fd/4", `echo a | ; cat /dev/fd/3 3<<"git push" | ; sh ${PUSHES} ; sh /dev/fd/3 3<<"git push" ${PUSHES} ; echo a | ; sh /dev/fd/4 ${IN_DOUBT}`],
      ["for `sed`, which prints some of it", "echo 'git push' | sed -n 1p /dev/stdin | sh; echo 'git push' | sed -n 1p - | sh; sed -n 1p a -e 'i\\' | sh", `${PUSH} ; sed -n 1p /dev/stdin | ; sh ${IN_DOUBT} ; ${PUSH} ; sed -n 1p - | ; sh ${IN_DOUBT} ; sed -n 1p a -e i\\ | ; sh ${IN_DOUBT}`],
      ["for a shell", "echo 'git push' | sh /dev/stdin; echo 'git push' | sh /dev/fd/0 a; echo 'git push' | bash -c '. /dev/stdin'; echo a | sh /dev/./stdin", `${PUSH} ; sh /dev/stdin ${PUSHES} ; ${PUSH} ; sh /dev/fd/0 a ${PUSHES} ; ${PUSH} ; bash -c ". /dev/stdin" runs(. /dev/stdin ${PUSHES}) ; echo a | ; sh /dev/./stdin runs({known-only-when-run: /dev/./stdin})`],
      ["a `-`, which for a shell ends its options", "echo 'git push' | sh -; echo a | sh - b.sh; sh -c - 'git push'; echo a | sh -- -; echo a | . - b", `${PUSH} ; sh - ${PUSHES} ; echo a | ; sh - b.sh ; sh -c - "git push" ${PUSHES} ; echo a | ; sh -- - ; echo a | ; . - b runs({known-only-when-run: -})`],
      ["a `+`, which for a shell changes nothing", "echo 'git push' | sh +; sh + -c 'git push'; echo a | sh + b.sh", `${PUSH} ; sh + ${PUSHES} ; sh + -c "git push" ${PUSHES} ; echo a | ; sh + b.sh`],
      ["for the other programs that run what they read", "echo a | make -f /dev/stdin; echo a | make -f/dev/fd/0; echo a | crontab /dev/stdin; echo a | at -f /dev/stdin now; at -f b now; crontab b", "echo a | ; make -f /dev/stdin runs(a) ; echo a | ; make -f/dev/fd/0 runs({known-only-when-run: make}) ; echo a | ; crontab /dev/stdin runs({known-only-when-run: crontab}) ; echo a | ; at -f /dev/stdin now runs({known-only-when-run: at}) ; at -f b now ; crontab b"],
    ]);
  });

  describe("what a whole group reads", () => {
    holds([
      // One shell reads the redirection alone, and another reads what is piped in before it.
      ["a text of its own, and what is piped into it", "echo ls | { sh; } <<< 'git push'; echo ls | sh <<< 'git push'; sh <<< ls <<< 'git push'", "echo ls | ; sh runs(ls ; git push) ; <<\"git push\" ; echo ls | ; sh <<\"git push\" runs(ls ; git push) ; sh <<ls <<\"git push\" runs(ls ; git push)"],
      ["what is piped into a loop or a `case`, and not what stands behind it", "echo a | for x in b; do sh; done; echo c | while sh; do d; done <<< e; echo f | case g in h) sh;; esac; echo i | case g in esac; sh", `echo a | ; for x in b ; sh runs(a) ; echo c | ; sh runs(c ; e) ; d ; <<e ; echo f | ; case g h ; sh runs(f) ; echo i | ; case g ; sh ${IN_DOUBT}`],
      ["a here-document, by each command of a subshell, a branch, a loop and a `case`", "(sh; sh) <<< a; if sh; then b; fi <<< c; while sh; do d; done <<END\ne\nEND\ncase f in g) sh;; esac <<< h", "sh runs(a) ; sh runs(a) ; <<a ; sh runs(c) ; b ; <<c ; sh runs(e) ; d ; <<\"e\\n\" ; case f g ; sh runs(h) ; <<h"],
      ["the innermost one that has a text", "echo a | { { sh; } <<< b; sh; }; { { sh; } 2> c; (sh <<< d); } <<< e", `echo a | ; sh runs(b) ; <<b ; sh ${IN_DOUBT} ; sh runs(e) ; 2>c ; sh <<d runs(d) ; <<e`],
      ["the innermost of two that have a text each, and a command with one in a group that is piped into", "{ { sh; } <<< a; } <<< b; echo c | { sh <<< d; }", "sh runs(a) ; <<a ; <<b ; echo c | ; sh <<d runs(d)"],
      ["a text beside the lines of a file", "cat a | sh <<< b", "cat a | ; sh <<b runs({known-only-when-run: sh} ; b)"],
      ["in it what a pipe of its own hands on, and after that nobody knows", "{ echo a | sh; sh; } <<< b; sh <<< c", `echo a | ; sh runs(a) ; sh ${IN_DOUBT} ; <<b ; sh <<c runs(c)`],
      ["a file, or another number", "echo a | { sh; } < b; echo a | { sh; } <&3; echo a | { sh; } 3<<< b", `echo a | ; sh runs({known-only-when-run: b} ; a) ; <b ; echo a | ; sh runs({known-only-when-run: 3} ; a) ; >&3 ; echo a | ; sh runs(a) ; 3<<b`],
      ["in a text that is handed a text", "bash -c '{ sh; } <<< a; sh' <<< b", "bash -c \"{ sh; } <<< a; sh\" <<b runs(sh runs(a) ; <<a ; sh runs(b))"],
      ["by a number in front of a mark that writes, and not by a name there", "echo a | sh 3<<< b 0>&3; echo 'git push' | sh {c}<<< d", `echo a | ; sh 3<<b 0>&3 runs({known-only-when-run: sh} ; a) ; ${PUSH} ; sh <<d ${PUSHES}`],
      ["after `exec` gave the shell another input", "bash -c 'exec <<< \"git push\"; sh' <<< a; { exec < b; sh; } <<< c; sh <<< d", `bash -c "exec <<< \\"git push\\"; sh" <<a runs(exec <<"git push" ; sh ${IN_DOUBT}) ; exec <b ; sh ${IN_DOUBT} ; <<c ; sh <<d runs(d)`],
      ["the body of a function, which is fed by what calls it", "f() { sh; } 2> b; echo 'git push' | f; echo a | { function g { cat | sh; }; echo 'git push' | g; }; bash -c 'f() { sh; }; f; sh' <<< d", `${F} ; sh ${IN_DOUBT} ; 2>b ; ${PUSH} ; f ; echo a | ; {not-understood: function g} ; cat | ; sh ${IN_DOUBT} ; ${PUSH} ; g ; bash -c "f() { sh; }; f; sh" <<d runs(${F} ; sh ${IN_DOUBT} ; f ; sh runs(d))`],
      ["a function with a text of its own, and a pipe in its body", "f() { sh; echo a | sh; } <<< b; f() { { sh; } <<< c; sh <<< d; }", `${F} ; sh runs({known-only-when-run: sh} ; b) ; echo a | ; sh runs(a) ; <<b ; ${F} ; sh runs(c) ; <<c ; sh <<d runs(d)`],
      ["behind a function with a pipe in its body, which reads what its caller is fed", "bash -c 'f() { a | b; }; f; sh' <<< d", `bash -c "f() { a | b; }; f; sh" <<d runs(${F} ; a | ; b ; f ; sh ${IN_DOUBT})`],
      ["a text of its own, beside what nobody knows", "curl a | { b; sh; } <<< c; { sh; } <<< c < d", "curl a | ; b ; sh runs({known-only-when-run: sh} ; c) ; <<c ; sh runs({known-only-when-run: sh} ; c) ; <<c <d"],
      ["what stands behind a function that gives the shell another input, wherever it is called", "bash -c 'f() { exec < a; }; { f; sh; } <<< b; sh; echo c | sh' <<< d", `bash -c "f() { exec < a; }; { f; sh; } <<< b; sh; echo c | sh" <<d runs(${F} ; exec <a ; f ; sh ${IN_DOUBT} ; <<b ; sh ${IN_DOUBT} ; echo c | ; sh runs(c))`],
    ]);
  });

  describe("`script`, which starts a program or is handed a text", () => {
    holds([
      ["a text, in front of its file and behind it", "script -qc 'git push' /dev/null; script /dev/null -c 'git push'; script -a b -q --command='git push'; script --command 'git push' -q", `script -qc "git push" /dev/null ${PUSHES} ; script /dev/null -c "git push" ${PUSHES} ; script -a b -q "--command=git push" ${PUSHES} ; script --command "git push" -q ${PUSHES}`],
      ["a program behind its file", "script /dev/null git push; script -q -T a b git push -f; script b -- git push", "[script /dev/null] git push ; [script -q -T a b] git push -f ; [script b --] git push"],
      ["a program with a text of its own, which one kind of it takes for its own", "script -q /dev/null bash -c 'git push'", `{not-understood: -c} ; [script -q /dev/null] bash -c "git push" ${PUSHES}`],
      ["two texts, of which the last one counts", "script -c a -c 'git push'", "{not-understood: -c} ; script -c a -c \"git push\" runs(a)"],
      ["neither, so that it runs what it reads", "echo 'git push' | script; echo 'git push' | script -q a; script", `${PUSH} ; script ${PUSHES} ; ${PUSH} ; script -q a ${PUSHES} ; script runs({known-only-when-run: script})`],
      ["an option that each kind reads in its own way, or that nobody knows", "script -t 0 a; echo b | script --comm 'git push'; script $A b git push", "{not-understood: -t} ; [script -t 0] a ; echo b | ; {not-understood: --comm} ; script --comm \"git push\" runs(b) ; {known-only-when-run: $A} ; [script ?$A] b git push"],
    ]);
  });

  describe("a program in front, read as it reads its own words", () => {
    holds([
      ["an option nobody knows where nothing stands behind it", "npm exec --frob='git push'; npx --version", "{not-understood: --frob='git push'} ; npm exec \"--frob=git push\" ; npx --version"],
      ["a runner of packages, with a version behind the program's name", "uvx twine==6 a; pipx run /b/twine~=6.0 a; npx npm@10 a; uv run 'twine[x]>=5' a; npx @s/a@1 b", "[uvx] twine==6 a ; [pipx run] /b/twine~=6.0 a ; [npx] npm@10 a ; [uv run] twine[x]>=5 a ; [npx] @s/a@1 b"],
      ["such a name beside an assignment", "A=1 uvx B==2 C=3; env A=1 B=2 c", "A=1 [uvx] B==2 C=3 ; A=1 B=2 [env] c"],
      ["a module of Python's, wherever `-m` stands among the options", "python3 -W error -m a b; python3 -W error -Ima b; python3 -Im a b; python3 -Xdev -Wd -ma==2 b; pypy3 -ma; python3 -m -a", "[python3 -W error -m] a b ; [python3 -W error] a b ; [python3 -Im] a b ; [python3 -Xdev -Wd] a==2 b ; [pypy3] a ; [python3 -m] -a"],
      ["Python with a text, or a script of its own", "python3 -W error a.py -m b; python3 -c a -m b", "python3 -W error a.py -m b ; python3 -c a -m b"],
      ["a program Ruby looks for, its option behind another in one word", "ruby -wS gem a; ruby -w a.rb -S b", "[ruby -wS] gem a ; ruby -w a.rb -S b"],
      ["a text npm runs in the place of a program", "npx -c 'git push'; npx -p a --call='git push'; npm exec -c='git push'; npm x --yes --call 'git push' b; npx -c a b", "npx -c \"git push\" ; npx -p a \"--call=git push\" ; npm exec \"-c=git push\" ; npm x --yes --call \"git push\" b ; [npx -c] a b"],
      ["a text where a runner of packages wants a name", "pnpm exec -c 'git push'; pnpm --shell-mode dlx 'git push' b; pnpx -c 'git push'; yarn exec 'git push'; python3 -m 'git push'; uvx \"a $B\"", "pnpm exec -c \"git push\" ; pnpm --shell-mode dlx \"git push\" b ; pnpx -c \"git push\" ; yarn exec \"git push\" ; python3 -m \"git push\" ; uvx ?\"a $B\""],
      ["a script of the project's that has the name of another runner's word", "yarn x publish; bun x publish", "yarn x publish ; [bun x] publish"],
      ["a time in parts of a second, and one that is no number", "timeout .5 git push; timeout inf git push", "[timeout .5] git push ; [timeout inf] git push"],
      ["a lock whose name only the shell knows, which may be an option or no word", "flock $A b c", "{known-only-when-run: $A} ; [flock ?$A] b c"],
      ["a text of env's that opens on an option of its own", "env -S '-i git push'", "env -S \"-i git push\" runs({known-only-when-run: -S} ; -i git push)"],
      ["`eval` behind the end of its options, and behind `builtin`", "eval -- git push; builtin eval 'git push'; command builtin eval 'git push'", `eval -- git push ${PUSHES} ; builtin eval "git push" ${PUSHES} ; [command] builtin eval "git push" ${PUSHES}`],
      ["`su` with a text of its own, whatever it is fed", "echo a | su root -c 'git push'; echo a | su - root", "echo a | ; su root -c \"git push\" runs({known-only-when-run: su}) ; echo a | ; su - root runs(a)"],
      ["`ssh` with options behind the machine", "ssh h -p 22 git push", `ssh h -p 22 git push ${PUSHES}`],
      ["a shell of another kind that is told which one to be", "zsh --emulate sh -c 'git push'", `zsh --emulate sh -c "git push" ${PUSHES}`],
    ]);
  });

  describe("a shell by its own words", () => {
    holds([
      ["with a value behind several options in one word, of either sign", "echo 'git push' | bash +eo pipefail; echo 'git push' | bash -eo pipefail; echo 'git push' | zsh +xo errexit; echo a | bash +eo pipefail b.sh", `${PUSH} ; bash +eo pipefail ${PUSHES} ; ${PUSH} ; bash -eo pipefail ${PUSHES} ; ${PUSH} ; zsh +xo errexit ${PUSHES} ; echo a | ; bash +eo pipefail b.sh`],
      ["with a value that is the next word, wherever its letter stands", "bash -oc pipefail 'git push'; sh -oe noglob -c 'git push'; echo 'git push' | bash -Oe extglob; bash -oOc pipefail extglob 'git push'", `bash -oc pipefail "git push" ${PUSHES} ; sh -oe noglob -c "git push" ${PUSHES} ; ${PUSH} ; bash -Oe extglob ${PUSHES} ; bash -oOc pipefail extglob "git push" ${PUSHES}`],
      ["with a value in the word of its letter", "echo 'git push' | zsh -opipefail; echo a | zsh -opipefail b.sh", `${PUSH} ; zsh -opipefail ${PUSHES} ; echo a | ; zsh -opipefail b.sh`],
      ["with an option that has the letter of another shell's", "echo 'git push' | bash -C; echo 'git push' | zsh -O; echo a | bash -C b.sh", `${PUSH} ; bash -C ${PUSHES} ; ${PUSH} ; zsh -O ${PUSHES} ; echo a | ; bash -C b.sh`],
      ["with a long option behind one dash", "echo 'git push' | bash -norc; echo 'git push' | bash -rcfile a; bash -login -c 'git push'", `${PUSH} ; bash -norc ${PUSHES} ; ${PUSH} ; bash -rcfile a ${PUSHES} ; bash -login -c "git push" ${PUSHES}`],
      ["with an option that goes by any name", "echo 'git push' | zsh --no-rcs; ksh --pipefail -c 'git push'", `${PUSH} ; zsh --no-rcs ${PUSHES} ; ksh --pipefail -c "git push" ${PUSHES}`],
      ["with what hands it a text behind a `+`", "bash +c 'git push'; echo 'git push' | bash +s a; echo a | zsh +s b.sh", `bash +c "git push" ${PUSHES} ; ${PUSH} ; bash +s a ${PUSHES} ; echo a | ; zsh +s b.sh`],
      ["with a name that `ksh` runs as a text where no file has it", "ksh 'git push' b; ksh -e a.sh; zsh 'git push'; echo a | ksh +c", "ksh \"git push\" b runs({known-only-when-run: 'git push'} ; git push) ; ksh -e a.sh ; zsh \"git push\" ; echo a | ; ksh +c runs(a)"],
      ["with an option that ends them", "echo a | zsh -b -c b; echo a | zsh -fb - b; echo a | bash - -c b; echo a | bash -- $A -c b", "echo a | ; zsh -b -c b ; echo a | ; zsh -fb - b ; echo a | ; bash - -c b ; echo a | ; bash -- ?$A -c b runs({known-only-when-run: $A} ; a)"],
      ["with a text and its input, which one kind runs one after the other", "echo a | dash -sc b; bash -sc b", "echo a | ; dash -sc b runs(a ; b) ; bash -sc b runs({known-only-when-run: bash} ; b)"],
      ["with no text where it wants one", "echo a | bash -c; echo a | fish -c", "echo a | ; bash -c ; echo a | ; fish -c"],
      ["told to run nothing, and told to run after all", "bash -n -c a; bash -o noexec -c a; echo a | bash -n +n; zsh --no-exec -c a; echo a | zsh -n -o exec; echo a | zsh +o exec", "bash -n -c a ; bash -o noexec -c a ; echo a | ; bash -n +n runs(a) ; zsh --no-exec -c a ; echo a | ; zsh -n -o exec runs(a) ; echo a | ; zsh +o exec"],
      ["with an option nobody knows", "echo a | bash --frob; bash --frob b.sh; bash -Z -c a", "echo a | ; bash --frob runs({known-only-when-run: --frob} ; a) ; bash --frob b.sh runs({known-only-when-run: --frob}) ; bash -Z -c a runs({known-only-when-run: -Z} ; a)"],
      ["with an option of which only the shell knows the rest", "bash -$A 'git push'; bash -$A -c a", "bash ?-$A \"git push\" runs({known-only-when-run: -$A}) ; bash ?-$A -c a runs({known-only-when-run: -$A} ; a)"],
      ["with a word that may come to no word", "echo a | bash $A; echo a | bash $A b; bash $A -c b; echo a | bash \"$@\"; echo a | bash \"$A\"; bash $A b", "echo a | ; bash ?$A runs({known-only-when-run: $A} ; a) ; echo a | ; bash ?$A b runs({known-only-when-run: $A} ; a) ; bash ?$A -c b runs({known-only-when-run: $A} ; b) ; echo a | ; bash ?\"$@\" runs({known-only-when-run: \"$@\"} ; a) ; echo a | ; bash ?\"$A\" ; bash ?$A b"],
      ["by those of `fish`", "fish -d 3 -c 'git push'; fish --command='git push'; fish -c'git push' -p a; fish -C a -c b; fish -C a b.fish; echo b | fish -C a; fish -n -c a; fish -v", `fish -d 3 -c "git push" ${PUSHES} ; fish "--command=git push" ${PUSHES} ; fish "-cgit push" -p a ${PUSHES} ; fish -C a -c b runs(a ; b) ; fish -C a b.fish runs(a) ; echo b | ; fish -C a runs(b ; a) ; fish -n -c a ; fish -v`],
      ["by those of `csh`", "csh -fc 'git push'; echo 'git push' | tcsh -b; echo 'git push' | tcsh -t a; echo a | csh -b -c; echo a | csh -f b.csh", `csh -fc "git push" ${PUSHES} ; ${PUSH} ; tcsh -b ${PUSHES} ; ${PUSH} ; tcsh -t a ${PUSHES} ; echo a | ; csh -b -c ; echo a | ; csh -f b.csh`],
    ]);
  });

  test("each keeps its place in the whole text", () => {
    const text = "sudo bash -c 'a '\\''b'\\'' && git push'";
    const [one] = read(text).commands;
    const inner = one?.is === "command" ? one.runs?.commands[1] : undefined;
    expect(text.slice(inner?.from, inner?.to)).toBe("git push");
  });
});

describe("what cannot be read", () => {
  holds([
    ["a quote nothing closes", "a; b 'c d", "a ; b ?'c d ; {never-closed: 'c d}"],
    ["double quotes nothing closes", "a \"b", "a ?\"b ; {never-closed: \"b}"],
    ["a command in a word nothing closes", "a $(b c", "a ?$(b c $({never-closed: $(b c} ; b c) ; {never-closed: $(b c}"],
    ["a variable nothing closes", "a ${b", "a ?${b ; {never-closed: ${b}"],
    ["a group, a branch and a loop nothing closes", "(a", "{never-closed: (a} ; a"],
    ["a branch nothing closes", "b; if a; then b", "b ; {never-closed: if a; then b} ; a ; b"],
    ["an array nothing closes", "a=(b", "a=?(b ; {never-closed: (b}"],
    ["a bracket too many", "a ) b", "a ; {not-understood: )} ; b"],
    ["a close of nothing", "a; } ; fi", "a ; {not-understood: }} ; {not-understood: ;} ; {not-understood: fi}"],
    ["a group and a branch that hold no command", "(); { }; if fi", "{not-understood: ()} ; {not-understood: { }} ; {not-understood: if fi}"],
    ["a mark with nothing before it", "a ;; b", "a ; {not-understood: ;} ; b"],
    ["a program only the shell knows", "$a b; \"$(c)\" d", "?$a b ; ?\"$(c)\" d $(c)"],
    ["a quote in a variable's other value in quotes, which shells read each in their own way", "a \"${b:-'c'}\"", "a ?\"${b:-'c'}\" ; {not-understood: '} ; {not-understood: '}"],
    ["a group in a variable's place, which newer shells run", "a ${ b; }", "a ?${ b; } ; {not-understood: ${}"],
    ["a group after a word", "a (b)", "a ; {not-understood: (} ; b"],
    ["a branch that is open where its command ends", "a $(if b) c", "a ?$(if b) c $(b ; {not-understood: )})"],
    ["a word after a group", "(a) b", "a ; {not-understood: b} ; b"],
    ["a character of number 0", "a $'b\\0c'", "a b\u0000c ; {not-understood: \\0}"],
  ]);

  test("more commands in each other than are read", () => {
    const deep = `${"a $(".repeat(60)}git push${")".repeat(60)}`;
    expect(said(deep)).toContain("{not-understood: $(");
    expect(said(deep).endsWith("}")).toBe(true);
    expect(said(`${"a $(".repeat(50)}\`b\`${")".repeat(50)}`)).toContain("{not-understood: `b`}");
  });

  /** Pieces of commands, put together as they come. */
  const PIECES = ["a", "git push", " ", " ", "\n", ";", "&&", "|", "&", "(", ")", "{ ", "}", "'", "\"", "`", "\\", "$", "$(", "${", "$((", "))", "<<E\n", "\nE\n", "<<<", "<(", ">", "2>&1", "#", "if ", "then ", "fi", "for x in ", "do ", "done", "case x in ", "esac", ";;", "[[ ", "]]", "f()", "=", "a=(", "*", "{a,b}", "~", "$'", "bash -c ", "eval ", "sudo ", "xargs ", "env -S "];
  const drawn = some(31, 20_000, (pick, below) => Array.from({ length: 1 + below(14) }, () => pick(PIECES)).join(""));
  /** Every place of a reading, at each depth. */
  const placesOf = (one: ParsedCommand): readonly { readonly from: number; readonly to: number }[] =>
    one.commands.flatMap((each) => [each, ...(each.is === "unread" ? [] : [...each.arguments, ...each.substituted.flatMap(placesOf), ...(each.runs === null ? [] : placesOf(each.runs))])]);

  test("no text throws, and no text that holds more than blanks and comments is read as nothing", () => {
    for (const text of drawn) {
      const one = read(text);
      expect([text, placesOf(one).every(({ from, to }) => 0 <= from && from <= to && to <= text.length)]).toEqual([text, true]);
      const covered = [...one.commands, ...one.comments].map(({ from, to }) => text.slice(from, to)).join("").length;
      const words = text.replaceAll(/\\\n|\\$/g, "").trim();
      expect([text, words === "" || covered > 0]).toEqual([text, true]);
    }
  });
});

// The reader keeps a program as it was typed, so the name it knows it by shows in what it does with the words after it.
describe("a program's name", () => {
  holds([
    ["the name as it stands", "bash -c a", "bash -c a runs(a)"],
    ["behind a folder", "/usr/bin/bash -c a", "/usr/bin/bash -c a runs(a)"],
    ["in capitals", "BASH -c a", "BASH -c a runs(a)"],
    ["behind a folder, with a capital", "./Bash -c a", "./Bash -c a runs(a)"],
    ["behind a `=`", "=bash -c a", "=bash -c a runs(a)"],
    ["a word of the shell in capitals, which is no program's name", "EVAL a", "EVAL a"],
    ["another word of the shell in capitals", "EXEC a", "EXEC a"],
    ["a capital outside the plain letters, which is no other spelling of a small one", "\u212ash -c a", "\u212ash -c a"],
    ["a folder, which has no name", "/bin/bash/ -c a", "/bin/bash/ -c a"],
  ]);
});

test("the reader refuses nothing: how much doubt a command may hold is for each guardrail to say", () => {
  expect(rules).toEqual([]);
});

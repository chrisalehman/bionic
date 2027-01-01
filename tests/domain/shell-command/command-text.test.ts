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

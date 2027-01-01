// What a read command does: where each of its commands runs, the files they touch, which command of git's each is, what a push sends and
// a commit takes in, and what kind of command it is. Each answer is shown in a short form of its own, a line of a table for each case.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { readCommand } from "../../../payload/ts/domain/shell-command/command-text.ts";
import { filesTouched } from "../../../payload/ts/domain/shell-command/files-touched.ts";
import { commitsIn, gitCommandsIn, pushOf } from "../../../payload/ts/domain/shell-command/git-commands.ts";
import { type DeclaredCommands, kindOf, kindsIn, weightOf } from "../../../payload/ts/domain/shell-command/kinds.ts";
import type { Argument, CommandsRun, FilesTouched, GitCommand, Where } from "../../../payload/ts/domain/shell-command/types.ts";
import { commandsRun } from "../../../payload/ts/domain/shell-command/where.ts";
import { ROOT } from "../../../tools/ts/sandbox.ts";
import { some } from "../../support/seeded.ts";

const START = { folder: "/w", variables: { HOME: "/h", CLAUDE_CONFIG_DIR: "/h/.claude" } } as const;
const run = (text: string): CommandsRun => commandsRun(readCommand({ raw: text }), START);

type Case = readonly [name: string, text: string, shown: string];
const table = (title: string, show: (text: string) => string, cases: readonly Case[]): void => describe(title, () => {
  for (const [name, text, expected] of cases) test(name, () => expect(show(text)).toBe(expected));
});

const word = (one: Argument): string => (one.is === "given" ? one.value : `?${one.word.text}`);
/** The folder that is meant, and after a `|` every one it may be, where those are not the same. */
const where = ({ meant, folders }: Where): string => {
  const all = folders?.join(",") ?? "?";
  return meant === all ? all : `${meant ?? "?"}|${all}`;
};
const placed = (text: string): string =>
  run(text).commands.map(({ command, where: at, here }) => `${here ? "" : "away "}${where(at)}: ${[...(command.program === null ? [] : [command.program]), ...command.arguments].map(word).join(" ")}`).join(" ; ");
const shown = ({ accesses, doubts }: FilesTouched): string => [...accesses.map(({ access, path, whole }) => `${access}${whole ? " all" : ""} ${path}`), ...doubts.map(({ why }) => `? ${why}`)].join(" ; ");
const files = (text: string): string => shown(filesTouched(run(text)));

// ---- where

table("where a command runs", placed, [
  ["with no change of folder, where the shell stands", "a; b", "/w: a ; /w: b"],
  ["after a change of folder that may fail, in either of the two", "cd /x; a", "/w: cd /x ; /x|/x,/w: a"],
  ["behind `&&`, only where the change was made", "cd /x && a", "/w: cd /x ; /x: a"],
  ["after a way out for a change that fails", "cd /x || exit 1; a", "/w: cd /x ; ?|/w: exit 1 ; /x: a"],
  ["after a way out in a group", "cd /x || { b; exit 1; }; a", "/w: cd /x ; ?|/w: b ; ?|/w: exit 1 ; /x: a"],
  ["a way out that is none, for `exit` takes one word", "cd /x || exit 1 2; a", "/w: cd /x ; ?|/w: exit 1 2 ; /x|/x,/w: a"],
  ["behind `||`, where the change failed", "cd /x || a", "/w: cd /x ; ?|/w: a"],
  ["behind a `!`, the other way round", "! cd /x && a", "/w: cd /x ; ?|/w: a"],
  ["behind a `!` before a group", "! { b; cd /x; } && a", "/w: b ; /w: cd /x ; /x|/x,/w: a"],
  ["a folder from there", "cd x && a", "/w: cd x ; /w/x: a"],
  ["up through what may be a link, in both ways a shell may take it", "cd x/../y && a", "/w: cd x/../y ; /w/y|/w/x/../y,/w/y: a"],
  ["up a second time", "cd x/.. && cd ../z && a", "/w: cd x/.. ; /w|/w/x/..,/w: cd ../z ; /z|?: a"],
  ["home", "cd && a; cd ~/b && a", "/w: cd ; /h: a ; /h|/h,/w: cd /h/b ; /h/b: a"],
  ["back to where it was, which the text does not say", "cd - && a", "/w: cd - ; ?|?: a"],
  ["by a word only the shell knows", "cd \"$X\" && a; cd /y && b", "/w: cd ?\"$X\" ; ?|?: a ; ?|?: cd /y ; /y: b"],
  ["with options and an end of them", "cd -P -- /x && a", "/w: cd -P -- /x ; /x: a"],
  ["with two words, which a shell refuses or takes for another thing", "cd /x /y && a", "/w: cd /x /y ; ?|?: a"],
  ["by `pushd` and back by `popd`", "pushd /x && a; popd; b", "/w: pushd /x ; /x: a ; /x|/x,/w: popd ; ?|?: b"],
  ["by a `cd` named as another shell names it", "chdir /x && a; builtin cd /y && b", "/w: chdir /x ; /x: a ; /x|/x,/w: builtin cd /y ; /y: b"],
  ["by a `cd` behind `command`, where some shells move and some do not", "command cd /x && a", "/w: cd /x ; ?|/x,/w: a"],
  ["a `cd` that another program starts moves nobody", "env cd /x; a", "/w: cd /x ; /w: a"],
  ["in a subshell, which moves nobody else", "(cd /x && a); b", "/w: cd /x ; /x: a ; /w: b"],
  ["in a group", "{ cd /x && a; }; b", "/w: cd /x ; /x: a ; /x|/x,/w: b"],
  ["before a pipe, and after one, where some shells stay and some move", "cd /x | a; cd /y; b | cd /z; c", "/w: cd /x ; /w: a ; /w: cd /y ; /y|/y,/w: b ; /y|/y,/w: cd /z ; ?|/y,/w,/z: c"],
  ["in the background", "cd /x & a", "/w: cd /x ; /w: a"],
  ["in a list in the background, of which some shells run the first part themselves", "cd /x && a & b", "/w: cd /x ; /x: a ; ?|/w,/x: b"],
  ["in a branch that may not be taken", "if a; then cd /x; fi; b", "/w: a ; /w: cd /x ; ?|/w,/x: b"],
  ["in a loop, whose next turn begins where the last one ended", "while a; do cd /x; done; b", "?|/w,/x: a ; ?|/w,/x: cd /x ; ?|/w,/x: b"],
  ["in a loop that goes on and on", "while a; do cd x; done; b", "?|?: a ; ?|?: cd x ; ?|?: b"],
  ["in an arm of a `case`", "case $a in b) cd /x;; c) d;; esac; e", "/w: case ?$a b c ; /w: cd /x ; ?|/w,/x: d ; ?|/w,/x: e"],
  ["in a function, whenever it is called", "f() { cd /x; }; cd /y && a", "?|?: cd /x ; ?|?: cd /y ; ?|?: a"],
  ["before a function is called that moves, and after", "f() { cd /x; }; a", "?|?: cd /x ; ?|?: a"],
  ["in a text that defines a function and moves in none", "f() { b; }; a", "?|?: b ; /w: a"],
  ["in a text for a shell, which begins there and moves nobody else", "cd /x && sh -c 'cd y && a'; b", "/w: cd /x ; /x: sh -c cd y && a ; /x: cd y ; /x/y: a ; /x|/x,/w: b"],
  ["in a text for the same shell", "eval 'cd /x' && a", "/w: eval cd /x ; /w: cd /x ; /x: a"],
  ["in a word", "a $(cd /x && b) c", "/w: cd /x ; /x: b ; /w: a ?$(cd /x && b) c"],
  ["in a word of a command that goes elsewhere", "env -C /x a; env --chdir=y b; env -iC /z c; sudo -D /v d", "/x: a ; /w/y: b ; /z: c ; ?|?: d"],
  ["of what runs in other folders", "find . -execdir a ';'; pnpm -C x exec b; uv --directory x run c", "/w: find . -execdir a ; ; ?|?: a ; ?|?: b ; ?|?: c"],
  ["on another machine", "ssh h 'cd /x && a'", "/w: ssh h cd /x && a ; away ?|?: cd /x ; away /x: a"],
  ["where the text says by which folders `cd` looks", "CDPATH=/x; cd a && b; cd /y && c", "/w:  ; /w: cd a ; ?|?: b ; ?|?: cd /y ; /y: c"],
  ["after a way out that is always taken", "exit; a; cd /x && b", "/w: exit ; ?|?: a ; ?|?: cd /x ; ?|?: b"],
]);

table("what a variable of the text stands for", placed, [
  ["a name that was given a value", "D=/x; a $D/y \"${D}\"", "/w:  ; /w: a /x/y /x"],
  ["one the shell starts with", "a $HOME/b ~ ~me '~' \"$CLAUDE_CONFIG_DIR\" $X", "/w: a /h/b /h ?~me ~ /h/.claude ?$X"],
  ["the last value it was given", "D=/x; D=/y; a $D", "/w:  ; /w:  ; /w: a /y"],
  ["one of two values", "D=/x; if b; then D=/y; fi; a $D", "/w:  ; /w: b ; /w:  ; /w: a /x ; /w: a /y"],
  ["a value that may not have been given", "b && D=/x; a $D", "/w: b ; /w:  ; /w: a ?$D"],
  ["a value that was given in a subshell", "(D=/x); a $D; D=/y | a; a $D", "/w:  ; /w: a ?$D ; /w:  ; /w: a ; /w: a ?$D"],
  ["a value of more than it, or in a part of it", "D=/x; D+=/y; a $D; E=(/x); a $E; F[0]=/x; a $F", "/w:  ; /w:  ; /w: a ?$D ; /w:  ; /w: a ?$E ; /w:  ; /w: a ?$F"],
  ["a value the shell would part into words, or look for as a pattern", "D='a b'; a $D; D='*'; a \"$D\" $D", "/w:  ; /w: a ?$D ; /w:  ; /w: a * ?$D"],
  ["a value only the shell knows", "D=/x; D=$(b); a $D", "/w:  ; /w: b ; /w:  ; /w: a ?$D"],
  ["a value made of another", "D=/x; E=$D/y; a $E", "/w:  ; /w:  ; /w: a /x/y"],
  ["a value it was given before a way out", "D=/x; b || exit 1; a $D", "/w:  ; /w: b ; /w: exit 1 ; /w: a /x"],
  ["a value of nothing, which without quotes is no word", "D=; a $D \"$D\"", "/w:  ; /w: a ?$D "],
  ["a value that is only given to one command", "D=/x a; b $D", "/w: a ; /w: b ?$D"],
  ["the folder the shell stands in, after it moved", "PWD=/q; a $PWD; cd /x && a $PWD", "/w:  ; /w: a /q ; /w: cd /x ; /x: a ?$PWD"],
  ["each word of two loops together", "for x in b c; do for y in d e; do a $x$y; done; done", "/w: for x in b c ; /w: for y in d e ; /w: a bd ; /w: a be ; /w: a cd ; /w: a ce"],
  ["each word of a loop", "for x in b c; do a $x; done", "/w: for x in b c ; /w: a b ; /w: a c"],
  ["each word of a loop, in a change of folder", "for x in b /c; do cd $x && a; done", "/w: for x in b /c ; ?|?: cd ?$x ; ?|?: a"],
  ["a word of a loop that is given another value in it", "for x in b c; do a $x; x=d; a $x; done", "/w: for x in b c ; /w: a b ; /w: a c ; /w: a d ; /w:  ; /w: a d"],
  ["a value that an arm of a branch gives, and another arm may not have", "if b; then D=/x; else a $D; fi; D=/y; if b; then D=/x; else a $D; fi", "/w: b ; /w:  ; /w: a ?$D ; /w:  ; /w: b ; /w:  ; /w: a /y ; /w: a /x"],
  ["a loop over what only the shell knows", "for x in b *; do a $x; done; for y; do a $y; done", "/w: for x in b ?* ; /w: a ?$x ; /w: for y ; /w: a ?$y"],
  ["a name another command may give a value", "D=/x; read D; a $D; D=/x; unset D; a $D; D=/x; export D=/y; a $D; D=/x; printf -v D b; a $D; D=/x; printf %s $Y; a $D", "/w:  ; /w: read D ; /w: a ?$D ; /w:  ; /w: unset D ; /w: a ?$D ; /w:  ; /w: export D=/y ; /w: a ?$D ; /w:  ; /w: printf -v D b ; /w: a ?$D ; /w:  ; /w: printf %s ?$Y ; /w: a /x"],
  ["any name, where the one that is given a value is known only as it runs", "D=/x; printf -v $Y b; a $D", "/w:  ; /w: printf -v ?$Y b ; /w: a ?$D"],
  ["a name that is given a value inside a word", "D=/x; b ${D:=/y}; a $D; D=/x; b $((D = 2)); a $D", "/w:  ; /w: b ?${D:=/y} ; /w: a ?$D ; /w:  ; /w: b ?$((D = 2)) ; /w: a ?$D"],
  ["any name, after a text only the shell knows was run in the same shell", "D=/x; eval \"$b\"; a $D", "/w:  ; /w: eval ?\"$b\" ; /w: ?$b ; /w: a ?$D"],
  ["any name, after the lines of a file were run in the same shell", "D=/x; . ./b; a $D", "/w:  ; /w: . ./b ; /w: a ?$D"],
  ["any name, where the text says what parts words", "D=/x; IFS=/; a $D", "/w:  ; /w:  ; /w: a ?$D"],
  ["any name, where the text makes a name stand for another", "E=/x; declare -n b=E; a $E", "/w:  ; /w: declare -n b=E ; /w: a ?$E"],
  ["any name, in a text that defines a function", "f() { b; }; D=/x; a $D", "?|?: b ; /w:  ; /w: a ?$D"],
  ["a name that is only given to the command", "HOME=/x a ~", "/w: a /h"],
  ["in a text for another shell, what the shell started with and no more", "D=/x; sh -c 'a $D ~'; HOME=/y; sh -c 'a ~'; HOME=/z sh -c 'a ~'", "/w:  ; /w: sh -c a $D ~ ; /w: a ?$D /h ; /w:  ; /w: sh -c a ~ ; /w: a ?~ ; /w: sh -c a ~ ; /w: a ?~"],
  ["in a text for the same shell", "D=/x; eval 'a $D'", "/w:  ; /w: eval a $D ; /w: a /x"],
  ["more values together than are worth a look", `for a in ${"1 ".repeat(9)}; do for b in ${"1 2 3 4 5 6 7 8 ".repeat(1)}9; do c $a$b; done; done`.replace("1 1 1 1 1 1 1 1 1 ", "1 2 3 4 5 6 7 8 9 "), "/w: for a in 1 2 3 4 5 6 7 8 9 ; /w: for b in 1 2 3 4 5 6 7 8 9 ; /w: c ?$a$b"],
]);

// ---- the files

table("the files a command writes", files, [
  ["by a redirection", "a > b 2>> /c; echo d >| e; echo f &> g >& h", "write /w/b ; write /c ; write /w/e ; write /w/g ; write /w/h ; ? program-not-known"],
  ["a redirection to a descriptor writes none", "echo a >&2 2>&1 2>&-", ""],
  ["by a redirection of a group", "{ echo a; } > b", "write /w/b"],
  ["by a redirection with no command", "> a", "write /w/a"],
  ["by a redirection to a name only the shell knows", "echo a > $B > /c/*.d", "? known-only-when-run ; ? known-only-when-run"],
  ["by `tee`, `touch` and `mkdir`", "tee -a a b; touch -t 1 -r r c -- -d; mkdir -pm 700 e", "write /w/a ; write /w/b ; write /w/c ; write /w/-d ; write /w/e"],
  ["by `mkdir` with the folders a path leaves again", "mkdir -p a/../b/c/../../d ../e; mkdir f/../g", "write /w/a/../b/c/../../d ; write /w/a/../b/c ; write /w/a/../b ; write /w/a ; write /w/../e ; write /w/f/../g"],
  ["by `sed` in place", "sed -i '' s/a/b/ c d; sed -i.bak -e s/a/b/ e; sed -Ei s/a/b/ f; sed -I bak s/a/b/ g", "read /w/c ; write /w/c ; read /w/d ; write /w/d ; read /w/e ; write /w/e ; write /w/e.bak ; read /w/f ; write /w/f ; read /w/s/a/b ; write /w/s/a/b ; write /w/s/a/b/bak ; read /w/g ; write /w/g ; write /w/gbak ; ? does-more"],
  ["by `sed` in place, where one of two kinds of it takes the next word for the ending of a copy", "sed -i -e s/a/b/ c; sed -ni 5d d; sed '-i.*~' 5d e; sed --in-place=~ 5d f", "read /w/c ; write /w/c ; write /w/c-e ; read /w/d ; write /w/d ; write /w/d5d ; read /w/e ; write /w/e ; write /w/e.*~ ; read /w/f ; write /w/f ; write /w/f~ ; ? does-more"],
  ["by `cp`", "cp a b /c", "read /w/a ; read /w/b ; write all /c"],
  ["by `cp` to a folder that is named first", "cp -R -t /c a; cp --target-directory=/d b; cp -t/e f", "read all /w/a ; write all /c ; read /w/b ; write all /d ; read /w/f ; write all /e ; ? link-may-stand-there ; ? link-may-stand-there"],
  ["by `ln`, which makes a link", "ln -s /a b; ln -s /c/d", "write all /w/b ; write all /w/d ; ? link-may-stand-there ; ? link-may-stand-there"],
  ["through a program that starts another", "env A=1 nice -n 5 tee a; timeout 5 touch b", "write /w/a ; write /w/b"],
  ["through a program that starts another as somebody else", "sudo tee /a", "write /a ; ? program-not-known"],
  ["by a redirection written oddly", "echo a >b>c; echo d 3<>e; >f echo g; echo h 2>|i; echo j>&k", "write /w/b ; write /w/c ; write /w/e ; write /w/f ; write /w/i ; write /w/k"],
  ["with a here-document, whose text is no command", "cat > a <<'E'\nrm b > c\nE", "write /w/a"],
  ["in a here-document for a shell, or in one the shell reads", "sh <<'E'\necho > a\nE\ncat <<E\n$(echo > b)\nE", "write /w/a ; write /w/b"],
  ["for each word of a loop", "for x in a b; do echo c > $x; done", "write /w/a ; write /w/b"],
  ["in a text for a shell, and in a word", "sh -c 'echo a > b'; echo $(echo c > d)", "write /w/b ; write /w/d"],
  ["nowhere on this machine, by another one", "ssh h 'echo a > /b'", "? program-not-known"],
]);

table("the files a command removes or moves", files, [
  ["by `rm`", "rm a; rm -rf b /c; rm -- -d", "delete /w/a ; delete all /w/b ; delete all /c ; delete /w/-d"],
  ["by `rm` written otherwise", "/bin/rm -r a; RM -R b; \\rm --recursive c; 'r'm d", "delete all /w/a ; delete all /w/b ; delete all /w/c ; delete /w/d"],
  ["by `rm` behind other programs", "env -i rm a; sudo rm b; sh -c \"sh -c 'rm c'\"; R=rm; $R d; command rm e; time rm f; echo 'rm g' | sh; (! rm h)", "delete /w/a ; delete /w/b ; delete /w/c ; delete /w/d ; delete /w/e ; delete /w/f ; delete /w/g ; delete /w/h ; ? program-not-known"],
  ["a program of that name that stands elsewhere", "./rm a", "delete /w/a ; ? program-not-known"],
  ["by `rmdir` and `unlink`", "rmdir -p a/b/c; rmdir d; unlink e", "delete /w/a/b/c ; delete /w/a/b ; delete /w/a ; delete /w/d ; delete /w/e"],
  ["by `mv`, which moves the whole of it", "mv a b /c", "delete all /w/a ; delete all /w/b ; write all /c"],
  ["by `mv` to a folder that is named first", "mv -t /c a", "delete all /w/a ; write all /c"],
  ["by `find`", "find a /b -name c -delete", "read all /w/a ; read all /b ; delete all /w/a ; delete all /b"],
  ["by `find` where no folder is named", "find -delete", "read all /w ; delete all /w"],
  ["by what `find` runs", "find a -exec rm {} ';'", "read all /w/a ; ? known-only-when-run"],
  ["by a pattern, a variable or a folder only the shell knows", "rm /a/*; rm $b; cd $c && rm d /e", "delete /e ; ? known-only-when-run ; ? known-only-when-run ; ? folder-not-known ; ? folder-not-known"],
  ["by what `xargs` reads", "echo a | xargs rm", "? known-only-when-run ; ? program-not-known"],
  ["in either folder it may stand in", "cd a; rm b", "delete /w/a/b ; delete /w/b"],
  ["in both ways a shell may go up", "cd l/.. && rm b; rm l/../c", "delete /w/l/../b ; delete /w/b ; delete /w/l/../l/../c ; delete /w/l/../c"],
  ["a name of nothing", "rm ''", ""],
  ["by an option nobody knows", "rm --all a; mv --target=/x a b", "delete /w/a ; delete all /w/a ; write all /w/b ; ? does-more ; ? does-more"],
]);

table("the files a command reads", files, [
  ["by a redirection", "a < b", "read /w/b ; ? program-not-known"],
  ["by the programs that only read", "cat a; head -n 5 b; tail -5 c; wc -l d; ls -l e", "read /w/a ; read /w/b ; read /w/c ; read /w/d ; read /w/e"],
  ["and what is under them", "ls -lR a; grep -rn b c; grep -d recurse b c; ls", "read all /w/a ; read all /w/c ; read /w"],
  ["by `grep`, whose first word is no file", "grep a b; grep -e m n; grep -f c b; grep -r a; grep --file=c b", "read /w/b ; read /w/n ; read /w/c ; read all /w"],
  ["by `sed`", "sed -n 5,10p a; sed 's/a/b/g;y/c/d/' b", "read /w/a ; read /w/b"],
  ["by git", "git status; git -C /a log; git --git-dir=/b diff --no-index c d", "read all /w ; read all /a ; read all /b ; read /w/c ; read /w/d"],
  ["none, by the programs that only print", "env; env A=1; echo a; printf '%s' b; test -f c; [ -f d ]; true; pwd; date +%s; cd /a; exit 0", ""],
]);

table("why a command may touch more than is named", files, [
  ["nobody here knows what the program does", "make a", "? program-not-known"],
  ["a program whose name only the shell knows", "$A b", "? known-only-when-run"],
  ["a script", "bash a.sh; . ./b; source c", "? runs-a-file ; ? runs-a-file ; ? runs-a-file"],
  ["a program in another language", "python3 -c 'a'", "? program-not-known"],
  ["a text that is a word of another program", "env -S 'rm a'; env -S \"$A\"", "delete /w/a ; ? known-only-when-run ; ? known-only-when-run"],
  ["a text only the shell knows", "bash -c \"$A\"; eval $B", "? known-only-when-run ; ? known-only-when-run ; ? known-only-when-run"],
  ["a quote nothing closes", "echo 'a", "? never-closed"],
  ["a program that is defined in the text", "cat() { rm a; }; cat b", "read /w/b ; ? not-understood ; ? folder-not-known"],
  ["a script of `sed` that writes, runs or is not understood", "sed -n 'w a' b; sed 's/a/b/w c' d; sed s/a/b/e e; sed -f f g; sed 's/a/b/gw h' i; sed '1e a' j", "read /w/b ; read /w/d ; read /w/e ; read /w/g ; read /w/i ; read /w/j ; ? does-more ; ? does-more ; ? does-more ; ? does-more ; ? does-more ; ? does-more"],
  ["an option of `find` that writes, runs or follows a link", "find a -fprint b; find -L c; find d -follow; find e -fls f", "read all /w/a ; read all /w/c ; read all /w/d ; read all /w/e ; ? does-more ; ? does-more ; ? does-more ; ? does-more"],
  ["a command of git's that changes something, or is told a setting or a file", "git add a; git -c a=b log; git --exec-path=/a log; git diff --output=b; git log --output c; git", "read all /w ; ? program-not-known ; ? does-more ; ? does-more ; ? does-more ; ? does-more ; ? program-not-known"],
  ["a change of the clock", "date -s 1; date 0101", "? does-more ; ? does-more"],
  ["a variable that says what runs, or where", "PATH=/a ls b; GIT_DIR=/c git log; export LD_PRELOAD=d; GREP_OPTIONS=-r grep a b", "read /w/b ; read all /w ; ? changes-what-runs ; ? changes-what-runs ; ? changes-what-runs ; ? program-not-known ; ? changes-what-runs"],
  ["a variable that says what a program loads", "LD_PRELOAD=a ls b", "read /w/b ; ? changes-what-runs"],
  ["that variable, by `printf`", "printf -v PATH /a; ls b", "read /w/b ; ? changes-what-runs"],
  ["that variable, in the word of the option", "printf -vPATH /a; ls b", "read /w/b ; ? changes-what-runs"],
  ["that variable, where it has no value yet", "echo ${GIT_DIR:=/a}", "? changes-what-runs"],
  ["that variable, in a value and in the name of a file", "A=${GIT_DIR:=/a}; pwd > b${GIT_DIR:=/a}", "? changes-what-runs ; ? changes-what-runs ; ? known-only-when-run"],
  ["that variable, whatever value it has", "echo ${PATH::=/a}", "? changes-what-runs"],
  ["that variable, with an option of its own", "echo ${(U)PATH::=/a}", "? changes-what-runs"],
  ["that variable, in a sum", "echo $((PATH = 1))", "? changes-what-runs"],
  ["that variable, by a loop", "for PATH in /a; do ls b; done", "read /w/b ; ? changes-what-runs"],
  ["that name where it is given no value", "printf 'PATH=%s' a; echo PATH=/a ${PATH:-b}; for a in PATH; do pwd; done", ""],
  ["a first word that may say where `printf` writes", 'printf "$X" a; printf -v $X a; printf %s "$X"', "? changes-what-runs ; ? changes-what-runs"],
  ["a command in the place of an array, which `printf` runs", "printf -v 'a[$(rm b)]' c", "? known-only-when-run"],
  ["a command in the place of an array, which a test runs", "[ -v 'a[`rm b`]' ]", "? known-only-when-run"],
  ["a command in a value that a sum runs", "X='a[$(rm b)]'; echo $((X))", "? known-only-when-run"],
  ["a command in a value that the place of an array runs", "X='a[$(rm b)]'; echo ${Y[X]}", "? known-only-when-run"],
  ["a command in a value that stands for a name", "X='a[$(rm b)]'; echo ${!X}", "? known-only-when-run"],
  ["a command in the place a value is put", "X='a[$(rm b)]'; Y[X]=1", "? known-only-when-run"],
  ["a command in a text that nothing runs", "echo 'a[$(rm b)]'; printf %s 'a[`rm b`]'; echo ${a:-b} ${a[0]} ${a[@]}", ""],
  ["a sum, where no text holds a command", "echo $((a + 1)) ${a[b]}; [ -v c ]", ""],
  ["a value run as a text by its option", "echo ${(e)X}", "? known-only-when-run"],
  ["a value run as a prompt's text", 'echo "${X@P}"', "? known-only-when-run"],
  ["a pattern that runs a text for each file", "echo *(e:'rm b':)", "? known-only-when-run"],
  ["a pattern that runs a function for each file", "echo *(+a)", "? known-only-when-run"],
  ["a pattern of several names", "echo *(a|b) ${(f)X}", ""],
  ["more changes of folder than are followed", `${"cd a; cd b; cd c; ".repeat(3)}rm /d e`, "delete /d ; ? folder-not-known"],
  ["a change of folder the text does not name", "cd -; popd; pushd", "? folder-not-known ; ? folder-not-known ; ? folder-not-known"],
  ["a copy before it, that may hold a link", "cp a b && rm c; echo d > e", "read /w/a ; write all /w/b ; delete /w/c ; write /w/e ; ? link-may-stand-there ; ? link-may-stand-there"],
  ["a copy beside it", "rm a | cp b c", "delete /w/a ; read /w/b ; write all /w/c ; ? link-may-stand-there ; ? link-may-stand-there"],
  ["a move after it in a loop", "for x in 1 2; do rm d; mv e f; done", "delete /w/d ; delete all /w/e ; write all /w/f ; ? link-may-stand-there ; ? link-may-stand-there"],
]);

test("no path that is not whole is given out, and a command that cannot be read is never one that touches nothing", () => {
  const PIECES = ["rm ", "a ", "../b ", "/c/./d ", "cd x ", "&& ", "|| ", "; ", "| ", "& ", "( ", ") ", "{ ", "} ", "> e ", "$A ", "$(", "'", "\"", "if ", "then ", "fi ", "for x in ", "do ", "done ", "sh -c ", "eval ", "exit ", "! ", "D=/f ", "$D ", "cp ", "git ", "-C ", "\n"];
  const drawn = some(32, 6000, (pick, below) => Array.from({ length: 1 + below(14) }, () => pick(PIECES)).join(""));
  let [paths, unread] = [0, 0];
  for (const text of drawn) {
    const read = run(text);
    const { accesses, doubts } = filesTouched(read);
    paths += accesses.length;
    unread += read.unread.length;
    for (const { path } of accesses) if (!/^\/(?:[^/]+(?:\/[^/]+)*)?$/.test(path) || /\/\.(?:\/|$)/.test(path)) throw new Error(`${JSON.stringify(text)}: ${path}`);
    for (const { from, to, why } of read.unread) if (!doubts.some((one) => one.from === from && one.to === to && one.why === why)) throw new Error(`${JSON.stringify(text)}: ${why} is not among the doubts`);
  }
  expect(paths).toBeGreaterThan(2000);
  expect(unread).toBeGreaterThan(2000);
});

test("a long text is read in time", () => {
  const began = performance.now();
  const text = `${"cd a; D=/b; for x in c d; do rm $x $D; done; ".repeat(400)}${"if e; then ".repeat(40)}cd f${"; fi".repeat(40)}; ${"while e; do ".repeat(40)}cd /g${"; done".repeat(40)}`;
  expect(filesTouched(run(text)).accesses.length).toBeGreaterThan(100);
  expect(performance.now() - began).toBeLessThan(5000);
});

// ---- git

const git = ({ where: at, name, repositoryNamed, settings, arguments: words, givenMore }: GitCommand): string =>
  [`${where(at)}:`, name ?? "?", ...words.map(word), ...settings.map((one) => `{${word(one)}}`), ...(repositoryNamed ? ["{repository}"] : []), ...(givenMore ? ["{more}"] : [])].join(" ");

table("the commands of git's", (text) => gitCommandsIn(run(text)).map(git).join(" ; "), [
  ["with their folder", "git commit -m a; git -C /x push; git -C x -C y add b; cd /z && git -C .. tag", "/w: commit -m a ; /x: push ; /w/x/y: add b ; /|/z/..,/: tag"],
  ["with a folder only the shell knows", "git -C $X commit", "?|?: commit"],
  ["with settings", "git -c user.name=a -c core.editor=b commit; git --config-env=a=B log", "/w: commit {user.name=a} {core.editor=b} ; /w: log {a=B}"],
  ["for a repository that is named", "git --git-dir=/a commit; git --work-tree /b commit; git commit", "/w: commit {repository} ; /w: commit {repository} ; /w: commit"],
  ["for a repository that a variable names", "GIT_DIR=/c git commit", "/w: commit {repository}"],
  ["for a repository that is named inside a word", "echo ${GIT_DIR:=/a}; git commit", "/w: commit {repository}"],
  ["for a repository that is named before", "export GIT_WORK_TREE=/a; git commit; GIT_INDEX_FILE=b; git add c", "/w: commit {repository} ; /w: add c {repository}"],
  ["written otherwise", "/usr/bin/git push; GIT push; \\git push; 'g'it push; env git push; sudo -u a git push; command git push", Array.from({ length: 7 }, () => "/w: push").join(" ; ")],
  ["in a text for a shell, and in a word", "bash -c 'git push'; echo $(git push); eval git push; echo git push | sh; sh <<< 'git push'", Array.from({ length: 5 }, () => "/w: push").join(" ; ")],
  ["with what `xargs` gives it", "echo a | xargs git push; echo a | xargs -I{} git push {}", "/w: push {more} ; /w: push ?{}"],
  ["with a name only the shell knows, and with none", "git $A b; git; git --version", "/w: ? b ; /w: ? ; /w: ?"],
  ["by a variable of the text", "G=git; C=commit; $G $C", "/w: commit"],
  ["in no command of another program, in quotes or in a comment", "echo git push; grep 'git commit' a # git push\ngitk", ""],
]);

const push = (text: string): string => gitCommandsIn(run(text)).map(pushOf).map((one) => {
  if (one === null) return "no push";
  const references = one.references.map(({ kind, from, name, does }) => `${does} ${kind}${from === null && name === null ? "" : ` ${from ?? ""}:${name ?? ""}`}`);
  return [one.remote ?? "-", ...references, ...(one.more ? ["more"] : []), ...(one.dryRun ? ["dry"] : [])].join(", ");
}).join(" ; ");

table("what a push sends", push, [
  ["as git's settings say", "git push; git push origin", "-, add configured ; origin, add configured"],
  ["a reference that is named", "git push origin a b:c HEAD:refs/heads/d refs/tags/e tags/f", "origin, add named a:a, add named b:c, add branch HEAD:d, add tag refs/tags/e:e, add tag tags/f:f"],
  ["a tag that is named as one", "git push origin tag a", "origin, add tag refs/tags/a:a"],
  ["with force", "git push -f; git push --force-with-lease=a origin b; git push origin +c d; git push -uf origin e; git push -fo a origin i; git push --force-w origin g; git push --forc origin h", "-, rewrite configured ; origin, rewrite named b:b ; origin, rewrite named c:c, add named d:d ; origin, rewrite named e:e ; origin, rewrite named i:i ; origin, rewrite named g:g ; origin, add named h:h, more"],
  ["a removal", "git push origin :a; git push -d origin b; git push --delete origin tag c; git push --prune origin d", "origin, delete named :a ; origin, delete named b:b ; origin, delete tag refs/tags/c:c ; origin, delete named d:d"],
  ["every branch, every tag", "git push --all; git push --mirror origin; git push --tags origin; git push origin :; git push --follow-tags origin a", "-, add every-branch ; origin, rewrite every-branch ; origin, add configured, add every-tag ; origin, add every-branch ; origin, add named a:a, add every-tag"],
  ["nothing, for it only shows what it would do", "git push -n origin a; git push --dry-run --no-dry-run origin a", "origin, add named a:a, dry ; origin, add named a:a"],
  ["with words that belong to an option", "git push -o a origin b; git push --push-option a --repo=c origin b; git push --receive-pack a origin b", "origin, add named b:b ; origin, add named b:b ; origin, add named b:b"],
  ["what only the shell knows, or nobody", "git push origin $A; git push $B; git push $B a; git push --frob origin a; git push -x origin a; echo | xargs git push -n; git push --recurse-submodules=on-demand origin a", "origin, add configured, more ; -, add configured, more ; -, add named a:a, more ; origin, add named a:a, more ; origin, add named a:a, more ; -, add configured, more ; origin, add named a:a, more"],
  ["by the commands below `push`", "git send-pack a b; git http-push a", "a, add named b:b ; a, add every-branch"],
  ["nothing, by another command", "git stash push; git commit", "no push ; no push"],
]);

const commits = (text: string): string => commitsIn(run(text)).map(({ git: one, stages }) =>
  [`${where(one.where)}:`, ...stages.map(({ where: at, takes }) => `(${where(at)} ${takes === "tracked" ? "tracked" : takes.map(word).join(" ")})`)].join(" ")).join(" ; ");

table("what a commit takes in", commits, [
  ["nothing of its own", "git commit -m a", "/w:"],
  ["what was added before it", "git add a b && git -C /x stage c; git commit -m a; git add d; git commit", "/w: (/w a b) (/x c) ; /w: (/w d)"],
  ["every tracked file", "git commit -am a; git commit --all -m b", "/w: (/w tracked) ; /w: (/w tracked)"],
  ["the files it names", "git commit -m a b c; git commit -m a -- -d; git commit --author a b; git commit -F a b", "/w: (/w -- b c) ; /w: (/w -- -d) ; /w: (/w -- b) ; /w: (/w -- b)"],
  ["the files of a list", "git commit --pathspec-from-file a --pathspec-file-nul; git commit --pathspec-from-file=b", "/w: (/w --pathspec-from-file a --pathspec-file-nul) ; /w: (/w --pathspec-from-file=b)"],
  ["what a person is asked for", "git commit -p a; git commit --interactive", "/w: ; /w:"],
  ["values of its options that stand in one word with them", "git commit -ma b; git commit -Sa -uno; git commit -C a", "/w: (/w -- b) ; /w: ; /w:"],
]);

// ---- kinds

const DECLARED: DeclaredCommands = { "test-command": "just test --all", "heavy-commands": [" just  bench ", "cargo fuzz run", " "] };
const kind = (text: string): string => run(text).commands.map((one) => kindOf(one, DECLARED) ?? "-").join(" ");

table("the kind of a command", kind, [
  ["the project's own test command", "just test --all; just test --all b; just test; just build; env A=1 just test --all", "test-run test-run - - test-run"],
  ["what the project says is heavy", "just bench; cargo fuzz run a; cargo fuzz; just benchmark", "check check - -"],
  ["a test file, and the project's runner of them", "bash a.test.sh; bash tests/run.sh --only a.test.sh; ./a.test.sh; tests/run.sh; bash -x /p/tests/run.sh; bash test.sh; bash A.TEST.SH; bash -c a.test.sh", "test-run test-run test-run test-run test-run test-run test-run - -"],
  ["a runner of another folder", "bash run.sh; ./run.sh; bash other/run.sh; cd tests && bash run.sh; cd $X && bash run.sh", "- - - - test-run - test-run"],
  ["a runner of a folder a change of folder may have left it in", "cd /x || bash run.sh; cd /x/tests; bash run.sh", "- - - test-run"],
  ["a runner beside a change of folder that failed", "cd /x/tests || bash run.sh", "- -"],
  ["a start that runs nothing", "bash -n a.test.sh; bash tests/run.sh --list; tests/run.sh --dry-run; bash tests/run.sh --only; bash --version; bash -o noexec a.test.sh", "- - - - - -"],
  ["a script whose name only the shell knows", "bash \"$X\"; for t in a.test.sh b.sh; do bash $t; done; X=a.sh; bash $X; bash -c \"$X\"", "perhaps-test-run - test-run - - - - -"],
  ["a script of which the end of the name is typed", "bash $X/run.sh; bash $(a b/c)/a.test.sh; bash $X.sh; bash *.test.sh; bash $X/a.sh; bash $X.py; bash $X/b$Y", "perhaps-test-run - perhaps-test-run perhaps-test-run perhaps-test-run - - perhaps-test-run"],
  ["a file that is named and not run", "cat a.test.sh; ls tests/run.sh; grep a tests/run.sh; a.test.sh; git add tests/run.sh", "- - - - -"],
  ["the usual programs for tests", "pytest; jest a; vitest run; npm test; pnpm test; yarn test; cargo test; go test ./...; make test; make check", Array.from({ length: 10 }, () => "test-run").join(" ")],
  ["through a runner of packages", "npx vitest; bunx jest; python3 -m pytest; uv run pytest; pnpm exec playwright test; pnpm vitest; yarn eslint a; npx --yes tsc", "test-run test-run test-run test-run browser test-run check check"],
  ["an install", "npm install; npm ci; pnpm add a; yarn install; pip install a; pip3 install a; uv sync; uv pip install a; brew install a", Array.from({ length: 9 }, () => "install").join(" ")],
  ["a build", "npm run build; cargo build; go build; make; make all; docker build .", Array.from({ length: 6 }, () => "build").join(" ")],
  ["what runs a browser, compiles or checks", "playwright test; cypress run; lighthouse a; next dev; next build; tsc -p a; eslint .; mypy a; pyright; cargo clippy; npm run lint; yarn typecheck; bun run lint; next lint; vue-tsc", "browser browser browser compile compile check check check check check check check check check check"],
  ["the same programs, asked for their version or their help", "tsc --version; eslint --help; lighthouse -h; playwright install; make clean; npm run dev; pip list; uv lock; brew list; docker ps; go vet; npm; npm lint", "- - - - - - - - - - - - -"],
  ["written otherwise", "/usr/bin/make test; MAKE test; 'pyt'est; A=1 pytest; sudo pytest; time pytest; if pytest; then a; fi", "test-run test-run test-run test-run test-run test-run test-run -"],
  ["in a text for a shell, and in a word", "bash -c 'pytest a'; echo $(pytest); echo pytest", "- test-run test-run - -"],
]);

test("each kind stands beside its command, and those that wait for room are told from those that do not", () => {
  expect(kindsIn(run("echo a; npm ci && pytest"), DECLARED).map(({ kind: one, command: { command } }) => [one, command.from])).toEqual([["install", 8], ["test-run", 18]]);
  expect((["test-run", "browser", "compile", "check", "install", "build", "perhaps-test-run"] as const).map(weightOf)).toEqual(["heavy", "heavy", "heavy", "heavy", "light", "light", "perhaps-heavy"]);
});

// ---- the places of the shell this module answers for

test("each place where the shell refuses by its own reading has the reason why no rule stands here, or the one difference in how a command is read", () => {
  // This module has no rule, so no place can name one.
  const given = (line: string): boolean => /^(?:[^\t]+\t){5}(?:no-rule \S+ \S+ .*\S|difference 13)$/.test(line);
  const lines = readFileSync(join(ROOT, "rules/shell-places/shell-command.tsv"), "utf8").split("\n").filter((line) => line !== "");
  expect(lines.length).toBe(68);
  expect(lines.filter((line) => !given(line))).toEqual([]);
  const [first = ""] = lines;
  expect(["", "no-rule", "no-rule because", "no-such-rule", "difference", "difference 1"].filter((wrong) => given(first.replace(/[^\t]*$/, wrong)))).toEqual([]);
});

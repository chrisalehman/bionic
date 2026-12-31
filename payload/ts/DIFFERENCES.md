# The record of differences

The program is a translation of the shell at the commit `tools/record/COMMIT` names, and that shell is the definition of
right. A fault of the shell is kept. Each place where the program differs on purpose is listed here, with the reason the change
of language forces it. One difference has another reason: the folder removal refuses more than `rm -rf` does, under the rule
that nothing bionic runs may delete outside its own folder (REQ-20).

Add a line with each new difference, and change the count with it. `tests/shape.test.ts`, section DIFFERENCES, checks the
count and the reasons, and that `payload/ts/MAP.tsv` holds a function under another name if, and only if, `stand-ins` is
listed.

Differences: 28

## Differences

| name | what differs | reason |
|---|---|---|
| folder-removal | A folder is removed with its contents only by a call that names its owner. An empty path, the root, `.`, `..`, the home or a folder that holds it, a path outside the owner, and an owner that is the root or holds the home are refused: nothing is removed, one line names the path and the owner, and the program ends with 99. A link handed over with a slash after it is removed itself, where `rm -rf` empties what it points at. | REQ-20: nothing bionic runs may delete outside its own folder. |
| judge-clock | The judge alone sets `BIONIC_CLOCK_EPOCH`, the second at which the program's clock starts; it runs on from there. | language: the program asks the system for the time, so the stand-in `date` on the search path, which pins the shell's clock, does not reach it. |
| stand-ins | A function the shell defines again for a while, over one that is there, is an entry of the state that the replaced function runs first. Each place is a row of `payload/ts/MAP.tsv` whose name differs from its function. | language: an imported function cannot be defined again. |
| launchers | Each script a person or the host starts is a launcher that starts the one program, a row of `tools/launchers/doors.tsv` with `program`; the libraries that were only sourced are gone. | language: the logic is TypeScript, which does not run as the script at that path. |
| first-build | The first call after an install or an update builds the program on the machine before it answers. | language: TypeScript is built into a program, and shell was run as it stood. |
| broken-program | Where the program is missing, cut short, dies, or has not answered the margin `SC_MARGIN_S` before the host's limit, which `tools/ts/launchers.ts` takes from the recorded commit, the launcher gives the answer its script gives without its library, and says in one line what is wrong. | language: a built program can be missing or cut short, or die, apart from the script that stands for it. |
| crash-code | A fault of the program itself, or a start it cannot read, ends it with 99, which no shell file exits with, and prints what went wrong. | language: a program can fail where bash says so and goes on. |
| older-version | An older version of the plugin left in the cache is named in the refusal and its shell library is never used. | language: that version holds no program that this launcher can start. |
| interrupt-without-perl | Under bash 3.2 on a machine with no `perl`, a call with no registered limit does not hear a terminal's INT or QUIT. | language: the launcher stays to answer for the program, so it starts it behind `&`, and bash 3.2 cannot undo what that ignores. |
| setup-bun | Setup offers Bun, the version `payload/ts/BUN` pins, checked against its published sum, as it offers git and jq. | language: the program is built with Bun. |
| setup-first-step | Setup's script keeps a first step in shell, written by hand, which obtains Bun, builds the program and hands over to it. | language: a machine with no Bun cannot start the program. |
| wall-lets-bun-through | While the program cannot start, the wall on shell commands lets through one more line, as one whole string: setup's line with the yes for Bun alone (`bun` in the `passes` column of `tools/launchers/doors.tsv`). | language: without it no session could obtain the Bun the program is built with. |
| remover | The script that removes bionic stays shell, and can remove two more things: the built program and the Bun setup fetched. | language: both exist only because the program is built with Bun. |
| text-tools | The program does the work of awk, sed, grep, tr, jq, cut, sort and their kind itself and starts none of them. | language: the program does its own text work. |
| tool-errors | What bash or a text tool itself writes to standard error, such as `cd: no such file`, is not copied. | language: the program runs neither bash's own commands nor those tools, so their words are not there. |
| signal-while-working | A signal with no trap that comes while the program works ends it at once, and the EXIT trap does not run. | language: the system hands a signal to a JavaScript program only between two of its steps. |
| signal-answered-later | A trapped signal that comes while another program runs is answered at the next wait or at the end, not right after that program. | language: the system hands a signal to a JavaScript program only between two of its steps. |
| interrupt-in-a-pause | INT with no trap ends a script that is pausing, where bash goes on if the signal reached the shell and not its `sleep`. | language: a pause is a wait inside the program, with no second process to tell the two apart. |
| quit | QUIT with no trap ends the program, where bash 5.3 ignores it. | language: the system's own answer to QUIT is left in place. |
| signal-exit | A program ended by a signal exits with 128 and the signal's number, and is not itself ended by the signal. | language: the program ends by a code of its own after its cleanup. |
| one-process | A subshell is no process, so it has the main program's process id. | language: a program cannot fork. |
| unbound-line | The line for an unbound variable names the variable without the file and line. | language: the program has no shell file or line to name. |
| failed-write | Text that could not be written is not printed again at the next write elsewhere, as bash 3.2 does. | language: the kit holds no buffer of bash's kind. |
| library-folder | A library is never taken from a folder. Where the folder `BIONIC_LIB` names, or the loader's own, holds another text under a library's name, the program runs its own; where the file is missing there, its functions are there all the same. | language: the program holds every library, so a folder can neither give it another text nor take one away. |
| environment-bytes | A value of the environment with bytes that are no text reaches the program, and what it starts, with the mark Bun puts in their place. | language: Bun reads the environment as text. |
| folder-gone | A program started from a folder that has gone is started in `/`, with `PWD` as it was. | language: the call that starts a program from JavaScript needs a folder that is there. |
| workshop-size | The release check counts TypeScript where it counted shell. | language: the source is TypeScript. |
| workshop-tests | The project's test command starts the judge, and the old test files leave the branch. | language: the old tests call shell functions, which the program does not have. |

## Fields the comparison does not hold to the byte

The fields the judge does not compare are listed with their reasons in `tools/record/cannot-repeat.tsv`.

## Changed lines of a page or a registration

Sections REGISTRATIONS and PAGES of `tests/shape.test.ts` hold every registration and every skill, role, command and context
page to the recorded commit's, but for the rows of a table here. There is no row. A row is the file, the line as it was and the
line as it is, each a JSON string between backticks (`-` for a line taken out), and the reason.

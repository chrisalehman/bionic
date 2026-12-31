# The record of differences

The program is a translation of the shell at the commit `tools/record/COMMIT` names, and that shell is the definition of
right. A fault of the shell is kept. Each place where the program differs on purpose is listed here, with the reason the change
of language forces it. One difference has another reason: the folder removal refuses more than `rm -rf` does, under the rule
that nothing bionic runs may delete outside its own folder (REQ-20).

Add a line with each new difference, and change the count with it. `tests/shape.test.ts`, section DIFFERENCES, checks the
count, the reasons, the places of the third part, and the fields of the fourth.

Differences: 27

## Differences

| name | what differs | reason |
|---|---|---|
| folder-removal | A folder is removed with its contents only by a call that names its owner. An empty path, the root, `.`, `..`, the home or a folder that holds it, a path outside the owner, and an owner that is the root or holds the home are refused: nothing is removed, one line names the path and the owner, and the program ends with 99. A link handed over with a slash after it is removed itself, where `rm -rf` empties what it points at. | REQ-20: nothing bionic runs may delete outside its own folder. |
| judge-clock | The judge alone sets `BIONIC_CLOCK_EPOCH`, the second at which the program's clock starts; it runs on from there. | language: the program asks the system for the time, so the stand-in `date` on the search path, which pins the shell's clock, does not reach it. |
| stand-ins | A function the shell defines again for a while, over one that is there, is an entry of the state that the replaced function runs first. The places are listed below. | language: an imported function cannot be defined again. |
| launchers | Each script a person or the host starts is a launcher that starts the one program; the libraries that were only sourced are gone. | language: the logic is TypeScript, which does not run as the script at that path. |
| first-build | The first call after an install or an update builds the program on the machine before it answers. | language: TypeScript is built into a program, and shell was run as it stood. |
| broken-program | Where the program is missing, cut short, dies, or has not answered 3 seconds before the host's limit, the launcher gives the answer its script gives without its library, and says in one line what is wrong. | language: a built program can be missing or cut short, or die, apart from the script that stands for it. |
| crash-code | A fault of the program itself, or a start it cannot read, ends it with 99, which no shell file exits with, and prints what went wrong. | language: a program can fail where bash says so and goes on. |
| older-version | An older version of the plugin left in the cache is named in the refusal and its shell library is never used. | language: that version holds no program that this launcher can start. |
| interrupt-without-perl | Under bash 3.2 on a machine with no `perl`, a call with no registered limit does not hear a terminal's INT or QUIT. | language: the launcher stays to answer for the program, so it starts it behind `&`, and bash 3.2 cannot undo what that ignores. |
| setup-bun | Setup offers Bun, one pinned version checked against its published sum, as it offers git and jq. | language: the program is built with Bun. |
| setup-first-step | Setup's script keeps a first step in shell, written by hand, which obtains Bun, builds the program and hands over to it. | language: a machine with no Bun cannot start the program. |
| wall-lets-bun-through | While the program cannot start, the wall on shell commands lets through one more line, as one whole string: setup's line with the yes for Bun alone. | language: without it no session could obtain the Bun the program is built with. |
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
| environment-bytes | A value of the environment with bytes that are no text reaches the program, and what it starts, with the mark Bun puts in their place. | language: Bun reads the environment as text. |
| folder-gone | A program started from a folder that has gone is started in `/`, with `PWD` as it was. | language: the call that starts a program from JavaScript needs a folder that is there. |
| workshop-size | The release check counts TypeScript where it counted shell. | language: the source is TypeScript. |
| workshop-tests | The project's test command starts the judge, and the old test files leave the branch. | language: the old tests call shell functions, which the program does not have. |

## The places a function stands in for another

Places: 27

| shell file | inside | in the place of | its name in the translation |
|---|---|---|---|
| `hooks/poker/judge.sh` | `cur7_judge` | `owed_list` | `cur7_judge__owed_list` |
| `hooks/poker/judge.sh` | `cur7_judge` | `poker_owed_close` | `cur7_judge__poker_owed_close` |
| `hooks/poker/plan.sh` | `run_counts` | `reader_events` | `run_counts__reader_events` |
| `hooks/poker/plan.sh` | `run_counts` | `reader_facts` | `run_counts__reader_facts` |
| `hooks/poker/proof.sh` | `poker_held` | `_log_put` | `poker_held___log_put` |
| `hooks/poker/sitrep.sh` | `_sitrep_ledger_facts` | `reader_facts` | `_sitrep_ledger_facts__reader_facts` |
| `hooks/poker/sitrep.sh` | `_sitrep_ledger_facts` | `reader_facts` | `_sitrep_ledger_facts__reader_facts_2` |
| `hooks/poker/sitrep.sh` | `_sitrep_ask` | `reader_facts` | `_sitrep_ask__reader_facts` |
| `hooks/session-start.sh` | `ss_ask` | `reader_facts` | `ss_ask__reader_facts` |
| `payload/scripts/close-out.sh` | `co_close_archived` | `reader_events` | `co_close_archived__reader_events` |
| `payload/scripts/lib/owed.sh` | `owed_open` | `_log_put` | `owed_open___log_put` |
| `payload/scripts/lib/plan-read.sh` | `plan_step_past` | `reader_facts` | `plan_step_past__reader_facts` |
| `payload/scripts/lib/plan.sh` | `_plan_matrix_acs` | `reader_facts` | `_plan_matrix_acs__reader_facts` |
| `payload/scripts/lib/proof.sh` | `_proof_facts_out` | `reader_events` | `_proof_facts_out__reader_events` |
| `payload/scripts/lib/proof.sh` | `proof_step_held` | `reader_facts` | `proof_step_held__reader_facts` |
| `payload/scripts/lib/proof.sh` | `_proof_ask` | `reader_facts` | `_proof_ask__reader_facts` |
| `payload/scripts/lib/reader.sh` | `_reader_answer` | `reader_facts` | `_reader_answer__reader_facts` |
| `payload/scripts/lib/reader.sh` | `reader_criteria` | `reader_facts` | `reader_criteria__reader_facts` |
| `payload/scripts/lib/units.sh` | `_units_place` | `reader_facts` | `_units_place__reader_facts` |
| `payload/scripts/lib/units.sh` | `units_runnable` | `_units_live` | `units_runnable___units_live` |
| `payload/scripts/lib/units.sh` | `units_runnable` | `_units_held_cmd` | `units_runnable___units_held_cmd` |
| `payload/scripts/lib/units.sh` | `_units_statuses` | `reader_facts` | `_units_statuses__reader_facts` |
| `payload/scripts/lib/walls.sh` | `wall_evidence_gate` | `refuse` | `wall_evidence_gate__refuse` |
| `payload/scripts/lib/walls.sh` | `wall_gate_judge_steps` | `refuse` | `wall_gate_judge_steps__refuse` |
| `payload/scripts/lib/walls.sh` | `matrix_person_owes` | `plan_read_criteria` | `matrix_person_owes__plan_read_criteria` |
| `payload/scripts/lib/walls.sh` | `_eg_prelude` | `bionic_finding_root` | `_eg_prelude__bionic_finding_root` |
| `payload/scripts/lib/walls.sh` | `wall_background_suite_guard` | `bionic_finding_root` | `wall_background_suite_guard__bionic_finding_root` |

## Fields the comparison does not hold to the byte

These are no differences of the program: two runs of the shell itself do not give them the same. `tools/record/cannot-repeat.tsv`
says where each stands.

| field | why it cannot repeat |
|---|---|
| unique-id | Made of the process number, a random number and a count. |
| pid | The machine numbers each process. |
| pid-name | A session file is named by the number of its process. |
| holder | The process that holds a lock is named by its number. |
| process-start | `ps` says when a process started by the system's clock, which nothing can pin. |
| seconds | The shell's own counter of seconds reads the real clock. |
| bash-clock | Under a newer bash a hook takes the time of its log line from the system's clock. |
| start-cost | The doctor measures how long this machine takes to start a program. |
| cpu | The processor time a run has used so far. |
| killed-sleep | bash says that a sleep was ended, with its process number, once for each look the watcher took. |
| progress | How many looks see a run at work depends on the machine. |
| git-index | git keeps the disk number and the change time of each file in it. |
| pid-file | The file holds a process number alone. |
| bash-trace | A test's own trace of the lines a hook ran holds process numbers, and is no answer of the hook. |
| watcher | The watcher goes on beside its test, so how often it has looked when the test comes back depends on the machine. |
| at-once | One test starts eight calls of one hook at once, and which is first is not fixed. |

## Changed lines of a page or a registration

None. The registrations and every skill, role, command and context page are the recorded commit's. A changed line is a row of
a table here: the file, the line as it was and the line as it is, each a JSON string between backticks (`-` for a line taken
out), and the reason.

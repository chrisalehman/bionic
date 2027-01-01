# The recorder

It runs the shell's old test files at the commit named in `COMMIT`, once, and writes down what every hook, verb and script answered: the call, its answer, and the folder before and after. The judge replays these recordings against the TypeScript program.

## Making them

```
bun install --frozen-lockfile                          # first, outside the sandbox
bun tools/ts/record.ts                                 # all test files, four at once
bun tools/ts/record.ts stop-check.test.sh              # or those named
```

`COMMIT` is the one place that names the commit: the judge and the tests read it there too. A commit this repository does not hold is refused.

It records only inside the sandbox, and starts itself through `tools/ts/sandbox.ts` when it is started outside. The result goes to the project's untracked `.bionic/recordings/<commit>/`, which every tree finds through git's common folder. Where a guard has put the sandbox up already, there are two commands: `bun tools/ts/sandbox.ts bun tools/ts/record.ts` inside it, then `bun tools/ts/record.ts put <the folder it names>` outside.

`bun tools/ts/record.ts same <a> <b>` compares two recordings, apart from the fields `cannot-repeat.tsv` names. It prints each call that differs and where, and ends with 1 if there is one.

## What of the environment is kept

`environment.tsv` lists the names of a call's environment that are kept, each with its reason. Every other name is dropped, with its value, before the call is written down. So a name nobody thought of is left out, and not kept by accident. A name whose value may be a secret is never listed.

A dropped value may still stand somewhere else: in what a script printed, or in a file it wrote. So two searches are made, each where the values are known, and each before anything is written where it would stay.

- **What a recorded call held.** When a test file has run, all that would be kept of it is searched for every dropped value of its calls. Where one is found, that test file is `refused`: its line in `ran.tsv` names the dropped names and where each stood, never a value, nothing of it is kept, and the making does not finish. A search that ends with an error keeps nothing either.
- **What whoever started the recorder holds.** The sandbox drops those values, so nothing inside it can look for them, and none is handed in. `put` looks for them, in all it is about to copy, with the environment it was itself started with. Where one is found it names it and the place, and copies nothing. The one command ends with `put`. Where `put` is a command of its own, start it from the same shell as the making.

Either the script or test that lets the value out is changed, or the name is no secret and is listed with its reason. Then a `refused` test file is made with `--after`, and a refused `put` is started again.

Three kinds of value are not searched for, or are no find. One under eight bytes, such as a count, stands in any text by chance. A path in the run's own folder is written in its fixed form. And a text that stands in the commit's own files is open to all who have the repository.

## What cannot repeat

`cannot-repeat.tsv` names every field that two makings of the same commit may differ in, each with its reason. A row is a name, a kind, a pattern and the reason:

- `text`: what the pattern finds may differ, apart from its first group. Most are process numbers and readings of the real clock.
- `line`: a line that begins so may be there or not.
- `file`: a file at such a path may differ, or be there or not.
- `time`: when the file or folder at such a path was last written may differ.
- `input`: of the calls the pattern names, by test file and number, the standard input may differ and nothing else.
- `commit`: of the calls the pattern names, by test file and number, the names of commits may differ, in the answers and in the folders, and git's own store with them. The test commits something that holds a path of the run, so the commit has another name in each run.
- `test`: of the calls the pattern names, by test file and number, the shell itself runs several processes at once and does not fix their order, or it reads the system's clock. So the times, the names of commits (which hold a time), the `line`, the input of each call and the folders may differ. The doors, their order, arguments, answers and codes may not.

A sum of a text that holds such a field cannot repeat either. The recorder keeps that text in `sums.tsv`, and the comparison goes by the text without its fields, not by the sum.

The judge uses the same list. For a call of a `test` row it can hold the program to its answer and its code, and to no time, and to a folder only where the call had none beside it.

`--width <n>` says how many test files run at once; it is 4 unless said. A whole making takes hours, so one that is stopped can be gone on with. However it is stopped, each world ends what it started and goes, and a test file that was under way is made again: `--after <its kept folder>` takes over each test file it has whole and runs only the rest. The same makes a failed file again.

Only a test file that passes is recorded from. `ran.tsv` has a line for each: name, `recorded`, `not-recorded` or `refused`, calls, seconds, reason. The recorder slows every program a door starts, so a check that counts or times programs may fail for that alone. `disturbed.tsv` names such checks, each with its reason. A file that fails no other is recorded, and its line says how many it failed.

## What a recording holds

| File | Content |
|---|---|
| `commit` | The commit, written last. A folder where it is empty or missing is not whole. |
| `calls/<test>.jsonl` | One call a line, in the order they were started. |
| `objects`, `objects.idx` | Each content once, deflated. A line of the index is `<id> <start> <length>` in `objects`; the id is the SHA-1 of the content. |
| `output/<test>.txt` | All that a test file wrote, each check line in its place, of the files that failed too. |
| `sums.tsv` | Sums the shell took of a text that holds a path of the run or a field that cannot repeat: sum, kind, id of the text. |
| `doors.tsv` | Each door and how many recordings it has. The scripts among them are those `scripts.tsv`, beside this file, lists. |
| `cannot-repeat.tsv` | The fields that cannot repeat, as this folder named them when the recordings were put there. |
| `began` | The commit, written first: what `--after` goes by. |
| `made-in` | Three lines: the fixed run folder, the locale, the time zone. |
| `unended.tsv` | Calls that never ended, because their test killed them and all around them. They have no recording. One may have ended just before that in another making: the comparison says so and does not count it. |
| `traced.tsv` | Calls the recorder left alone, since it starts a door's bash a second time: those with a `BASH_ENV` or under bash's trace, by which a test counts what that bash does, and those of a copy with a line of the test's own ahead of the recorder's. They have no recording. |
| `logs/` | What the runner said of each test file, in the kept folder only. |

A call has these fields:

| Field | Meaning |
|---|---|
| `commit`, `test`, `n` | Where it comes from; `n` is its number in its test file. |
| `line` | How many lines its test file had written when it started. A call with `line` 41 came after line 41 of `output/<test>.txt` and before line 42, so the check it served is among the next check lines. Like `test` and `n` it says where the call comes from. It is no answer of the door, and nothing to hold the program to. |
| `door`, `script`, `args` | The shipped script, the path it was started by (which may be a test's own copy), its arguments. |
| `bash`, `cwd`, `env`, `umask` | The shell that ran it, its folder, its umask, and of its environment the names `environment.tsv` lists. |
| `clock` | The second the pinned clock stood at when it began. |
| `stdin`, `out`, `err` | `kind` (`file`, `pipe`, `null`, `tty`, `closed`) and `id`, the content. An `err` of kind `out` went to the same place as the output and is inside it. |
| `code` or `signal` | How it ended. A `code` of null: a watcher killed outright. |
| `before`, `after` | The id of the world's folder. |
| `changed` | The script is a test's own copy and differs from the shipped one, so the answer is not the shipped script's. A copy may also stand beside a changed library: compare the folder it is in. |
| `inner` | Doors it started itself. They are noted, not recorded. |
| `node` | What it asked of `node`, `npm` or `npx`, a line each. The stand-ins answered; no Node was started. |
| `beside` | Calls that ran at the same moment. Its answer may depend on which came first. |
| `left` | It left a job running that still held its output. |
| `kept` | The watcher, which kept its own process: the folder after it was kept a moment late. |
| `own_clock` | It ran under a bash that reads the system's clock itself, so its times are real ones. |
| `ms` | How long it took, the recorder included. |

A folder is a content too: a line for each name, `<kind> <mode> <time> <id> <name>`. The kinds are `d` folder, `f` file, `l` link (its id is that of what it says), `u` unreadable, `x` neither. The time is a pinned one. Its fraction only keeps the order in which files of one second were written.

## Replaying one

**Put the paths back.** A run's folder has a new random name each time, so a recording is written as if it had been made in the folder `made-in` names, a path of the same length. A world is `<run>/r<nn>`, with `t` the temp folder, `h` the home and `p` the plugin, a clone of `<run>/g`. To replay in another run's folder, replace the fixed path by it in every text, name and link. It occurs in four forms: whole, without `/private`, each of those with every other character than a letter or a digit turned into `-`, and the last part of its name alone.

**Leave git's own store as it is.** The name of a commit is a sum too, of all it holds. So the stand-in git stores every text with the fixed path in it, and gives the path of the run back when it writes a file or prints what is stored. Put the paths back in the files beside `.git` and in git's own small files, never in `.git/objects`; the stand-in git then finds both the same. Its `index` is kept without the sizes and times of the files and has the time 0, so git compares the files themselves.

**Put the sums back.** The shell names files by the sum of a path. Those sums too are written as they would be in the fixed folder. For each line of `sums.tsv`, put the paths back in the text and take its sum: that is what the fixed sum becomes. The kinds are `cksum`, `cksum-hex` (the same number as eight hexadecimal digits) and `sha256`. A text may hold an earlier sum of the list, so go in the list's order.

**Start the stand-ins.** `bun tools/ts/record.ts stand-ins <world> <second>` puts in `<world>/b` the programs the recording ran with: a clock pinned at that second, git's dates, numbered temporary names, a calm machine, an `npm` that always answers the same, a `diff` that compares a pipe or a device without a file in `/tmp`, which the sandbox closes. They also pin git's configuration. The person's and this Mac's are never read: a world's home has a `.gitconfig` with a name, an address and the first branch `main`, and where a test sets another home and names no configuration, git still finds `init.defaultBranch=main` in `<world>/o/gitconfig`. What a test sets itself stands. Git packs with one thread, so the same objects always give the same pack. `b` comes before the system's programs in the recorded search path, and a test's own folder of links points to it.

**The clock stands still.** It moves on by a second when a test starts a door, and by a sleep's length when the sleep runs to its end, whoever sleeps. A sleep ended early does not move it. Two kinds of sleep never do, for how many of them end before the test looks does not repeat. A sleep of a second or less is one look of many at something, unless the test's own shell sleeps that second; only a loop that waits for the clock itself moves it by such looks. And a sleep of half a minute or more only keeps a process alive, or is a door's deadline.

**The Mac shows through in places.** The search path is the system's and Homebrew's, so the doctor's answers say which of Homebrew's programs this Mac had. Where a script writes a path with `%` for each `/`, or cuts one short, the path keeps this Mac's own temp folder in place of the fixed one. The person's home, settings and git configuration do not.

## What the recorder does to a test

It changes six things in its copy of a test file or its prelude. They are taken out again of what is kept.

- The system's `stat`, named by its whole path, becomes the stand-in.
- A `sleep` started under another name becomes the system's own.
- A folder made in `/tmp`, which the sandbox closes, is made in the world's temp folder.
- What a test starts in `/` is started in the world's own folder, which is in no project either. Bash can write no here-document in `/`, and would hand the door nothing.
- Bash's `$RANDOM` becomes the world's next number, from 10001 on. A test writes it into files it commits, and so into the name of every commit after it.
- The two builds `time-target` starts at once go one after the other.

Every program is slower under the recorder. So that a test does not fail for that, its own short looks are three times as far apart, a deadline it lowers comes up to a second and a half later, and a script of its own that sleeps a second sleeps three. The pinned clock counts what was asked for.

Three test files cannot pass here and are not recorded, for each needs a path outside the sandbox: `grant` and `detect-probes` (the system's folder for here-documents; neither starts a door) and `walk-kit` (the system's own `mktemp`, which a search path of the test's own finds before the stand-in).

## The other files here

`tools/ts/record.ts` starts everything here: it makes each world, runs its test file, and refuses or keeps what came of it. `World.pm` holds the clock, the fixed form and the store. `tap.pl` records one call: one line, put before the first line of code of every door in the clone, hands the call to it. `standin.pl` is every stand-in. `filter.pl` keeps the run's path out of what git stores. `finish.pl` gathers, counts the doors and compares. `disturbed.tsv` lists the checks that fail only because their file is recorded. `unrecorded.tsv` lists the doors with no recording, each with its reason. The five programs are Perl, not TypeScript, because one or more of them starts for every program a recorded script runs, and they last only as long as there is shell to record.

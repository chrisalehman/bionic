# How a shell file of bionic becomes a TypeScript module

For the writer of a module. The shell is the definition of right: the module prints the same bytes, ends with the same code, and leaves the same files, for the same input. Nothing is improved on the way. A fault of the shell is copied and written down.

Read the first three parts whole. The tables at the end say which kit operation stands for which shell form.

## 1. The frame of a module

- **One shell file is one module, one shell function is one exported function with the same name**, in the same order. `hooks/stop.sh` is `payload/ts/hooks/stop.ts`; `payload/scripts/lib/time.sh` is `payload/ts/scripts/lib/time.ts`. The shell file's own lines, those outside any function, are its door: one function that takes `(st, self, args)`, where `self` is `$0`.
- **A module imports nothing from outside `payload/ts/`.** The sum that names a built program covers that folder alone, so a change outside it would be served by the old build.
- **The declarations are written for you, with empty bodies.** You fill bodies. A declaration that is wrong is reported, not changed: other writers call it.
- **A module reaches files, programs, the clock and chance only through the kit**, `payload/ts/kit/`. It imports the kit, `shapes.ts`, `state.ts` and other modules, nothing else.
- **No code runs when a module loads.** Only constants stand outside functions, because the libraries import one another in circles.
- **The text that a person or a caller sees is copied, never typed anew.**
- **An operation the kit lacks is asked for.** Say which shell line needs it. Do not write it in your module: the next writer would write it again, differently.
- **A name that a shell variable had stays its name.** A comment says why the code is so, and names no task and no document of the work.

`bun run check` passes before you hand in. It checks the types of the whole tree. It also refuses what the compiler lets through: a value with no type, `as` and `!` (save on `JSON.parse`), a number asked as true or false, a promise nobody awaits, a module that reaches past the kit, and one from outside `payload/ts/`. The compiler is needed only for this check, never to build or to run the program.

A test is started as `bun tools/ts/fenced.ts bun test <file>`, with the file's path in the repository, and in no other way: the system then refuses every write outside the run's own folder. The first import of a test file is `"./preload.ts"`, which ends a run that is not inside that fence. The packages are fetched before, outside it, with `bun install --frozen-lockfile`.

### The state

`st` is the first argument of every function that reads or sets a shared variable, or reaches the environment, the folder, the clock or a stream, or calls one that does. It holds what the shell held:

| Shell | State |
|---|---|
| a variable that functions share, `OBS_ROW` | `st.OBS_ROW`, the same name in capitals |
| an exported variable, `$HOME`, `${BIONIC_X:-}` | `st.env["BIONIC_X"] ?? ""` |
| `$PWD`, `$IFS`, `$$`, `$PPID` | `st.PWD`, `st.IFS`, `st.pid`, `st.ppid` |
| `set -o pipefail`, `set -u`, `set -f`, `shopt -s nocasematch` | `st.options` |
| `${BASH_VERSINFO[0]}` | `st.bash`, asked by `atLeast(st.bash, 4, 2)` |
| `f() { …; }` over a function that is there | `st.standIns.f` |
| `declare -F f`, `type -t f` | `isDefined(st, "f")`, imported from `state.ts` |
| `bionic_need lib.sh f` | `bionic_need(st, "lib.sh", "f")`, of `scripts/lib/loader.ts` |
| `>&2`, standard output | `st.err(…)`, `st.out(…)` |

A list in the state is replaced, never changed in place: `st.LIST = [...st.LIST, x]`. A subshell's copy shares it.

One program holds every function, while a script had only its own and those of the libraries it loaded, and some functions answer differently for that. `isDefined` is the one question: it is yes where any file in `st.loaded` defines the function, and where `st.standIns` holds it. Do not look up which file defines a function, and do not ask `st.loaded` for it: `bionic_need run.sh plan_read_header` loads nothing where `plan-read.sh`, which defines it, is there.

The door puts its own script and each library its script loads into `st.loaded`; a library loaded by `bionic_need` is put there by it, and one loaded by `.` by the line that runs its `load`. Each is named by its path in the repository, as `MAP.tsv` writes it, because two files can have one base name: `payload/scripts/lib/line.sh` and `hooks/poker/line.sh` hold other functions. `unset -f f` takes the file out again.

## 2. The eight ways a function answers

A shell function can print, set variables, give a status, or end the program. Its declaration says which, and the type of `st` says whether it may write: **a function that returns its text takes a state without `st.out`**, so the compiler refuses a stray write.

A function returns exactly what the shell printed, the last newline included. The caller trims, where the shell had `$( )`.

### Answer 1. It prints, and nobody reads its status: `Prints`

```sh
fmt_mark() { printf '%s: %s\n' "$1" "${2:-none}"; }
```
```ts
export function fmt_mark(name: string, value = ""): Prints {
  return `${name}: ${value || "none"}\n`;
}
```

A long printer collects: `let out = ""; … out += …; return out;`. A function that may call `exit` half way writes with `st.out` as it goes instead, or what it had printed is lost; its declaration then has `Shell & Voice` and `Acts`.

### Answer 2. It prints and gives a status: `PrintsStatus`

```sh
first_row() { local r; r="$(head -1 "$1" 2>/dev/null)"; [ -n "$r" ] || return 1; printf '%s\n' "$r"; }
row="$(first_row "$f")" || row=none
```
```ts
export function first_row(st: Shell, f: string): PrintsStatus {
  const r = firstLine(st, f);
  return r === "" ? { out: "", rc: 1 } : { out: `${r}\n`, rc: 0 };
}
export function use(st: Shell, f: string): Prints {
  const answer = first_row(st, f);
  const row = ok(answer) ? cap(answer.out) : "none";
  return `row ${row}\n`;
}
```

With no `return` of its own, a function's status is that of its last command: `printf` gives 0, `[ … ]` gives `status(truth)`, `[ … ] && x` gives 1 when the test fails.

### Answer 3. It answers by its status alone: `StatusOnly`

```sh
is_open() { [ -f "$1/open" ]; }
if is_open "$d"; then …
```
```ts
export function is_open(st: Shell, d: string): StatusOnly {
  return status(isFile(st, `${d}/open`));
}
export const asked = (st: Shell, d: string): boolean => ok(is_open(st, d));
```

A status is a number, and 0 is yes. JavaScript reads it the other way round, so it is asked only as `ok(f())` or `f() === 3`; the check refuses `if (f())` and `!f()`. Its values stand in the type: `StatusOnly<0 | 1 | 75>`. `number` is the type where a program outside gives it.

### Answer 4. It sets shared variables: `Sets<…>`

```sh
OBS_ROW=""; OBS_OK=0
observe() { OBS_ROW="$1"; OBS_OK=1; }
```
```ts
export function observe(st: State, row: string): Sets<"OBS_ROW" | "OBS_OK"> {
  st.OBS_ROW = row;
  st.OBS_OK = 1;
}
```

The names in the type are the answer; the caller reads them from the `st` it gave. `printf -v "$1"`, where the caller names the variable, returns the value instead, and `undefined` where the shell gave a bad status.

### Answer 5. It sets shared variables and gives a status: `SetsStatus<…>`

```sh
pick() { OBS_ROW=""; [ -n "$1" ] || return 2; OBS_ROW="$1"; }
```
```ts
export function pick(st: State, v: string): SetsStatus<"OBS_ROW", 0 | 2> {
  st.OBS_ROW = "";
  if (v === "") return 2;
  st.OBS_ROW = v;
  return 0;
}
```

### Answer 6. It prints and sets shared variables: `PrintsSets<…>`

```sh
count() { OBS_OK=$((OBS_OK + 1)); echo "seen $1"; }
count a; n="$(count b)"
```
```ts
export function count(st: State, v: string): PrintsSets<"OBS_OK"> {
  st.OBS_OK += 1;
  return { out: `seen ${v}\n`, rc: 0 };
}
export function twice(st: State & Voice): Acts {
  st.out(count(st, "a").out);
  const n = capture(st, (st) => count(st, "b")).out;
  st.out(`${n}\n`);
}
```

The second call stood in `$( )`, so the shell lost what it set: `OBS_OK` grows by one here, not by two. `capture` runs it on a copy. This is the one place where a plain call would be wrong and look right.

### Answer 7. It always ends the program: `Ends`

```sh
refuse() { echo "no: $1" >&2; exit 2; }
```
```ts
export function refuse(st: Shell, why: string): Ends {
  st.err(`no: ${why}\n`);
  return exit(2);
}
```

`exit` throws `Exit`; the entry turns it into the code. Never catch it: a `try` in a module hides the end of the program. The kit catches it where the shell did, at `$( )`, `( )` and a pipe.

### Answer 8. It acts, and nobody reads anything: `Acts`

```sh
note() { echo "$1" >> "$LOG" 2>/dev/null; }
```
```ts
export function note(st: Shell, log: string, v: string): Acts {
  appendText(st, log, echo(v));
}
```

A function that speaks to the person as it goes takes `Shell & Voice` and is `Acts` or a status.

### A function that waits: `Later<…>`

Any shape may be `Later`, a promise of it. JavaScript runs a trap only while the program waits at an `await`, so a function that waits where a trap is set, or watches a program it started, is `async`; so is every caller, and each call has `await` before it. All others are plain.

```sh
rest() { local i=0; while [ "$i" -lt 3 ]; do kill -0 "$P" 2>/dev/null || return 0; sleep 1; i=$((i + 1)); done; return 1; }
```
```ts
export async function rest(st: Shell, P: number): Later<StatusOnly> {
  for (let i = 0; i < 3; i++) {
    if (!isAlive(P)) return 0;
    await pause(st, 1);
  }
  return 1;
}
```

### A function that runs the function it is handed

It has the answer of what it is given. Say so with a type parameter, not with every value today's callers can get. A detector, and a filter that was an awk program, are handed over the same way, as an argument.

```sh
held() { local rc; ( "$@" ); rc=$?; [ "$rc" -ne 9 ] || echo "held"; return "$rc"; }
ask() { "$@"; }
```
```ts
export function held(st: Shell & Voice, f: (st: Shell & Voice) => Said): Status<number> {
  const rc = subshell(st, f);
  if (rc === 9) st.out("held\n");
  return rc;
}
export function ask<Answered extends Said>(st: State, f: (st: State) => Answered): Answered {
  return f(st);
}
export type Detector = (st: Shell, file: string) => StatusOnly;
export function fires(st: Shell, detector: Detector, file: string): StatusOnly {
  return detector(st, file);
}
```

In `held` the function may be `Ends`: its `exit` ends the subshell alone and comes back as the status.

### A function put in the place of another

This is for a function that the shell **defines again** over one that is there, and not for one it is handed by name. The new one is met by every function called below, through as many as 56 of them, so it is no argument: it is an entry of `st.standIns`, under the name of the function it stands for and with that function's own type.

```sh
facts_of() { cat "$1.facts"; }
count_facts() { facts_of "$1" | grep -c .; }
over() { ( facts_of() { printf '%s\n' "$KEPT"; }; count_facts "$1" ); }
```
```ts
export function facts_of(st: State, plan: string): PrintsStatus {
  const other = st.standIns.facts_of;
  if (other !== undefined) return other(st, plan);
  const text = readText(st, `${plan}.facts`);
  return text === undefined ? { out: "", rc: 1 } : { out: text, rc: 0 };
}
export function count_facts(st: State, plan: string): Answer {
  const n = lines(facts_of(st, plan).out).filter((line) => line !== "").length;
  return { out: `${n}\n`, rc: status(n > 0) };
}
export function over(st: State & Voice, plan: string, KEPT: string): Status<number> {
  return subshell(st, (st) => {
    st.standIns = { ...st.standIns, facts_of: () => ({ out: `${KEPT}\n`, rc: 0 }) };
    return count_facts(st, plan);
  });
}
```

- The replaced function asks for the entry first, before its own first line, and hands it every argument it got.
- Set the entry where the shell defined the function. In a subshell it is lost at the end by itself. Where the shell put the old one back in the same shell, as `eval` of a kept `declare -f` does, keep `st.standIns` in a constant and put it back. Where it did neither, the entry stays.
- A part (see "In the background") cannot be handed a stand-in. Ask when you meet one.
- Each place is one line of your record: the record of differences lists all of them.

### A call of a function that is not there

A few lines call a function that nothing defines, or one of a library their script did not load. bash says so on standard error and goes on, with status 127. So does the module: `notFound` takes the file as `$BASH_SOURCE` had it, the number of the line, and the name. Where the shell threw standard error away, it stands inside `quiet`.

```sh
marked="$(poker_marked_runs "$1")" || return 1
```
```ts
export function marked_runs(st: Shell, plugin: string): StatusOnly {
  const marked = capture(st, (st) => notFound(st, `${plugin}/hooks/poker/plan.sh`, 471, "poker_marked_runs"));
  return ok(marked) ? 0 : 1;
}
```

## 3. The ten habits

These are the shell's ways that a line-for-line writer gets wrong.

### Habit 1. `$( … )` drops trailing newlines, NUL bytes, and everything that was set

```sh
age="$(fmt_mark age "$v")"
echo "  ($age)"
lines_of_f | while read -r l; do n=$((n + 1)); done
```
<!-- with: declare function fmt_mark(name: string, value?: string): Prints; declare function lines_of_f(st: Shell): Prints; -->
```ts
export function show(st: Shell, v: string): Prints {
  const age = cap(fmt_mark("age", v));
  let out = `  (${age})\n`;
  let n = 0;
  for (const _ of readLines(lines_of_f(st))) n += 1; // the shell lost this count: it stood behind a pipe
  n = 0;
  return `${out}${n}\n`;
}
```

| Shell | TypeScript |
|---|---|
| `$( f )`, `f` returns its text and sets nothing | `cap(f(…))` |
| `$( f )`, any other `f`, or more than one command | `capture(st, (st) => …)`, an `Answer` already trimmed |
| `f \| g`, `<( f )` | `g(f(…))`, or `piped(st, (st) => …).out` where `f` sets or ends |
| `( … )` | `subshell(st, (st) => …)`, the status |
| `f >file`, `f 2>&1`, `1>&3` | `redirect(st, { out: … }, () => …)`; a `Sink` is `"null"`, `"out"`, `"err"` or a function |
| `f 2>/dev/null` | `quiet(st, () => …)` |

`fork(st)` is the copy that these make, for a call that needs only that; `st.subshell` is true in it. A pipe's own text is whole text, with no newline dropped. Inside `redirect`, what is set is kept: it is the same shell. What a caller fed by `|`, `<` or `<<<` is the argument `input`, right after `st`: `f <<< "$v"` is `f(st, `${v}\n`)`. Where it is `undefined`, the function reads the file it is told of. A function whose comment says "Reads standard input." has the program's own, by `stdinText` or `stdinLine`. A stream the shell kept open under a number, `exec 3>&1`, is `st.out` kept in a constant, or in the state when another function writes to it.

### Habit 2. Trimming is matching, and case is by the locale

```sh
name="${path##*/}"; base="${name%.md}"
v="${v#"${v%%[![:space:]]*}"}"
case "$id" in ''|*[!0-9]*) return 1 ;; T[1-9]*) kind=row ;; esac
[[ "$l" =~ ^([a-z]+)=(.*)$ ]] && k="${BASH_REMATCH[1]}"
```
```ts
export function parts(st: Shell, path: string, v: string, id: string, l: string): PrintsStatus {
  const loc = bashLocale(st);
  const name = afterLast(path, "/");
  const base = stripSuffix(name, ".md");
  const left = trimStart(loc, v, "[:space:]");
  if (glob(loc, id, "", "*[!0-9]*")) return { out: "", rc: 1 };
  const kind = glob(loc, id, "T[1-9]*") ? "row" : "";
  const k = match(ere(loc, "^([a-z]+)=(.*)$"), l)?.groups[1] ?? "";
  return { out: `${base} ${left} ${kind} ${k}\n`, rc: 0 };
}
```

- **Copy a pattern; do not write it over.** `glob`, `ere`, `bre` and their sisters take the shell's own text and mean what it meant: the longest match, where JavaScript takes the first alternative that fits, and `[a-z]` by the locale. A JavaScript expression, `/…/`, stays out of a module.
- A pattern that is fixed text needs none: `case` arms `x)`, `x*)`, `*x)` and `*x*)` are `===`, `startsWith`, `endsWith` and `includes`, unless `nocasematch` can be on.
- A quoted value in a pattern is fixed text: `*"$x"*` is `v.includes(x)`, or `quoteGlob(x)` and `quoteEre(x)` inside a longer one.
- Keep the arms in their order. The first that fits wins.
- A text without the separator comes back whole from `beforeFirst` and its sisters.
- The locale says whose expression it is. `ere(bashLocale(st), …)` is that of `[[ =~ ]]`; `ere` and `bre` with `toolLocale(st)` or `C` are grep's. **sed's are `sedEre` and `sedBre`, and awk's is `awkEre`**: each tool reads `\s`, `\t`, `\+` and a `$` in its own way, and only these two go into `sub` and `gsub`.
- **Where awk, sed or grep stops, the kit throws, and `asTool` gives back what the shell got**: what was printed by then, and the bad status. Part 4 says which programs go inside it. bash's own `[[ =~ ]]` goes on, and there an expression it refuses, and any expression beside a text with a byte that is no character, fits nothing. grep passes such a text over.
- An expression the kit does not hold, as one with `\1` in it or awk's with one `$` behind another, is refused by name when it is made. No line of the shell had one.
- New text in `sub` and `gsub` is taken as it stands. In `replaceFirst`, `replaceAll` and `replaceGlob` it is so under bash 3.2, and under 5.3 an `&` in it is what was replaced: the kit reads which from `bashLocale(st)`. JavaScript's `replace` would read `$&` in it.

Which locale: `bashLocale(st)` for what bash does itself, `toolLocale(st)` for what awk, sed, grep, tr, cut or sort did, `C` where the line has `LC_ALL=C`. They differ when a script sets `LC_ALL` and does not export it.

There is no one locale the program is right in. Where the shell answers differently by locale, the module answers as the shell does under the locale the call came with, and it does so when each operation is given the locale that the shell's own command had.

### Which bash

Two are on this Mac: `/bin/bash` 3.2, which runs a script by its first line, and 5.3, which runs one started as `bash x.sh`. The right answer is that of the bash the door runs under today. The launcher says which, and the kit's operations read it, from `st` or from `bashLocale(st)`. What is yours to write:

| Shell | 3.2 | 5.3 |
|---|---|---|
| `"${list[@]}"` or `"${list[*]}"` of an empty list under `set -u` | ends the script with 1, as `bound` does | nothing |
| `printf '%d' ""` | 0, and status 0 | 0, and status 1 |
| `read` of a line with a NUL byte in it | the line up to that byte | the line without it |
| `"${v/x/"$y"}"`, quoted once more inside the quotes | the inner quote marks are kept in the text | they are not |
| `${BASHPID}` | empty | the subshell's id |

What the kit reads for you: `[a-z]` in a shell pattern, `[[ a < b ]]`, `&` in the new text of `${v/…}`, `nocasematch` there, `%q`, `-nt` and `-ot`, `.*` as a file pattern, and `exec` of a program that is not there. A script that asks the version itself asks it here too: `atLeast(st.bash, 4, 2)`.

### Habit 3. Unset, empty and default

```sh
a="${1:-none}"; b="${2-none}"; [ -n "${BIONIC_X:-}" ] && c="${BIONIC_X:+set}"
list="${list:+$list,}$a"; d="$HOME"
```
```ts
export function defaults(st: Shell, list: string, one?: string, two?: string): Prints {
  const a = one || "none"; // `:-`: unset or empty
  const b = two ?? "none"; // `-`: unset only
  const c = (st.env["BIONIC_X"] ?? "") === "" ? "" : "set";
  const joined = `${list === "" ? "" : `${list},`}${a}`;
  const d = bound(st, "HOME", st.env["HOME"]);
  return `${a} ${b} ${c} ${joined} ${d}\n`;
}
```

A shared variable starts as `""`, `0` or `[]`, as its script sets it. `$NAME` with no default is `bound(…)` only where the name can be unset: under `set -u` it ends the script. An unquoted empty value is no argument at all, a quoted one is an empty argument: `f ${v:+"$v"}` is `f(...(v === "" ? [] : [v]))`.

### Habit 4. `echo`, `printf` and the last newline

```sh
echo "$v"; echo "row $v"; printf '%s\n' "$v"; printf '%-12s|%05d|%.8s\n' "$a" "$n" "$sha"
grep -q x <<< "$v"
printf '%s\n' "${list[@]}"
```
```ts
export function said(v: string, a: string, n: string, sha: string, list: readonly string[]): Prints {
  let out = echo(v); // a bare value: `-n` is an option to echo
  out += `row ${v}\n${v}\n`;
  out += `${padEnd(a, 12)}|${fmtInt(int(n) ?? 0, { width: 5, zero: true })}|${firstBytes(sha, 8)}\n`;
  const here = `${v}\n`; // `<<<` adds one newline
  out += String(here.includes("x"));
  return out + (list.length === 0 ? "\n" : list.map((one) => `${one}\n`).join("")); // the format runs again for each value, and once for none
}
```

- `printf %d` of a text that is no number prints 0 and gives a bad status; `%.8s` and `%-12s` count **bytes**; `%.1f` rounds as C does (`fmtFixed`, `fmtGeneral`, `padStart`); `%q` is `quoteForShell`.
- A here-document is a template with a newline at its end.
- Which tool adds a missing last newline: awk, grep and sort do; sed, head and tail do not; cut does for a line it cut, and not for one without the separator. `joinWith` always ends with one, where `paste -s` does so only for a text that did.

### Habit 5. Nothing stops at a failure

```sh
cd "$d" 2>/dev/null
x="$(cat "$f" 2>/dev/null)"
rm -f "$tmp"; mv "$a" "$b" || return 1
[ "$n" -gt 5 ] && big=1
```
```ts
export function goes_on(st: Shell & Voice, d: string, f: string, tmp: string, a: string, b: string, n: string): PrintsStatus {
  cd(st, d); // where it fails the script goes on, in the old folder
  const x = cap(readText(st, f) ?? "");
  removeFile(st, tmp);
  if (!ok(moveInto(st, a, b))) return { out: "", rc: 1 };
  const number = int(n);
  const big = number !== undefined && number > 5 ? "1" : "";
  return { out: `${x}${big}\n`, rc: 0 };
}
```

- No script here has `set -e`. The kit's operations never throw for a file or a program that is not there: they give a status, `undefined` or an empty text. Go on where the shell went on.
- `[ "$n" -gt 5 ]` with a text that is no number fails, and so does `[ "$n" -le 5 ]`: `int(n)` is `undefined`, and each test is written with that in mind.
- `$(( ))` cuts towards 0: `Math.trunc(a / b)`. `$((v))` of a text is `arith(v)`.
- What bash or a tool itself writes to standard error, such as `cd: no such file`, is not copied, since nearly every line sends it to `/dev/null`. Where a line does not, list it.

### Habit 6. awk counts bytes, and its numbers are text

```sh
awk -F'\t' -v want="$w" '
  $1 == want { n++; name = substr($2, 1, 8) }
  END { printf "%d %s\n", n, name }' "$f"
```
```ts
export function count_rows(st: Shell, w: string, f: string): Prints {
  const want = awkVar(w); // `-v` turns `\t` and `\n` in the value into characters
  let n = 0;
  let name = "";
  for (const line of lines(readText(st, f) ?? "")) {
    const row = fields(line, "\t");
    if (awkEqual(toolLocale(st), row.get(1), want)) {
      n += 1;
      name = awkSubstr(row.get(2), 1, 8);
    }
  }
  return `${fmtInt(n)} ${name}\n`;
}
```

- **Places are bytes**: `bytes`, `awkSubstr`, `awkIndex`, `awkMatch`. bash's are characters: `chars`, `sliceChars`. Never `v.length` or `v.slice(n)` on text that a person wrote. Where a program only cuts at a place it found, `match(…)` with `before`, `text` and `after` needs no counting at all. **awk's expressions, `tolower` and `toupper` go by character** in a UTF-8 locale all the same: `.` takes a whole `é`, and `awkMatch` then gives its two bytes as the length.
- **Two values that both came from input** (a field, a `-v` value, a line, a piece of `split`) compare as numbers when both look like numbers, else in the order of the locale: `awkEqual`, `awkLess`. Beside a text written in the program both are texts: `$1 == "x"` is `compare(toolLocale(st), a, "x") === 0`. `===` is the same only where the line has `LC_ALL=C`; see habit 9 for what else is equal. `x + 0` is `awkNumber(x)`; a number joined to text is `awkText(n)`.
- **An array is an `AwkMap`** where the program reads elements that may not be there, or runs `for (k in a)`: reading makes the element, and the loop has an order of its own that the shell's output shows. Elsewhere a `Map` or a `Set` will do.
- A field past the end is empty; `setField` puts the line together again. Letters: `awkLower`, `awkUpper`; `sprintf("%c", 7)` is `awkChar(7)`; two keys are joined by `SUBSEP`; new text that is a value goes through `awkBy`.
- `next` is `continue`; `exit` in a rule still runs `END`; a missing file is an empty input here and a bad status there.
- One long program is one function with its helpers beside it. A function that several programs shared becomes one exported function.

### Habit 7. A status is a number with a meaning of its own, and `exit` works from any depth

```sh
f; rc=$?
case "$rc" in 0) ;; 3) stale=1 ;; *) exit "$rc" ;; esac
git log | grep -q x; rc=$?
trap 'rm -f "$tmp"' EXIT
```
<!-- with: declare function f(st: Shell): StatusOnly<0 | 3 | 4>; declare function git_log(st: Shell): Answer; -->
```ts
export function codes(st: Shell, tmp: string): PrintsStatus<number> {
  const rc = f(st);
  let stale = 0;
  if (rc === 3) stale = 1;
  else if (!ok(rc)) exit(rc);
  const log = git_log(st);
  const found = grepLines(log.out, (line) => line.includes("x"));
  const piped_rc = pipeStatus(st, log.rc, found.rc);
  trap(st, "EXIT", () => { removeFile(st, tmp); });
  return { out: `${stale}\n`, rc: piped_rc };
}
```

- **The status of a pipe depends on who runs the script.** Some doors turn `pipefail` on and some do not, and one library serves both. Wherever the shell reads the status of a pipe, also as the last line of a function or in an `if`, write `pipeStatus(st, …)` with every part's status in order. It reads the option from the state. A part that cannot fail is 0. `rcOf` gives the status of an answer of any shape.
- **Each door sets what its script sets**, with `setOptions(st, { pipefail: true, nounset: true })`, and never what the other doors set. An option turned on for a few lines is `withOptions(st, { nocasematch: true }, () => …)`: it holds in the functions called there too, since `bashLocale(st)` reads it.
- `local x="$(f)"` hides the status of `f`; `x="$(f)"` keeps it.
- The work of an EXIT trap is handed the status the script is ending with, which the shell read as `$?`: `trap 'run_last $?' EXIT` is `trap(st, "EXIT", (rc) => { run_last(st, rc); })`.
- An EXIT trap is replaced by a later one, not added to. `trapOf` gives the one now set. `settle` runs it at the end of the program and of a subshell, once.
- `CRASH` is the code of a program that broke. No script uses it.

### Habit 8. Variables are answers, and a capital `local` is seen below

```sh
outer() { local LIST=(a b); inner; }
VERBOSE=1 inner
```
<!-- with: declare function inner(st: State, options?: { readonly VERBOSE?: string }): Acts; -->
```ts
export function outer(st: State): Acts {
  const kept = st.LIST;
  st.LIST = ["a", "b"];
  try {
    inner(st);
  } finally {
    st.LIST = kept;
  }
}
export const loud = (st: State): Acts => inner(st, { VERBOSE: "1" });
```

- A `local` that no function called below reads is a `const` or a `let`. One that is read below is a field, saved, set and put back in `finally`.
- A name given for one call is an argument. One given to a program is `env` in its options, or `withEnv` around a function that starts several.
- A function defined again over another is an entry of `st.standIns`: see part 2.
- Read each name's row before you call: a function that sets what your function also uses is the shell's own trap, and it is kept.

### Habit 9. Bytes, characters and order

```sh
short="${v:0:60}"; size="$(printf '%s' "$v" | wc -c | tr -d ' ')"
ls_sorted="$(printf '%s\n' "$list" | LC_ALL=C sort -u)"
[ "$a" \> "$b" ] && late=1
[[ "$a" > "$b" ]] && after=1
```
```ts
export function sizes(st: Shell, v: string, list: string, a: string, b: string): Prints {
  const short = sliceChars(bashLocale(st), v, 0, 60);
  const size = bytes(v);
  const ls_sorted = cap(sortLines(C, `${list}\n`, { unique: true }));
  const late = compareBytes(a, b) > 0 ? "1" : ""; // `[` goes by byte in every locale
  const after = compare(bashLocale(st), a, b) > 0 ? "1" : ""; // `[[` by the locale, but for bash 3.2
  return `${short} ${size} ${ls_sorted} ${late}${after}\n`;
}
```

**In en_US.UTF-8 two texts that are not the same can be equal.** The locale has no place in its order for `✓`, `✗`, `→`, an emoji and many other marks, so awk's `==` and `<`, and `[[ a < b ]]` of bash 5.3, pass over them: `$1 == "✓"` is true of `✗` too, and `x✓` equals `x`. sort goes by the length after that. `==` in `[[ ]]`, `case` and `[ ]` are not touched by it. The kit keeps this, `compare` and `awkEqual` among it. So never write `===` for awk's `==` beside such a mark.

A text that is not UTF-8 is kept: the kit reads each bad byte as one mark and writes the same byte back (`decode`, `encode`). Never `.sort()`, `<` or `localeCompare` on text: `compareBytes` or `compare`. Upper and lower case differ by tool: `translate(loc, v, "[:upper:]", "[:lower:]")` for `tr`.

### Habit 10. Locks, moves and signals

```sh
mkdir "$lock" 2>/dev/null || return 75
( set -C; echo "$me" > "$claim" ) 2>/dev/null || return 75
printf '%s\n' "$v" > "$f.tmp" && mv -f "$f.tmp" "$f"
while kill -0 "$pid" 2>/dev/null; do sleep 0.1; done
```
```ts
export async function claim(st: Shell, lock: string, held: string, me: string, f: string, v: string, pid: number): Later<StatusOnly<0 | 75>> {
  if (!makeFolderOnly(st, lock)) return 75;
  if (!createOnly(st, held, `${me}\n`)) return 75;
  if (ok(writeText(st, `${f}.tmp`, `${v}\n`))) moveInto(st, `${f}.tmp`, f);
  while (isAlive(pid)) await pause(st, 0.1);
  return 0;
}
```

A shell session may hold or want the same lock at the same moment. So take it by the same act, under the same path, with the same text in it, written in the same order. The acts are `makeFolderOnly`, `createOnly` and `linkInto`; the common lock is `takeLock` and `dropLock`; `holderAlive` and `olderThan` tell a dead holder. Never ask "is it there" and then make it: between the two another takes it.

- A finished file appears by a move: keep the shell's own temporary name where a line has one, `writeWhole` where the name is any.
- An added line is one `appendText`, so two sessions never mix.
- `takeLock` is one try. How long to wait, and when a dead holder's lock is taken, differs from lock to lock: write out the loop of the shell's own function.
- `dropLock(st, store, path)` is `_slots_drop`: it makes its own new folder in `store`, moves the lock there and removes both. Where that folder cannot be made the lock stays, and nothing is said. `store` is the removal's owner: a lock that is not in it is refused before it is moved.
- `$$` in a subshell is the main shell's: `st.pid`. `ownId(st)` is this process's id, which stands where the shell wrote `$BASHPID` beside a number drawn by chance.
- A trap runs where the program waits, `pause`, `waitFor` and `withDeadline`, and at its end. A signal that comes in `waitFor` ends the wait with 128 and its number, as it ends `wait`; in `pause` and `withDeadline` the wait goes on. `sleep` is for a short wait where no trap is set.
- A signal with no trap ends the program. Where that finds it waiting, the EXIT trap runs first, as in the shell. Where it is working, the system ends it at once and no trap runs: so a script that must clean up after a signal has a trap for it, or waits.
- `kill` goes to one process or, with a negative number, to one group. `signal` to 0 or to -1 is a fault.

## 4. Other shapes you will meet

### Removing a folder

```sh
tmp="$(mktemp -d "${TMPDIR:-/tmp}/bionic.XXXXXX")" || return 1
rm -rf "$tmp"
[ -z "$_KEYS_HOME" ] || rm -rf "$_KEYS_HOME/.reap"
```
<!-- with: declare const _KEYS_HOME: string; -->
```ts
export function clears(st: Shell): StatusOnly {
  const temp = st.env["TMPDIR"] || "/tmp";
  const tmp = tempFolder(st, `${temp}/bionic.XXXXXX`);
  if (tmp === "") return 1;
  removeTree(st, temp, [tmp]);
  return _KEYS_HOME === "" ? 0 : removeTree(st, _KEYS_HOME, [`${_KEYS_HOME}/.reap`]);
}
```

`removeTree` is the only way a folder goes with what it holds. Its second argument is **the owner: the folder the shell built the path under**. You name it at each of the 59 places where the shell runs `rm -rf`.

- Read the owner off the line that made the path, never off the path: `dirname(tmp)` is right for every path there is, so it refuses nothing.
- Name the nearest one. The folder a path sits in must be the owner or lie in it, so the owner itself is never removed.
- The whole call is refused, and the program ends as a fault does, when a path is empty, is the root, is or ends in `.` or `..`, is the home or holds it, or is not in the owner; and when the owner is empty, the root, the home or a folder that holds it.
- The shell's `rm -rf ""` did nothing and went on. Where the shell could come to a removal with an empty path, ask first: `if (tmp !== "") removeTree(…)`.
- A link goes and what it points at stays. `removeFile` is `rm -f`: it leaves a folder and gives 1.
- Where a removal has no folder that bionic made or was handed above it, stop and ask for its owner.

### A tool that stops

awk, sed and grep end by themselves at an expression they refuse. awk and sed do so too, in a UTF-8 locale, at a text with a byte that is no character. The shell went on with what was printed by then, and with the tool's status: 2 for awk, 1 for sed, 2 for grep. `asTool` runs the body of one such program and gives both.

```sh
names="$(awk -v want="$want" '$0 ~ want { print "row " NR; exit 3 } END { print "end" }' "$f")"
printf '%s' "$names"
sed -E "s/$want/<&>/" "$f" | cut -c1-9 || return 2
```
```ts
export function marked(st: Shell, want: string, f: string): PrintsStatus<0 | 2> {
  const loc = toolLocale(st);
  const text = readText(st, f) ?? "";
  const names = cap(asTool((print) => { // the line does not ask for the status, so it takes the text alone
    let NR = 0;
    let rc: 0 | 3 = 0;
    for (const line of lines(text)) {
      NR += 1;
      if (!test(awkEre(loc, awkVar(want)), line)) continue;
      print(`row ${NR}\n`);
      rc = 3;
      break; // `exit 3` in a rule: END still runs, which it does not after a stop
    }
    print("end\n");
    return rc;
  }).out);
  const changed = asTool((print) => {
    const e = sedEre(loc, want);
    print(mapLines(text, (line) => sub(e, (m) => `<${m.text}>`, line).text));
  });
  const out = `${names}${cutChars(loc, changed.out, "1-9")}`;
  return ok(pipeStatus(st, changed.rc, stopStatus(loc, changed.out, "cut"))) ? { out, rc: 0 } : { out, rc: 2 };
}
```

- **Inside it goes every awk, sed or grep whose expression holds a value, and every awk or sed that lays an expression on a text from outside the script**, a file, a person's words or another program's output. `trimStart` and its sisters where they stand for sed, `awkLower` and `awkUpper` count as an expression.
- **One `asTool` is one tool.** Two in a pipe are two, and the second reads the `out` of the first.
- **A value leaves the program only through `print`.** awk's variables end with it, so nothing set outside the body is changed in it.
- **An expression is made inside the body.** One written in the program is made first, before anything is printed: the tool refuses it before it reads a line. One that awk takes from a variable or a field is made where it is used.
- A line that ignored the status takes `out`, one that tested it reads `rc`, and one in a pipe hands `rc` to `pipeStatus`. sort, cut and tr stop at such a byte too: their operations give what was printed, and `stopStatus` the status, for the lines that read it.
- A stop outside `asTool` ends the program with 99 and names the tool. So does what the kit refuses by name, inside it as well: that is a lack of the kit, and you ask for it.

### Splitting

Four tools cut one line in four ways. Use the one the shell used. A separator outside ASCII is refused by name: the C locale takes each byte of it for one.

```sh
while IFS=$'\t' read -r id state rest; do …; done < "$f"
IFS=','; set -f; set -- $names; set +f
for w in $words; do …; done
```
```ts
export function split(st: Shell, f: string, names: string, words: string): Prints {
  let out = "";
  for (const line of readLines(readText(st, f) ?? "")) {
    const [id, state, rest] = readFields(line, "\t", 3); // tabs merge: an empty middle field is lost
    out += `${id} ${state} ${rest}\n`;
  }
  for (const name of splitIfs(names, ",")) out += `${name}\n`;
  for (const w of expandWords(bashLocale(st), st, words)) out += `${w}\n`; // no `set -f`: file names too
  return out;
}
```

### Starting a program

```sh
head="$(git -C "$d" rev-parse HEAD 2>/dev/null)" || head=""
printf '%s\n' "$in" | GIT_DIR="$g" git hash-object --stdin
npm install
```
```ts
export function programs(st: Shell & Voice, d: string, g: string, input: string): Status<number> {
  const head = run(st, ["git", "-C", d, "rev-parse", "HEAD"], { err: "null" });
  st.out(ok(head) ? cap(head.out) : "");
  st.out(run(st, ["git", "hash-object", "--stdin"], { env: { GIT_DIR: g }, input: { text: `${input}\n` } }).out);
  return runThrough(st, ["npm", "install"]);
}
```

- Text tools are never started: awk, sed, grep, tr, jq, perl, cut, sort, head, tail, wc, paste, cat, date, dirname, basename, stat, find and their kind are the kit's. **One exception:** `diff -u`, at the two places that print it for a person to read. `diff -q` asks only whether two files differ: `sameBytes`. The kit itself starts three programs of the system, where nothing else can give their answer: `mktemp` with no template, `touch -r`, and `mv` to another disk.
- git, gh, claude, ps, a project's own commands and `bash -c` are started as today, with the same words. Where the shell read a list from `<`, or a person answers on standard input, a program started inside must not eat it: `input: "null"`.
- Another script of bionic that a line starts with `bash x.sh` is started as today too: it has its own environment, traps and end.
- Output that must appear while a program runs is `runThrough`, never `run` and then a print.
- `exec cmd` is `replaceProcess`. It comes back only where a file for a stream cannot be opened: the script then goes on, as in the shell.
- `IFS= read -r line` from standard input is `stdinLine()`: its `rc` is 1 at the end, where `out` holds what stood there with no newline. A loop `while IFS= read -r line` stops at that 1, and `|| [ -n "$line" ]` beside it is `rc === 0 || out !== ""`.

### In the background, and a time limit

Work under a time limit runs in a second process, always. JavaScript cannot stop running code from inside, and it runs a trap only while the program waits at an `await`, so a limit kept in the same process would be felt after the work was done.

A program cannot split in two as the shell does. A function run with `&`, or read through `<( )` while it works, is a part: it is named in the entry's table of parts, and `startPart` starts this program again on it with a copy of the state. What it sets is lost, as in the shell.

```sh
exec 3< <( body "$x" ); … ; wait
```
```ts
export async function bounded(st: Shell & Voice, x: string): Later<StatusOnly<0 | 1>> {
  const job = startPart(st, "body", [x], { out: "keep", group: true });
  const answer = await withDeadline(st, job, 30);
  if (answer === undefined) return 1;
  st.out(answer.out);
  return 0;
}
```

### The clock

`now(st)` is `date +%s`. Only the lines that obey `BIONIC_NOW_EPOCH` today use `pinnedNow(st)`. A time printed is `utcText` or `localText`, with the shell's own form. `seconds(st)` is `$SECONDS`. No other reading of a clock exists.

### jq

A filter becomes plain code. Where jq stops with a fault, the kit throws `JqError`, and nothing after it in that filter is printed.

```sh
jq -r 'select(.type == "user") | .message.content // empty' <<< "$line"
```
```ts
export function said_by(line: string): Prints {
  let out = "";
  for (const v of values(line)) {
    if (get(v, "type") !== "user") continue;
    const content = or(get(get(v, "message"), "content"), null);
    if (content !== null) out += `${rawText(content)}\n`;
  }
  return out;
}
```

`jq -R 'fromjson? | …'` over a transcript is `perLine(eachLine(st, path), (v, print) => …)`: a line that is no JSON is passed over. `null | .x` is null and no fault; `false // x` is `x`; `0` and `""` are true. A number that was read keeps the text it was written with, `1.0`, and one that a filter made does not. jq prints one value on several lines when the text has newlines, so `tail -1` after it takes the last line, not the last value. jq's own expressions, in `test` and `sub`, are not POSIX: put each to `ere` only when it means the same there, and ask when it does not.

## 5. What each operation stands for

Each has a comment in its file with the shell form and its edges. `Locale` is `loc` below.

| File | Operations |
|---|---|
| `text.ts`, the locale | `bashLocale`, `toolLocale`, `C`, `withLocale` (`local LC_ALL=C`), `Locale` |
| `text.ts`, bytes | `bytes`, `firstBytes`, `lastBytes`, `fromByte`, `cksum`, `sha256`, `decode`, `encode` |
| `text.ts`, characters | `chars`, `sliceChars`, `cutChars` |
| `text.ts`, lines | `echo`, `lines`, `readLines`, `mapLines` (sed), `firstLines` (head), `lastLines`, `fromLine` (tail), `countLines` (wc), `joinWith` (paste), `sortLines`, `stopStatus` (of sort, cut and tr) |
| `text.ts`, splitting | `readFields` and its type `Names`, `readArray`, `splitIfs`, `splitWords`, `splitNul`, `cutFields` |
| `text.ts`, fixed text | `beforeFirst`, `beforeLast`, `afterFirst`, `afterLast`, `stripPrefix`, `stripSuffix`, `replaceFirst`, `replaceAll`, `trimStart`, `trimEnd`, `trim` |
| `text.ts`, tr | `translate`, `drop`, `keepOnly`, `squeeze` |
| `text.ts`, comparing | `compareBytes`, `compare`, `int`, `arith` |
| `pattern.ts` | `glob`, `quoteGlob`, `dropStart`, `dropStartLongest`, `dropEnd`, `dropEndLongest`, `replaceGlob`; `ere`, `bre`, `sedEre`, `sedBre`, `awkEre`, `quoteEre`, `test`, `match`, `sub`, `gsub`, with `Expression`, `Match`, `Replaced`; `grepLines`, `grepOnly`, `fixed` |
| `printf.ts` | `fmtInt`, `fmtFixed`, `fmtGeneral`, `padEnd`, `padStart`, `quoteForShell` |
| `awk.ts` | `fields`, `awkSplit`, `setField`, `Cells`; `awkSubstr`, `awkIndex`, `awkMatch`, `awkLower`, `awkUpper`, `awkChar`, `awkBy`; `awkVar`, `awkNumber`, `awkText`, `awkEqual`, `awkLess`; `AwkMap`, `SUBSEP` |
| `jq.ts` | `fromJson`, `values`, `perLine`, `get`, `maybe`, `or`, `truthy`, `kindOf`, `items`, `keys`, `length`, `equal`, `order`, `join`, `object`, `rawText`, `toJson`, `tsv`; `Json`, `JsonNumber`, `JsonObject`, `JqError` |
| `out.ts` | `cap`, `fork`, `capture`, `piped`, `subshell`, `redirect`, `Sink`, `quiet`; `stdinText`, `stdinLine`, `isTerminal` |
| `codes.ts` | `exit`, `Exit`, `ok`, `rcOf`, `status`, `pipeStatus`, `asTool` (awk, sed and grep), `setOptions`, `withOptions`, `bound`, `atLeast`, `notFound`, `trap`, `trapOf`, `settle`, `CRASH` |
| `proc.ts`, programs | `run`, `runThrough`, `RunOptions`, `ThroughOptions`, `replaceProcess` (`exec`), `hasProgram`, `which` (`command -v`) |
| `proc.ts`, jobs | `start`, `startPart`, `startDetached`, `StartOptions`, `Job`, `waitFor`, `ended`, `withDeadline`, `pause`, `sleep` |
| `proc.ts`, processes | `signal` and `Signal` (`kill`), `isAlive`, `processInfo`, `allProcesses`, `startOf`, `childSeconds` (`times`), `ownId` |
| `proc.ts`, names | `exportVar`, `unexport`, `withEnv`, `random`, `randomHex` |
| `fs.ts`, tests | `isFile`, `isDir`, `isLink`, `exists`, `hasContent`, `isReadable`, `isWritable`, `isRunnable`, `ownedByMe`, `isNewer`, `isOlder`, `newerThan` (`find -newer`), `sameFile`, `sameBytes`, `fileFacts` and `Facts` (`stat`) |
| `fs.ts`, reading | `readText`, `eachLine`, `tailLines`, `firstLine` |
| `fs.ts`, writing | `writeText`, `appendText`, `writeWhole`, `moveInto`, `copy`, `link`, `readLink`, `removeFile`, `removeTree`, `makeFolders`, `removeEmpty`, `touch`, `setMode`, `withMask`, `tempFile`, `tempFolder` |
| `fs.ts`, names | `globUnder`, `expandWords`, `walk` and `Found` (`find`), `list` (`ls`, `ls -t`), `dirname`, `basename`, `cd`, `cdPwd`, `physical` |
| `lock.ts` | `makeFolderOnly`, `createOnly`, `linkInto`, `takeLock`, `dropLock`, `holderAlive`, `olderThan` |
| `clock.ts` | `now`, `pinnedNow`, `utcText`, `localText`, `zoneOffset`, `seconds` |

The entry alone uses `enter`, `programWords`, `thisShell`, `endProcess`, `partOf`, `PART` and `firstPwd`. The kit alone uses `during`, `ToolStop`, `STOPPED`, `toEnd`, `orSignal`, `noReader`, `streamOf`, `codeOf`, `put`, `at` and `removable`, and of `text.ts` `LOCALES`, `timeLocale`, `isWide`, `Range`, `merged`, `classOf`, `lowerOf`, `upperOf`, `casesOf`, `byteText`, `fromByteText`, `isAscii`, `badByte`, `stopAtBadByte`, `asciiMarks`, `pointsOf`, `LETTERS`, `unescaped` and `orderOf`, and of `pattern.ts` `between`. `unwritten` is the body of an operation still to come.

## 6. Forms that are written out by hand, in place

Each stands at a few places, and an operation would cost more to explain than to write. Work them out from the kit's own operations.

| Shell | By hand |
|---|---|
| awk `RS`, `ORS`, `FS` or `OFS` set in the program | split the whole text by the new mark first, join with it last |
| awk `getline` for the next line, `cmd \| getline` | a loop with its own index over `lines(…)`; `run` before the loop |
| awk `NF = n`, `ARGV`, a format made at run time | `setField`, a list of paths, a small switch over the formats that occur |
| awk `delete a`, `split("", a)` | `clear` of its `AwkMap` |
| sed with a block or an address, `1d`, `/x/d`, `2,5p`, `1{s/…//;p;}` | `mapLines`, whose second argument is the line's number; `test(sedBre(…), line)` for `/x/` |
| sed `&` and `\1` | the function form of `sub`: `(m) => m.groups[1] ?? ""` |
| `grep -r`, `-l`, `-n`, `-H`, `-h`, `--include` | `walk`, then `grepLines` over each file, the name or number put in front |
| `uniq -d`, `comm -23`, `fold -s -w`, `wc -w`, `sort -V`, `sort -z` | a loop over `lines(…)`, or over `splitNul(…)` |
| `find` with its other tests, `-exec`, `-print -quit` | the body of a loop over `walk(…)`: `glob` for `-name`, `newerThan` for `-newer`, `olderThan` for `-mmin +n`, `break` for `-quit` |
| `ls -t`, `touch -r`, `read -r v < f` | `list` with `newest`, `touch` with `like`, `readFields(firstLine(st, f), st.IFS, 1)`: only `IFS= read -r` keeps the blanks at the ends |
| `ls -ld` whose own line is printed | `run` starts `ls`: no operation gives the names of owner and group |
| perl that lists the changes of the time zone | a search over `zoneOffset(st, at)` and `localText(st, at, "%Z")` |
| `${v:=w}`, `${v:?w}`, `${v/#p/r}` | an `if`, an `if` with `exit`, `startsWith` |
| `printf %b`, `printf '%(…)T'` | the escapes that occur, `localText` |
| `read -d` with byte 31 | `v.split("\x1f")`, a last piece with no mark lost |
| `disown`, `nohup`, `setsid` by perl | `startDetached`, or nothing where a part is only not waited for |
| `eval`, `${!v}`, `compgen`, a function's name made at run time | a table from each name that occurs to its field or function |
| streams 75, 76 and 77 of a time limit | `startPart` and `withDeadline` |

## 7. How you show that it is right

The recorded calls are too gentle to be the only judge: with `>` changed to `>=` in one script, all 62 of its recorded calls still passed, and a harder call caught it. So each unit writes hard calls of its own, and compares what the shell and the module print, answer and leave for each:

- an empty value, a missing file, an empty file, and a last line with no newline;
- text of several bytes to a letter, `é` and an emoji, beside every length, cut and width;
- a byte that is not UTF-8;
- a decimal, a number with a leading zero, a negative one, and a text where a number is meant;
- each bound of a comparison: one below, the same, one above, and two that are equal;
- the locales `C`, `C.UTF-8` and `en_US.UTF-8`, where a class, a range, an order or a length decides.

`tests/units/compare.ts` makes the comparison: one line for a function, `same("<name>", <function>, …calls)`, and its first lines say the rest. Starting the shell is what costs, so one start serves many calls.

A unit's state is made as a script makes its own, by the lines that load: `state: (shell) => { const st = startState(shell); load(st); return st; }`. The comparison starts it with nothing loaded, and the shell answers for each library's lines that are not written.

A function may call one of another unit whose body is not written yet. You ask for nothing: while your function runs, the comparison has such a callee answered by the same function of the recorded shell, with your state's variables handed over, and puts what it printed, returned and set back into your state. A written body is always called as it is, so the stand-in is gone the day the body lands.

- The run prints which functions the shell answered for, and `await <comparison>.stoodIn()` gives the list for the test file. Put it in your record: that much of your proof rests on the shell's own callee.
- A function of the module you compare is never stood in for. A unit hands in with every body of its own written, and its callees either written or stood in for.
- A callee that is handed a function, that sets a trap, or that is called while `st.standIns` holds one, cannot be asked of the shell. The call fails and names it. Compare such a function when its callee is written, or write the callee's answer by hand in that one call, and say so in your record.

A fault planted in your own module, one for each function, shows whether a call would catch it.

## 8. What you write down

In your own record, not in the code: each fault of the shell you copied, each line where bash's or a tool's own error text is not copied, each place where a value is lost behind a pipe and matters, and each place where two readings were possible and which one you took. So is each place where one function stands in for another.

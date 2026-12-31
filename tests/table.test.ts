// The table of functions, read from small shell texts: one for each shape, and one for each thing a table cannot tell by itself.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { readAwk, type Row, SETTLED_COLUMNS, tableOf } from "../tools/ts/table.ts";

const [LIB, OTHER, PROGRAM] = ["payload/scripts/lib/time.sh", "payload/scripts/lib/log.sh", "hooks/watch.sh"];
const read = (text: string, settled = ""): ReturnType<typeof tableOf> => tableOf(new Map([[LIB, text]]), settled);
/** The row of the last function of that name. */
function row(text: string, name = "f", settled = ""): Row {
  const found = read(text, settled).rows.filter((one) => one.function === name).at(-1);
  if (found === undefined) throw new Error(`no function ${name}`);
  return found;
}

describe("the eight shapes", () => {
  const shapes: readonly (readonly [string, string, string])[] = [
    ["prints", `f() { printf '%s' "$1"; }\nx="$(f a)"`, "0"],
    ["prints+status", `f() { [ -n "$1" ] || return 3; echo "$1"; }\nx="$(f a)" || echo "$?"`, "0 3"],
    ["status", `f() { [ -f "$1" ] || return 2; return 0; }\nf a || exit 1`, "0 2"],
    ["globals", `f() { GOT="$1"; }\nf a; echo "$GOT"`, "0"],
    ["globals+status", `f() { GOT="$1"; [ -n "$1" ] || return 4; }\nf a || echo "$GOT"`, "0 4"],
    ["prints+globals", `f() { GOT="$1"; echo "$1"; }\nf a; echo "$GOT"`, "0"],
    ["ends", `f() { echo "$1" >&2; exit 2; }\nf a`, "-"],
    ["effect", `f() { rm -f "$1"; return 0; }\nf a`, "0"],
  ];
  for (const [shape, text, status] of shapes) {
    test(shape, () => {
      const one = row(text);
      expect([one.case, one.status_values]).toEqual([shape, status]);
    });
  }

  test("a row says where the function stands, what it takes and who calls it", () => {
    const { rows } = tableOf(new Map([
      [LIB, `# about\nf() {\n  echo "$1 $2"\n}\n`],
      [PROGRAM, `. "$D/time.sh"\ng() { f a b; f a b | cat; }\ng\nx="$(f a b)"\n`],
    ]));
    const one = rows.find((some) => some.function === "f");
    expect(one).toMatchObject({ file: LIB, unit: "A1", first_line: "2", last_line: "4", highest_param: "2", files_calling: "1", called_in_subst: "yes", how_called: "$()=1 direct=1 pipe=1" });
    expect(rows.find((some) => some.function === "g")).toMatchObject({ files_calling: "0", called_in_subst: "no", how_called: "direct=1" });
  });
  test("a file no writer has yet is left to be read", () => {
    expect(tableOf(new Map([["payload/scripts/lib/brand-new.sh", "f() { :; }\nf"]])).open).toEqual(["payload/scripts/lib/brand-new.sh:1 f unit: ?"]);
  });
  test("all from one argument on is said as such", () => {
    expect(row(`f() { shift; echo "$@"; }\nf a b`)).toMatchObject({ highest_param: "all", notes: "all from $2 on" });
  });
});

describe("what a function prints", () => {
  test("a command it is handed prints where its caller's does", () => {
    const text = `run() { "$@"; }\nloud() { echo a; }\nmute() { : ; }\nf() { run loud; }\ng() { run mute; }\nf; g`;
    expect(row(text, "f").answers).toBe("prints");
    expect(row(text, "g").answers).toBe("-");
  });
  test("a command its own caller handed it is followed through both", () => {
    const text = `in() { "$@"; }\nout() { in "$@"; }\nloud() { echo a; }\nmute() { : ; }\nf() { out loud; }\ng() { out mute; }\nf; g`;
    expect([row(text, "f").answers, row(text, "g").answers]).toEqual(["prints", "-"]);
  });
  test("what is captured or sent away is not printed", () => {
    const text = `loud() { echo a; }\nf() { local x; x="$(loud)"; loud >/dev/null; loud >&2; }\ng() { loud; }\nf; g`;
    expect([row(text, "f").answers, row(text, "g").answers]).toEqual(["-", "prints"]);
  });
  test("errors turned into output are printed", () => {
    const text = `say() { echo a >&2; }\nf() { say 2>&1; }\ng() { say; }\nf; g`;
    expect([row(text, "f").answers, row(text, "g").answers]).toEqual(["prints", "-"]);
  });
  test("a third stream is named", () => {
    expect(row(`f() { echo a >&3; }\nf 3>&1`)).toMatchObject({ answers: "-", notes: "writes to stream 3" });
  });
  test("a text run by eval is left to be read", () => {
    const { rows, open } = read(`f() { eval "$1"; }\nf a`);
    expect(rows[0]?.notes).toBe("runs a text by eval");
    expect(open).toContain(`${LIB}:1 f answers: prints?`);
  });
  test("a program the table does not know is left to be read", () => {
    expect(read(`f() { frobnicate "$1"; }\nf a`).open).toContain(`${LIB}:1 f answers: prints?`);
  });
});

describe("awk", () => {
  test("a program prints by print, printf or a rule with no action", () => {
    expect(["{ print }", 'END { printf "%s", x }', "$1 == 2", "NR > 1 { n++ }\n/a/"].map((one) => readAwk(one).prints)).toEqual([true, true, true, true]);
    expect(["{ n++ } END { exit !n }", '{ x = "print" }', "/print/ { n++ }", '{ print "a" > "/dev/stderr" }', "function p(x) { return x } { n = p(1) }"].map((one) => readAwk(one).prints)).toEqual([false, false, false, false, false]);
  });
  test("BEGIN rules alone read nothing", () => {
    expect(["BEGIN { print 1 }", "function a(x) { return x }\nBEGIN { print a(1) }"].map((one) => readAwk(one).reads)).toEqual([false, false]);
    expect(["{ print }", "BEGIN { a = 1 } END { print NR }"].map((one) => readAwk(one).reads)).toEqual([true, true]);
  });
  test("an option glued to a variable is an option, not the program", () => {
    const text = `f() { awk -F"$SEP" '{ n++ } END { exit !n }' "$1"; }\ng() { awk -F"$SEP" '{ print $2 }' "$1"; }\nf a; g a`;
    expect([row(text, "f").answers, row(text, "g").answers]).toEqual(["-", "prints"]);
  });
  test("a program held in a variable is followed: set, glued, named again, or read from a here-document", () => {
    const text = [
      `A='{ print $1 }'`, `B="\${A:-}"`, `C="$B$NONE"`, `Q='{ n++ }'`, `IFS= read -r -d '' H <<'END' || true`, `{ sub(/"/, ""); print }`, "END", `H="$Q$H"`,
      `a() { awk "$A" "$1"; }`, `b() { awk "$B" "$1"; }`, `h() { awk "$H" "$1"; }`, `q() { awk "$Q" "$1"; }`, `a x; b x; h x; q x`,
    ].join("\n");
    expect(["a", "b", "h", "q"].map((name) => row(text, name).answers)).toEqual(["prints", "prints", "prints", "-"]);
    expect(read(text).open).toEqual([]);
  });
  test("a program its callers hand over prints when one of theirs does", () => {
    const text = (program: string): string => `f() { awk "$1" "$2"; }\nf '${program}' a`;
    expect(row(text("{ print }")).answers).toBe("prints");
    expect(row(text("{ n++ } END { exit !n }")).answers).not.toBe("prints");
  });
  test("a library pasted into a program neither prints nor reads", () => {
    const text = `lib() { printf '%s' 'function a(x) { return x }'; }\nf() { awk "$(lib)"'{ n = a(1) }' "$1"; }\ng() { awk "$(lib)"'{ print a(1) }' "$1"; }\nf a; g a`;
    expect([row(text, "f").answers, row(text, "g").answers]).toEqual(["-", "prints"]);
  });
});

describe("standard input", () => {
  const reads = (body: string, call = "f a"): string => row(`f() { ${body}; }\n${call}`).reads_stdin;
  test("a command that names no file reads it, and one fed or given a file does not", () => {
    expect([reads("cat"), reads("read -r x"), reads("while read -r x; do :; done"), reads("grep -q a"), reads("awk '{ n++ }'")]).toEqual(["yes", "yes", "yes", "yes", "yes"]);
    expect([reads(`cat "$1"`), reads(`read -r x < "$1"`), reads("echo a | cat"), reads("grep -q a <<< b"), reads("awk 'BEGIN { exit }'")]).toEqual(["no", "no", "no", "no", "no"]);
  });
  test("a caller reads it through what it runs, but not behind a pipe", () => {
    const text = `in() { cat; }\nf() { in; }\ng() { echo a | in; }\nf; g`;
    expect([row(text, "f").reads_stdin, row(text, "g").reads_stdin]).toEqual(["yes", "no"]);
  });
  test("a file its caller names is the input when the caller names '-' or /dev/stdin", () => {
    for (const body of [`cat "$1"`, `awk '{ print }' "$1"`, `read -r x < "$1"`]) {
      expect([reads(body, "echo a | f -"), reads(body, "f /dev/stdin <<< a"), reads(body, "f a")]).toEqual(["yes", "yes", "no"]);
    }
  });
  test("files its caller may leave out are the input when it leaves them all out", () => {
    expect([reads(`cat "$@"`, "echo a | f"), reads(`cat "$@"`, "f a")]).toEqual(["yes", "no"]);
  });
  test("a name handed on is followed", () => {
    const text = `in() { cat "$1"; }\nf() { in "$1"; }\ng() { in "$1"; }\necho a | f -\ng a`;
    expect([row(text, "f").reads_stdin, row(text, "g").reads_stdin]).toEqual(["yes", "no"]);
  });
});

describe("the status", () => {
  const status = (body: string): string => row(`g() { [ -n "$1" ] && return 0; return 7; }\nf() { ${body}; }\nf a`).status_values;
  test("the last command's, a call's, and an outside program's", () => {
    expect([status("g"), status("g || return 3"), status("! g"), status("g; :"), status(`git -C "$1" status`)]).toEqual(["0 7", "0 3", "0 1", "0", "ext"]);
  });
  test("a status kept in a variable and given back is followed", () => {
    expect([status("local rc; g; rc=$?; return $rc"), status("g; local rc=$?; return $rc")]).toEqual(["0 7", "0 7"]);
  });
  test("a status written at the end of a text and cut from it is followed", () => {
    expect(status(`local t; t="$(g; printf 'x%s' "$?")"; return "\${t##*x}"`)).toBe("0 7");
  });
  test("an argument handed on to a function of the same line is followed", () => {
    expect(row(`f() { return "$1"; }; g() { f "$1"; }\ng 3`).status_values).toBe("3");
  });
  test("a pipe can give the status of each part, as under pipefail", () => {
    expect(status("g | :")).toBe("0 7");
  });
  test("a part of its own gives its end as its status", () => {
    expect(row(`f() ( exit 5 )\nf a`)).toMatchObject({ case: "status", status_values: "5" });
  });
});

describe("the end of the program", () => {
  test("a function that calls one that ends can end, and says with what", () => {
    const text = `stop() { exit 3; }\nf() { [ -n "$1" ] || stop; echo a; }\nf a`;
    expect(row(text, "f")).toMatchObject({ case: "prints", answers: "prints,exit-via", notes: "can end with 3" });
    expect(row(text, "stop")).toMatchObject({ case: "ends", answers: "exit", notes: "can end with 3" });
  });
  test("an end inside a subshell, a capture or a pipe stays there", () => {
    const text = `stop() { exit 3; }\nf() { ( stop ); x="$(stop)"; stop | cat; return 0; }\ng() { stop; }\nf; g`;
    expect(row(text, "f").answers).not.toContain("exit");
    expect(row(text, "g").answers).toBe("exit-via");
  });
  test("nothing after an end is read", () => {
    expect(row(`f() { exit 1; echo a; }\nf`).answers).toBe("exit");
    expect(row(`f() { [ -n "$1" ] || exit 1; echo a; }\nf a`).answers).toBe("prints,exit");
  });
  test("a call comes back or not by the function its own caller means", () => {
    const inner = `f() { stop() { exit 2; }; stop; echo never; }\ng() { stop() { return 0; }; stop; echo after; }\nf\ng`;
    expect([row(inner, "f").answers, row(inner, "g").answers]).toEqual(["exit-via", "prints"]);
    const placed = `stop() { exit 2; }\ng() { ( stop() { return 0; }; stop; echo after ); }\ng\nstop`;
    // What follows the call is read; the status may still be either function's.
    expect(row(placed, "g").answers).toBe("prints,status");
  });
  test("a trap's function ends with the code the program had", () => {
    const one = row(`f() { local rc=$?; rm -f a; exit "$rc"; }\ntrap f EXIT`);
    expect(one).toMatchObject({ how_called: "trap=1", notes: "can end with a code worked out as it runs" });
  });
  test("a trap it sets is named", () => {
    expect(row(`f() { trap 'rm -f a' EXIT; }\nf`).notes).toBe("sets a trap on EXIT");
  });
  test("a function called from the text of another shell is called", () => {
    for (const start of ["bash", "exec env -u A /bin/bash", "job /bin/bash"]) {
      expect(row(`f() { :; }\njob() { "$@" & }\n${start} -c 'f "$1"' _ a`)).toMatchObject({ how_called: "bash -c=1", notes: "-" });
    }
  });
});

describe("the shared variables", () => {
  test("a local is not one, and what a subshell sets is lost", () => {
    expect(row(`f() { local a=1; b=2; read -r c; printf -v d '%s' x; ( e=1 ); }\nf`).globals_assigned).toBe("b c d");
  });
  test("a variable set through the name handed over is set by the one that names it", () => {
    const text = `put() { printf -v "$1" '%s' x; }\non() { local to="$1"; put "$to"; }\nf() { local mine; on OUT; on mine; echo "$OUT$mine"; }\nf; echo "$OUT"`;
    expect(row(text, "f")).toMatchObject({ globals_assigned: "OUT", globals_read_only: "-", globals_read_then_assigned: "-" });
    expect(row(text, "put")).toMatchObject({ globals_assigned: "-", notes: "sets the variable named by $1" });
    expect(read(text).globals.map((one) => [one.name, one.kind])).toEqual([["OUT", "result"]]);
  });
  test("a name read that nobody sets is the environment's, or the local of a function above", () => {
    const { globals } = read(`f() { echo "$HOME$V"; }\ng() { local V=1; f; }\nh() { f; }\ng; h`);
    expect(globals.map((one) => [one.name, one.kind])).toEqual([["HOME", "environment"], ["V", "a caller's local"]]);
  });
  test("what a function sets for its caller is told from what is the caller's own local", () => {
    const always = `f() { V=1; }\ng() { local V; f; echo "$V"; }\ng`;
    expect(row(always)).toMatchObject({ globals_assigned: "V", of_these_always_a_callers_local: "V", of_these_sometimes_a_callers_local: "-", assigned_and_read_by_a_direct_caller: "V" });
    expect(row(`${always}\nf; echo "$V"`)).toMatchObject({ of_these_always_a_callers_local: "-", of_these_sometimes_a_callers_local: "V" });
  });
  test("a name read before it is surely set brings a value in", () => {
    const first = (body: string): string => row(`f() { ${body}; }\nf a; echo "$V"`).globals_read_then_assigned;
    expect([first(`echo "$V"; V=1`), first(`[ -z "$1" ] || V=1; echo "$V"; V=2`), first(`[ -n "$1" ] || return; V="\${V:-a}"`)]).toEqual(["V", "V", "V"]);
    expect([first(`V=1; echo "$V"`), first(`if [ -n "$1" ]; then V=1; else V=2; fi; echo "$V"`), first(`V=1 && echo "$V"`), first(`read -r V <<< a && echo "$V"; V=2`)]).toEqual(["-", "-", "-", "-"]);
  });
  test("the name of a loop is surely set only where its list holds a fixed word, and an element set leaves the list's others", () => {
    const first = (body: string): string => row(`f() { ${body}; }\nf a; echo "$V"`).globals_read_then_assigned;
    expect([first(`for V in $1; do :; done; echo "$V"`), first(`for V; do :; done; echo "$V"`), first(`V[1]=a; echo "\${V[0]}"`)]).toEqual(["V", "V", "V"]);
    expect([first(`for V in $1 b; do :; done; echo "$V"`), first(`for V in $1; do echo "$V"; done`), first(`V=(); V[1]=a; echo "\${V[0]}"`)]).toEqual(["-", "-", "-"]);
  });
  test("one function's own name is a variable where its value is met again after the call", () => {
    const names = (text: string): readonly string[] => read(text).globals.map((one) => one.name);
    expect([names(`f() { [ "$V" = "$1" ] || V="$1"; }\nf a`), names(`f() { V="$1"; }\ng() { local V; f a; echo "$V"; }\ng`)]).toEqual([["V"], ["V"]]);
    expect([names(`f() { V="$1"; echo "$V"; }\nf a`), names(`f() { V="$1"; }\ng() { local V; f a; }\ng`)]).toEqual([[], []]);
  });
  test("names given for one call are the called function's, and nobody's shared variable", () => {
    const { rows, globals } = read(`f() { echo "$ONE"; }\nONE=1 f`);
    expect(rows[0]).toMatchObject({ names_given_for_one_call: "ONE", globals_read_only: "ONE" });
    expect(globals.find((one) => one.name === "ONE")?.given_for_one_call).not.toBe("no");
  });
  test("a variable of two files crosses, and one of one file does not", () => {
    const { globals } = tableOf(new Map([[LIB, `f() { SHARED=1; MINE=1; }\nh() { f; echo "$MINE"; }`], [PROGRAM, `. "$D/time.sh"\ng() { h; echo "$SHARED"; }\ng`]]));
    const crosses = (name: string): string | undefined => globals.find((one) => one.name === name)?.crosses;
    expect([crosses("SHARED"), crosses("MINE")]).toEqual(["yes", "no"]);
  });
});

describe("the same name twice", () => {
  test("a function put in another's place for one subshell takes the calls made there, and no others", () => {
    const text = `g() { echo a; }\nuse() { g; }\nf() { ( g() { return 9; }; use ); }\nf; use`;
    const { rows } = read(text);
    const [outer, inner] = rows.filter((one) => one.function === "g");
    expect(outer).toMatchObject({ first_line: "1", case: "prints" });
    expect(inner).toMatchObject({ first_line: "3", status_values: "9", notes: "inside f; in the place of another for one subshell" });
  });
  test("of a library's function and the program's own, a third file runs the one defined last", () => {
    const load = `. "$D/time.sh"; . "$D/log.sh"`;
    const f = (own: string): string | undefined => tableOf(new Map([[LIB, "stop() { return 2; }"], [OTHER, "f() { stop; }"], [PROGRAM, own]])).rows.find((one) => one.function === "f")?.answers;
    expect(f(`${load}\nstop() { exit 2; }\nf`)).toBe("exit-via");
    expect(f(`stop() { exit 2; }\n${load}\nf`)).toBe("status");
  });
  test("a function nobody calls says so", () => {
    expect(row(`f() { :; }\ng() { :; }\ng`, "f").notes).toBe("no caller found");
    expect(row(`f() { :; }\ng() { :; }\ng`, "g").notes).toBe("-");
  });
});

describe("answers settled by a reader", () => {
  const text = `f() { eval "$1"; }\ng() { f a; }\ng`;
  const line = (cells: Partial<Record<(typeof SETTLED_COLUMNS)[number], string>> = {}, shell = text): string => {
    const all = { file: LIB, function: "f", sum: row(shell).sum, column: "answers", read: "prints?", answer: "-", by: "me", why: "It runs a silent text.", ...cells };
    return SETTLED_COLUMNS.map((one) => all[one]).join("\t");
  };
  const status = line({ column: "status_values", read: "?", answer: "0 3" });

  test("without them the cells stay open, by name", () => {
    expect(read(text).open).toEqual([`${LIB}:1 f answers: prints?`, `${LIB}:1 f case: ?prints+status`, `${LIB}:1 f status_values: ?`, `${LIB}:2 g answers: prints?`, `${LIB}:2 g case: ?prints+status`, `${LIB}:2 g status_values: ?`]);
  });
  test("an answer stands in its row with who and why, and is carried to the callers", () => {
    const { rows, open, refused } = read(text, `${SETTLED_COLUMNS.join("\t")}\n${line()}\n${status}\n`);
    expect({ open, refused }).toEqual({ open: [], refused: [] });
    expect(rows[0]).toMatchObject({ status_values: "0 3", case: "status", settled_by: "me", why: "answers was prints?: It runs a silent text.; status_values was ?: It runs a silent text." });
    expect(rows[1]).toMatchObject({ function: "g", status_values: "0 3", case: "status", settled_by: "-", why: "-" });
  });
  test("an answer for a function whose shell has changed is refused by name, and nothing of it is used", () => {
    const changed = text.replace(`eval "$1"`, `eval "$1 "`);
    const { rows, open, refused } = read(changed, `${line()}\n${status}\n`);
    expect(refused).toEqual([1, 2].map((n) => `line ${n}: ${LIB} f ${n === 1 ? "answers" : "status_values"}: the function's text is another now, or it is gone`));
    expect(rows[0]).toMatchObject({ settled_by: "-", status_values: "?" });
    expect(open).toEqual(read(changed).open);
  });
  test("a change elsewhere in the file leaves the answer standing", () => {
    expect(read(`# moved\n\n${text}`, `${line()}\n${status}\n`)).toMatchObject({ refused: [], open: [] });
  });
  test("an answer to a cell the tool now reads otherwise is refused, and so is one given twice or not whole", () => {
    expect(read(text, line({ read: "-" })).refused).toEqual([`line 1: ${LIB} f answers: the tool reads 'prints?' now, not '-'`]);
    expect(read(text, `${line()}\n${line()}`).refused).toEqual([`line 2: ${LIB} f answers: settled twice`]);
    expect([line({ why: "" }), line({ by: "" }), line({ column: "nothing" })].map((one) => read(text, one).refused[0])).toEqual([`line 1: ${LIB} f answers: not a whole line`, `line 1: ${LIB} f answers: not a whole line`, `line 1: ${LIB} f nothing: not a whole line`]);
  });
  test("of two functions that start on one line, an answer for one is not the other's", () => {
    const pair = `f() { eval "$1"; }; h() { eval "$1"; }\ng() { h a; }\ng`;
    const { rows, open, refused } = read(pair, `${line({}, pair)}\n${line({ column: "status_values", read: "?", answer: "0 3" }, pair)}`);
    expect(refused).toEqual([]);
    expect(rows.map((one) => [one.function, one.answers, one.status_values, one.settled_by])).toEqual([["f", "-", "0 3", "me"], ["h", "prints?", "?", "-"], ["g", "prints?", "?", "-"]]);
    expect(open).toEqual(read(pair).open.filter((one) => !one.includes(" f ")));
  });
  test("of two functions that start on one line, one's input is not the other's", () => {
    const pair = `f() { [ -n "$IN" ] || cat; }; h() { cat; }\ng() { h; }\ng`;
    const own = line({ column: "reads_stdin", read: "yes", answer: "yes, callers no" }, pair);
    expect([row(pair, "h", own), row(pair, "g", own)].map((one) => [one.reads_stdin, one.settled_by])).toEqual([["yes", "-"], ["yes", "-"]]);
  });
  test("an answer that no longer fits one of the functions it names is used for none of them", () => {
    const twice = `g() {\nf() { eval "$1"; }\nf a\n}\nh() {\nf() { eval "$1"; }\n}\ng\nh`;
    const { rows, refused } = read(twice, line({ column: "how_called", read: "direct=1", answer: "once" }, twice));
    expect(rows.filter((one) => one.function === "f").map((one) => [one.how_called, one.settled_by])).toEqual([["direct=1", "-"], ["-", "-"]]);
    expect(refused).toEqual([`line 1: ${LIB} f how_called: the tool reads '-' now, not 'direct=1'`]);
  });

  // It prints for one word of its first argument and not for the other: a refusal, by its channel.
  const modes = `refuse() { if [ "$1" = exit2 ]; then echo "$2" >&2; else echo "$2"; fi; exit 2; }\nf() { refuse exit2 a; }\nh() { refuse json a; }\nk() { refuse "$1" a; }\nf\nh\nk exit2`;
  const quiet = (shell = modes): string => line({ function: "refuse", sum: row(shell, "refuse").sum, read: "prints,exit", answer: "prints,exit; with exit2: exit" }, shell);
  const answers = (rows: readonly Row[]): readonly (readonly string[])[] => rows.map((one) => [one.function, one.answers]);
  test("what a function does for one first argument is settled for the callers that give it", () => {
    const { rows, refused } = read(modes, quiet());
    expect(refused).toEqual([]);
    expect(answers(rows)).toEqual([["refuse", "prints,exit"], ["f", "exit-via"], ["h", "prints,exit-via"], ["k", "prints,exit-via"]]);
    expect(rows[0]).toMatchObject({ settled_by: "me", why: "answers was prints,exit, is prints,exit; with exit2: exit: It runs a silent text." });
  });
  test("it is settled for a function of any name and a word of any kind", () => {
    const other = modes.replaceAll("refuse", "tell").replaceAll("exit2", "quiet");
    const own = line({ function: "tell", sum: row(other, "tell").sum, read: "prints,exit", answer: "prints,exit; with quiet: exit" }, other);
    expect(answers(read(other, own).rows).slice(0, 3)).toEqual([["tell", "prints,exit"], ["f", "exit-via"], ["h", "prints,exit-via"]]);
  });
  test("without that answer every caller prints", () => {
    expect(answers(read(modes).rows)).toEqual([["refuse", "prints,exit"], ["f", "prints,exit-via"], ["h", "prints,exit-via"], ["k", "prints,exit-via"]]);
  });
  test("when that function changes, its answer is refused by name and its callers are not called silent", () => {
    const changed = modes.replace(`echo "$2" >&2`, `echo "$2"`);
    const { rows, refused } = read(changed, quiet());
    expect(refused).toEqual([`line 1: ${LIB} refuse answers: the function's text is another now, or it is gone`]);
    expect(answers(rows)).toEqual(answers(read(changed).rows));
    expect(answers(rows)[1]).toEqual(["f", "prints,exit-via"]);
  });
  test("another function in its place for one subshell has not its answer", () => {
    const placed = `${modes}\nw() { ( refuse() { echo "$2"; exit 3; }; refuse exit2 a ); }\nw`;
    // The answer names the function outside, so it fits that one alone.
    const { rows, refused } = read(placed, line({ function: "refuse", sum: read(placed).rows[0]?.sum ?? "", read: "prints,exit", answer: "prints,exit; with exit2: exit" }, placed));
    expect(refused).toEqual([]);
    expect(answers(rows).filter(([name]) => name === "f" || name === "w")).toEqual([["f", "exit-via"], ["w", "prints,status"]]);
  });
  test("an answer for a first argument is refused where it is not whole or is another column's", () => {
    const at = `line 1: ${LIB} refuse`;
    for (const answer of ["prints,exit; with : exit", "prints,exit; with exit2:", "prints,exit; exit2: exit", "prints,exit; with exit2: exit; with exit2: prints"]) expect(read(modes, quiet().replace("prints,exit; with exit2: exit", answer)).refused).toEqual([`${at} answers: not a whole line`]);
    const other = line({ function: "refuse", sum: row(modes, "refuse").sum, column: "status_values", read: "-", answer: "0; with exit2: 2" }, modes);
    expect(read(modes, other).refused).toEqual([`${at} status_values: not a whole line`]);
  });
  test("a reader that reads for some callers alone is settled for itself", () => {
    const some = `f() { [ -n "$IN" ] || cat; }\ng() { f; }\ng`;
    expect(row(some, "g").reads_stdin).toBe("yes");
    const own = line({ column: "reads_stdin", read: "yes", answer: "yes, callers no" }, some);
    expect([row(some, "f", own).reads_stdin, row(some, "g", own).reads_stdin]).toEqual(["yes", "no"]);
  });
});

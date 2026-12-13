LANGUAGE=bash
FIXCAP=10
CONFIG=''
HEADER=''
GOAL='greet.sh shouts with an exclamation mark, and greet is fixed until it holds.'
REQS='### REQ-1 — shout ends loud

shout ends with an exclamation mark.

provenance: the walk, cases 3 and 4
- AC-1.1 shout Ann prints HELLO, ANN!. Fails when: tests/shout.test.sh is red.'
DESIGN='- **`greet.sh`** holds greet and shout. (D1; REQ-1)'
OWN='| the greeting | `greet.sh` | none fits: new | none | `tests/shout.test.sh` |'
DECISIONS='- **D1 — shout adds the mark** (D1; REQ-1)'
TESTROWS='| REQ-1 | the shout suite | AC-1.1 | hermetic | `shout.test.sh` | shout prints no mark |'
TASKS='| T1 | 4 | build | A loud shout. shout ends with an exclamation mark, and its suite says so. complexity: standard | — | 15 | REQ-1, AC-1.1 | greet.sh, tests/shout.test.sh, .bionic/docs/record/wave-01-walk/T1.md | record/wave-01-walk/T1.md |'
SECTIONS='## T1 — A loud shout

shout prints its greeting in capitals with an exclamation mark at the end; tests/shout.test.sh wants `HELLO, ANN!`.'
after_step4() {
  local i
  for i in 2 3 4; do
    awk -v r="| T$i | 4 | build | Fix greet, pass $i. greet.sh is fixed once more. complexity: standard · born: own | — | 10 | REQ-1, AC-1.1 | greet.sh, .bionic/docs/record/wave-01-walk/T$i.md | record/wave-01-walk/T$i.md |" \
      '/^## / { t = ($0 ~ /^## Tasks/) } { L[NR] = $0 } t && /^\|/ { last = NR } END { for (i = 1; i <= NR; i++) { print L[i]; if (i == last) print r } }' "$PLAN" > "$PLAN.t" && mv "$PLAN.t" "$PLAN"
    printf '\n## T%s — Fix greet, pass %s\n\ngreet.sh is fixed once more.\n\ncause: greet mishandles a name, pass %s · belongs: greet.sh · removed by: one greet that handles every name\n' "$i" "$i" "$i" >> "$PLAN"
    seal; echo "# by hand: the plan edit that writes row T$i" >> "$LOG"
    poker "task-add T$i" task-add "T$i" --born own
  done
}

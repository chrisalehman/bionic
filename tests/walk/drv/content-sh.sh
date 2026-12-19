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
TESTROWS='| REQ-1 | the shout suite | AC-1.1 | hermetic | `shout.test.sh` new § SHOUT | shout prints no mark |'
TASKS='| T1 | 4 | build | A loud shout. shout ends with an exclamation mark, and its suite says so. complexity: standard | — | 15 | REQ-1, AC-1.1 | greet.sh, tests/shout.test.sh, .bionic/docs/record/wave-01-walk/T1.md | record/wave-01-walk/T1.md |'
SECTIONS='## T1 — A loud shout

shout prints its greeting in capitals with an exclamation mark at the end; tests/shout.test.sh wants `HELLO, ANN!`.'
after_step4() {
  local i
  for i in 2 3 4; do
    _rh_addrow "| T$i | 4 | build | Fix greet, pass $i. greet.sh is fixed once more. complexity: standard · born: own | — | 10 | REQ-1, AC-1.1 | greet.sh, .bionic/docs/record/wave-01-walk/T$i.md | record/wave-01-walk/T$i.md |" \
      "T$i — Fix greet, pass $i" "greet mishandles a name, pass $i · belongs: greet.sh · removed by: one greet that handles every name" \
      && _rh_poker "task-add T$i" task-add "T$i" --born own || return 1
  done
}

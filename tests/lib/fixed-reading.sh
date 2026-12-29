# tests/lib/fixed-reading.sh — fixture writers, no assertion; each prints to stdout. Source tests/lib/plan-fixture.sh first.
#   fr_record <from> <to> <question> <result> <scope> [<n>]  a reading record; finding k an S2 on lib/f<k>.sh
#   fr_causes <from> <to> <question> <result> <scope> [<S> <on|off> <yes|no> <place>...]...  a record that rates causes: each
#                                                            argument one cause, its places <path>:<line> or -
#   fr_cause <n> <S> <on|off> <yes|no> <title> [<place>...]  one cause's lines inside a record: its rating and title, a finding:
#                                                            line per place (none: -), met-by: and by-mistake:; the record adds
#                                                            sentence:, and shown: for a place in a file
#   fr_row <row> <Files>                                     a Tasks row: a build at step 4 born of a review
#   fr_top <base-sha>                                        a page's head at 15 on wave/01-fixture, to its Tasks head
#   fr_page <base-sha> [<row> <Files>]...                    fr_top, T1, each fix row, R1 reading adversarial
#   fr_proof <head> <evidence> <question> <result> <scope> <at>  a reading's proof event
#   fr_born <row> <evidence>#<n> <at>                        a fix row's born event
#   fr_call <evidence>#<n> <fix|defer> <by> <at> [<of>] [<sentence>]  the call on a cause: what it is held to, its known limit
#   fr_landed <row> <commit> <minute>                        its dispatch, green verdict and published, in 2026-11-02T00:<minute>
#   fr_open <T1's commit> <step>...                          a log entering each step, approved at Step 3, T1 landed at the commit
#   fr_diagnosis <id> <question> <recorded> <at>             a diagnosis of the question, its opinion passed

fr_record() {
  local k=0
  printf 'reviewed: %s..%s\nquestion: %s\nresult: %s\nscope: %s\nfindings: %s\n' "$1" "$2" "$3" "$4" "$5" "${6:-0}"
  while [ "$k" -lt "${6:-0}" ]; do
    k=$((k + 1)); printf 'finding: %s S2 on lib/f%s.sh:1 the f%s writer drops its error\nshown: %s bash tests/a.test.sh\n' "$k" "$k" "$k" "$k"
  done
  printf '\nwhat the reader found\n'
}

fr_cause() {
  local k="$1" m="$4" p
  printf 'cause: %s %s %s %s\n' "$1" "$2" "$3" "$5"
  shift 5; [ "$#" -gt 0 ] || set -- -
  for p in "$@"; do printf 'finding: %s %s the exit is not read\n' "$k" "$p"; done
  printf 'met-by: %s a person saving twice loses the second save\nby-mistake: %s %s\n' "$k" "$k" "$m"
}

fr_causes() {
  local k=0 c s r m w
  printf 'reviewed: %s..%s\nquestion: %s\nresult: %s\nscope: %s\n' "${@:1:5}"; shift 5
  printf 'causes: %s\n' "$#"
  for c in "$@"; do
    k=$((k + 1)); read -r s r m w <<< "$c"
    fr_cause "$k" "$s" "$r" "$m" "writer $k drops its error" $w
    case "$w" in *:*) printf 'shown: %s bash tests/a.test.sh\n' "$k" ;; esac
    printf 'sentence: %s A save can be lost.\n' "$k"
  done
  printf '\nwhat the reader found\n'
}

fr_row() {
  printf '| %s | 4 | build | a fix · born: review | — | 30 | REQ-1 | %s | — |\n' "$1" "$2"
}

fr_top() {
  printf -- '---\ncanonical_sdlc_version: 15\nrigor: double\nscale: wave\nworking-branch: wave/01-fixture\nbase-sha: %s\n---\n\n# fixture\n\n' "$1"
  plan_fixture_head
}

fr_page() {
  fr_top "$1"; shift
  printf '| T1 | 4 | build | the x code | — | 30 | REQ-1 | lib/x.sh | — |\n'
  while [ $# -ge 2 ]; do fr_row "$1" "$2"; shift 2; done
  printf '| R1 | 6 | review | the critic reads it · questions: adversarial | — | 30 | REQ-1 | record/wave-01-fixture/critic-adversarial.md | — |\n\n'
}

fr_proof() {
  printf 'run/v1|ev=proof|kind=review|head=%s|evidence=%s|question=%s|reader=w-crit|result=%s|scope=%s|at=%s\n' "$1" "$2" "$3" "$4" "$5" "$6"
}

fr_born() {
  printf 'run/v1|ev=born|row=%s|reason=review S2 on|finding=%s|at=%s\n' "$1" "$2" "$3"
}

fr_call() {
  printf 'run/v1|ev=finding|ref=%s|to=%s|by=%s|why=weighed%s%s|at=%s\n' "$1" "$2" "$3" "${5:+|of=$5}" "${6:+|stated=$6}" "$4"
}

fr_landed() {
  printf 'run/v1|ev=dispatch|row=%s|name=w-%s|at=2026-11-02T00:%s:00Z\n' "$1" "$1" "$3"
  printf 'run/v1|ev=verdict|row=%s|commit=%s|suite=a.test.sh|result=green|log=/fixture/%s.log|at=2026-11-02T00:%s:10Z\n' "$1" "$2" "$1" "$3"
  printf 'run/v1|ev=published|row=%s|commit=%s|kind=land|by=w-%s|why=landed|at=2026-11-02T00:%s:20Z\n' "$1" "$2" "$1" "$3"
}

fr_open() {
  local c="$1" i=0 n; shift
  for n in "$@"; do i=$((i + 1)); printf 'run/v1|ev=step|n=%s|at=2026-11-02T00:00:0%sZ\n' "$n" "$i"; done
  printf 'run/v1|ev=approval|key=step3|by=fixture|said=approved|at=2026-11-02T00:00:04Z\n'
  fr_landed T1 "$c" 01
}

fr_diagnosis() {
  printf 'run/v1|ev=ruling|id=%s|row=|writer=-|question=%s|recorded=%s|cause=each writer drops its error|belongs=lib/f1.sh|missed=each fix read one writer|adds=20|answer=pass|by=diagnosis|text=one error path for the writers|at=%s\n' "$1" "$2" "$3" "$4"
}

#!/bin/bash
# payload/scripts/card.sh — the release approval card: whether it may render, and its drawing from the release's facts.
#
# USAGE
#     bash card.sh early <plan>                         (the CARD-EARLY line, or what the release approval card settles)
#     bash card.sh release <record> <name> < facts      (the release approval card; <record> takes what it counts)
#     bash card.sh release-kinds                        (the table of the kinds of fact the release card draws)
#     bash card.sh release-shape                        (the release card's length limits)
#     bash card.sh fold                    < lines      (each `<hang> TAB <text>` folded at the shared width)
#
# An unknown verb, or none, is a usage error: one stderr line, exit 64. The locale is C, as lib/width.sh pins it, so the
# fold counts columns as the pad does.
LC_ALL=C

set -u

CARD_SELF_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=/dev/null
. "${CARD_SELF_DIR}/lib/width.sh"
# shellcheck source=/dev/null
. "${CARD_SELF_DIR}/lib/loader.sh"
# shellcheck source=/dev/null
. "${CARD_SELF_DIR}/lib/english.sh"
# shellcheck source=/dev/null
. "${CARD_SELF_DIR}/lib/root.sh"
# shellcheck source=/dev/null
. "${CARD_SELF_DIR}/lib/run.sh"
# shellcheck source=/dev/null
. "${CARD_SELF_DIR}/lib/proof.sh"

_card_usage() {  # <message>
  printf 'card.sh: %s — usage: card.sh early <plan>, or card.sh release <record> <name> with its facts on stdin, or card.sh release-kinds, or card.sh release-shape, or card.sh fold with its lines on stdin\n' \
    "${1:-no verb}" >&2
  exit 64
}

_card_spaces() {  # <n> -> n spaces (0 or less -> none)
  local n="${1:-0}"
  [ "$n" -gt 0 ] || { printf ''; return 0; }
  printf '%*s' "$n" ''
}

_card_rstrip() {  # <string> -> the string with its trailing spaces removed
  local s="${1:-}"
  printf '%s' "${s%"${s##*[! ]}"}"
}
# Split on tabs by hand: `read -a` drops an empty field, and an empty cell is a real row.
CARD_TAB="$(printf '\t')"
_card_split() {  # <line> — sets CARD_CELLS[]
  local rest="${1:-}" cell
  CARD_CELLS=()
  while :; do
    case "$rest" in
      *"$CARD_TAB"*) cell="${rest%%"$CARD_TAB"*}"; rest="${rest#*"$CARD_TAB"}" ;;
      *) CARD_CELLS[${#CARD_CELLS[@]}]="$rest"; break ;;
    esac
    CARD_CELLS[${#CARD_CELLS[@]}]="$cell"
  done
}

_card_phys() {  # <path> -> its absolute physical path; rc 1 when its directory does not resolve
  local d
  case "$1" in */*) d="${1%/*}" ;; *) d=. ;; esac
  d="$(cd "${d:-/}" 2>/dev/null && pwd -P)" || return 1
  printf '%s/%s' "$d" "${1##*/}"
}

# ── Whether the release approval card may render. `early <plan>`, for the session's bound run, asks cheapest first:
# (1) an open auditor or critic, or a reader row past the release unregistered; (2) an owed reading unregistered at
# the head; (3) the advances to 6, 7 and 8, one ask of the judge. The first that fails prints `CARD-EARLY —
# <reason>` on stderr, exit 0; else one `settles: <key>` line per item the page settles with the person's decision.
_card_early_ctx() {  # <plan as given> -> 0 and the CF_* context, or 1 and CF_ERR
  local bound=""
  CF_ERR=""
  CF_SID="${CLAUDE_CODE_SESSION_ID:-}"
  [ -n "$CF_SID" ] || { CF_ERR="no session key (CLAUDE_CODE_SESSION_ID is unset), and the release approval card is a session's own run"; return 1; }
  CF_PLAN="$(_card_phys "$1")" || { CF_ERR="no plan at '$1'"; return 1; }
  CF_ROOT="$(project_root "${CF_PLAN%/*}" 2>/dev/null)"
  [ -n "$CF_ROOT" ] || { CF_ERR="'$1' is under no project root"; return 1; }
  bound="$(session_plan "$CF_ROOT" "$CF_SID" 2>/dev/null)" && bound="$(_card_phys "$bound" 2>/dev/null)" || bound=""
  [ "$bound" = "$CF_PLAN" ] || {
    CF_ERR="'$1' is not the run this session is bound to (${bound:-none}); the release approval card checks the bound run"
    return 1
  }
  CF_HEAD="$(proof_branch_head "$CF_PLAN" "$CF_ROOT" 2>/dev/null)" || CF_HEAD=""
  case "$CF_HEAD" in
    [0-9a-f]*) : ;;
    *) CF_ERR="the plan's working branch names no commit, so there is no head to check"; return 1 ;;
  esac
  CF_HEAD8="${CF_HEAD:0:8}"
  CF_POKER="${CARD_SELF_DIR}/../hooks/session-poker.sh"
  [ -f "$CF_POKER" ] || { CF_ERR="no session-poker.sh beside this file (${CF_POKER}) to check the advances with"; return 1; }
  return 0
}

_card_poke() {  # <verb> <args...> -> the poker's output, stdout and stderr, run as this session in the run's root; its rc
  ( cd "$CF_ROOT" && exec env -u UNITS_LIVE_HEAD -u UNITS_READINGS_STATE -u CARD_EARLY_JUDGED CLAUDE_CODE_SESSION_ID="$CF_SID" \
      "${BASH:-bash}" "$CF_POKER" "$@" ) 2>&1
}

# The judge's answer for steps 6 to 8 that the caller handed in CARD_EARLY_JUDGED: a first line `head=<the head it
# judged at>`, then what `judge 6 7 8` printed. Taken only at this card's head and only when every step's closing
# `judged <N> exit <rc>` line is there; any other answer is no answer, and the card judges for itself.
_card_judged_handed() {  # -> the judge's lines, 0; 1 when no readable answer was handed
  local a="${CARD_EARLY_JUDGED:-}" n
  [ "${a%%$'\n'*}" = "head=$CF_HEAD" ] || return 1
  a="${a#*$'\n'}"
  for n in 6 7 8; do
    printf '%s\n' "$a" | /usr/bin/grep -Eq "^poker: judged $n exit [0-9]+\$" || return 1
  done
  printf '%s\n' "$a"
}

_card_early() {  # -> 0 when the page may render; 1 and CARD_EARLY_WHY on the first of the three facts that fails
  local roster ledger names n type st q head8 out rc line
  CARD_EARLY_WHY=""
  roster="$(roster_path "$CF_ROOT" "$CF_SID")"
  if [ -f "$roster" ] && [ ! -L "$roster" ]; then
    ledger="$(roster_ack_ledger "$roster")"
    names="$(roster_open_names "$roster" "$ledger" "$CF_SID")"
    while IFS= read -r n; do
      [ -n "$n" ] || continue
      type="$(CF_NM="$n" awk -v rpfx="roster-state/${ROSTER_SCHEMA_VERSION}|" '
        index($0, rpfx) != 1 { next }
        { np = split($0, p, "|"); nm = ""; st = ""
          for (i = 1; i <= np; i++) {
            if (substr(p[i], 1, 5) == "name=") nm = substr(p[i], 6)
            else if (substr(p[i], 1, 14) == "subagent_type=") st = substr(p[i], 15)
          }
          if (nm == ENVIRON["CF_NM"]) t = st }
        END { print t }' "$roster" 2>/dev/null)"
      case "$type" in
        *auditor|*critic) CARD_EARLY_WHY="reviewer $n open"; return 1 ;;
      esac
    done <<CF_OPEN
$names
CF_OPEN
  fi
  while IFS='	' read -r n st q; do
    case "$st:$q" in
      pending:unread|active:unread) CARD_EARLY_WHY="review row $n reads what landed after the release, and its review is not registered"; return 1 ;;
    esac
  done <<CF_POST
$(units_post_readers "$CF_PLAN" 2>/dev/null)
CF_POST
  # A failing reading is registered; its advance refuses it. The tick's answer is reused at this head.
  head8="$CF_HEAD8"
  if [ -n "${UNITS_READINGS_STATE:-}" ] && [ "${UNITS_LIVE_HEAD:-}" = "$CF_HEAD" ]; then
    st="$UNITS_READINGS_STATE"
  else
    st="$(_units_readings_state "$CF_PLAN")"
  fi
  if [ "$st" != covered ]; then
    q="$(printf '%s\n' "$st" | awk '{ n = split($0, a, /; /)
      for (i = 1; i <= n; i++) { split(a[i], f, " "); if (f[1] == "review" && (f[5] == "absent" || f[5] == "uncovered")) { print f[2]; exit } } }')"
    if [ -n "$q" ]; then CARD_EARLY_WHY="$q unregistered at $head8"; return 1; fi
    case "$st" in
      review" "*) : ;;
      *) CARD_EARLY_WHY="the reviews cannot be judged at $head8: $st"; return 1 ;;
    esac
  fi
  # Only the closing `judged <N> exit <rc>` line carries a step's code; a step not closed reads as 2.
  CF_SETTLE=""
  local judged b="" s x r
  local -a jo=() jr=()
  judged="$(_card_judged_handed)" || judged="$(_card_poke judge 6 7 8)"
  while IFS= read -r line; do
    case "$line" in
      "poker: judged "*) read -r _ _ s x r _ <<< "$line"
        case "$s" in [678]) [ -n "${jo[$s]+x}" ] || jo[s]="$b"; [ "$x" != exit ] || [ -n "${jr[$s]:-}" ] || jr[s]="$r" ;; esac
        b="" ;;
      *) b="$b$line"$'\n' ;;
    esac
  done <<< "$judged"
  for n in 6 7 8; do
    out="${jo[$n]:-}"; rc="${jr[$n]:-}"
    while [ "${out%$'\n'}" != "$out" ]; do out="${out%$'\n'}"; done
    [ -n "$rc" ] || { out="$judged"; rc=2; }
    [ "$rc" -eq 0 ] && continue
    _card_settles "$out" && continue
    line="$(printf '%s\n' "$out" | awk 'NF { print; exit }')"; line="${line#poker: }"
    CARD_EARLY_WHY="${line:-current $n --check exited $rc}"
    return 1
  done
  return 0
}

# The confirmation key of a tier-4 row, as walls.sh `keys_for_tier` names it.
_card_t4_confirm_key() {
  ( bionic_need walls.sh keys_for_tier || exit 1
    for _ck in $(keys_for_tier T4); do [ "$_ck" = evidence ] || { printf '%s' "$_ck"; break; }; done )
}

# A release-approval refusal's format, from judge.sh in a subshell.
_card_judge_line() {
  ( . "${CF_POKER%/*}/poker/judge.sh" >/dev/null 2>&1 && declare -F "$1" >/dev/null 2>&1 || exit 1
    "$1" )
}

# The evidence gate's spellings for an unanswered and a failing review, from walls.sh.
_card_review_fact() {
  ( bionic_need walls.sh eg_review_unanswered_fact || exit 1
    eg_review_unanswered_fact )
}
_card_review_failing() {
  ( bionic_need walls.sh eg_review_failing_line || exit 1
    eg_review_failing_line )
}

# The evidence gate's repair for a live criterion, %s the criterion, from walls.sh.
_card_live_exit() {
  ( bionic_need walls.sh matrix_live_row_exit || exit 1
    matrix_live_row_exit '%s' )
}

# 0 when <line> is <format>, each %s any text and every other piece a literal.
_card_fmt_is() {
  local f="$1" l="$2" m='%s' p
  [ -n "$f" ] || return 1
  p="${f%%"$m"*}"
  case "$l" in "$p"*) l="${l#"$p"}" ;; *) return 1 ;; esac
  f="${f#"$p"}"
  while [ -n "$f" ]; do
    f="${f#"$m"}"
    [ -n "$f" ] || return 0
    case "$f" in
      *"$m"*) p="${f%%"$m"*}" ;;
      *) case "$l" in *"$f") return 0 ;; *) return 1 ;; esac ;;
    esac
    case "$l" in *"$p"*) l="${l#*"$p"}" ;; *) return 1 ;; esac
    f="${f#"$p"}"
  done
  [ -z "$l" ]
}

# _card_settles <a red check's output> -> 0 when every refusal is one the page settles, the items appended to
# CF_SETTLE: an unconfirmed or awaiting matrix row, a tier-4 row whose confirmation is a placeholder, a live criterion
# nothing discharged (`row:<AC>`); a failing reading (`waive:<q>`); a missing or stale release approval
# (`approve:release`); and the unproved regression, which no answer settles: the page names the follower's state
# in place of the release's ask. 1 on anything else. Each
# refusal is known by its owner's format.
_card_settles() {
  local l q k judge=0 reading=0 any=0 held=0 unap stale rfact rfail live await
  local -a _cs_f=()
  unap="$(_card_judge_line cur8_unapproved_line)"; stale="$(_card_judge_line cur8_stale_line)"; await="$(_card_judge_line cur8_awaiting_line)"
  rfact="$(_card_review_fact)"; rfail="$(_card_review_failing)"; live="$(_card_live_exit)"
  while IFS= read -r l; do
    if { [ -n "$unap" ] && _card_fmt_is "poker: $unap" "$l"; } || { [ -n "$stale" ] && _card_fmt_is "poker: $stale" "$l"; }; then
      CF_SETTLE="${CF_SETTLE}approve:release"$'\n'; any=1; continue
    fi
    if [ -n "$await" ] && _card_fmt_is "$await" "$l"; then
      q="${l#"${await%%"%s"*}"}"; CF_SETTLE="${CF_SETTLE}row:${q%% *}"$'\n'; any=1; continue
    fi
    if [ -n "$rfact" ]; then
      case "$l" in "bionic: commit refused — $rfact "*) reading=1; any=1; continue ;; esac
    fi
    if [ "$reading" = 1 ] && [ -n "$rfail" ] && _card_fmt_is "$rfail" "$l"; then
      q="${l#- }"; q="${q%%:*}"; CF_SETTLE="${CF_SETTLE}waive:$q"$'\n'; continue
    fi
    case "$l" in
      "bionic: commit refused — the auditor has not confirmed "*)
        q="${l#bionic: commit refused — the auditor has not confirmed }"; q="${q%% *}"
        CF_SETTLE="${CF_SETTLE}row:$q"$'\n'; any=1 ;;
      "bionic: commit refused — "*" has placeholder "*" evidence (record what actually ran)")
        q="${l#bionic: commit refused — }"; k="${q#* has placeholder }"; k="${k%% evidence (*}"; q="${q%% *}"
        [ "$k" = "$(_card_t4_confirm_key)" ] || return 1
        CF_SETTLE="${CF_SETTLE}row:$q"$'\n'; any=1 ;;
      "bionic: commit refused — "*) [ -n "$live" ] || return 1; held=1 ;;
      "Fix: "*)
        [ "$held" = 1 ] || continue
        _card_fmt_is "Fix: $live" "$l" || return 1
        q="${l#"Fix: ${live%%"%s"*}"}"; q="${q%"${live#*"%s"}"}"
        [ -n "$q" ] || return 1
        CF_SETTLE="${CF_SETTLE}row:$q"$'\n'; any=1; held=0 ;;
      "bionic: "*) return 1 ;;
      "- "*) [ "$reading" = 1 ] && return 1 ;;
      "poker: current "*" --check: would refuse") : ;;
      "poker: REFUSED — the commit gate refused the plan with current: "*) [ "$held" = 0 ] || return 1 ;;
      "poker: REFUSED — current: "*", and these do not (facts_state):") judge=1; any=1 ;;
      "poker: REFUSED"*) return 1 ;;
      *"	"*)
        [ "$judge" = 1 ] || continue
        IFS='	' read -r -a _cs_f <<< "$l"
        case "${_cs_f[0]}" in
          review)
            [ "${_cs_f[4]:-}" = failing ] || return 1
            CF_SETTLE="${CF_SETTLE}waive:${_cs_f[1]}"$'\n' ;;
          regression)
            [ "${_cs_f[1]:-}" = unproved ] || return 1 ;;
          *) return 1 ;;
        esac ;;
    esac
  done <<CF_CHECKED
$1
CF_CHECKED
  [ "$held" = 0 ] && [ "$any" = 1 ]
}

# ── The release approval card, from hooks/poker/plan.sh's facts on stdin, one a line, tab-separated: a kind, then
# its fields. CARD_RELEASE_KINDS is the one table of the kinds; their fields:
#
#   title       <project> <release> <clock> <head8> <tasks landed> <tasks>
#   early       <why>    preview    criteria <in the matrix> <waived>    miss <AC>    owed <AC> <close|later>
#   check       <path>   reply <word for the first decision's other choice>    failed <question>
#   decision    <kind> <key> <default|other> <sentence> <default label> <other label> <what the default does> <what the other does>
#   aside       <the ask's own text> <answer> <what it does> [<answer> <what it does>]...
#   goal        <status> <mark> <name> <reading> <evidence>
#   sofar | ratio | standing | acceptance | regression | run   <the line>    review <the line> [<landing>]...
#   before      <check owed> <rc|-> <head|-> [answered]   standing-red <suite> <head8>   slow-suite <suite> <seconds>
#   measure     <criterion> <target> <measured> <met|missed|unmarked>
#   overrun     <budget> <number> <declared> <`row <id>`|`no row`>    lateends <n>    planrow <id> <added|changed|dropped>
#   instruction <id> <words>    call <sort> <subject> <what|-> <why|-> <answers|->
#   finding | finding-fixed | finding-carried | finding-unlogged | finding-unstated
#               <severity> <sentence|title> <record>#<n> <note|-> <`not run again: <code>`|-> <census|->
#   landed      <commit> <row> <suites> <state>   read by a finding's unrun note, never drawn
#
# Forms: a decision first, its sentence then a line an answer; else a line a fact, never folded, and
# past CARD_RELEASE_OUTSIDE lines a section ends `and <n> more — <record>`; a count `<n> <noun> — <record>`, its facts
# in the record; a call counted by sort, listed in calls.md. On a preview, which writes none, <record> says when it is
# written. A kind the table lacks is recorded, not drawn. A noun is
# `<one>/<many>`; a sum `-` counts the facts, else names the field added; the line is the record's entry: `{k}` the
# k-th field, `*<n>` the first n joined, else all; a `-` field is left out. Lists keep their order. No title refuses (64).
CARD_RELEASE_KINDS='title|title|reason|every decision|||
early|bottom|reason|every decision|||
check|bottom|reason|approve:release|||
miss|bottom|reason|row:<criterion>|||
failed|bottom|reason|waive:<question>|||
owed|bottom|count|approve:release|criterion owed at a later step/criteria owed at a later step|-|{1}, owed by {2}
criteria|bottom|reason|row:<criterion>|||
goal|goals|reason|approve:release|||
sofar|middle|reason|approve:release|||
lateends|middle|count|approve:release|late check, left unjudged/late checks, left unjudged|1|{1}
planrow|middle|count|approve:release|plan row changed since its approval/plan rows changed since its approval|-|{1} {2}
instruction|middle|count|approve:release|standing instruction with no home/standing instructions with no home|-|{1}: "{2}"
call|calls|call|approve:release|||
standing|middle|count|approve:<name>|standing approval or use/standing approvals and uses|-|{1}
ratio|middle|reason|approve:release|||
acceptance|tests|reason|row:<criterion>|||
regression|tests|reason|approve:release|||
before|tests|reason|approve:release|||
standing-red|tests|reason|approve:release|||
measure|tests|reason|approve:release|||
run|tests|count|approve:release|run behind the whole-suite line/runs behind the whole-suite line|-|{1}
overrun|tests|count|approve:release|allowance overrun/allowance overruns|-|{1} {2}/{3}, {4}
slow-suite|tests|count|approve:release|suite over ten minutes/suites over ten minutes|-|{1}
review|reviews|reason|waive:<question>|||
finding|findings|reason|finding:<record>#<n>|||
finding-fixed|findings|count|approve:release|finding fixed/findings fixed|-|*5
finding-carried|findings|reason|approve:release|||
finding-unlogged|findings|count|approve:release|finding carried by its record alone/findings carried by their records alone|-|*5
finding-unstated|findings|count|approve:release|finding with no sentence/findings with no sentence|-|*5
decision|decisions|decision|every decision|||
aside|decisions|decision|approve:release|||
preview|end|reason|every decision|||
reply|end|decision|every decision|||'

# The orchestrator's calls' sorts, in drawn order: <sort>|<one>/<many>.
CARD_RELEASE_CALLS='design|design call/design calls
fourth-fix|fourth-fix call/fourth-fix calls
diagnosis|diagnosis/diagnoses
raise|raise of the fix cap/raises of the fix cap
repeat|repeated full run/repeated full runs
born|task added/tasks added
amend|plan amendment/plan amendments
person-raise|raise by the person/raises by the person'

# Lines outside decisions, lines a decision, the line the first decision starts by.
CARD_RELEASE_OUTSIDE=40
CARD_RELEASE_DECISION=6
CARD_RELEASE_FIRST=10

# Folded at BIONIC_LINE_WIDTH, continuations on <hang> spaces, the line's own spaces kept.
_card_hang() {  # <hang> <text>
  local text="${2:-}" pad lead rest word line more=1
  _bionic_cols_into "$text"
  if [ "$BIONIC_COLS" -le "$BIONIC_LINE_WIDTH" ]; then printf '%s\n' "$text"; return 0; fi
  pad="$(_card_spaces "${1:-0}")"
  rest="${text#"${text%%[! ]*}"}"; lead="${text%"$rest"}"
  case "$rest" in *' '*) line="$lead${rest%% *}"; rest="${rest#* }" ;; *) line="$text"; more=0 ;; esac
  while [ "$more" = 1 ]; do
    case "$rest" in *' '*) word="${rest%% *}"; rest="${rest#* }" ;; *) word="$rest"; more=0 ;; esac
    _bionic_cols_into "$line $word"
    if [ "$BIONIC_COLS" -le "$BIONIC_LINE_WIDTH" ]; then line="$line $word"
    else _card_rstrip "$line"; printf '\n'; line="$pad$word"; fi
  done
  printf '%s\n' "$line"
}

_card_line() {  # <text>
  local t="${1:-}" h a b
  _bionic_cols_into "$t"
  if [ "$BIONIC_COLS" -le "$BIONIC_LINE_WIDTH" ]; then printf '%s\n' "$t"; return 0; fi
  h="$t"
  while :; do
    a="${h%"; "*}"; b="${h%" · "*}"
    [ "$a" != "$h" ] || a=""; [ "$b" != "$h" ] || b=""
    if [ -n "$a" ] && [ "${#a}" -ge "${#b}" ]; then
      h="$a"; _bionic_cols_into "$h;"
      [ "$BIONIC_COLS" -gt "$BIONIC_LINE_WIDTH" ] || { printf '%s;\n' "$h"; _card_line "${t#"$h; "}"; return 0; }
    elif [ -n "$b" ]; then
      h="$b"; _bionic_cols_into "$h ·"
      [ "$BIONIC_COLS" -gt "$BIONIC_LINE_WIDTH" ] || { printf '%s ·\n' "$h"; _card_line "${t#"$h · "}"; return 0; }
    else break; fi
  done
  [ -z "${RL_WHOLE:-}" ] || { printf '%s\n' "$t"; return 0; }
  t="$(bionic_trunc "$t" "$BIONIC_LINE_WIDTH")"; t="${t%…}"
  case "$t" in *' '*) t="${t% *}" ;; esac
  printf '%s …\n' "$(_card_rstrip "$t")"
}

_card_list_line() {  # <before> <after> <cap> <more> <none> <item>...
  local b="$1" a="$2" cap="$3" x="$4" none="$5" t
  shift 5
  while IFS= read -r t; do
    [ -n "$t" ] || continue
    _bionic_cols_into "$b$t$a"
    [ "$BIONIC_COLS" -gt "$BIONIC_LINE_WIDTH" ] || { printf '%s\n' "$b$t$a"; return 0; }
  done <<< "$(awk -v cap="$cap" -v x="$x" "$_ENGLISH_AWK"'BEGIN {
    n = ARGC - 1; for (i = 1; i <= n; i++) w[i] = ARGV[i]
    for (k = (n < cap ? n : cap); k >= 1; k--) {
      if (x == 0) { print english_join(w, n, k); continue }
      s = w[1]; for (i = 2; i <= k; i++) s = s ", " w[i]
      print s " and " (n - k + x) " more" } }' "$@")"
  _card_line "$none"
}

# The landings whose suites, or their census lines, name <what>; the landings are the `landed` facts.
_card_unrun() {  # <path or suite>
  local c="$RL_CENSUS"; [ -f "$c" ] || c=/dev/null
  printf '%s\n' "$RL_ALL" | awk -F'\t' '$1 == "landed" { print $2, $3, $4, $5 }' | awk -v w="$1" -v c="$c" '
    FILENAME == c { if (split($0, f, / [|] /) >= 4 && index(f[4], w)) s[f[1]] = 1; next }
    { n = split($3, u, ","); for (i = 1; i <= n; i++) { sub(/^tests\//, "", u[i]); if (u[i] == w || u[i] in s) { r = r (r ? "; " : "") $2 " at " $1 " (" u[i] ", " $4 ")"; break } } }
    END { printf "not run again: %s — %s\n", w, r ? "read since the last whole run by " r : "no landing since the last whole run reads it" }' "$c" -
}

_card_release_dec_of() {  # <key> -> the decision number the card gives it; 1 when none
  local i=0
  while [ "$i" -lt "$RL_N" ]; do
    [ "${RL_DKEY[$i]}" != "$1" ] || { printf '%s' "$((i + 1))"; return 0; }
    i=$((i + 1))
  done
  return 1
}

_card_release_kinds() {  # -> the table, one row a kind: <kind> <section> <form> <read by> <noun|-> <sum|-> <line|->, tab-separated
  printf '%s\n' "$CARD_RELEASE_KINDS" | awk -F'|' '{ for (i = 5; i <= 7; i++) if ($i == "") $i = "-"; print $1 "\t" $2 "\t" $3 "\t" $4 "\t" $5 "\t" $6 "\t" $7 }'
}

# The facts of one listed kind, one line each, the kind its first field; set by _card_release_read.
_card_release_of() {  # <kind>
  local v="RLK_${1//-/_}"
  [ -z "${!v:-}" ] || printf '%s' "${!v}"
}

_card_release_read() {  # facts on stdin -> RL_ALL, each listed kind's facts in RLK_<kind>, the decisions; 64 with no title
  local l t v
  RL_ALL=""; RL_N=0; RL_CENSUS=""
  RL_DKIND=(); RL_DKEY=(); RL_DPICK=(); RL_DSUBJ=(); RL_DLAB=(); RL_OLAB=(); RL_DDO=(); RL_ODO=()
  while IFS='|' read -r t _; do v="RLK_${t//-/_}"; printf -v "$v" '%s' ''; done <<< "$CARD_RELEASE_KINDS"
  while IFS= read -r l || [ -n "$l" ]; do
    [ -n "$l" ] || continue
    RL_ALL="$RL_ALL$l"$'\n'
    t="${l%%"$CARD_TAB"*}"
    case $'\n'"$CARD_RELEASE_KINDS" in *$'\n'"$t|"*) : ;; *) continue ;; esac
    v="RLK_${t//-/_}"; printf -v "$v" '%s' "${!v}$l"$'\n'
  done
  [ -n "$RLK_title" ] || { printf 'card.sh: release: no title fact, so there is no card to draw\n' >&2; return 64; }
  _card_split "${RLK_title%%$'\n'*}"
  RL_PROJ="${CARD_CELLS[1]:-}"; RL_REL="${CARD_CELLS[2]:-}"; RL_CLOCK="${CARD_CELLS[3]:-}"; RL_H8="${CARD_CELLS[4]:-}"
  RL_TDONE="${CARD_CELLS[5]:-0}"; RL_TOTAL="${CARD_CELLS[6]:-0}"
  RL_EARLY=""; [ -z "$RLK_early" ] || { _card_split "${RLK_early%%$'\n'*}"; RL_EARLY="${CARD_CELLS[1]:-}"; }
  while IFS= read -r l; do
    [ -n "$l" ] || continue
    _card_split "$l"
    RL_DKIND[RL_N]="${CARD_CELLS[1]:-}"; RL_DKEY[RL_N]="${CARD_CELLS[2]:-}"; RL_DPICK[RL_N]="${CARD_CELLS[3]:-default}"
    RL_DSUBJ[RL_N]="${CARD_CELLS[4]:-}"; RL_DLAB[RL_N]="${CARD_CELLS[5]:-}"; RL_OLAB[RL_N]="${CARD_CELLS[6]:-}"
    RL_DDO[RL_N]="${CARD_CELLS[7]:-}"; RL_ODO[RL_N]="${CARD_CELLS[8]:-}"; RL_N=$((RL_N + 1))
  done <<< "$RLK_decision"
  return 0
}

# The record of what the card counts or leaves undrawn, and RL_COUNTS, `<kind> <n>` per count kind with facts, which
# the card draws though the record cannot be written. It is written whole or not at all, never through a link.
_card_release_record() {  # <record file>
  local f="$1" tmp l facts=""
  tmp="$(_card_release_new "$f")"; RL_REC_TMP="$tmp"
  # A counted finding's code not run again is listed with the landings that read it.
  while IFS= read -r l; do
    case "$l" in
      finding-*"$CARD_TAB"*)
        _card_split "$l"
        case "${CARD_CELLS[5]:-}" in "not run again: "?*)
          RL_CENSUS="${CARD_CELLS[6]:-}"; CARD_CELLS[5]="$(_card_unrun "${CARD_CELLS[5]#not run again: }")"
          l="$(IFS="$CARD_TAB"; printf '%s' "${CARD_CELLS[*]}")" ;;
        esac ;;
      slow-suite"$CARD_TAB"*) _card_split "$l"; l="slow-suite$CARD_TAB$(line_open_said slow "${CARD_CELLS[1]:-}" "${CARD_CELLS[2]:-}")" ;;
    esac
    facts="$facts$l"$'\n'
  done <<< "$RL_ALL"
  RL_COUNTS="$( { printf '%s\n' "$CARD_RELEASE_KINDS"; printf '\034\n'; printf '%s' "$facts"; } | awk -F'|' -v o="${tmp:-/dev/null}" -v t="$(t="${RL_REC_NAME%/*}"; printf %s "${t##*/}") at $RL_H8" '
    function subst(e, k, v,   p, o) { o = ""; while ((p = index(e, k)) > 0) { o = o substr(e, 1, p - 1) v; e = substr(e, p + length(k)) } return o e }
    function entry(k, s,   n, f, i, e, m) {
      n = split(s, f, "\t")
      if (tpl[k] ~ /^\*[0-9]+$/) { m = substr(tpl[k], 2) + 1; if (m < n) n = m }
      else if (tpl[k] != "") { e = tpl[k]; for (i = 2; i <= 10; i++) e = subst(e, "{" (i - 1) "}", (i <= n && f[i] != "" ? f[i] : "-")); return e }
      e = ""; for (i = 2; i <= n; i++) if (f[i] != "" && f[i] != "-") e = e (e == "" ? "" : " · ") f[i]
      return e
    }
    $0 == "\034" { facts = 1; FS = "\t"; next }
    !facts { kind[$1] = $3; read[$1] = $4; sum[$1] = $6; tpl[$1] = $7; if ($3 == "count") ord[++nk] = $1; next }
    $0 == "" { next }
    { k = $1; listed = (k in kind) }
    listed && kind[k] != "count" { next }
    !listed && !(k in seen) { un[++nu] = k }
    { seen[k] = 1; e = entry(k, $0); body[k] = body[k] "- " e "\n"
      if (listed) c[k] += (sum[k] == "-" || sum[k] == "") ? 1 : $(sum[k] + 1) + 0 }
    END {
      printf "# Release facts — %s\n\nWhat the release approval card counts, and what it does not draw, from the facts it was drawn from: one section a kind, one entry a fact.\n", t > o
      for (i = 1; i <= nk; i++) { k = ord[i]; if (!(k in seen)) continue
        printf "\n## %s — %d, counted on the card for %s\n\n%s", k, c[k], read[k], body[k] > o; print k " " c[k] }
      for (i = 1; i <= nu; i++) printf "\n## %s — not drawn\n\n%s", un[i], body[un[i]] > o
      close(o) }')"
}

_card_release_new() { [ -n "$RLK_preview" ] || [ -L "$1" ] || ! bionic_new "$1.new" || printf '%s' "$BIONIC_NEW"; }  # <record> -> its temp
_card_release_put() {  # <temp|""> <record> -> 1 when the temp could not replace it
  [ -n "$1" ] && mv -f "$1" "$2" 2>/dev/null || { [ -z "$1" ] || rm -f "$1" 2>/dev/null; return 1; }
}

# RL_CALLS_SAID, the calls' counts by sort; calls.md lists each with its reason and the minutes it adds, or that none
# is recorded, gone when none; an unknown sort is listed, uncounted.
_card_release_calls() {  # <calls.md> -> 0; 1 when the write failed
  local f="$1" tmp=""
  RL_CALLS_SAID=""
  if [ -z "$RLK_call" ]; then [ -n "$RLK_preview" ] || [ -L "$f" ] || [ ! -e "$f" ] || rm -f "$f" 2>/dev/null; return 0; fi
  tmp="$(_card_release_new "$f")"
  RL_CALLS_SAID="$( { printf '%s\n\034\n' "$CARD_RELEASE_CALLS"; printf '%s' "$RLK_call"; } | awk -v o="${tmp:-/dev/null}" -v t="${RL_REC_NAME%/*}" -v h="$RL_H8" '
    $0 == "\034" { facts = 1; FS = "\t"; next }
    !facts { split($0, a, "|"); ord[++ns] = a[1]; noun[a[1]] = a[2]; next }
    { s = $2; if (!(s in n)) { if (!(s in noun)) un[++nu] = s }
      e = $3 (($4 != "" && $4 != "-") ? ": " $4 : "") (($5 != "" && $5 != "-") ? " — because " $5 : " — no reason recorded")
      e = e (($6 != "" && $6 != "-") ? " · " $6 : "") (($7 ~ /^[0-9]+$/) ? " · adds " $7 " min" : " · adds not recorded")
      n[s]++; body[s] = body[s] "- " e "\n" }
    END {
      sub(/.*\//, "", t)
      printf "# Orchestrator'"'"'s calls — %s at %s\n\nEach call the orchestrator made on its own, and each amendment and raise the person made, with its reason and the minutes it adds: one section a sort, one entry a call.\n", t, h > o
      for (i = 1; i <= ns; i++) { s = ord[i]; if (!(s in n)) continue
        printf "\n## %s — %d\n\n%s", s, n[s], body[s] > o
        split(noun[s], w, "/"); l = l (l == "" ? "" : " · ") n[s] " " (n[s] == 1 ? w[1] : w[2]) }
      for (i = 1; i <= nu; i++) printf "\n## %s — %d, not counted\n\n%s", un[i], n[un[i]], body[un[i]] > o
      close(o); printf "%s", l }')"
  [ -n "$RLK_preview" ] || _card_release_put "$tmp" "$f"
}

_card_release_calls_line() {
  if [ -z "$RL_CALLS_SAID" ]; then printf "Orchestrator's calls — none\n"
  else _card_line "Orchestrator's calls — $RL_CALLS_SAID — $RL_CALLS_AT"; fi
}

# One section's count lines, in the table's order.
_card_release_counts() {  # <section>
  local k s f n noun
  while IFS='|' read -r k s f _ noun _; do
    [ "$s" = "$1" ] && [ "$f" = count ] || continue
    n="$(printf '%s\n' "$RL_COUNTS" | awk -v k="$k" '$1 == k { print $2 }')"
    [ -n "$n" ] || continue
    if [ "$n" = 1 ]; then noun="${noun%%/*}"; else noun="${noun#*/}"; fi
    _card_line "$n $noun — $RL_REC_AT"
  done <<< "$CARD_RELEASE_KINDS"
}

# A count kind's number on the card; 0 when none.
_card_release_n() {  # <kind>
  local n; n="$(printf '%s\n' "$RL_COUNTS" | awk -v k="$1" '$1 == k { print $2 }')"; printf '%s' "${n:-0}"
}

# A question whose newest reading failed stands where "every check holds" would.
_card_release_bottom() {
  local p l n act=0 acw=0 owed=0 x f=""
  local -a nums=() miss=() chk=() fq=() fd=()
  while IFS= read -r l; do [ -z "$l" ] || { _card_split "$l"; miss[${#miss[@]}]="${CARD_CELLS[1]:-}"; }; done <<< "$RLK_miss"
  while IFS= read -r l; do [ -z "$l" ] || { _card_split "$l"; chk[${#chk[@]}]="${CARD_CELLS[1]:-}"; }; done <<< "$RLK_check"
  while IFS= read -r l; do
    [ -n "$l" ] || continue
    _card_split "$l"; fq[${#fq[@]}]="${CARD_CELLS[1]:-}"; n="$(_card_release_dec_of "waive:${CARD_CELLS[1]:-}")" && fd[${#fd[@]}]="$n"
  done <<< "$RLK_failed"
  [ -z "$RLK_criteria" ] || { _card_split "${RLK_criteria%%$'\n'*}"; act="${CARD_CELLS[1]:-0}"; acw="${CARD_CELLS[2]:-0}"; }
  owed="$(_card_release_n owed)"
  if [ "${#fq[@]}" -gt 0 ]; then
    l=""
    if [ "${#fd[@]}" -eq 1 ]; then l=" (decision ${fd[0]})"; elif [ "${#fd[@]}" -gt 1 ]; then l=" (decisions $(english_list 6 "${fd[@]}"))"; fi
    if [ "${#fq[@]}" -eq 1 ]; then f="The ${fq[0]} review did not pass; a confirming read, or your waiver$l, answers it"
    else f="The $(english_list 6 "${fq[@]}") reviews did not pass; a confirming read, or your waiver$l, answers each"; fi
  fi
  [ -z "$RL_EARLY" ] || _card_line "- Not ready for your decisions: $RL_EARLY."
  if [ -n "$f" ]; then _card_line "- $f."
  elif [ -n "$RL_EARLY" ]; then :
  elif [ "$RL_N" -gt 0 ]; then _card_line "- Ready for your decisions: every check holds at $RL_H8."
  else _card_line "- Every check holds at $RL_H8."; fi
  [ "${#chk[@]}" -eq 0 ] || _card_list_line "- This release changes the release check: " "." 2 0 \
    "- This release changes the release check: ${#chk[@]} of its files." "${chk[@]}"
  if [ "${#miss[@]}" -gt 0 ]; then
    l=""
    for p in "${miss[@]}"; do n="$(_card_release_dec_of "row:$p")" && nums[${#nums[@]}]="$n"; done
    if [ "${#nums[@]}" -eq 1 ]; then l=" (decision ${nums[0]})"
    elif [ "${#nums[@]}" -gt 1 ]; then
      n="${nums[$(( ${#nums[@]} - 1 ))]}"
      if [ "$(( n - nums[0] + 1 ))" -eq "${#nums[@]}" ]; then l=" (decisions ${nums[0]} to $n)"
      else l=" (decisions $(english_list 6 "${nums[@]}"))"; fi
    fi
    _card_list_line "- $(english_plural "${#miss[@]}" criterion criteria) not proved: " "$l." 6 0 \
      "- $(english_plural "${#miss[@]}" criterion criteria) not proved$l." "${miss[@]}"
  fi
  # A criterion owed later is counted apart from the proved line.
  _card_release_counts bottom
  x=""; [ "$owed" -eq 0 ] || x=" other"
  if [ "${#miss[@]}" -gt 0 ]; then :
  elif [ "$owed" -gt 0 ] && [ "$act" -le "$owed" ]; then :
  elif [ "$acw" -gt 0 ]; then printf -- '- Every%s criterion is proved or waived by you.\n' "$x"
  elif [ "$act" -gt 0 ]; then printf -- '- Every%s criterion is proved.\n' "$x"
  else printf -- '- The matrix holds no criterion.\n'; fi
}

_card_release_lines() {  # <kind>
  local l
  while IFS= read -r l; do [ -z "$l" ] || { _card_split "$l"; _card_line "${CARD_CELLS[1]:-}"; }; done <<< "$(_card_release_of "$1")"
}

# Past CARD_RELEASE_DECISION lines, a part cut ends `…`; a last line names the record.
_card_release_decision() {  # <name> <sentence> [<answer>]...
  local name="$1" s="$2" a i n k left
  local -a hl=() al=() len=()
  shift 2
  while IFS= read -r a; do hl[${#hl[@]}]="$a"; done <<< "$(_card_hang 3 "$s")"
  n=${#hl[@]}
  for a in "$@"; do
    i=${#al[@]}
    while IFS= read -r k; do al[${#al[@]}]="$k"; done <<< "$(_card_hang 5 "   - $a")"
    len[${#len[@]}]=$(( ${#al[@]} - i )); n=$(( n + ${#al[@]} - i ))
  done
  if [ "$n" -le "$CARD_RELEASE_DECISION" ]; then printf '%s\n' "${hl[@]}" ${al[@]+"${al[@]}"}; return 0; fi
  left=$(( CARD_RELEASE_DECISION - 1 )); k=$(( left - ${#al[@]} ))
  [ "$k" -ge 1 ] || { k=$(( left - $# )); [ "$k" -le "${#hl[@]}" ] || k=${#hl[@]}; [ "$k" -ge 1 ] || k=1; }
  _card_release_cut "$k" "${hl[@]}"; left=$(( left - k )); i=0; n=1
  for a in ${len[@]+"${len[@]}"}; do
    k=$(( left - $# + n )); [ "$k" -le "$a" ] || k="$a"
    _card_release_cut "$k" "${al[@]:$i:$a}"; left=$(( left - k )); i=$(( i + a )); n=$(( n + 1 ))
  done
  printf '   cut; read whole under "%s" — %s\n' "$name" "$RL_REC_AT"
  [ -z "$RL_REC_TMP" ] || { printf '\n## %s — cut on the card\n\n%s\n' "$name" "$s"; printf -- '- %s\n' "$@"; } >> "$RL_REC_TMP"
}
_card_release_cut() {
  local k="$1" a; shift
  [ "$k" -lt "$#" ] || { printf '%s\n' "$@"; return 0; }
  [ "$k" -le 1 ] || printf '%s\n' "${@:1:$((k - 1))}"
  a="${@:$k:1}"; printf '%s …\n' "${a% *}"
}

# The decisions, each answered by one of its options, numbered, then the asks answered in the person's words.
_card_release_decisions() {
  local i l lab mark k n=0
  local -a ans=()
  for ((i = 0; i < RL_N; i++)); do
    if [ "${RL_DPICK[$i]}" = default ]; then lab="recommended, default"; else lab="default"; fi
    ans=("${RL_DLAB[$i]} ($lab): ${RL_DDO[$i]}")
    mark=""; [ "${RL_DPICK[$i]}" = default ] || mark=" (recommended)"
    [ -z "${RL_OLAB[$i]}" ] || ans[1]="${RL_OLAB[$i]}$mark: ${RL_ODO[$i]}"
    _card_release_decision "decision $((i + 1))" "$((i + 1)). ${RL_DSUBJ[$i]}" "${ans[@]}"
  done
  while IFS= read -r l; do
    [ -n "$l" ] || continue
    _card_split "$l"; ans=(); k=2
    while [ -n "${CARD_CELLS[$k]:-}" ]; do ans[${#ans[@]}]="${CARD_CELLS[$k]}: ${CARD_CELLS[$((k + 1))]:-}"; k=$((k + 2)); done
    l="${CARD_CELLS[1]:-}"; n=$((n + 1)); _card_release_decision "ask $n" "- Asked of you: ${l%.}." "${ans[@]}"
  done <<< "$RLK_aside"
}

_card_release_opens() {
  local a n w o
  a="$(printf '%s' "$RLK_aside" | /usr/bin/grep -c .)"; n=$((RL_N + a))
  if [ "$n" -eq 0 ]; then w="nothing: every approval and waiver is recorded"
  elif [ "$a" -eq 0 ]; then w="$n, each ruled by one of its options"
  elif [ "$RL_N" -eq 0 ]; then w="$n, each in your own words"
  else w="$n, $RL_N ruled by their options and $a in your own words"; fi
  o="This page is for your decisions: you owe"
  [ -z "$RL_EARLY" ] || [ "$n" -eq 0 ] || o="This page is for your decisions: once the run is ready, you will owe"
  _bionic_cols_into "$o $w."
  [ "$BIONIC_COLS" -le "$BIONIC_LINE_WIDTH" ] || w="$n"
  _card_line "$o $w."
}

_card_release_goals() {
  local g o x
  local -a it=()
  while IFS= read -r g; do
    [ -n "$g" ] || continue
    _card_split "$g"
    [ "${CARD_CELLS[1]}" != reached ] || continue
    o="${CARD_CELLS[5]:-}"; x=0
    _bionic_cols_into "${CARD_CELLS[2]:-} ${CARD_CELLS[3]:-} — ${CARD_CELLS[4]:-}, $o"
    [ "$BIONIC_COLS" -gt "$BIONIC_LINE_WIDTH" ] || o="whole: $o"
    case "$o" in
      "whole: "*) printf '%s\n' "${CARD_CELLS[2]:-} ${CARD_CELLS[3]:-} — ${CARD_CELLS[4]:-}, ${o#whole: }" ;;
      "open: "?*)
        o="${o#open: }"
        case "$o" in *" and "[0-9]*" more") x="${o##* and }"; x="${x% more}"; o="${o% and * more}" ;; esac
        IFS=',' read -r -a it <<< "${o//, /,}"
        _card_list_line "${CARD_CELLS[2]:-} ${CARD_CELLS[3]:-} — ${CARD_CELLS[4]:-}, open: " "" "${#it[@]}" "$x" \
          "${CARD_CELLS[2]:-} ${CARD_CELLS[3]:-} — ${CARD_CELLS[4]:-}, $(( ${#it[@]} + x )) open" "${it[@]}" ;;
      *) _card_line "${CARD_CELLS[2]:-} ${CARD_CELLS[3]:-} — ${CARD_CELLS[4]:-}, $o" ;;
    esac
  done <<< "$RLK_goal"
}

_card_release_tests() {
  local l x g
  _card_release_lines acceptance; _card_release_lines regression
  while IFS= read -r l; do
    [ -n "$l" ] || continue
    _card_split "$l"
    if [ "${CARD_CELLS[3]:--}" = - ]; then x="❔ ${CARD_CELLS[1]:-} — not run"
    else g="✖️"; [ "${CARD_CELLS[2]:-}" != 0 ] || g="✅"; x="ran rc=${CARD_CELLS[2]:-?} at ${CARD_CELLS[3]:0:8}"
      [ -z "${CARD_CELLS[4]:-}" ] || x="answered by the whole run at ${CARD_CELLS[3]:0:8}, rc=${CARD_CELLS[2]:-?}"; x="$g ${CARD_CELLS[1]:-} — $x"; fi
    _card_line "$x"
  done <<< "$RLK_before"
  while IFS= read -r l; do
    [ -z "$l" ] || { _card_split "$l"; _card_line "$(line_open_said standing "${CARD_CELLS[1]:-}" "${CARD_CELLS[2]:-}")"; }
  done <<< "$RLK_standing_red"
  while IFS= read -r l; do
    [ -z "$l" ] || { _card_split "$l"; _card_line "${CARD_CELLS[1]:-} — target ${CARD_CELLS[2]:-}, measured ${CARD_CELLS[3]:-}: ${CARD_CELLS[4]:-}"; }
  done <<< "$RLK_measure"
  _card_release_counts tests
}

_card_release_reviews() {
  local l h w
  while IFS= read -r l; do
    [ -n "$l" ] || continue
    _card_split "$l"; h="${CARD_CELLS[1]:-}"; w="$h"
    [ "${#CARD_CELLS[@]}" -le 2 ] || { w="$(printf '%s, ' "${CARD_CELLS[@]:2}")"; w="$h by ${w%, }"; }
    _bionic_cols_into "$w"
    if [ "$BIONIC_COLS" -le "$BIONIC_LINE_WIDTH" ] || [ "${#CARD_CELLS[@]}" -le 2 ]; then _card_line "$w"
    else _card_list_line "$h by " "" 2 0 "$h by $(english_plural "$(( ${#CARD_CELLS[@]} - 2 ))" landing landings)" "${CARD_CELLS[@]:2}"; fi
  done <<< "$RLK_review"
}

# A carried finding is drawn in the sentence the release entry and the pull request state for it, never counted.
_card_release_findings() {
  local l k v
  _card_release_counts findings
  for k in finding finding-carried; do
    v="RLK_${k//-/_}"; [ -n "${!v}" ] || continue
    if [ "$k" = finding ]; then printf 'Awaiting your decision\n'; else printf 'Carried as known limits\n'; fi
    while IFS= read -r l; do
      [ -n "$l" ] || continue
      _card_split "$l"
      _card_line "  ${CARD_CELLS[1]:-}   ${CARD_CELLS[2]:-}"
      [ "${CARD_CELLS[5]:--}" = - ] || { RL_CENSUS="${CARD_CELLS[6]:-}"; _card_line "       $(_card_unrun "${CARD_CELLS[5]#not run again: }")"; }
    done <<< "${!v}"
  done
}

_card_release_end() {
  if [ -n "$RLK_preview" ]; then printf 'Preview only: nothing is recorded.\n'; return 0; fi
  _card_split "${RLK_title%%$'\n'*}"
  _card_line "To release, release ${CARD_CELLS[2]:-<version>} asks you once: yes approves it, pushes and opens the pull request."
}

CARD_RELEASE_SECTIONS='bottom|Bottom line
goals|-
middle|-
calls|-
tests|Tests
reviews|Reviews
findings|-
end|-'

_card_release_outside() {
  local i n s h total best bn k l
  local -a nm=() hd=() body=() len=() keep=()
  local RL_WHOLE=yes
  i=0
  while IFS='|' read -r s h; do
    nm[i]="$s"; hd[i]="$h"
    case "$s" in
      bottom) body[i]="$(_card_release_bottom)" ;;
      goals) body[i]="$(_card_release_goals)" ;;
      middle) body[i]="$(_card_release_lines sofar; _card_release_counts middle; _card_release_lines ratio)" ;;
      calls) body[i]="$(_card_release_calls_line)" ;;
      tests) body[i]="$(_card_release_tests)" ;;
      reviews) body[i]="$(_card_release_reviews)" ;;
      findings) body[i]="$([ "$RL_FINDINGS" -eq 0 ] || _card_release_findings)" ;;
      end) body[i]="$(_card_release_end)" ;;
    esac
    case "$s" in
      goals) if [ -z "$RLK_goal" ]; then hd[i]="Goals — none declared"; else hd[i]="Goals — $RL_GOALS_MET of $RL_GOALS reached"; fi ;;
      findings) if [ "$RL_FINDINGS" -eq 0 ]; then hd[i]="Findings — none"; else hd[i]="Findings — $RL_FINDINGS"; fi ;;
    esac
    l="${body[i]//[!$'\n']/}"; len[i]=0; [ -z "${body[i]}" ] || len[i]=$(( ${#l} + 1 )); keep[i]="${len[i]}"
    i=$((i + 1))
  done <<< "$CARD_RELEASE_SECTIONS"
  n="$i"; RL_WHOLE=""
  while :; do
    total=2; best=-1; bn=0
    for ((i = 0; i < n; i++)); do
      [ "${len[i]}" -gt 0 ] || [ "${hd[i]}" != - ] || continue
      k="${keep[i]}"; [ "$k" -eq "${len[i]}" ] || k=$((k + 1))
      total=$((total + 1 + k)); [ "${hd[i]}" = - ] || total=$((total + 1))
      [ "${nm[i]}" != end ] || continue
      [ "$k" -lt "$bn" ] || { best="$i"; bn="$k"; }
    done
    [ "$total" -gt "$CARD_RELEASE_OUTSIDE" ] && [ "$bn" -gt 2 ] || break
    if [ "${keep[best]}" -eq "${len[best]}" ]; then keep[best]=$((len[best] - 2)); else keep[best]=$((keep[best] - 1)); fi
  done
  for ((i = 0; i < n; i++)); do
    [ "${len[i]}" -gt 0 ] || [ "${hd[i]}" != - ] || continue
    printf '\n'; [ "${hd[i]}" = - ] || printf '%s\n' "${hd[i]}"
    [ "${len[i]}" -gt 0 ] || continue
    k=0
    while IFS= read -r l; do
      if [ "$k" -lt "${keep[i]}" ]; then _card_line "$l"
      else
        [ "$k" -gt "${keep[i]}" ] || { _card_line "and $(( len[i] - keep[i] )) more — $RL_REC_AT"
          [ -z "$RL_REC_TMP" ] || printf '\n## %s — %d left off the card\n\n' "${nm[i]}" "$(( len[i] - keep[i] ))" >> "$RL_REC_TMP"; }
        [ -z "$RL_REC_TMP" ] || printf -- '- %s\n' "${l#"${l%%[! ]*}"}" >> "$RL_REC_TMP"
      fi
      k=$((k + 1))
    done <<< "${body[i]}"
  done
}

_card_release() {  # <record file> <its name on the card>; facts on stdin -> the release approval card; 64 when the facts refuse
  local g l
  _card_release_read || return 64
  bionic_need line.sh line_open_said || return 1
  RL_REC_NAME="$2"; RL_REC_TMP=""
  RL_REC_AT="$2"; RL_CALLS_AT="${2%/*}/calls.md"
  [ -z "$RLK_preview" ] || { RL_REC_AT="recorded when the card is drawn for real"; RL_CALLS_AT="$RL_REC_AT"; }
  _card_release_record "$1"
  _card_release_calls "${1%/*}/calls.md" || printf 'card.sh: release: %s; the calls are still counted\n' "$(bionic_unwritten "${1%/*}/calls.md")" >&2
  l="${RLK_goal//[!$'\n']/}"; RL_GOALS="${#l}"; RL_GOALS_MET=0
  while IFS= read -r l; do case "$l" in "goal${CARD_TAB}reached${CARD_TAB}"*) RL_GOALS_MET=$((RL_GOALS_MET + 1)) ;; esac; done <<< "$RLK_goal"
  RL_FINDINGS=0
  for g in finding finding-fixed finding-carried finding-unlogged finding-unstated; do
    l="RLK_${g//-/_}"; l="${!l//[!$'\n']/}"; RL_FINDINGS=$((RL_FINDINGS + ${#l}))
  done
  _card_line "Release approval · ${RL_PROJ}${RL_REL:+ $RL_REL} · $RL_CLOCK · head $RL_H8$([ "$RL_TOTAL" -gt 0 ] && printf ' · %d of %d tasks landed' "$RL_TDONE" "$RL_TOTAL")"
  _card_release_opens
  _card_release_decisions
  _card_release_outside
  [ -n "$RLK_preview" ] || _card_release_put "$RL_REC_TMP" "$1" \
    || printf 'card.sh: release: %s; its counts are still drawn\n' "$(bionic_unwritten "the record $1")" >&2
}

# ── The command line
[ "$#" -ge 1 ] || _card_usage "no verb"

case "$1" in
  fold)
    [ "$#" -eq 1 ] || _card_usage "fold takes no argument; its lines come on stdin (got $(( $# - 1 )))"
    while IFS= read -r _card_l || [ -n "${_card_l:-}" ]; do
      case "$_card_l" in
        *"$CARD_TAB"*) _card_k="${_card_l%%"$CARD_TAB"*}"; _card_l="${_card_l#*"$CARD_TAB"}" ;;
        *) _card_k=0 ;;
      esac
      case "$_card_k" in ''|*[!0-9]*) _card_k=0 ;; esac
      _card_hang "$_card_k" "$_card_l"
    done
    exit 0 ;;
  release)
    [ "$#" -eq 3 ] || _card_usage "release takes the record it writes and that record's name on the card; its facts come on stdin (got $(( $# - 1 )) arguments)"
    _card_release "$2" "$3" || exit 64
    exit 0 ;;
  release-kinds)
    [ "$#" -eq 1 ] || _card_usage "release-kinds takes no argument (got $(( $# - 1 )))"
    _card_release_kinds
    exit 0 ;;
  release-shape)
    [ "$#" -eq 1 ] || _card_usage "release-shape takes no argument (got $(( $# - 1 )))"
    printf 'outside %s\ndecision %s\nfirst %s\n' "$CARD_RELEASE_OUTSIDE" "$CARD_RELEASE_DECISION" "$CARD_RELEASE_FIRST"
    exit 0 ;;
  early)
    [ "$#" -eq 2 ] || _card_usage "$1 takes exactly one plan path (got $(( $# - 1 )))"
    [ -f "$2" ] && [ -r "$2" ] || _card_usage "$1: no readable plan at '$2'"
    bionic_need owed.sh owed_list && bionic_need roster.sh roster_open_names && bionic_need refuse.sh refuse_ordinary_exit \
      && bionic_need units.sh units_post_readers \
      || { printf 'card.sh: %s: %s\n' "$1" "$(bionic_unloaded "lib/owed.sh, lib/roster.sh, lib/refuse.sh and lib/units.sh")" >&2; exit 1; }
    _card_early_ctx "$2" || { printf 'card.sh: %s: %s\n' "$1" "$CF_ERR" >&2; exit 1; }
    if declare -F _proof_facts >/dev/null 2>&1; then _proof_facts "$CF_PLAN" >/dev/null 2>&1 || :; _proof_facts_libsum || :; fi
    ! bionic_need plan-read.sh plan_read_hold || plan_read_hold "$CF_PLAN" || :
    if ! _card_early; then printf 'CARD-EARLY — %s\n' "$CARD_EARLY_WHY" >&2; exit "$(refuse_ordinary_exit card-early 1)"; fi
    printf '%s' "$CF_SETTLE" | awk 'NF && !seen[$0]++ { print "settles: " $0 }'
    exit 0 ;;
  *) _card_usage "unknown verb '$1'" ;;
esac

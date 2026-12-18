#!/bin/bash
# payload/scripts/card.sh — the card renderer, the one owner of every card row width bionic prints.
#
# A format is parsed and padded in columns through `bionic_cols`, never handed to printf, which neither folds a
# long value nor counts columns (an em dash is three bytes, one column). One free cell per row folds inside its
# column, the trailing columns staying on the first line; every line fits BIONIC_LINE_WIDTH.
#
# USAGE
#     bash card.sh <requirement|decision|ownership|test-design|task>  < rows.tsv
#     bash card.sh <step0|step1|step2|step3> <artifact> (the whole card; no stdin)
#     bash card.sh rigor <word>                         (a rigor level, printed with its meaning)
#     bash card.sh opening [<rigor> [<intent> <scale>]]   (the version, engaged and rigor lines)
#     bash card.sh regression <scale> [<plan>]          (the regression line the Step-0 card prints)
#     bash card.sh inherited <requirements file>       (the inherited deferrals, tagged; close-out's)
#     bash card.sh issues <requirements file>          (each requirement's issues and criteria; close-out's)
#     bash card.sh early <plan>                         (the CARD-EARLY line, or what the release approval card settles)
#     bash card.sh task-cell <id> <cell> [<id> <cell>]...  (Tasks cells judged by the Step-3 title cap and sentence rule)
#     bash card.sh release <record> <name> < facts      (the release approval card; <record> takes what it counts)
#     bash card.sh release-kinds                        (the table of the kinds of fact the release card draws)
#     bash card.sh release-shape                        (the release card's length limits)
#     bash card.sh sitrep <sheet>          < judgment   (the sitrep card)
#     bash card.sh sitrep-check <sheet>    < card       (the sitrep card's check alone)
#     bash card.sh fold                    < lines      (each `<hang> TAB <text>` folded at the shared width)
#
# One row per input line, cells separated by tabs. A missing trailing cell renders empty. An unknown kind, or
# none, is a usage error: one stderr line, exit 64. The locale is C, as lib/width.sh pins it, so the pad and the
# fold agree on a width.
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
# roots.sh and fill.sh answer the regression line and the batch widths as the gates and the tick do.
# shellcheck source=/dev/null
. "${CARD_SELF_DIR}/lib/roots.sh"
# shellcheck source=/dev/null
. "${CARD_SELF_DIR}/lib/fill.sh"
# shellcheck source=/dev/null
. "${CARD_SELF_DIR}/lib/run.sh"
# shellcheck source=/dev/null
. "${CARD_SELF_DIR}/lib/plan.sh"
# shellcheck source=/dev/null
. "${CARD_SELF_DIR}/lib/scale.sh"

# A task-scale run writes its design in its plan; the whole-card verbs set this from the artifact's `scale:`.
CARD_SCALE="wave"

_card_usage() {  # <message>
  printf 'card.sh: %s — usage: card.sh <requirement|decision|ownership|test-design|task> with TSV rows on stdin, or card.sh <step0|step1|step2|step3> <artifact>, or card.sh inherited <requirements file>, or card.sh issues <requirements file>, or card.sh task-cell <id> <cell> [<id> <cell>]..., or card.sh release <record> <name> with its facts on stdin, or card.sh release-kinds, or card.sh release-shape, or card.sh <sitrep|sitrep-check> <sheet file> with the judgment or the card on stdin, or card.sh fold with its lines on stdin\n' \
    "${1:-no row kind}" >&2
  exit 64
}

# ── The formats
# `CARD_FOLD_n` is the zero-based index of the one free cell that folds; every other cell prints as given.
# bash 3.2: no associative arrays, `mapfile` or `${var,,}`.
_card_spec() {  # <kind> -> 0 and the spec globals, or 1 for an unknown kind
  CARD_LINES=1; CARD_FMT_1=""; CARD_FOLD_1=0; CARD_NF_1=0
  CARD_FMT_2=""; CARD_FOLD_2=0; CARD_NF_2=0
  CARD_SECTION=""; CARD_HDRCOLS=""
  # A label (`surfaces `) is part of the folding cell's value, so a continuation line starts under it.
  CARD_LABEL_1=""; CARD_LABEL_2=""
  case "${1:-}" in
    requirement)
      CARD_SECTION="Requirements"
      # The fourth cell is the requirement's sentence, drawn under the row.
      CARD_FMT_1='    %-7s %-30s  ACs %s'; CARD_NF_1=3; CARD_FOLD_1=1
      _card_sentence_line ;;
    decision)
      CARD_SECTION="Decisions"
      CARD_HDRCOLS="2:serves 3:ADR"
      CARD_FMT_1='    %-4s %-30s %-14s %s';            CARD_NF_1=4; CARD_FOLD_1=1
      _card_sentence_line ;;
    ownership)
      CARD_SECTION="Ownership"
      CARD_FMT_1='    %-12s owner %-14s %-22s test %s'; CARD_NF_1=4; CARD_FOLD_1=2
      CARD_LABEL_1="surfaces " ;;
    ownership-reuses)
      _card_spec ownership || return 1
      CARD_LINES=2; CARD_FMT_2='    reuses %s'; CARD_NF_2=1; CARD_FOLD_2=0 ;;
    test-design)
      CARD_SECTION="Test design"
      CARD_HDRCOLS="2:existing 3:static 4:unit 5:hermetic 6:live 7:human"
      # A count starts under its label, so it is padded on the right.
      CARD_FMT_1='    %-8s %-36s %-8s %-6s %-5s %-9s %-5s %-6s';  CARD_NF_1=8; CARD_FOLD_1=1 ;;
    task)
      CARD_SECTION="Tasks"
      CARD_HDRCOLS="2:serves 3:kind 4:depends 5:agent"
      CARD_FMT_1='    %-5s %-30s %-12s %-9s %-12s %s';  CARD_NF_1=6; CARD_FOLD_1=1
      _card_sentence_line ;;
    *) return 1 ;;
  esac
  return 0
}

# The sentence line: the cell after the row's own prints under the row from the title column, folding there; a row
# with no sentence draws one line. Call it from a `_card_spec` arm after CARD_FMT_1 and CARD_FOLD_1 are set.
_card_sentence_line() {  # -> the kind's second line is the item's sentence
  local i=0 ind=0
  _card_parse "$CARD_FMT_1"
  while [ "$i" -le "$CARD_FOLD_1" ]; do
    _bionic_cols_into "${CARD_LIT[$i]}"; ind=$(( ind + BIONIC_COLS ))
    [ "$i" -lt "$CARD_FOLD_1" ] && ind=$(( ind + ${CARD_W[$i]:-0} ))
    i=$(( i + 1 ))
  done
  CARD_LINES=2; CARD_FMT_2="$(_card_spaces "$ind")%s"; CARD_NF_2=1; CARD_FOLD_2=0
}

# ── Parsing a format: each `%[-][width]s` becomes a literal, an alignment and a width.
_card_parse() {  # <fmt> — sets CARD_LIT[] CARD_DASH[] CARD_W[] CARD_TAIL
  local rest="${1:-}"
  CARD_LIT=(); CARD_DASH=(); CARD_W=()
  while [[ "$rest" =~ ^([^%]*)%(-?)([0-9]*)s(.*)$ ]]; do
    CARD_LIT[${#CARD_LIT[@]}]="${BASH_REMATCH[1]}"
    CARD_DASH[${#CARD_DASH[@]}]="${BASH_REMATCH[2]}"
    CARD_W[${#CARD_W[@]}]="${BASH_REMATCH[3]}"
    rest="${BASH_REMATCH[4]}"
  done
  CARD_TAIL="$rest"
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

# ── The header: each column label at the column its field starts at, computed from the format.
_card_header() {
  local line="  ${CARD_SECTION}" pair idx lbl col i want
  if [ -n "$CARD_HDRCOLS" ]; then
    _card_parse "$CARD_FMT_1"
    for pair in $CARD_HDRCOLS; do
      idx="${pair%%:*}"; lbl="${pair##*:}"
      col=1; i=0
      while [ "$i" -lt "$idx" ]; do
        _bionic_cols_into "${CARD_LIT[$i]}"; col=$(( col + BIONIC_COLS ))
        want="${CARD_BW1[$i]:-}"; [ -n "$want" ] || want="${CARD_W[$i]:-}"
        [ -n "$want" ] || want=0
        col=$(( col + want ))
        i=$(( i + 1 ))
      done
      _bionic_cols_into "${CARD_LIT[$idx]}"; col=$(( col + BIONIC_COLS ))
      _bionic_cols_into "$line"
      line="${line}$(_card_spaces $(( col - 1 - BIONIC_COLS )))${lbl}"
    done
  fi
  _card_rstrip "$line"
  printf '\n'
}

# ── Per-batch widths: a structured column is as wide as its widest cell in the card, so trailing columns align.
# The fold column (held by wrap) and the last field (nothing trails it) are excluded.
CARD_BW1=(); CARD_BW2=()
CARD_FOLDSET1=(); CARD_FOLDSET2=()
_card_compute_batch_widths() {  # reads CARD_ROWS[] — sets CARD_BW1[] CARD_BW2[] CARD_FOLDSET1[] CARD_FOLDSET2[]
  CARD_FOLDSET1=(); CARD_FOLDSET2=()
  _card_parse "$CARD_FMT_1"
  local nf1="${#CARD_LIT[@]}" i=0
  CARD_BW1=()
  while [ "$i" -lt "$nf1" ]; do
    if [ "$i" -ne "$CARD_FOLD_1" ] && [ -n "${CARD_W[$i]:-}" ]; then
      CARD_BW1[$i]="${CARD_W[$i]}"
    else
      CARD_BW1[$i]=""
    fi
    i=$(( i + 1 ))
  done
  local nf2=0
  if [ "$CARD_LINES" -gt 1 ]; then
    _card_parse "$CARD_FMT_2"
    nf2="${#CARD_LIT[@]}"
    CARD_BW2=(); i=0
    while [ "$i" -lt "$nf2" ]; do
      if [ "$i" -ne "$CARD_FOLD_2" ] && [ -n "${CARD_W[$i]:-}" ]; then
        CARD_BW2[$i]="${CARD_W[$i]}"
      else
        CARD_BW2[$i]=""
      fi
      i=$(( i + 1 ))
    done
  fi

  local line
  for line in ${CARD_ROWS[@]+"${CARD_ROWS[@]}"}; do
    [ -n "$line" ] || continue
    _card_split "$line"
    i=0
    while [ "$i" -lt "$CARD_NF_1" ]; do
      if [ -n "${CARD_BW1[$i]:-}" ]; then
        _bionic_cols_into "${CARD_CELLS[$i]:-}"
        [ "$BIONIC_COLS" -gt "${CARD_BW1[$i]}" ] && CARD_BW1[$i]="$BIONIC_COLS"
      fi
      i=$(( i + 1 ))
    done
    if [ "$nf2" -gt 0 ]; then
      i=0
      while [ "$i" -lt "$CARD_NF_2" ]; do
        if [ -n "${CARD_BW2[$i]:-}" ]; then
          _bionic_cols_into "${CARD_CELLS[$(( CARD_NF_1 + i ))]:-}"
          [ "$BIONIC_COLS" -gt "${CARD_BW2[$i]}" ] && CARD_BW2[$i]="$BIONIC_COLS"
        fi
        i=$(( i + 1 ))
      done
    fi
  done

  _card_shrink_line 1
  [ "$CARD_LINES" -gt 1 ] && _card_shrink_line 2
  return 0
}

# ── The line width outranks the widening: only when the batch overflows, the widest structured column gives up
# one column at a time until the trailing cell has CARD_MIN_TRAIL columns, and a column narrower than a cell it
# holds folds it. The floor is the format's width, dropped to one only if the trailing cell has no room.
CARD_MIN_TRAIL=24

CARD_MAX=()
_card_widest_cells() {  # <line 1|2> — sets CARD_MAX[] over CARD_ROWS[]
  local nf off i line
  if [ "$1" = "2" ]; then nf="$CARD_NF_2"; off="$CARD_NF_1"; else nf="$CARD_NF_1"; off=0; fi
  CARD_MAX=()
  i=0
  while [ "$i" -lt "$nf" ]; do CARD_MAX[$i]=0; i=$(( i + 1 )); done
  for line in ${CARD_ROWS[@]+"${CARD_ROWS[@]}"}; do
    [ -n "$line" ] || continue
    _card_split "$line"
    i=0
    while [ "$i" -lt "$nf" ]; do
      _bionic_cols_into "${CARD_CELLS[$(( off + i ))]:-}"
      [ "$BIONIC_COLS" -gt "${CARD_MAX[$i]}" ] && CARD_MAX[$i]="$BIONIC_COLS"
      i=$(( i + 1 ))
    done
  done
}

# The label's width joins the fold field's only when something trails it (`surfaces`); a field that ends its line
# spends the label from its own budget. `_card_shrink_line` and `_card_emit` both call this, so they agree.
_card_extend_fold_for_label() {  # <fold index> <line 1|2> <field count on this line>
  local fold="$1" lineno="$2" nf="$3" label=""
  [ "$fold" -lt "$(( nf - 1 ))" ] || return 0
  [ "$lineno" = "2" ] && label="$CARD_LABEL_2" || label="$CARD_LABEL_1"
  [ -n "$label" ] && [ -n "${CARD_W[$fold]:-}" ] || return 0
  _bionic_cols_into "$label"; CARD_W[$fold]=$(( CARD_W[$fold] + BIONIC_COLS ))
}

_card_shrink_line() {  # <line 1|2> — narrows CARD_BW[] and sets CARD_FOLDSET[]
  local lineno="$1" fmt fold nf i
  if [ "$lineno" = "2" ]; then fmt="$CARD_FMT_2"; fold="$CARD_FOLD_2"; nf="$CARD_NF_2"
  else fmt="$CARD_FMT_1"; fold="$CARD_FOLD_1"; nf="$CARD_NF_1"; fi
  _card_parse "$fmt"
  _card_extend_fold_for_label "$fold" "$lineno" "${#CARD_LIT[@]}"
  local nfields="${#CARD_LIT[@]}"
  [ "$nfields" -gt 0 ] || return 0
  _card_widest_cells "$lineno"

  # `tf` is the trailing cell, the last field with no declared width.
  local w=() floor=() litw=() start=() tf=-1
  i=0
  while [ "$i" -lt "$nfields" ]; do
    _bionic_cols_into "${CARD_LIT[$i]}"; litw[$i]="$BIONIC_COLS"
    floor[$i]="${CARD_W[$i]:-}"
    if [ "$lineno" = "2" ]; then w[$i]="${CARD_BW2[$i]:-}"; else w[$i]="${CARD_BW1[$i]:-}"; fi
    [ -n "${w[$i]}" ] || w[$i]="${CARD_W[$i]:-}"
    [ -n "${CARD_W[$i]:-}" ] || tf="$i"
    i=$(( i + 1 ))
  done

  local col over
  _card_line_extent() {
    col=1; i=0
    while [ "$i" -lt "$nfields" ]; do
      col=$(( col + ${litw[$i]} ))
      start[$i]="$col"
      [ -n "${w[$i]}" ] && col=$(( col + ${w[$i]} ))
      i=$(( i + 1 ))
    done
    if [ "$tf" -ge 0 ]; then over=$(( ${start[$tf]} - 1 + ${CARD_MAX[$tf]:-0} ))
    else over=$(( col - 1 )); fi
  }

  _card_line_extent
  if [ "$lineno" = "2" ]; then CARD_FOLDSET2=(); else CARD_FOLDSET1=(); fi
  i=0
  while [ "$i" -lt "$nfields" ]; do
    if [ "$lineno" = "2" ]; then CARD_FOLDSET2[$i]=0; else CARD_FOLDSET1[$i]=0; fi
    i=$(( i + 1 ))
  done
  # Nothing overflows, nothing moves.
  [ "$over" -gt "$BIONIC_LINE_WIDTH" ] || { unset -f _card_line_extent; return 0; }

  local phase=1 want widest widx floorv
  while [ "$phase" -le 2 ]; do
    if [ "$phase" -eq 1 ]; then want="$CARD_MIN_TRAIL"; else want=1; fi
    while :; do
      _card_line_extent
      if [ "$tf" -ge 0 ]; then
        [ $(( ${start[$tf]} - 1 + want )) -gt "$BIONIC_LINE_WIDTH" ] || break
      else
        [ $(( col - 1 )) -gt "$BIONIC_LINE_WIDTH" ] || break
      fi
      widest=0; widx=-1; i=0
      while [ "$i" -lt "$nfields" ]; do
        if [ "$i" -ne "$fold" ] && [ -n "${w[$i]}" ]; then
          if [ "$phase" -eq 1 ]; then floorv="${floor[$i]}"; else floorv=1; fi
          [ -n "$floorv" ] || floorv=1
          if [ "${w[$i]}" -gt "$floorv" ] && [ "${w[$i]}" -gt "$widest" ]; then
            widest="${w[$i]}"; widx="$i"
          fi
        fi
        i=$(( i + 1 ))
      done
      [ "$widx" -ge 0 ] || break
      w[$widx]=$(( widest - 1 ))
    done
    _card_line_extent
    if [ "$tf" -ge 0 ]; then
      [ $(( ${start[$tf]} )) -gt "$BIONIC_LINE_WIDTH" ] || break
    else
      [ $(( col - 1 )) -gt "$BIONIC_LINE_WIDTH" ] || break
    fi
    phase=$(( phase + 1 ))
  done
  unset -f _card_line_extent

  # The narrowed widths go back; a column narrower than a cell it holds, and the trailing cell, fold.
  i=0
  while [ "$i" -lt "$nfields" ]; do
    if [ "$i" -ne "$fold" ] && [ -n "${floor[$i]}" ]; then
      if [ "$lineno" = "2" ]; then CARD_BW2[$i]="${w[$i]}"; else CARD_BW1[$i]="${w[$i]}"; fi
      if [ "${CARD_MAX[$i]:-0}" -gt "${w[$i]}" ]; then
        if [ "$lineno" = "2" ]; then CARD_FOLDSET2[$i]=1; else CARD_FOLDSET1[$i]=1; fi
      fi
    fi
    i=$(( i + 1 ))
  done
  if [ "$tf" -ge 0 ] && [ "$tf" -ne "$fold" ]; then
    if [ "$lineno" = "2" ]; then CARD_FOLDSET2[$tf]=1; else CARD_FOLDSET1[$tf]=1; fi
  fi
  return 0
}

# ── One row, which may be more than one line
_card_emit() {  # <fmt> <fold index> <line 1|2> <cell>...
  local fmt="$1" fold="$2" lineno="$3"; shift 3
  local vals=("$@")
  _card_parse "$fmt"
  local nf="${#CARD_LIT[@]}"
  local i col=1 val w eff bw budget chunk
  local startcol=() effw=() folds=()

  # The batch width wins over the format's; the format's free cell always folds.
  i=0
  while [ "$i" -lt "$nf" ]; do
    if [ "$lineno" = "2" ]; then bw="${CARD_BW2[$i]:-}"; folds[$i]="${CARD_FOLDSET2[$i]:-0}"
    else bw="${CARD_BW1[$i]:-}"; folds[$i]="${CARD_FOLDSET1[$i]:-0}"; fi
    [ -n "$bw" ] && CARD_W[$i]="$bw"
    [ "$i" -eq "$fold" ] && folds[$i]=1
    i=$(( i + 1 ))
  done

  # The label prints at the front of the folding cell's value.
  local label=""
  [ "$lineno" = "2" ] && label="$CARD_LABEL_2" || label="$CARD_LABEL_1"
  [ -n "$label" ] && vals[$fold]="${label}${vals[$fold]:-}"
  _card_extend_fold_for_label "$fold" "$lineno" "$nf"

  # Pass one: each cell's start, against the actual values before it, and the columns it occupies.
  i=0
  while [ "$i" -lt "$nf" ]; do
    _bionic_cols_into "${CARD_LIT[$i]}"; col=$(( col + BIONIC_COLS ))
    startcol[$i]="$col"
    w="${CARD_W[$i]}"
    if [ "${folds[$i]}" = "1" ]; then
      eff="$w"; [ -n "$eff" ] || eff=0
    else
      val="${vals[$i]:-}"; _bionic_cols_into "$val"; eff="$BIONIC_COLS"
      if [ -n "$w" ] && [ "$w" -gt "$eff" ]; then eff="$w"; fi
    fi
    effw[$i]="$eff"
    col=$(( col + eff ))
    i=$(( i + 1 ))
  done

  # The chunks: a folding cell breaks inside its column, or at the line's end when nothing trails it.
  local chflat=() choff=() chcnt=() maxc=1
  i=0
  while [ "$i" -lt "$nf" ]; do
    choff[$i]="${#chflat[@]}"
    val="${vals[$i]:-}"
    if [ "${folds[$i]}" = "1" ]; then
      budget="${CARD_W[$i]}"
      [ -n "$budget" ] || budget=$(( BIONIC_LINE_WIDTH - ${startcol[$i]} + 1 ))
      [ "$budget" -ge 1 ] || budget=1
      _bionic_cols_into "$val"
      if [ "$i" -ne "$fold" ] && [ "$BIONIC_COLS" -le "$budget" ]; then
        chflat[${#chflat[@]}]="$val"
      else
        while IFS= read -r chunk; do chflat[${#chflat[@]}]="$chunk"; done < <(bionic_wrap "$val" "$budget")
      fi
    else
      chflat[${#chflat[@]}]="$val"
    fi
    chcnt[$i]=$(( ${#chflat[@]} - ${choff[$i]} ))
    [ "${chcnt[$i]}" -gt "$maxc" ] && maxc="${chcnt[$i]}"
    i=$(( i + 1 ))
  done

  # Pass two: the first line carries every first chunk and the trailing columns; each further line the next chunk
  # of what still folds, literals printed as spaces.
  local out pad dash k=0
  while [ "$k" -lt "$maxc" ]; do
    out=""
    i=0
    while [ "$i" -lt "$nf" ]; do
      if [ "$k" -eq 0 ]; then
        out="${out}${CARD_LIT[$i]}"
      else
        _bionic_cols_into "${CARD_LIT[$i]}"; out="${out}$(_card_spaces "$BIONIC_COLS")"
      fi
      if [ "$k" -lt "${chcnt[$i]}" ]; then val="${chflat[$(( ${choff[$i]} + k ))]}"; else val=""; fi
      _bionic_cols_into "$val"; eff="$BIONIC_COLS"
      w="${effw[$i]}"; dash="${CARD_DASH[$i]}"; pad=""
      if [ "$w" -gt "$eff" ]; then pad="$(_card_spaces $(( w - eff )))"; fi
      if [ "$dash" = "-" ]; then out="${out}${val}${pad}"; else out="${out}${pad}${val}"; fi
      i=$(( i + 1 ))
    done
    _card_rstrip "${out}${CARD_TAIL}"; printf '\n'
    k=$(( k + 1 ))
  done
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

# ── The whole card: `step1 <requirements.md>`, `step2 <spec.md>` and `step3 <plan.md>` read the artifact, never
# stdin, and hand the parse's TSV to `_card_render_batch`, so a whole card's row is a hand-fed row's bytes. A
# defective artifact (no `## Goal`, a `### REQ-` with no `provenance:`) is a usage error before anything prints,
# exit 64. Backticks come off every cell.

# A decision row's words: the label and closing period off the title, then the concept (first sentence) and the
# detail. Shared by the parse and the loader.
_CARD_DEC_AWK='
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
function clean(s) { gsub(/`/, "", s); gsub(/\t/, " ", s); return trim(s) }
function firstsent(s) { if (match(s, /\. /)) return substr(s, 1, RSTART); return s }
function dec_out(id, serves, title, detail,   sent) {
  gsub(/\*\*/, "", detail)
  title = clean(title)
  sub(/^D[0-9]+[ \t]*(—|--|-|:)[ \t]*/, "", title)
  sub(/\.$/, "", title)
  gsub(/\t/, " ", detail); detail = trim(detail)
  while (detail ~ /^(\.|:|—|--)/) { sub(/^(\.|:|—|--)[ \t]*/, "", detail) }
  sent = firstsent(detail); detail = substr(detail, length(sent) + 1)
  print "DROW" OFS id OFS title OFS clean(serves) OFS trim(sent)
  print "DDET" OFS id OFS clean(detail)
}
'
# A Criterion cell is read by lib/plan-read.sh's criteria_of, and a Test cell by its test_named: the rules every reader
# of the table shares.
bionic_need plan-read.sh plan_read_criteria || :
_CARD_AWK="${_CARD_DEC_AWK}${_PLAN_READ_CRITERIA_AWK:-}${_PLAN_READ_TEST_AWK:-}"'
function cells(line, arr,   n, i) {
  gsub(/\\\|/, "\001", line)
  sub(/^[ \t]*\|/, "", line); sub(/\|[ \t]*$/, "", line)
  n = split(line, arr, "|")
  for (i = 1; i <= n; i++) { gsub(/\001/, "|", arr[i]); craw[i] = trim(arr[i]); arr[i] = clean(arr[i]) }
  return n
}
function err(m) { if (ERRMSG == "") ERRMSG = m }
function flush_nd() { if (ndbuf != "") { print "ND" OFS clean(ndbuf); ndbuf = "" } }
function crit_close() { if (rcur != "") { rcrit = rcrit (rcrit == "" ? "" : "\037") rcur; rcur = "" } }
# A requirement row: id, title, criteria count, and the sentence, which keeps its backticks so they can be refused.
function flush_req() {
  if (rid == "") return
  crit_close()
  if (rprov == "") { err("REQ-" rid " has no provenance: line"); rid = ""; return }
  print "RROW" OFS "REQ-" rid OFS rtext OFS racs OFS rsent
  print "RDET" OFS "REQ-" rid OFS rprov OFS rcrit
  if (riss != "") print "RISS" OFS "REQ-" rid OFS riss OFS racids
  rid = ""; rtext = ""; rprov = ""; racs = 0; rcrit = ""; rcur = ""; rsent = ""; rsentdone = 0; riss = ""; racids = ""; rlast = ""
}
# A decision title is its leading bold span, else its first sentence; the (D<n>; REQ-...) group is lifted out and
# the text on both sides read as one. The concept keeps its backticks.
function decl_splice(line,   before, after) {
  match(line, /\(D[0-9]+;[^)]*\)/)
  before = trim(substr(line, 1, RSTART - 1)); after = trim(substr(line, RSTART + RLENGTH))
  if (after == "") return before
  if (after ~ /^[.,;:]/) return before after
  return before " " after
}
function flush_dec(   line, id, serves, title, detail, sent) {
  if (dbuf == "") return
  line = dbuf; dbuf = ""
  if (match(line, /\(D[0-9]+;[^)]*\)/)) {
    id = substr(line, RSTART + 1, RLENGTH - 2)
    serves = id; sub(/^D[0-9]+;[ \t]*/, "", serves)
    sub(/;.*$/, "", id)
    line = decl_splice(line)
    if (match(line, /^\*\*[^*]+\*\*/)) dec_out(id, serves, substr(line, 3, RLENGTH - 4), substr(line, RLENGTH + 1))
    else {
      gsub(/\*\*/, "", line); gsub(/\t/, " ", line)
      print "DCUT" OFS id OFS serves OFS line
    }
    return
  }
  # An untagged bullet is refused, naming it.
  gsub(/\*\*/, "", line)
  err("decision bullet carries no (D<n>; REQ-…) tag: " words(clean(line), 10))
}
function words(s, n,   a, m, k, o) {
  m = split(s, a, /[ \t]+/); o = ""
  for (k = 1; k <= m && k <= n; k++) o = o (o == "" ? "" : " ") a[k]
  return o
}
function flush_worth(   t) {
  if (wbuf == "") return
  t = wbuf; wbuf = ""
  gsub(/\*\*/, "", t)
  print "WORTH" OFS clean(t)
}
function flush_adr(   line, path, rest, id) {
  if (abuf == "") return
  line = abuf; abuf = ""
  if (!match(line, /`[^`]*adr-[^`]*`/)) return
  path = substr(line, RSTART + 1, RLENGTH - 2)
  rest = line
  if (rest !~ /\(D[0-9]+[^)]*\)/) { err("ADR line names " path " with no (D<n>) group"); return }
  while (match(rest, /\(D[0-9]+[^)]*\)/)) {
    gs = RSTART; gl = RLENGTH
    grp = substr(rest, gs + 1, gl - 2)
    while (match(grp, /D[0-9]+/)) {
      print "ADR" OFS substr(grp, RSTART, RLENGTH) OFS path
      grp = substr(grp, RSTART + RLENGTH)
    }
    rest = substr(rest, gs + gl)
  }
}
function flush_all() { flush_nd(); flush_req(); flush_dec(); flush_adr(); flush_worth() }
BEGIN { OFS = "\t"; ERRMSG = ""; enum = 0 }
/^## / {
  flush_all()
  h = substr($0, 4); sub2 = ""
  if (h == "Goal") { sec = "goal"; sawgoal = 1 }
  else if (h == "Design") { sec = "design"; sawdesign = 1 }
  else if (h == "Not Doing") sec = "nd"
  else if (h == "Tasks") { sec = "tasks"; sawtasks = 1 }
  else if (h == "Test design" || h == "Eval design") { sec = "test"; sawtest = 1; erow = 0 }
  else if (h ~ /^Requirements/) sec = "reqs"
  else sec = ""
  next
}
/^### / {
  flush_all()
  h = substr($0, 5)
  if (h ~ /^REQ-/) {
    sec = "reqs"; sub2 = ""; sub(/^REQ-/, "", h)
    rid = h; sub(/[ \t].*$/, "", rid)
    rtext = h; sub(/^[^ \t]+[ \t]*/, "", rtext); sub(/^— */, "", rtext)
    rtext = clean(rtext); rprov = ""; racs = 0; rcrit = ""; rcur = ""; rsent = ""; rsentdone = 0; riss = ""; racids = ""; rlast = ""
  }
  else if (h ~ /Component boundaries/) sub2 = "dec"
  else if (h ~ /Ownership table/) { sub2 = "own"; orow = 0 }
  else if (h ~ /ADR pointers/) sub2 = "adr"
  else if (h ~ /^Approach[ \t]*$/) sub2 = "approach"
  else if (h ~ /^(Risks|Worth your eye)[ \t]*$/) sub2 = "worth"
  else sub2 = ""
  next
}
sec == "goal" { next }
# Read before the design-paragraph arm. `### Worth your eye` is the older name of Risks.
sub2 == "approach" {
  if (trim($0) != "") APPROACH = APPROACH (APPROACH == "" ? "" : " ") clean($0)
  next
}
sub2 == "worth" {
  if (/^- /) { flush_worth(); wbuf = substr($0, 3) }
  else if (trim($0) != "" && wbuf != "") wbuf = wbuf " " trim($0)
  else if (trim($0) == "") flush_worth()
  next
}
# A task-scale design paragraph: the first paragraph under `## Design`, else the Goal.
sec == "design" && designdone != 1 {
  if (trim($0) == "") { if (DESIGN != "") designdone = 1 }
  else DESIGN = DESIGN (DESIGN == "" ? "" : " ") clean($0)
  next
}
sec == "nd" {
  if (/^- /) { flush_nd(); ndbuf = substr($0, 3) }
  else if (/^[ \t]+[^ \t]/ && ndbuf != "") ndbuf = ndbuf " " trim($0)
  else if (trim($0) == "") flush_nd()
  next
}
# The sentence is the first paragraph under the heading, before `provenance:`. The issues a requirement delivers are
# `issues: <n>[, <n>]` on the line directly after `provenance:`: lower, the line would read as the text of the last
# criterion, so any other place, or a value that is not issue numbers, is refused. An issue named in the provenance text is none.
sec == "reqs" && rid != "" {
  was = rlast; rlast = ""
  if (/^issues:/) {
    v = trim(substr($0, 8))
    if (was != "provenance") err("REQ-" rid ": its issues: line is not directly after its provenance: line")
    else if (v !~ /^[0-9]+([ \t]*,[ \t]*[0-9]+)*$/) err("REQ-" rid ": issues: takes issue numbers joined by commas, not " v)
    else { gsub(/[ \t]*,[ \t]*/, " ", v); riss = v }
  }
  else if (/^provenance:/) { rprov = clean(substr($0, 12)); rsentdone = 1; rlast = "provenance" }
  else if (/^- AC-/) { crit_close(); racs++; rcur = clean(substr($0, 3)); rsentdone = 1
    split(rcur, w, /[ \t]+/); racids = racids (racids == "" ? "" : " ") w[1] }
  else if (trim($0) == "") { crit_close(); if (rsent != "") rsentdone = 1 }
  else if (rcur != "") rcur = rcur " " trim($0)
  else if (rsentdone != 1) { sline = $0; gsub(/\t/, " ", sline); rsent = rsent (rsent == "" ? "" : " ") trim(sline) }
  next
}
# The Approach cell is said once per requirement, in plain words: a second approach or a backtick is refused. The Test
# cell names a section that stands, a new one, or, on a human row, a person; a section said to stand is checked after
# the parse (TSEC), and each requirement counts the criteria such a section covers.
sec == "test" && /^[ \t]*\|/ {
  erow++
  if (erow <= 2) next
  n = cells($0, c)
  if (n < 4) next
  r = c[1]
  ncrit++; crow[ncrit] = r OFS c[3] OFS c[4] OFS c[5] OFS c[6]
  nc = criteria_of(craw[3], cids); if (nc < 1) nc = 1
  named = test_named(craw[5])
  if (verb == "step2") {
    erowid = "Test design row " r " " c[3]
    if (criteria_of(craw[3], cids) == 0) err("Test design row " r ": the Criterion cell \047" craw[3] "\047 holds words that are no criterion; write its criterion ids, several joined by commas")
    else if (craw[2] ~ /`/) err(erowid ": the Approach cell carries a backtick: " craw[2])
    else if ((r in eapp) && eapp[r] != c[2]) err(erowid ": a second approach for " r ": " c[2] " (the first: " eapp[r] ")")
    else if (!named && !test_human(c[4])) err(erowid ": its Test cell names no section: write <file> § <title> for a test that exists, or <file> new § <title> for one to write; a human row may name the person who checks it")
    if (!(r in eapp)) print "EAPP" OFS erowid OFS c[2]
    if (named && !TN_NEW) print "TSEC" OFS erowid OFS TN_FILE OFS TN_TITLE
  }
  if (!(r in eapp)) { eapp[r] = c[2]; enum++; eord[enum] = r }
  ecnt[r, c[4]]++
  tot[c[4]]++
  call[r] += nc; tcall += nc
  if (named && !TN_NEW) { cov[r] += nc; tcov += nc }
  next
}
sub2 == "dec" {
  if (/^- /) { flush_dec(); dbuf = substr($0, 3) }
  else if (/^[ \t]+[^ \t]/ && dbuf != "") dbuf = dbuf " " trim($0)
  else if (trim($0) == "") flush_dec()
  next
}
sub2 == "own" && /^[ \t]*\|/ {
  orow++
  # A `reuses` third header cell makes a five-cell table; the reuses cell goes out fifth.
  if (orow == 1) { n = cells($0, c); own5 = (n >= 5 && tolower(trim(c[3])) == "reuses"); next }
  if (orow == 2) next
  n = cells($0, c)
  if (own5) { if (n >= 5) print "OROW" OFS c[1] OFS c[2] OFS c[4] OFS c[5] OFS c[3]; next }
  if (n < 4) next
  print "OROW" OFS c[1] OFS c[2] OFS c[3] OFS c[4]
  next
}
sub2 == "adr" {
  if (/^- /) { flush_adr(); abuf = substr($0, 3) }
  else if (/^[ \t]+[^ \t]/ && abuf != "") abuf = abuf " " trim($0)
  else if (trim($0) == "") flush_adr()
  next
}
END {
  flush_all()
  if (!sawgoal) err("the artifact has no ## Goal section")
  if (verb == "step3" && !sawtasks) err("the plan has no ## Tasks ledger")
  if (verb == "step2" && !sawtest && scale != "task") err("the spec has no ## Test design table")
  if (ERRMSG != "") { print "ERR" OFS ERRMSG; exit 0 }
  print "META" OFS "design" OFS DESIGN
  print "META" OFS "approach" OFS APPROACH
  for (i = 1; i <= ncrit; i++) print "CROW" OFS crow[i]
  for (i = 1; i <= enum; i++) {
    r = eord[i]
    print "EROW" OFS r OFS eapp[r] OFS (cov[r] + 0) "/" (call[r] + 0) OFS (ecnt[r, "static"] + 0) OFS (ecnt[r, "unit"] + 0) \
      OFS (ecnt[r, "hermetic"] + 0) OFS (ecnt[r, "live"] + 0) OFS (ecnt[r, "human"] + 0)
  }
  if (enum > 0) {
    print "EROW" OFS "total" OFS "" OFS (tcov + 0) "/" (tcall + 0) OFS (tot["static"] + 0) OFS (tot["unit"] + 0) \
      OFS (tot["hermetic"] + 0) OFS (tot["live"] + 0) OFS (tot["human"] + 0)
  }
}
'

_card_load() {  # <verb> <artifact> — sets the WCARD_* globals, or WCARD_ERR and 1
  WCARD_ERR=""; WCARD_GOAL=""; WCARD_DESIGN=""; WCARD_SCALE=""
  WCARD_WB=""; WCARD_IB=""; WCARD_BASE=""; WCARD_RIGOR=""; WCARD_WALK=""; WCARD_ADRS=""
  WCARD_WRITERS=""; WCARD_MROWS="0"
  WCARD_LEDGER=""; WCARD_REQS=""; WCARD_APPROACH=""; WCARD_WORTH=(); WCARD_CROW=()
  WCARD_SPEC=""; WCARD_DPTR=""
  WCARD_ND=(); WCARD_RROW=(); WCARD_DROW=(); WCARD_OROW=(); WCARD_EROW=(); WCARD_TROW=()
  WCARD_RDET=(); WCARD_DDET=(); WCARD_RISS=()
  WCARD_ADRK=(); WCARD_ADRV=()
  local out line key rest k v wide="" _wc_rc tsec=""
  while IFS= read -r line; do
    k="${line%%=*}"; v="${line#*=}"
    case "$k" in
      scale) WCARD_SCALE="$v" ;;            base-sha) WCARD_BASE="$v" ;;
      rigor) WCARD_RIGOR="$v" ;;            walk) WCARD_WALK="$v" ;;
      adrs) WCARD_ADRS="$v" ;;              design-ledger) WCARD_LEDGER="$v" ;;
      requirements) WCARD_REQS="$v" ;;      spec) WCARD_SPEC="$v" ;;
      design) WCARD_DPTR="$v" ;;
    esac
  done < <(plan_read_header "$2" 2>/dev/null)
  out="$(awk -v verb="$1" -v scale="$WCARD_SCALE" "$_CARD_AWK" "$2" 2>/dev/null)" || {
    WCARD_ERR="the artifact could not be parsed"; return 1; }
  case "$out" in *"DCUT$CARD_TAB"*)
    out="$(while IFS= read -r line; do
        case "$line" in
          (DCUT"$CARD_TAB"*)
            rest="${line#DCUT"$CARD_TAB"}"; k="${rest%%"$CARD_TAB"*}"; rest="${rest#*"$CARD_TAB"}"
            v="${rest%%"$CARD_TAB"*}"; rest="${rest#*"$CARD_TAB"}"
            plan_cut "$rest" || :
            printf 'DCUT\t%s\t%s\t%s\t%s\n' "$k" "$v" "$PLAN_CUT_HEAD" "${rest:${#PLAN_CUT_HEAD}}" ;;
          (*) printf '%s\n' "$line" ;;
        esac
      done <<< "$out" | awk -F'\t' "$_CARD_DEC_AWK"'BEGIN { OFS = "\t" } $1 == "DCUT" { dec_out($2, $3, $4, $5); next } { print }')" ;;
  esac
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    key="${line%%"$CARD_TAB"*}"; rest="${line#*"$CARD_TAB"}"
    case "$key" in
      ERR)  WCARD_ERR="$rest"; return 1 ;;
      META)
        k="${rest%%"$CARD_TAB"*}"; v="${rest#*"$CARD_TAB"}"
        [ "$v" != "$rest" ] || v=""
        case "$k" in
          approach) WCARD_APPROACH="$v" ;;
          design) WCARD_DESIGN="$v" ;;
        esac ;;
      ND)   WCARD_ND[${#WCARD_ND[@]}]="$rest" ;;
      WORTH) WCARD_WORTH[${#WCARD_WORTH[@]}]="$rest" ;;
      CROW) WCARD_CROW[${#WCARD_CROW[@]}]="$rest" ;;
      RROW) WCARD_RROW[${#WCARD_RROW[@]}]="$rest" ;;
      RDET) WCARD_RDET[${#WCARD_RDET[@]}]="$rest" ;;
      RISS) WCARD_RISS[${#WCARD_RISS[@]}]="$rest" ;;
      DROW) WCARD_DROW[${#WCARD_DROW[@]}]="$rest" ;;
      DDET) WCARD_DDET[${#WCARD_DDET[@]}]="$rest" ;;
      OROW) WCARD_OROW[${#WCARD_OROW[@]}]="$rest" ;;
      EROW) WCARD_EROW[${#WCARD_EROW[@]}]="$rest" ;;
      TSEC) tsec="${tsec}${rest}"$'\n' ;;
      EAPP) [ -n "$wide" ] || {
              _bionic_cols_into "${rest#*"$CARD_TAB"}"
              [ "$BIONIC_COLS" -le "$CARD_APPROACH_CAP" ] \
                || wide="${rest%%"$CARD_TAB"*}: the Approach cell is ${BIONIC_COLS} columns, the cap is ${CARD_APPROACH_CAP}: ${rest#*"$CARD_TAB"}"
            } ;;
      ADR)  WCARD_ADRK[${#WCARD_ADRK[@]}]="${rest%%"$CARD_TAB"*}"
            WCARD_ADRV[${#WCARD_ADRV[@]}]="${rest#*"$CARD_TAB"}" ;;
    esac
  done < <(printf '%s\n' "$out")
  [ -z "$wide" ] || { WCARD_ERR="$wide"; return 1; }
  [ -z "$tsec" ] || _card_sections_held "$2" "$tsec" || return 1
  # The Tasks rows are `units_rows`; the role is read from the cell's tag in `_card_task_rows`.
  if [ "$1" = step3 ]; then
    _card_units_rows "$2"
    while IFS= read -r line; do
      [ -n "$line" ] && WCARD_TROW[${#WCARD_TROW[@]}]="$line"
    done < <(printf '%s\n' "$CARD_UROWS" | awk -F'\t' '
      function clean(s) { gsub(/`/, "", s); sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
      $1 != "" { sv = clean($8); if (sv !~ /[A-Za-z0-9]/) sv = ""
        print clean($1) "\t" clean($4) "\t" clean($3) "\t" clean($6) "\t\t" sv "\t" $4 }')
    WCARD_MROWS="$(_proof_ask "$2" reader_cells "$2")"; _wc_rc=$?
    case "$_wc_rc" in 0) WCARD_MROWS="$(printf '%s\n' "$WCARD_MROWS" | grep -c .)" ;; 1) WCARD_MROWS=0 ;;
      *) WCARD_ERR="$(bionic_unread "the run's facts"), so its criteria are not counted"; return 1 ;; esac
  fi
  # The person's writer cap, a whole `writers=` field, or not declared.
  WCARD_WRITERS="$(budget_cap "$2")"; WCARD_WRITERS="${WCARD_WRITERS#writers=}"
  WCARD_GOAL="$(plan_goal_paragraph "$2")"
  WCARD_WB="$(plan_working_branch "$2")"
  WCARD_IB="$(plan_integration_branch "$2")"
  case "$WCARD_SCALE" in
    task) CARD_SCALE="task" ;;
    *)    CARD_SCALE="wave" ;;
  esac
  return 0
}

# A Test cell's section said to stand is held to the project's committed suites; the first it does not hold is refused.
_card_sections_held() {  # <spec> <`<row>\t<file>\t<title>` lines> -> 0, or 1 with WCARD_ERR
  local root out row file title
  root="$(_card_plan_root "$1")"
  bionic_need proof.sh proof_sections_absent \
    || { WCARD_ERR="$(bionic_unloaded "lib/proof.sh"), so no named test section is looked for"; return 1; }
  out="$(printf '%s' "$2" | proof_sections_absent "${root:-.}" HEAD)" \
    || { WCARD_ERR="the test sections of ${root:-the project} at HEAD cannot be read: ${out}"; return 1; }
  [ -n "$out" ] || return 0
  IFS=$'\t' read -r row file title <<< "${out%%$'\n'*}"
  WCARD_ERR="${row}: its Test cell names ${file} § ${title}, which ${file} does not hold at HEAD; name a section it holds, or write new § ${title} for one to write"
  return 1
}

# ── The title rule: an item opens on a title of at most PLAN_TITLE_CAP characters, refused, never cut.
# A Tasks cell's title is `plan_task_title`'s, its sentence what follows; a Not Doing item's is the text before `: `.
CARD_APPROACH_CAP=60

_card_title() {  # <cell|item|heading> <text> -> the title, on stdout
  local t="${2:-}"
  case "$1" in
    cell) t="$(plan_task_title "$t")" ;;
    item)
      case "$t" in *": "*) t="${t%%: *}" ;; esac ;;
  esac
  printf '%s' "$t"
}

_card_cell_sentence() {  # <Tasks cell> -> its sentence, on stdout, or nothing
  local t="${1:-}"
  plan_cut "$t" || return 0
  t=" $PLAN_CUT_REST"
  case "$t" in *" · "*) t="${t%%" · "*}" ;; esac
  case "$t" in *". "*) t="${t%%". "*}." ;; esac
  t="${t#"${t%%[![:space:]]*}"}"; t="${t%"${t##*[![:space:]]}"}"
  printf '%s' "$t"
}

# Every title over the cap is named in one refusal; a Not Doing item's id is its place.
CARD_TITLE_BAD=""
_card_title_refusals() {  # <step1|step2|step3> — sets CARD_TITLE_BAD to one REFUSED line per title over the cap
  local row i=0
  CARD_TITLE_BAD=""
  case "$1" in
    step1)
      for row in ${WCARD_RROW[@]+"${WCARD_RROW[@]}"}; do
        _card_split "$row"
        _card_title_check requirement "${CARD_CELLS[0]}" "${CARD_CELLS[1]:-}"
        _card_sentence_check requirement "${CARD_CELLS[0]}" "${CARD_CELLS[3]:-}" "before its provenance: line"
      done
      for row in ${WCARD_ND[@]+"${WCARD_ND[@]}"}; do
        i=$(( i + 1 ))
        _card_title_check not-doing "$i" "$(_card_title item "$row")"
      done ;;
    step2)
      for row in ${WCARD_DROW[@]+"${WCARD_DROW[@]}"}; do
        _card_split "$row"
        _card_title_check decision "${CARD_CELLS[0]}" "${CARD_CELLS[1]:-}"
        _card_sentence_check decision "${CARD_CELLS[0]}" "${CARD_CELLS[3]:-}" "after its title"
      done ;;
    step3)
      for row in ${WCARD_TROW[@]+"${WCARD_TROW[@]}"}; do
        _card_split "$row"
        _card_title_check task "${CARD_CELLS[0]}" "$(_card_title cell "${CARD_CELLS[1]:-}")"
        _card_sentence_check task "${CARD_CELLS[0]}" "$(_card_cell_sentence "${CARD_CELLS[6]:-}")" "after its title"
      done ;;
  esac
}

_card_title_check() {  # <kind> <id> <title> — appends the REFUSED line to CARD_TITLE_BAD when it is over the cap
  _bionic_cols_into "$3"
  [ "$BIONIC_COLS" -gt "$PLAN_TITLE_CAP" ] || return 0
  CARD_TITLE_BAD="${CARD_TITLE_BAD}REFUSED — $1 $2: title is ${BIONIC_COLS} characters, the cap is ${PLAN_TITLE_CAP}: $3"$'\n'
}

# A missing sentence, or one carrying a backtick, is refused, never cleaned.
_card_sentence_check() {  # <kind> <id> <sentence> <where the sentence belongs> — appends the REFUSED line to CARD_TITLE_BAD
  case "$3" in
    '')    CARD_TITLE_BAD="${CARD_TITLE_BAD}REFUSED — $1 $2: no sentence $4"$'\n' ;;
    *'`'*) CARD_TITLE_BAD="${CARD_TITLE_BAD}REFUSED — $1 $2: the sentence carries a backtick: $3"$'\n' ;;
  esac
  return 0
}

_card_titles_or_refuse() {  # <step1|step2|step3> — returns when every title fits, else exits 1
  _card_title_refusals "$1"
  [ -z "$CARD_TITLE_BAD" ] || { printf '%s' "$CARD_TITLE_BAD" >&2; exit 1; }
  return 0
}

_card_adr_for() {  # <D-id> -> the ADR file name that names it, or the word none
  local i=0 n="${#WCARD_ADRK[@]}" v
  while [ "$i" -lt "$n" ]; do
    if [ "${WCARD_ADRK[$i]}" = "$1" ]; then v="${WCARD_ADRV[$i]}"; printf '%s' "${v##*/}"; return 0; fi
    i=$(( i + 1 ))
  done
  printf 'none'
}

_card_fold_at() {  # <indent> <text>
  local ind="${1:-4}" line
  while IFS= read -r line; do
    _card_rstrip "$(_card_spaces "$ind")${line}"; printf '\n'
  done < <(bionic_wrap "${2:-}" $(( BIONIC_LINE_WIDTH - ind )))
}

_card_pad() {  # <string> <width> -> the string padded to width IN COLUMNS
  local s="${1:-}"
  _bionic_cols_into "$s"
  printf '%s%s' "$s" "$(_card_spaces $(( ${2:-0} - BIONIC_COLS )))"
}

# The path root-relative when under the project, else as given. No realpath: the directory resolves by `pwd -P`.
_card_artifact_rel() {  # <path as given by the caller>
  local given="${1:-}" abs d b root
  case "$given" in
    /*) abs="$given" ;;
    *)  abs="${PWD%/}/$given" ;;
  esac
  d="$(dirname "$abs")"; b="$(basename "$abs")"
  d="$(cd "$d" 2>/dev/null && pwd -P)" || { printf '%s' "$given"; return 0; }
  case "$d" in
    /) abs="/$b" ;;
    *) abs="$d/$b" ;;
  esac
  root="$(project_root "$PWD" 2>/dev/null)"
  case "$abs" in
    "$root"/*) printf '%s' "${abs#"$root"/}"; return 0 ;;
  esac
  printf '%s' "$given"
}

# What the plan's base already carries above the last release: `<n> commits · code <+|-><change> · above tag <name>`,
# or nothing when the base is the release, or no release can be named. The commits are git's count of release..base;
# the change in code is the release check's own count (`<declared command up to its script> --count <rev>`, field 2)
# at the base less the release's, and is left out when the declared check does not answer it.
_card_lead() {  # <plan as given> -> the row's text, or nothing
  local plan="$1" root base rel n cmd w words="" a b t
  [ -n "$WCARD_BASE" ] || return 0
  root="$(_card_plan_root "$plan")"
  [ -n "$root" ] && bionic_need worktree.sh release_base || return 0
  base="$(git -C "$root" rev-parse --verify -q "${WCARD_BASE}^{commit}" 2>/dev/null)" || return 0
  release_base "$plan" "$root" "$base" || return 0
  rel="$RB_RELEASE"
  [ -n "$rel" ] && [ "$rel" != "$base" ] || return 0
  n="$(git -C "$root" rev-list --count "${rel}..${base}" 2>/dev/null)" || return 0
  case "$n" in ''|*[!0-9]*|0) return 0 ;; esac
  t="$(git -C "$root" tag --points-at "$rel" 2>/dev/null | LC_ALL=C sort | head -n 1)"
  if [ -n "$t" ]; then t="tag $t"; else t="${rel:0:12}"; fi
  cmd="$(config_value "$root" release-check "" 2>/dev/null)"
  set -f
  # shellcheck disable=SC2086  # the configured command is meant to split on blanks
  for w in $cmd; do words="$words $w"; case "$w" in *.sh) break ;; esac; done
  a=""; b=""
  if [ -n "$words" ]; then
    # shellcheck disable=SC2086
    a="$(cd "$root" && $words --count "$rel" 2>/dev/null </dev/null)" && b="$(cd "$root" && $words --count "$base" 2>/dev/null </dev/null)" || { a=""; b=""; }
  fi
  set +f
  printf '%s commit%s' "$n" "$([ "$n" = 1 ] || echo s)"
  case "$a:$b" in
    [0-9]*" "[0-9]*" "[0-9]*" "[0-9]*" "[0-9]*:[0-9]*" "[0-9]*" "[0-9]*" "[0-9]*" "[0-9]*)
      set -- $a; a="$2"; set -- $b; b="$2"
      if [ "$b" -ge "$a" ]; then _card_num $(( b - a )); printf ' · code +%s' "$CARD_NUM"
      else _card_num $(( a - b )); printf ' · code -%s' "$CARD_NUM"; fi ;;
  esac
  printf ' · above %s' "$t"
}

# An absent branch prints `not declared`, never inferred from the checkout. With a plan named, a base above the last
# release adds the lead row.
_card_branches() {  # [<indent of the heading, 2 by default> [<plan as given>]]
  local wb="$WCARD_WB" ib="$WCARD_IB" from="" ind="${1:-2}" lead=""
  [ -z "${2:-}" ] || lead="$(_card_lead "$2")"
  [ -n "$wb" ] || wb="not declared"
  [ -n "$ib" ] || ib="not declared"
  [ -n "$WCARD_BASE" ] && from="(from ${WCARD_BASE})"
  printf '%sBranches\n' "$(_card_spaces "$ind")"
  ind="$(_card_spaces $(( ind + 2 )))"
  _card_rstrip "${ind}$(_card_pad working 14)$(_card_pad "$wb" 22)${from}"; printf '\n'
  _card_rstrip "${ind}$(_card_pad integration 14)$(_card_pad "$ib" 22)(Step 8 merges here)"; printf '\n'
  [ -z "$lead" ] || _card_labelled "${#ind}" lead "$lead" 14
}

# ── The regression line. A plan resolves to its own project root, never the renderer's.
_card_plan_root() {  # <plan path> -> the project root it resolves under, or ""
  local d
  d="$(dirname "${1:-.}")"
  d="$(cd "$d" 2>/dev/null && pwd -P)" || { printf ''; return 0; }
  project_root "$d" 2>/dev/null
}

# Every fault the plan's text shows that a later step refuses, at once: lib/units.sh `units_runnable`.
_card_runnable_or_refuse() {  # <plan path> — returns when the plan can run, else exits 64 (1 when it is unread)
  local f rc
  f="$(units_runnable "$1")" && return 0
  rc=$?; printf '%s\n' "$f" | sed 's/^/REFUSED — /' >&2
  [ "$rc" = 1 ] && exit 64; exit 1
}

# Each planned whole run, their count, and the unplanned budget with its rule.
_card_whole_runs() {  # <plan path>
  local runs id n b
  runs="$(units_whole_runs "$1")"
  b="$(plan_frontmatter_get "$1" unplanned-runs)"
  [ -n "$runs" ] || [ -n "$b" ] || [ "$(plan_regression "$1")" = yes ] || return 0
  printf '\n  Whole runs\n'
  while IFS=$'\t' read -r id _; do
    [ -n "$id" ] || continue
    printf '%s\n' "$CARD_UROWS" | awk -F'\t' -v id="$id" '$1 == id { printf "%s\t%s\t%s\n", $2, $7, $4; exit }' | {
      IFS=$'\t' read -r st sz cell
      _card_fold_at 4 "$id  $(_card_title cell "$cell") · step $st · covers $(_card_range "$(units_point_rows "$1" "$id")") · size $sz"
    }
  done <<< "$runs"
  n="$(printf '%s' "$runs" | awk 'END { print NR }')"
  set -- $(_card_budget "$1" runs)
  printf '    %s planned whole run%s · unplanned budget %s%s\n' "$n" "$([ "$n" = 1 ] || echo s)" "${b:-1}" "$(_card_rule "${2:-}")"
}

_card_floor() {  # [<plan path>] -> the plan's regression: value, or "not declared"
  local v
  v="$(plan_regression "${1:-}")"
  printf '%s' "${v:-not declared}"
}

# One line: the scale's regression cell `(scale default)`, or with a `regression-override:` line the plan's value
# `(overridden)`, anything but `no` reading `yes`.
_card_regression_line() {  # <scale> [<plan>] -> the line; returns 1 on a word that is no scale
  local scale="$1" plan="${2:-}" d v
  d="$(scale_cell "$scale" regression 2>/dev/null)" || return 1
  if [ -n "$(plan_frontmatter_get "$plan" regression-override)" ]; then
    v="$(plan_regression "$plan")"
    [ "$v" = "no" ] || v=yes
    printf 'regression %s  (overridden)\n' "$v"
  else
    printf 'regression %s  (scale default)\n' "$d"
  fi
}

# ── Per-batch width against the rung: a batch is the rows at one depth of `units_edges`; its count is
# `fill_ready_set`'s, asked of a copy of the plan with the earlier batches landed. No width it cannot compute.
CARD_UROWS=""; CARD_UROWS_OF=""; CARD_BUDGETS=""
_card_units_rows() {  # <plan> -> sets CARD_UROWS to its `units_rows` answer; 1 when it has no table
  if [ "$CARD_UROWS_OF" != "${1:-}" ]; then
    CARD_UROWS_OF="${1:-}"; CARD_UROWS="$(units_rows "${1:-}" 2>/dev/null)" || CARD_UROWS=""
  fi
  [ -n "$CARD_UROWS" ]
}

_card_batch_rows() {  # <plan> -> `<batch>\t<step>\t<id>` per row, in table order
  local rows edges
  _card_units_rows "${1:-}" || return 1
  rows="$CARD_UROWS"
  [ -n "$rows" ] || return 1
  edges="$(units_edges "${1:-}" 2>/dev/null)" || edges=""
  { printf '%s\n' "$rows" | awk -F'\t' '$1 != "" { print "N\t" $1 "\t" $2 }'
    printf '%s\n' "$edges" | awk -F'\t' 'NF >= 2 && $1 != "" { print "E\t" $1 "\t" $2 }'
  } | awk -F'\t' '
    $1 == "N" { n++; id[n] = $2; stp[n] = $3; idx[$2] = n; d[n] = 0; next }
    $1 == "E" { ne++; ef[ne] = $2; et[ne] = $3; next }
    END {
      if (n == 0) exit 1
      for (pass = 1; pass <= n; pass++) {
        changed = 0
        for (e = 1; e <= ne; e++) {
          if (!(ef[e] in idx) || !(et[e] in idx)) continue
          k = idx[ef[e]]; i = idx[et[e]]
          if (k != i && d[k] + 1 > d[i]) { d[i] = d[k] + 1; changed = 1 }
        }
        if (!changed) break
      }
      for (i = 1; i <= n; i++) print (d[i] + 1) "\t" stp[i] "\t" id[i]
    }'
}

# _card_project_open <plan> <tmpdir> -> the approved copy's path, a run of its own in a git repository there
# _card_project <copy> <step> <ids> -> 0 once the copy stands at <step> with <ids> landed
_card_project_open() {
  local copy="${2:-}/.bionic/docs/plans/run/${1##*/}"
  git init -q "${2:-}" >/dev/null 2>&1 && mkdir -p "${copy%/*}" && cp "${1:-}" "$copy" || return 1
  bionic_need proof.sh proof_approval_event && bionic_need line.sh line_log || return 1
  proof_approval_event "$copy" step3 by=card said=projected || return 1
  printf '%s' "$copy"
}
_card_project() {
  local copy="${1:-}" id
  for id in ${3:-}; do line_published_event "$copy" "row=$id" kind=projection by=card why=projected || return 1; done
  proof_step_event "$copy" "${2:-}" || return 1
  # fill.sh memoises the run's place by path.
  fill_current_forget
}

_card_batch_widths() {  # <plan> <rung> -> one `batch <k> · <n> of <rung>` per batch
  local plan="${1:-}" rung="${2:-}" rows maxk k landed step
  local tmpd copy idsf n out=""
  case "$rung" in ''|*[!0-9]*) return 1 ;; esac
  [ "$rung" -gt 0 ] || return 1
  rows="$(_card_batch_rows "$plan")" || return 1
  [ -n "$rows" ] || return 1
  maxk="$(printf '%s\n' "$rows" | awk -F'\t' 'BEGIN { m = 0 } $1 + 0 > m { m = $1 + 0 } END { print m + 0 }')"
  [ "$maxk" -gt 0 ] || return 1
  tmpd="$(mktemp -d "${TMPDIR:-/tmp}/card-batch.XXXXXX")" || return 1
  idsf="${tmpd}/ids"
  copy="$(_card_project_open "$plan" "$tmpd")" || { rm -rf "$tmpd"; return 1; }
  k=1
  while [ "$k" -le "$maxk" ]; do
    landed="$(printf '%s\n' "$rows" | awk -F'\t' -v k="$k" '$1 + 0 == k - 1 { printf "%s ", $3 }')"
    : > "$idsf"
    # At the batch's highest step cell, never below 4.
    step="$(printf '%s\n' "$rows" | awk -F'\t' -v k="$k" '
      BEGIN { m = 4 }
      $1 + 0 == k && $2 ~ /^[0-9]+$/ && $2 + 0 > m { m = $2 + 0 }
      END { print m }')"
    _card_project "$copy" "$step" "$landed" || { rm -rf "$tmpd"; return 1; }
    fill_ready_set "$copy" "$rung" 0 >> "$idsf"
    # Distinct ids: this awk has no `length(array)`.
    n="$(awk 'NF && !($1 in seen) { seen[$1] = 1; c++ } END { print c + 0 }' "$idsf")"
    [ "$n" -le "$rung" ] || n="$rung"
    out="${out}$(printf '    batch %s · %s of %s' "$k" "$n" "$rung")"$'\n'
    k=$(( k + 1 ))
  done
  rm -rf "$tmpd"
  printf '%s' "$out"
}

# ── The longest chain, peak and mean width, `units_width` over the open rows weighted by `size` minutes. Sets
# CARD_CHAIN, CARD_CHAIN_MIN, CARD_TOTAL, CARD_PEAK, CARD_MEAN, CARD_EDGES, CARD_RUNWAIT (`<row> <point>` per wait on
# a whole run no file explains) and CARD_ROWWAIT (`<row> <on>` per wait its deps cell names on a row it shares a file
# with), or returns 1 with CARD_CHAIN_ERR. Split by expansion, since `read` folds a run of tabs.
_card_chain() {  # <plan> <writer ceiling>
  local rows out line rest
  CARD_CHAIN=""; CARD_CHAIN_MIN=0; CARD_TOTAL=0; CARD_PEAK=0; CARD_MEAN=0; CARD_RUNWAIT=""; CARD_ROWWAIT=""; CARD_CHAIN_ERR=""
  _card_units_rows "${1:-}"; rows="$CARD_UROWS"
  CARD_EDGES="$(units_edges "${1:-}" 2>/dev/null)" || CARD_EDGES=""
  out="$(units_plan_chain "${1:-}" "${2:-1}" "$rows" "$CARD_EDGES")" || { CARD_CHAIN_ERR="${out#units_width: }"; return 1; }
  while IFS= read -r line; do
    rest="${line#*"$CARD_TAB"}"
    case "$line" in
      chain"$CARD_TAB"*)
        CARD_CHAIN="${rest%%"$CARD_TAB"*}"
        case "$rest" in *"$CARD_TAB"*) CARD_CHAIN_MIN="${rest#*"$CARD_TAB"}" ;; esac ;;
      width"$CARD_TAB"*) CARD_PEAK="${rest:-0}" ;;
      total"$CARD_TAB"*) CARD_TOTAL="${rest:-0}" ;;
      mean"$CARD_TAB"*) CARD_MEAN="$rest" ;;
      wait"$CARD_TAB"waits-run"$CARD_TAB"*) rest="${rest#*"$CARD_TAB"}"; CARD_RUNWAIT="${CARD_RUNWAIT}${rest/"$CARD_TAB"/ }"$'\n' ;;
      wait"$CARD_TAB"waits-row"$CARD_TAB"*) rest="${rest#*"$CARD_TAB"}"; CARD_ROWWAIT="${CARD_ROWWAIT}${rest/"$CARD_TAB"/ }"$'\n' ;;
    esac
  done < <(printf '%s\n' "$out")
  [ -n "$CARD_CHAIN_MIN" ] || CARD_CHAIN_MIN=0
  return 0
}

# Each wait owing a reason, `<row> <on> <its task cell's mark, or nothing>`: with waits-run a build row's wait on a
# whole run, with waits-row a wait on a row it shares a file with.
_card_waits() {  # <mark>
  local list="$CARD_ROWWAIT" r p cell
  [ "$1" != waits-run ] || list="$CARD_RUNWAIT"
  while read -r r p; do
    [ -n "$r" ] || continue
    cell="$(printf '%s\n' "$CARD_UROWS" | awk -F'\t' -v r="$r" -v k="$1" '$1 == r && (k != "waits-run" || $3 == "build") { print $4; f = 1; exit } END { exit !f }')" || continue
    printf '%s %s %s\n' "$r" "$p" "$(plan_read_mark "$cell" "$1")"
  done <<< "$list"
}

# The chain is read before any line draws; whether each wait says why is lib/units.sh `units_runnable`'s.
_card_chain_read() { CARD_CHAIN_RC=0; _card_chain "$1" "$(_card_chain_ceil "$1")" || CARD_CHAIN_RC=1; }   # <plan>

# On a table with a `reads` column or a page at 15, depends is what a row waits on: the ids `units_edges` puts
# before it, then the cell's `approval:` and `ext:` tokens; a dash when none.
_card_edge_depends() {  # <plan> — rewrites field 4 of every WCARD_TROW entry
  local out line
  units_has_column "${1:-}" reads \
    || [ "$(plan_read_header "${1:-}" canonical_sdlc_version 2>/dev/null)" = canonical_sdlc_version=15 ] || return 0
  [ "${#WCARD_TROW[@]}" -gt 0 ] || return 0
  out="$( { printf '%s\n' "${CARD_EDGES:-}"; printf '\034\n'; printf '%s\n' "${WCARD_TROW[@]}"; } | awk -F'\t' '
    function trim(v) { sub(/^[ \t]+/, "", v); sub(/[ \t]+$/, "", v); return v }
    $0 == "\034" { rows = 1; next }
    !rows { if (NF >= 2 && $1 != "" && $2 != "") before[$2, $1] = 1; next }
    $0 != "" { n++; line[n] = $0; id[n] = $1 }
    END {
      for (i = 1; i <= n; i++) {
        m = split(line[i], f, "\t")
        dep = ""
        for (j = 1; j <= n; j++) if (j != i && ((id[i], id[j]) in before)) dep = dep (dep == "" ? "" : ", ") id[j]
        k = split(f[4], tok, ",")
        for (t = 1; t <= k; t++) {
          v = trim(tok[t])
          if (v ~ /^(approval|ext):/) dep = dep (dep == "" ? "" : ", ") v
        }
        if (dep == "") dep = "—"
        f[4] = dep
        out = f[1]
        for (j = 2; j <= m; j++) out = out "\t" f[j]
        print out
      }
    }')" || return 0
  [ -n "$out" ] || return 0
  WCARD_TROW=()
  while IFS= read -r line; do
    [ -n "$line" ] && WCARD_TROW[${#WCARD_TROW[@]}]="$line"
  done < <(printf '%s\n' "$out")
}

# The writer budget, or with none the row count.
_card_chain_ceil() {  # <plan>
  local ceil="$WCARD_WRITERS"
  case "$ceil" in ''|*[!0-9]*|0) _card_units_rows "${1:-}"; ceil="$(printf '%s' "$CARD_UROWS" | grep -c .)" ;; esac
  [ "${ceil:-0}" -gt 0 ] 2>/dev/null || ceil=1
  printf '%s' "$ceil"
}

# The chain, its minutes, the peak against the gate's room and any declared writer cap, and the batch widths; `_card_chain` has run.
_card_chain_block() {  # <plan>
  local plan="$1" w="$WCARD_WRITERS" chain peak mean="not computed" r p why
  printf '  Chain and width\n'
  if [ "${CARD_CHAIN_RC:-1}" -eq 0 ]; then
    if [ -n "$CARD_CHAIN" ]; then
      chain="${CARD_CHAIN//,/ → } · ${CARD_CHAIN_MIN} min"
    else
      chain="no open task"
    fi
    peak="${CARD_PEAK} · room for $(fill_gate_width 0 0 "$CARD_PEAK") now"
    case "$w" in ''|*[!0-9]*|0) ;; *) peak="${peak} · ${w} writers declared" ;; esac
    mean="$CARD_MEAN"
  else
    chain="not computed: ${CARD_CHAIN_ERR}"; peak="not computed"
  fi
  _card_labelled 4 "longest chain" "$chain" 15
  _card_labelled 4 "work in all" "$([ "${CARD_CHAIN_RC:-1}" -eq 0 ] && printf '%s min' "$CARD_TOTAL" || printf 'not computed')" 15
  _card_labelled 4 "peak width" "$peak" 15
  _card_labelled 4 "mean width" "$mean" 15
  while read -r r p why; do _card_labelled 4 "waits on a run" "$r on $p: $why" 15; done < <(_card_waits waits-run)
  while read -r r p why; do _card_labelled 4 "waits on a row" "$r on $p: $why" 15; done < <(_card_waits waits-row)
  _card_batch_widths "$plan" "$WCARD_WRITERS" || :
}

# ── Inherited deferrals. Close-out writes each open deferral under `## Deferrals` of
# `record/<wave slug>/continuation.md`:
#
#     deferred: <record>#<n> <S> <reach> "<title>" stated="<sentence|->" from=<wave name>
#
# The requirements file's `## Inherited deferrals` disposes of one, `<id>` being `<record>#<anchor>`, by:
#
#     adopted: <id> as REQ-<n>   ·   again: <id>   ·   closed: <id> <reason>
#
# A disposal naming an id not carried, or of no shape, is refused. The predecessor is the newest other continuation by
# mtime. `step1` and close-out's `card.sh inherited` read through one function.
_card_predecessor() {  # <docs root> <own wave slug> -> the newest other continuation, or nothing
  local f best=""
  for f in "$1"/record/*/continuation.md; do
    [ -f "$f" ] || continue
    [ "$f" != "$1/record/$2/continuation.md" ] || continue
    if [ -z "$best" ] || [ "$f" -nt "$best" ]; then best="$f"; fi
  done
  printf '%s' "$best"
}

_card_disposals() {  # <requirements file> -> `<adopted|again|closed>\t<id>\t<line>` per disposal
  [ -f "$1" ] && [ -r "$1" ] || return 0
  awk '
    { sub(/\r$/, ""); sub(/[ \t]+$/, "") }
    /^## / { s = ($0 == "## Inherited deferrals"); next }
    !s { next }
    /^adopted:[ \t]+[^ \t]+#[^ \t]+[ \t]+as[ \t]+REQ-[0-9]+$/ { split($0, f, /[ \t]+/); print "adopted\t" f[2] "\t" $0; next }
    /^again:[ \t]+[^ \t]+#[^ \t]+$/ { split($0, f, /[ \t]+/); print "again\t" f[2] "\t" $0; next }
    /^closed:[ \t]+[^ \t]+#[^ \t]+[ \t]+[^ \t]/ { split($0, f, /[ \t]+/); print "closed\t" f[2] "\t" $0; next }
    /^(adopted|again|closed):/ { print "shapeless\t-\t" $0 }' "$1"
}

# _card_inherited <requirements file> -> `<open|adopted|again|closed>\t<deferred line>` per predecessor line, then
# `unknown\t<disposal line>` per disposal naming none or of no shape, and `dropped\t<line>` per `debt:` line: the
# deleted debt list's, counted on the Step 1 card and never carried.
_card_inherit_from() {  # <requirements file> -> the continuation its run inherits from, or nothing
  local root slug
  root="$(_card_plan_root "$1")"
  [ -n "$root" ] || return 0
  slug="${1##*/}"; slug="${slug%.requirements.md}"
  _card_predecessor "$(docs_root "$root")" "$slug"
}

_card_inherited() {
  local cont
  [ -n "$(_card_plan_root "$1")" ] || return 0
  cont="$(_card_inherit_from "$1")"
  [ -n "$cont" ] || cont=/dev/null
  CARD_DISPOSALS="$(_card_disposals "$1")" awk '
    BEGIN {
      n = split(ENVIRON["CARD_DISPOSALS"], d, "\n")
      for (i = 1; i <= n; i++) {
        if (split(d[i], p, "\t") < 3 || (p[2] in kind)) continue
        kind[p[2]] = p[1]; said[p[2]] = p[3]; ord[++m] = p[2]
      }
    }
    { sub(/\r$/, "") }
    /^[ \t]*```/ { fence = !fence; next }
    fence { next }
    /^## / { s = ($0 ~ /^## Deferrals[ \t]*$/); next }
    s && /^deferred:[ \t]/ {
      split($0, f, /[ \t]+/); seen[f[2]] = 1
      print ((f[2] in kind) ? kind[f[2]] : "open") "\t" $0
    }
    s && /^debt:[ \t]/ { print "dropped\t" $0 }
    END { for (i = 1; i <= m; i++) if (!(ord[i] in seen)) print "unknown\t" said[ord[i]] }' "$cont"
}

_card_inherit_refuse() {  # <the line> [<why>]
  printf 'card.sh: step1 refused — %s\n  %s\n' "${2:-a disposal names a deferral the newest continuation does not carry}" "$1" >&2
  exit 2
}

# A deferral whose `from=` is not the predecessor's own run was carried once already; the person's reply to the ask
# this card opens carries it again.
_card_twice() {  # <requirements file> <the _card_inherited reading> -> exit 2 on the first such line unruled
  local cont prev k l f id
  case "$2" in *'deferred: '*) ;; *) return 0 ;; esac
  cont="$(_card_inherit_from "$1")"
  [ -n "$cont" ] || return 0
  prev="${cont%/continuation.md}"; prev="${prev##*/}"
  while IFS=$'\t' read -r k l; do
    case "$k:$l" in open:deferred:*|again:deferred:*) ;; *) continue ;; esac
    f="${l##* from=}"
    [ "$f" != "$l" ] && f="${f%% *}" && [ "$f" != "$prev" ] || continue
    id="${l#deferred: }"; id="${id%% *}"
    if [ "$k" = open ]; then
      _card_inherit_refuse "$l" "carried twice already (from=$f), and unruled: fix it as REQ-<n> (adopted: $id as REQ-<n>), close it (closed: $id <reason>), or carry it again on the person's reply to this card's ask (again: $id)"
    fi
    _card_again "$1" "$id" "$l" "$f"
  done <<< "$2"
}

_card_again() {  # <requirements file> <id> <deferred line> <from=> -> 0 carried, its ask closed; else exit 2
  local key ans="carry $2 again" sid="${CLAUDE_CODE_SESSION_ID:-}" root plan
  key="again:$(printf '%s' "$2" | LC_ALL=C tr -c 'A-Za-z0-9._-' ':')"
  root="$(_card_plan_root "$1")"; plan="$(_card_config_src "$1")"; case "$plan" in *.plan.md) ;; *) plan="" ;; esac
  if [ -n "$sid" ] && [ -n "$root" ] && bionic_need owed.sh owed_open && bionic_need said.sh said_answer; then
    if OWED_ROOT="$root" OWED_SID="$sid" said_answer "$key" "$plan" "$root"; then
      OWED_ROOT="$root" OWED_SID="$sid" owed_close "$key" "card.sh step1" "" "$SAID_REPLY" >/dev/null 2>&1; return 0
    fi
    OWED_ROOT="$root" OWED_SID="$sid" owed_open --answers "$ans" "$key" "carry again: $2" "$2 was carried twice already; carry it to this wave again?" >/dev/null 2>&1
  fi
  _card_inherit_refuse "$3" "carried twice already (from=$4): the ask $key is open, and the person's reply \"$ans\" carries it; or fix it as REQ-<n>, or close it"
}

# ── The Step 0 configuration card, from the frontmatter of the plan beside the requirements file
# (`<docs root>/plans/<its directory name>/<stem>.plan.md`), or of the artifact itself.
_card_config_src() {  # <artifact path as given> -> the file whose frontmatter the settings are read from
  local a="$1" root d cand
  case "$a" in *.plan.md) printf '%s' "$a"; return 0 ;; esac
  root="$(_card_plan_root "$a")"
  if [ -n "$root" ]; then
    d="$(dirname "$a")"; d="${d##*/}"
    cand="$(docs_root "$root")/plans/${d}/$(_card_stem "$a").plan.md"
    [ -f "$cand" ] && { printf '%s' "$cand"; return 0; }
  fi
  printf '%s' "$a"
}

# Two-space separators while it fits, else `_card_labelled`.
_card_cfg_row() {  # <indent> <label> <text> <label width>
  _bionic_cols_into "$3"
  if [ $(( $1 + $4 + BIONIC_COLS )) -le "$BIONIC_LINE_WIDTH" ]; then
    _card_rstrip "$(_card_spaces "$1")$(_card_pad "$2" "$4")$3"; printf '\n'
  else
    _card_labelled "$@"
  fi
}

_card_fm() {  # <key> -> the settings source's value, or `unknown`
  local v
  v="$(plan_frontmatter_get "$CARD_CFG" "$1")"
  printf '%s' "${v:-unknown}"
}

# `(from rigor)` while the field holds its level's default, `(set)` otherwise.
_card_review_field() {  # <label> <value as written, or empty> <the level's default, or empty>
  local v="$2"
  [ -n "$v" ] || v="$3"
  if [ -z "$v" ]; then _card_cfg_row 4 "$1" unknown 16
  elif [ "$v" = "$3" ]; then _card_cfg_row 4 "$1" "$v  (${4:-from rigor})" 16
  else _card_cfg_row 4 "$1" "$v  (set)" 16
  fi
}

_card_model_of() {  # <model_plan value> <role> -> the tier it names for the role, or nothing
  printf '%s\n' "$1" | tr ';' '\n' | sed -n "s/^[[:space:]]*$2=//p" | head -1 | sed 's/[[:space:]]*$//'
}

_card_config() {  # <artifact path as given> — the Step-0 card's settings, Seed to Models; sets CARD_CFG
  local root scale rig lvl v t rec docs mp r f m e
  CARD_CFG="$(_card_config_src "$1")"
  root="$(_card_plan_root "$CARD_CFG")"
  scale="$(plan_frontmatter_get "$CARD_CFG" scale)"
  rig="$(plan_frontmatter_get "$CARD_CFG" rigor)"
  lvl="$(rigor_level "$rig" 2>/dev/null)"
  if [ "$CARD_CFG" != "$1" ]; then
    v="$(plan_working_branch "$CARD_CFG")"; [ -z "$v" ] || WCARD_WB="$v"
    v="$(plan_integration_branch "$CARD_CFG")"; [ -z "$v" ] || WCARD_IB="$v"
    v="$(plan_frontmatter_get "$CARD_CFG" base-sha)"; [ -z "$v" ] || WCARD_BASE="$v"
  fi
  v="$(plan_frontmatter_get "$CARD_CFG" seed)"
  [ -z "$v" ] || { printf '\n  Seed\n'; _card_cfg_row 4 brief "$v" 14; }
  printf '\n  Run\n'
  _card_cfg_row 4 intent "$(_card_fm intent)" 16
  t="(scale default)"; [ -z "$(plan_frontmatter_get "$CARD_CFG" rigor-override)" ] || t="(overridden)"
  v="$(_card_rigor_line "$rig")"; v="${v#review rigor: }"
  [ -n "$lvl" ] || t=""
  _card_cfg_row 4 rigor "${v}${t:+  $t}" 16
  v="$(_card_regression_line "$scale" "$CARD_CFG" 2>/dev/null)" || v="unknown"
  _card_cfg_row 4 regression "${v#regression }" 16
  _card_review_field review-cadence "$(plan_frontmatter_get "$CARD_CFG" review-cadence)" \
    "$([ -n "$lvl" ] && printf '%s' "$REVIEW_CADENCE_DEFAULT")"
  _card_review_field fix-policy "$(plan_frontmatter_get "$CARD_CFG" fix-policy)" \
    "$([ -n "$lvl" ] && printf '%s' "$FIX_POLICY_DEFAULT")"
  _card_review_field fix-cap "$(plan_frontmatter_get "$CARD_CFG" fix-cap)" "$(fix_cap_default "$lvl" 2>/dev/null)"
  v="$(plan_frontmatter_get "$CARD_CFG" fix-cap-raiser)"; [ "$v" = person ] || v=orchestrator
  _card_review_field fix-cap-raiser "$v" orchestrator "default"
  rec="$(plan_frontmatter_get "$CARD_CFG" scale-recommendation)"
  _card_cfg_row 4 scale "${scale:-unknown} — ${rec:-(no recommendation recorded)}" 16
  _card_cfg_row 4 name "$(_card_stem "$CARD_CFG")" 16
  printf '\n'
  _card_branches
  printf '\n  Paths\n'
  if [ -n "$root" ]; then
    _card_cfg_row 4 project "$root" 14
    docs="$(docs_root "$root")"
    _card_cfg_row 4 docs "${docs#"$root"/}" 14
    _card_cfg_row 4 tmp ".bionic/tmp  (default)" 14
    v="$(plan_frontmatter_get "$CARD_CFG" archive-root)"
    if [ -z "$v" ]; then
      t="(default)"; [ -z "$(config_value "$root" archive-root "")" ] || t="(from config.yaml)"
      v="$(archive_root "$root")  $t"
    fi
    _card_cfg_row 4 archive "$v" 14
  else
    for v in project docs tmp archive; do _card_cfg_row 4 "$v" unknown 14; done
  fi
  printf '\n  Shape\n'
  _card_cfg_row 4 surface "$(_card_fm surface_type)" 14
  case "$(plan_frontmatter_get "$CARD_CFG" multi_agent)" in
    true) v="multi-agent, tiered dispatch" ;; false) v="single-thread" ;; *) v=unknown ;;
  esac
  _card_cfg_row 4 agents "$v" 14
  _card_cfg_row 4 deploy "$(_card_fm deploy_target)" 14
  _card_cfg_row 4 worktree "$(_card_fm use_worktree)" 14
  _card_cfg_row 4 cleanup "$(_card_fm cleanup_on_finish)" 14
  printf '\n  Gates\n'
  _card_cfg_row 4 walk "$(_card_fm walk)" 14
  v="$(plan_frontmatter_get "$CARD_CFG" design-interview)"
  case "$v" in
    false*) v="${v#false}"; v="${v# }"; v="waived (${v:-the user})" ;;
    *) v=required ;;
  esac
  _card_cfg_row 4 interview "$v" 14
  v="answered from the run's workspace"
  [ -z "$root" ] || [ "$(config_value "$root" permission-answers "")" != false ] || v=off
  _card_cfg_row 4 permissions "$v" 14
  if bionic_need owed.sh owed_unheard && v="$(owed_unheard)"; then v="${v#notify: }"; elif [ -n "${OWED_UNHEARD:-}" ]; then v=declared; else v=none; fi
  _card_cfg_row 4 notify "$v" 14
  # A role model_plan does not name shows its role file's model.
  printf '\n  Models\n'
  mp="$(plan_frontmatter_get "$CARD_CFG" model_plan)"
  v="$(_card_model_of "$mp" orchestrator)"
  _card_cfg_row 4 orchestrator "${v:-not declared}" 20
  for f in "${CARD_SELF_DIR}/../agents/"*.md; do
    [ -f "$f" ] || continue
    r="${f##*/}"; r="${r%.md}"
    v="$(_card_model_of "$mp" "$r")"
    if [ -z "$v" ]; then
      m="$(awk '/^model:/ { print $2; exit }' "$f")"; e="$(awk '/^effort:/ { print $2; exit }' "$f")"
      v="${m:-unknown}${e:+-$e}  (role file)"
    fi
    _card_cfg_row 4 "$r" "$v" 20
  done
}

# ── The inherited line: counts of the carried, adopted, again and closed lines, and where they are listed.
_card_inherited_line() {  # <the _card_inherited reading> <artifact path as given>
  local root cont counts dropped
  root="$(_card_plan_root "$2")"
  cont="$(_card_inherit_from "$2")"
  { IFS= read -r counts; IFS= read -r dropped; } < <(printf '%s\n' "$1" | awk -F'\t' '$1 == "dropped" { d++; next }
    $1 != "" { n++ } $1 == "adopted" { a++ } $1 == "again" { c++ } $1 == "closed" { k++ }
    END { printf "%d inherited · %d adopted · %d carried · %d closed\n%d\n", n, a, c, k, d }')
  if [ -n "$cont" ]; then
    _card_labelled 2 Inherited "${counts} · listed in ${cont#"$root"/}#Deferrals" 11
  else
    _card_labelled 2 Inherited "${counts} · no closed run above this one" 11
  fi
  [ "${dropped:-0}" = 0 ] || _card_labelled 2 Dropped "${dropped} debt: line$([ "$dropped" = 1 ] || echo s) of an older release dropped: the debt list is gone" 11
}

_card_step0() {  # <artifact path as given>
  printf 'Step 0 · Plan Configuration\n\n  Purpose\n'
  _card_fold_at 4 "$WCARD_GOAL"
  _card_config "$1"
  printf '\n'; _card_q 0
}

_card_step1() {  # <citation path> <artifact path as given>
  local inh l
  inh="$(_card_inherited "$2")"
  l="$(printf '%s\n' "$inh" | sed -n "s/^unknown${CARD_TAB}//p" | head -1)"
  case "$l" in
    '') ;;
    *) _card_inherit_refuse "$l" ;;
  esac
  _card_twice "$2" "$inh"
  printf 'Step 1 · Requirements\n\n  Purpose\n'
  _card_fold_at 4 "$WCARD_GOAL"
  printf '\n'
  CARD_ROWS=( ${WCARD_RROW[@]+"${WCARD_RROW[@]}"} )
  _card_render_batch requirement
  printf '\n  Not Doing\n'
  local b
  for b in ${WCARD_ND[@]+"${WCARD_ND[@]}"}; do _card_fold_at 4 "$(_card_title item "$b")"; done
  printf '\n'
  _card_inherited_line "$inh" "$2"
  printf '\n  Artifacts\n    requirements  %s\n\n' "$1"
  _card_q 1
  printf 'explain <requirement> · explain not-doing · set <flag>=<value>\n'
}

# `explain <requirement>` (id or bare number) or `explain not-doing`.
_card_step1_view() {  # <artifact path as given> <args...>
  shift
  local key row id title
  if [ "${1:-}" != explain ] || [ "$#" -ne 2 ]; then
    _card_view_refuse "unknown sub-view '${*:-}'" "step1 <requirements> · step1 <requirements> explain <REQ-id> · step1 <requirements> explain not-doing"
  fi
  key="$2"
  if [ "$key" = not-doing ]; then
    printf '  Not Doing\n'
    for row in ${WCARD_ND[@]+"${WCARD_ND[@]}"}; do _card_entry "$row"; done
    return 0
  fi
  case "$key" in REQ-*) ;; *[0-9]) key="REQ-${key}" ;; esac
  for row in ${WCARD_RROW[@]+"${WCARD_RROW[@]}"}; do
    _card_split "$row"
    [ "${CARD_CELLS[0]}" = "$key" ] || continue
    printf '  %s · %s\n' "$key" "${CARD_CELLS[1]}"
    for row in ${WCARD_RDET[@]+"${WCARD_RDET[@]}"}; do
      _card_split "$row"
      [ "${CARD_CELLS[0]}" = "$key" ] || continue
      _card_labelled 4 provenance "${CARD_CELLS[1]:-}" 12
      local crit rest="${CARD_CELLS[2]:-}"
      while [ -n "$rest" ]; do
        case "$rest" in
          *$'\037'*) crit="${rest%%$'\037'*}"; rest="${rest#*$'\037'}" ;;
          *) crit="$rest"; rest="" ;;
        esac
        _card_entry "$crit"
      done
    done
    return 0
  done
  id=""
  for row in ${WCARD_RROW[@]+"${WCARD_RROW[@]}"}; do _card_split "$row"; id="${id}${id:+ }${CARD_CELLS[0]}"; done
  _card_view_refuse "no requirement '$2' in the file" "step1 <requirements> explain <REQ-id> (REQ-id: ${id}) · step1 <requirements> explain not-doing"
}

# The paragraph card, for a design with no decision and no test row: it offers no sub-view.
_card_step2_paragraph() { [ "${#WCARD_DROW[@]}" -eq 0 ] && [ "${#WCARD_EROW[@]}" -eq 0 ]; }

_card_step2_task() {  # <citation path>
  local d="$WCARD_DESIGN"
  [ -n "$d" ] || d="$WCARD_GOAL"
  printf 'Step 2 · Design\n\n'
  _card_branches
  printf '\n  Design\n'
  _card_fold_at 4 "$d"
  printf '\n  Artifacts\n    plan  %s\n' "$1"
  printf '\n'; _card_q 2
}

# The docs root as a reader opens it: project-relative when under the project.
_card_docs_prefix() {
  local root d
  root="$(project_root "$PWD" 2>/dev/null)"
  d="$(docs_root "$root" 2>/dev/null)"
  case "$d" in
    "$root"/*) printf '%s' "${d#"$root"/}" ;;
    *)         printf '%s' "${d:-.bionic/docs}" ;;
  esac
}

# Only `specs/`, `adrs/` and `record/` values get the root in front; others print as written.
_card_full_path() {  # <value> <docs prefix>
  case "$1" in
    specs/*|adrs/*|record/*) printf '%s/%s' "$2" "$1" ;;
    *)                       printf '%s' "$1" ;;
  esac
}

_card_artifact_lines() {  # <label> <value> <docs prefix>
  local label="$1" v="$2" p
  [ -n "$v" ] || return 0
  while IFS= read -r p; do
    p="${p#"${p%%[![:space:]]*}"}"; p="${p%"${p##*[![:space:]]}"}"
    [ -n "$p" ] || continue
    _card_path_line "$label" "$(_card_full_path "$p" "$3")"
  done < <(printf '%s\n' "${v// · /$'\n'}")
}

# A path too long breaks after its last `/` that fits, continuing under its first column.
_card_path_line() {  # <label> <path>
  local label="$1" rest="$2" ind avail head cut first=1
  ind=$(( 4 + ${#label} + 2 ))
  avail=$(( BIONIC_LINE_WIDTH - ind ))
  [ "$avail" -ge 8 ] || avail=8
  while :; do
    if [ "${#rest}" -le "$avail" ]; then
      head="$rest"; rest=""
    else
      head="${rest:0:$avail}"
      case "$head" in
        */*) cut="${head%/*}/" ;;
        *)   cut="$head" ;;
      esac
      head="$cut"; rest="${rest:${#cut}}"
    fi
    if [ "$first" -eq 1 ]; then
      printf '    %s  %s\n' "$label" "$head"; first=0
    else
      printf '%s%s\n' "$(_card_spaces "$ind")" "$head"
    fi
    [ -n "$rest" ] || break
  done
}

_card_step2() {  # <artifact path>
  if [ "$CARD_SCALE" = "task" ] && _card_step2_paragraph; then _card_step2_task "$1"; return 0; fi
  local e dp
  printf 'Step 2 · Design\n\n  Goal\n'
  _card_fold_at 4 "$WCARD_GOAL"
  printf '\n'
  if [ -n "$WCARD_APPROACH" ]; then
    printf '  Approach\n'
    _card_fold_at 4 "$WCARD_APPROACH"
    printf '\n'
  fi
  if [ "${#WCARD_WORTH[@]}" -gt 0 ]; then
    printf '  Risks\n'
    for e in "${WCARD_WORTH[@]}"; do _card_entry "$e"; done
    printf '\n'
  fi
  _card_branches
  printf '\n'
  CARD_ROWS=()
  local r
  for r in ${WCARD_DROW[@]+"${WCARD_DROW[@]}"}; do
    _card_split "$r"
    CARD_ROWS[${#CARD_ROWS[@]}]="${CARD_CELLS[0]}${CARD_TAB}${CARD_CELLS[1]:-}${CARD_TAB}${CARD_CELLS[2]:-}${CARD_TAB}$(_card_adr_for "${CARD_CELLS[0]}")${CARD_TAB}${CARD_CELLS[3]:-}"
  done
  _card_render_batch decision
  printf '\n'
  CARD_ROWS=( ${WCARD_EROW[@]+"${WCARD_EROW[@]}"} )
  _card_render_batch test-design
  dp="$(_card_docs_prefix)"
  printf '\n  Artifacts\n    spec  %s\n' "$1"
  _card_artifact_lines design "$WCARD_DPTR" "$dp"
  _card_artifact_lines adr "$WCARD_ADRS" "$dp"
  _card_artifact_lines ledger "$WCARD_LEDGER" "$dp"
  _card_artifact_lines reqs "$WCARD_REQS" "$dp"
  printf '\n'; _card_q 2
  printf 'show tests <req> · explain <decision> · show ownership\n'
}

# One entry: its first line at the indent, continuations two columns in, drawn whole.
_card_entry() {  # <text>
  local line first=1
  while IFS= read -r line; do
    if [ "$first" -eq 1 ]; then
      _card_rstrip "    ${line}"; first=0
    else
      _card_rstrip "      ${line}"
    fi
    printf '\n'
  done < <(bionic_wrap "${1:-}" $(( BIONIC_LINE_WIDTH - 6 )))
}

# ── The Step-2 sub-views, over the whole card's parse.
_card_step2_ownership() {
  CARD_ROWS=( ${WCARD_OROW[@]+"${WCARD_OROW[@]}"} )
  case "${CARD_ROWS[0]:-}" in
    *"$CARD_TAB"*"$CARD_TAB"*"$CARD_TAB"*"$CARD_TAB"*) _card_render_batch ownership-reuses ;;
    *) _card_render_batch ownership ;;
  esac
}

_card_labelled() {  # <indent> <label> <text> [<label width, 12 by default>]
  local ind="$1" label="$2" text="$3" line first=1 lw="${4:-12}"
  while IFS= read -r line; do
    if [ "$first" -eq 1 ]; then
      _card_rstrip "$(_card_spaces "$ind")$(_card_pad "$label" "$lw")${line}"; first=0
    else
      _card_rstrip "$(_card_spaces $(( ind + lw )))${line}"
    fi
    printf '\n'
  done < <(bionic_wrap "$text" $(( BIONIC_LINE_WIDTH - ind - lw )))
}

_card_step2_tests() {  # <REQ id>
  local row crit typ ev fails
  printf '  Test design · %s\n' "$1"
  for row in ${WCARD_CROW[@]+"${WCARD_CROW[@]}"}; do
    _card_split "$row"
    [ "${CARD_CELLS[0]:-}" = "$1" ] || continue
    crit="${CARD_CELLS[1]:-}"; typ="${CARD_CELLS[2]:-}"; ev="${CARD_CELLS[3]:-}"; fails="${CARD_CELLS[4]:-}"
    _card_fold_at 4 "$crit"
    _card_labelled 6 type "$typ"
    _card_labelled 6 test "$ev"
    _card_labelled 6 "fails when" "$fails"
  done
}

# Exit 2, not 64: the artifact was fine, the request was not.
_card_view_refuse() {  # <what was wrong> <valid forms>
  printf 'card.sh: %s — valid forms: %s\n' "$1" "$2" >&2
  exit 2
}

_card_step2_refuse() {  # <what was wrong>
  local ids="" row r
  for row in ${WCARD_EROW[@]+"${WCARD_EROW[@]}"}; do
    r="${row%%"$CARD_TAB"*}"
    case "$r" in total|'') continue ;; esac
    ids="${ids}${ids:+ }${r}"
  done
  _card_view_refuse "$1" "step2 <spec> · step2 <spec> ownership · step2 <spec> tests <REQ-id>${ids:+ (REQ-id: ${ids})} · step2 <spec> explain <D-id>"
}

# A paragraph card refuses every view.
_card_step2_view() {  # <artifact path as given> <args...>
  shift
  local view="${1:-}" known=0 row r
  if [ "$CARD_SCALE" = "task" ] && _card_step2_paragraph; then _card_step2_refuse "a paragraph design has no sub-views"; fi
  case "$view" in
    ownership)
      [ "$#" -eq 1 ] || _card_step2_refuse "ownership takes no argument"
      _card_step2_ownership ;;
    tests)
      [ "$#" -eq 2 ] || _card_step2_refuse "tests takes one requirement id"
      for row in ${WCARD_EROW[@]+"${WCARD_EROW[@]}"}; do
        r="${row%%"$CARD_TAB"*}"
        [ "$r" = "$2" ] && [ "$r" != "total" ] && known=1
      done
      [ "$known" -eq 1 ] || _card_step2_refuse "no requirement '$2' in the Test design"
      _card_step2_tests "$2" ;;
    explain)
      [ "$#" -eq 2 ] || _card_step2_refuse "explain takes one decision id"
      _card_step2_explain "$2" ;;
    *) _card_step2_refuse "unknown sub-view '${view}'" ;;
  esac
}

_card_step2_explain() {  # <D-id or number>
  local key="$1" row
  case "$key" in D*) ;; *) key="D${key}" ;; esac
  for row in ${WCARD_DROW[@]+"${WCARD_DROW[@]}"}; do
    _card_split "$row"
    [ "${CARD_CELLS[0]}" = "$key" ] || continue
    printf '  %s · %s\n' "$key" "${CARD_CELLS[1]}"
    local serves="${CARD_CELLS[2]:-}"
    for row in ${WCARD_DDET[@]+"${WCARD_DDET[@]}"}; do
      _card_split "$row"
      [ "${CARD_CELLS[0]}" = "$key" ] || continue
      [ -z "${CARD_CELLS[1]:-}" ] || _card_fold_at 4 "${CARD_CELLS[1]}"
    done
    _card_labelled 4 serves "$serves" 12
    _card_labelled 4 adr "$(_card_adr_for "$key")" 12
    return 0
  done
  _card_step2_refuse "no decision '$1' in the Decisions"
}

# `$1` is the citation printed; `$2` the path as given, which the plan readers resolve.
_card_step3() {  # <citation path> <artifact path as given>
  local fcast cap
  if ! fcast="$(units_fix_forecast "$2")"; then
    printf 'card.sh: step3 refused — the plan states no fix-forecast: a whole number, the fix rows it expects, in its header (fix-forecast: 3)\n' >&2
    exit 2
  fi
  cap="$(units_fix_cap "$2")" || cap="not declared"
  # The chain, read by the refusal before this, gives its edges to the depends column.
  _card_edge_depends "$2"
  printf 'Step 3 · Plan\n\n'
  _card_branches 2 "$2"
  printf '\n'
  _card_task_rows "$2"
  _card_render_batch task
  printf '\n'
  _card_chain_block "$2"
  _card_size "$2"
  printf '\n  Verification\n    %s matrix rows · regression %s · walk %s\n    %s\n    fix rows: forecast %s · cap %s\n' \
    "$WCARD_MROWS" "$(_card_floor "$2")" "${WCARD_WALK:-not declared}" "$(_card_rigor_line "$WCARD_RIGOR")" "$fcast" "$cap"
  _card_whole_runs "$2"
  printf '\n  Artifacts\n    plan  %s\n' "$1"
  _card_artifact_lines spec "$WCARD_SPEC" "$(_card_docs_prefix)"
  printf '\n'; _card_q 3
  printf 'show task <n> · explain <decision>\n'
}

_card_num() {  # <n> -> CARD_NUM: n with a comma before each group of three digits
  local n="$1" o=""
  while [ "${#n}" -gt 3 ]; do o=",${n: -3}$o"; n="${n%???}"; done
  CARD_NUM="$n$o"
}
_card_rule() {  # <allowance> -> ` · <the rule>`
  case "$1" in
    '') ;;
    -) printf ' · no rule: none lands' ;;
    0) printf ' · no overrun lands' ;;
    *) _card_num "$1"; printf ' · over by up to %s lands, listed' "$CARD_NUM" ;;
  esac
}
_card_budget() {  # <plan> <budget> -> `<amount> <allowance>`
  [ -n "$CARD_BUDGETS" ] || CARD_BUDGETS="$(plan_budgets "$1")"
  printf '%s\n' "$CARD_BUDGETS" | awk -v b="$2" '$1 == b { print $2, $3; exit }'
}
_card_rules_or_refuse() {  # <plan path> — exits 64 naming each budget stated with no rule
  local b n a st bad=""
  CARD_BUDGETS="$(plan_budgets "$1")"
  [ "$(printf '%s\n' "$CARD_BUDGETS" | awk 'NF == 4' | wc -l | tr -d ' ')" = "$(set -- $PLAN_BUDGETS; echo $#)" ] \
    || { printf 'card.sh: step3 refused — %s\n' "$(bionic_unread "the budgets of $1")" >&2; exit 1; }
  while read -r b n a st; do
    case "$a" in
      '?') printf 'REFUSED — overrun-%s: reads %s; it takes a whole number, how far over the %s budget may land and be listed (0: none)\n' \
        "$b" "$(plan_frontmatter_get "$1" "overrun-$b")" "$b" >&2; bad=1 ;;
      -) [ "$st" = yes ] || continue
        printf 'REFUSED — the plan states the %s budget and no rule for going over it: add the header line overrun-%s: <n>, how far over it may land and be listed (0: none)\n' \
          "$b" "$b" >&2; bad=1 ;;
    esac
  done <<< "$CARD_BUDGETS"
  [ -z "$bad" ] || exit 64
}
# One line a kind with its rule.
_card_size() {  # <plan>
  local p="$1" room cells row k v a b
  cells="$(for row in ${WCARD_TROW[@]+"${WCARD_TROW[@]}"}; do _card_split "$row"; printf '%s\n' "${CARD_CELLS[6]:-}"; done)"
  set -- $(_card_budget "$p" code)
  _card_num "${1:-0}"; room=" · room $CARD_NUM"
  printf '\n  Size\n'
  for k in rows- tests- tools-; do
    b="${k%-}"; [ "$b" != rows ] || b=code; a="$(_card_budget "$p" "$b")"
    set -- $(printf '%s\n' "$cells" | plan_size_sum "${k#rows-}") ${a#* }
    v=$(($1 - $2)); _card_num "${v#-}"; case "$v" in 0) ;; -*) v="-$CARD_NUM" ;; *) v="+$CARD_NUM" ;; esac
    _card_num "$1"; a="$CARD_NUM"; _card_num "$2"
    printf '    %s +%s -%s · net %s%s · %s of %s rows state a size%s\n' "${k%-}" "$a" "$CARD_NUM" "$v" "$room" "$3" "$4" "$(_card_rule "$5")"; room=""
  done
  set -- $(_card_budget "$p" comment)
  printf '    comment · net 0%s\n' "$(_card_rule "$2")"
  _card_growth "$p"
  printf '    growth · tests net %s · program net %s%s\n' "$CARD_GROWTH_TESTS" "$CARD_GROWTH_CODE" "${CARD_GROWTH_WHY:+ · tests grow faster: $CARD_GROWTH_WHY}"
}
# The tests may grow faster than the program only for a reason the plan's header states (`tests-growth-reason:`).
_card_growth() {  # <plan> -> CARD_GROWTH_TESTS and CARD_GROWTH_CODE, each net signed; CARD_GROWTH_FASTER 1 when the
  # tests' net is above 0 and above the program's, and CARD_GROWTH_WHY the header's reason then
  local plan="$1" row cells t c
  cells="$(for row in ${WCARD_TROW[@]+"${WCARD_TROW[@]}"}; do _card_split "$row"; printf '%s\n' "${CARD_CELLS[6]:-}"; done)"
  set -- $(printf '%s\n' "$cells" | plan_size_sum ""); c=$(($1 - $2))
  set -- $(printf '%s\n' "$cells" | plan_size_sum tests-); t=$(($1 - $2))
  CARD_GROWTH_FASTER=""; CARD_GROWTH_WHY=""
  [ "$t" -gt 0 ] && [ "$t" -gt "$c" ] && CARD_GROWTH_FASTER=1
  [ -z "$CARD_GROWTH_FASTER" ] || CARD_GROWTH_WHY="$(plan_frontmatter_get "$plan" tests-growth-reason)"
  _card_signed "$t"; CARD_GROWTH_TESTS="$CARD_NUM"; _card_signed "$c"; CARD_GROWTH_CODE="$CARD_NUM"
}
_card_signed() {  # <n> -> CARD_NUM: n with its groups of three, + before a gain
  _card_num "${1#-}"
  case "$1" in 0) ;; -*) CARD_NUM="-$CARD_NUM" ;; *) CARD_NUM="+$CARD_NUM" ;; esac
}
_card_growth_or_refuse() {  # <plan> — exits 64 when the tests grow faster than the program with no reason stated
  _card_growth "$1"
  [ -n "$CARD_GROWTH_FASTER" ] && [ -z "$CARD_GROWTH_WHY" ] || return 0
  printf 'REFUSED — the tests grow faster than the program (net %s against %s): add the header line tests-growth-reason: <why>, the reason they must\n' \
    "$CARD_GROWTH_TESTS" "$CARD_GROWTH_CODE" >&2
  exit 64
}
# tests/lib/release-check.sh holds tests and tools at the release's count plus these nets above 0.
_card_size_net() {  # <plan> -> `<tests net> <tools net>`
  budget_text "$1" || case $? in 2) printf 'card.sh: size-net refused — %s Fix: %s\n' "$(budget_unkept "$1" "no size is read" "nothing was printed")" "$BUDGET_WAY_BACK" >&2; exit 2 ;; *)
    echo "0 0"; return 0 ;; esac
  plan_budgets "$1" "$BUDGET_TEXT" | awk '$1 == "tests" { t = $2 } $1 == "tools" { w = $2 } END { print t + 0, w + 0 }'
}

_card_task_rows() {  # <plan> — sets CARD_ROWS[] from WCARD_TROW[]
  local row serves
  CARD_ROWS=()
  for row in ${WCARD_TROW[@]+"${WCARD_TROW[@]}"}; do
    _card_split "$row"
    serves="${CARD_CELLS[5]:-}"; [ -n "$serves" ] || serves="—"
    CARD_ROWS[${#CARD_ROWS[@]}]="${CARD_CELLS[0]}${CARD_TAB}$(_card_title cell "${CARD_CELLS[1]:-}")${CARD_TAB}${serves}${CARD_TAB}${CARD_CELLS[2]:-}${CARD_TAB}$(_card_range "${CARD_CELLS[3]:-}")${CARD_TAB}$(_card_task_role "${CARD_CELLS[2]:-}" "${CARD_CELLS[6]:-}" "$1")${CARD_TAB}$(_card_cell_sentence "${CARD_CELLS[6]:-}")"
  done
}

# The role is `units_kind_role`'s; no role is guessed.
_card_task_role() {  # <kind> <Tasks cell> <plan> -> the role, or —, on stdout
  local r
  r="$(units_kind_role "${1:-}" "${2:-}" "${3:-}")"
  printf '%s' "${r:-—}"
}

# Three or more consecutive ids fold to `first–last`; two stay two, gaps stay as written.
_card_range() {  # <depends cell> -> the cell, runs of three or more folded
  local cell="$1" re='^([A-Za-z]+)([0-9]+)$' rest tok i=0 j k n m out="" part
  local -a t=()
  rest="${cell//,/ }"
  for tok in $rest; do t[${#t[@]}]="$tok"; done
  n="${#t[@]}"
  [ "$n" -gt 0 ] || { printf '—'; return 0; }
  while [ "$i" -lt "$n" ]; do
    j="$i"
    if [[ "${t[$i]}" =~ $re ]]; then
      local pre="${BASH_REMATCH[1]}" num="${BASH_REMATCH[2]}"
      while [ "$(( j + 1 ))" -lt "$n" ] && [[ "${t[$(( j + 1 ))]}" =~ $re ]] \
            && [ "${BASH_REMATCH[1]}" = "$pre" ] && [ "$(( 10#${BASH_REMATCH[2]} ))" -eq "$(( 10#$num + 1 ))" ]; do
        j=$(( j + 1 )); num="${BASH_REMATCH[2]}"
      done
    fi
    if [ "$(( j - i + 1 ))" -ge 3 ]; then
      part="${t[$i]}–${t[$j]}"
    else
      part=""; k="$i"
      while [ "$k" -le "$j" ]; do part="${part}${part:+, }${t[$k]}"; k=$(( k + 1 )); done
    fi
    out="${out}${out:+, }${part}"
    i=$(( j + 1 ))
  done
  printf '%s' "$out"
}

_card_step3_view() {  # <artifact path as given> <args...>
  shift
  local key row
  if [ "${1:-}" != task ] || [ "$#" -ne 2 ]; then
    _card_view_refuse "unknown sub-view '${*:-}'" "step3 <plan> · step3 <plan> task <n>"
  fi
  key="$2"
  case "$key" in T*) ;; *) key="T${key}" ;; esac
  for row in ${WCARD_TROW[@]+"${WCARD_TROW[@]}"}; do
    _card_split "$row"
    [ "${CARD_CELLS[0]}" = "$key" ] || continue
    printf '  Task %s\n' "$key"
    _card_fold_at 4 "${CARD_CELLS[1]:-}"
    return 0
  done
  row=""
  for key in ${WCARD_TROW[@]+"${WCARD_TROW[@]}"}; do row="${row}${row:+ }${key%%"$CARD_TAB"*}"; done
  _card_view_refuse "no task '$2' in the plan" "step3 <plan> task <n> (task: ${row})"
}

# ── The review rigor: `review rigor: <level> (<one|two> independent mind[s])`, or what the word is not.
_card_rigor_line() {  # <rigor word, as the plan carries it> -> the Verification block's rigor phrase
  [ -n "${1:-}" ] || { printf 'review rigor: not declared'; return 0; }
  rigor_print "$1" 2>/dev/null || printf "review rigor: '%s' is no level (%s)" "$1" "$(write_gate_or "$WRITE_GATE_RIGORS")"
}

# A blank second line reads as the section's end, so it is not drawn.
_card_line2_blank() {  # reads _card_b[] and CARD_FMT_2 -> 0 when the row's second line would be blank
  local c lit
  for c in ${_card_b[@]+"${_card_b[@]}"}; do [ -z "$c" ] || return 1; done
  _card_parse "$CARD_FMT_2"
  lit="${CARD_LIT[*]-}${CARD_TAIL}"
  [ -z "${lit//[[:space:]]/}" ]
}

# ── One batch: every row is read before any renders, since the widths need the last row.
_card_render_batch() {  # <kind> — renders CARD_ROWS[], already set
  _card_spec "$1" || return 1
  _card_compute_batch_widths
  _card_header
  local _row _i
  for _row in ${CARD_ROWS[@]+"${CARD_ROWS[@]}"}; do
    _card_split "$_row"
    _card_a=()
    _i=0
    while [ "$_i" -lt "$CARD_NF_1" ]; do _card_a[$_i]="${CARD_CELLS[$_i]:-}"; _i=$(( _i + 1 )); done
    _card_emit "$CARD_FMT_1" "$CARD_FOLD_1" "1" "${_card_a[@]}"
    if [ "$CARD_LINES" -gt 1 ]; then
      _card_b=()
      _i=0
      while [ "$_i" -lt "$CARD_NF_2" ]; do
        _card_b[$_i]="${CARD_CELLS[$(( CARD_NF_1 + _i ))]:-}"; _i=$(( _i + 1 ))
      done
      _card_line2_blank || _card_emit "$CARD_FMT_2" "$CARD_FOLD_2" "2" "${_card_b[@]}"
    fi
  done
  return 0
}

# ── What the person owes: a whole card for the session's own run (the bound plan, or its stem) opens
# `approve:step<n>` on the person's ledger with the card's question, closing the earlier steps' items; the card's
# question line is the prompt that ask records, and nothing else the ledger holds changes what the card prints.
CARD_Q_STEP0='Do you approve this configuration?'
CARD_Q_STEP1='Do you approve these requirements?'
CARD_Q_STEP2='Do you approve this design?'
CARD_Q_STEP3='Do you approve this plan?'
# What a step card's ask accepts. The card prints the prompt its ask records (CARD_PROMPT), so the answer it states
# is the one the record holds, named when another open ask holds it too.
CARD_ANSWERS=approved
CARD_PROMPT=""
_card_q() {  # <step 0-3> -> the card's question line: its ask's recorded prompt, else the question and its answers
  local q r=""
  [ -z "$CARD_PROMPT" ] || { printf '%s\n' "$CARD_PROMPT"; return 0; }
  case "$1" in 0) q="$CARD_Q_STEP0" ;; 1) q="$CARD_Q_STEP1" ;; 2) q="$CARD_Q_STEP2" ;; *) q="$CARD_Q_STEP3" ;; esac
  ! bionic_need owed.sh owed_reply_line || r="$(owed_reply_line "$CARD_ANSWERS")"
  printf '%s%s\n' "$q" "${r:+ $r}"
}

_card_phys() {  # <path> -> its absolute physical path; rc 1 when its directory does not resolve
  local d
  case "$1" in */*) d="${1%/*}" ;; *) d=. ;; esac
  d="$(cd "${d:-/}" 2>/dev/null && pwd -P)" || return 1
  printf '%s/%s' "$d" "${1##*/}"
}
_card_stem() {  # <path> -> the name without `.<kind>.md`: x.plan.md -> x
  local b="${1##*/}"
  b="${b%.md}"
  printf '%s' "${b%.*}"
}

# Settled when the reader holds this step's or a later approval, or a later step; a render in a dispatched writer's
# linked tree (its `bionic-agent` marker) owes nothing; the environment's agent name is not asked, since a suite
# run inherits it.
_card_writer() {  # -> 0 when the working tree is a linked tree marked with a dispatched writer's name
  local gitdir
  gitdir="$(git_linked_dir "$PWD")" && [ -s "$gitdir/bionic-agent" ]
}
_card_settled() {  # <step> <plan> -> 0 when the step's approval is recorded, its document unchanged, or the renderer is a writer
  local facts
  _card_writer && return 0
  _proof_reader_load || return 1
  [ "$1" = 3 ] || ! plan_step_changed "$2" "$1" || return 1
  proof_facts_at "$2" || return 2
  facts="$_PROOF_FACTS_TEXT"
  ( _PROOF_READ_FILE="$_PROOF_FACTS_FILE"; reader_facts() { if [ -n "$_PROOF_READ_FILE" ]; then cat "$_PROOF_READ_FILE"; else printf '%s' "$facts"; fi; }
    m="$1"
    while [ "$m" -le 3 ] 2>/dev/null; do reader_q_approved "$2" "step$m" && exit 0; m=$((m + 1)); done
    s="$(reader_q_step "$2" | sed -n 's/^n=//p')"; s="${s%[ab]}"
    case "$s" in ''|*[!0-9]*) exit 1 ;; esac
    [ "$1" -lt "$s" ] )
}

_card_owe() {  # <step 0-3> <artifact path as given> -> always 0, prints nothing; CARD_OWED=yes once it opened the ask
  local n="$1" sid="${CLAUDE_CODE_SESSION_ID:-}" art root plan m q t
  [ -n "$sid" ] && [ -n "${2:-}" ] || return 0
  [ -r "${CARD_SELF_DIR}/lib/owed.sh" ] || return 0
  declare -F session_plan >/dev/null 2>&1 && declare -F project_root >/dev/null 2>&1 || return 0
  art="$(_card_phys "$2")" || return 0
  root="$(project_root "${art%/*}" 2>/dev/null)"
  [ -n "$root" ] || return 0
  plan="$(session_plan "$root" "$sid" 2>/dev/null)" || return 0
  plan="$(_card_phys "$plan")" || return 0
  if [ "$art" != "$plan" ]; then
    case "$n" in 1|2) [ "$(_card_stem "$art")" = "$(_card_stem "$plan")" ] || return 0 ;; *) return 0 ;; esac
  fi
  _card_settled "$n" "$plan" && return 0
  bionic_need owed.sh owed_open || return 0
  case "$n" in
    0) q="$CARD_Q_STEP0"; t="approval: Step 0 configuration" ;;
    1) q="$CARD_Q_STEP1"; t="approval: Step 1 requirements" ;;
    2) q="$CARD_Q_STEP2"; t="approval: Step 2 design" ;;
    3) q="$CARD_Q_STEP3"; t="approval: Step 3 plan" ;;
    *) return 0 ;;
  esac
  m=0
  while [ "$m" -lt "$n" ]; do
    OWED_ROOT="$root" OWED_SID="$sid" owed_close "approve:step$m" "card.sh step$n" >/dev/null 2>&1
    m=$((m + 1))
  done
  OWED_ROOT="$root" OWED_SID="$sid" owed_open --answers "$CARD_ANSWERS" --proposes "approve:step$n" "$t" "$q" "$(cksum < "$(plan_step_document "$plan" "$n")")" >/dev/null 2>&1 \
    && CARD_OWED=yes && CARD_PROMPT="$OWED_PROMPT"
  return 0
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
  ( cd "$CF_ROOT" && exec env -u UNITS_LIVE_HEAD -u UNITS_READINGS_STATE CLAUDE_CODE_SESSION_ID="$CF_SID" "${BASH:-bash}" "$CF_POKER" "$@" ) 2>&1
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
  judged="$(_card_poke judge 6 7 8)"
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
# nothing discharged (`row:<AC>`); a failing reading (`waive:<q>`); the unproved regression, which the release
# approval settles, and a missing or stale release approval (`approve:release`). 1 on anything else. Each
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
            [ "${_cs_f[1]:-}" = unproved ] || return 1
            CF_SETTLE="${CF_SETTLE}approve:release"$'\n' ;;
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

# Those the reply answers, numbered as its replay table is, then the asks answered in the person's words.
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
    l="${CARD_CELLS[1]:-}"; n=$((n + 1)); _card_release_decision "ask $n" "- Not by reply: ${l%.}." "${ans[@]}"
  done <<< "$RLK_aside"
}

_card_release_opens() {
  local a n w o
  a="$(printf '%s' "$RLK_aside" | /usr/bin/grep -c .)"; n=$((RL_N + a))
  if [ "$n" -eq 0 ]; then w="nothing: every approval and waiver is recorded"
  elif [ "$a" -eq 0 ]; then w="$n, each answered by your reply"
  elif [ "$RL_N" -eq 0 ]; then w="$n, each in your own words"
  else w="$n, $RL_N answered by your reply and $a in your own words"; fi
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
  local l
  if [ -n "$RLK_preview" ]; then printf 'Preview only: nothing is recorded, and reply cannot act on it.\n'; return 0; fi
  [ "$RL_N" -gt 0 ] || return 0
  _card_split "${RLK_reply%%$'\n'*}"
  l="Reply \"${CARD_CELLS[2]:-approved}\" (or \"${CARD_CELLS[3]:-all recommended}\"), \"${CARD_CELLS[4]:-all default}\", or by number, as \"1 ${CARD_CELLS[1]:-}, rest default\"."
  _bionic_cols_into "$l"
  [ "$BIONIC_COLS" -le "$BIONIC_LINE_WIDTH" ] || l="Reply \"${CARD_CELLS[2]:-approved}\", \"${CARD_CELLS[4]:-all default}\", or by number, as \"1 ${CARD_CELLS[1]:-}, rest default\"."
  _card_line "$l"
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

# ── The sitrep card. The sheet (hooks/poker/sitrep.sh) gives every fact row; the model writes the judgment, one
# tagged line each on stdin:
#
#   purpose: <row>      one: what the wave is for and whether it is on course
#   call: <row>         one or more: what the person should do now
#   grade: <A-F>        one
#   point: <row>        one to three
#   ask <key>[, <key>...]: <what> — recommend <answer>   for an ask that waits on the person
#   close: <row>        one or more: what the predicted close depends on
#
# Where an ask is drawn is the sheet's fact: one waiting on an event is counted; one that blocks is under Blocked on
# you; one that holds nothing goes under "Open, blocking nothing:". The check refuses only what makes the card
# false: a missing purpose, call, grade or close; an unknown tag; a number the sheet does not vouch for
# (`_card_bind`); a task's state the sheet denies; a call saying nothing is owed while an ask blocks; an unknown ask
# key; a refused word. It repairs the rest, and holds the drawn text to its shape (`_card_sitrep_check`). A refusal
# prints every reason on stderr and nothing on stdout.
CARD_SITREP_NOTHING="None"
CARD_SITREP_UNHELD="Open, blocking nothing:"
CARD_SITREP_SECTIONS="Call to action|Task list|Metrics|Assessment|Blocked on you|Predicted close"
CARD_SITREP_TAGS="purpose:, call:, grade:, point:, ask <key>: and close:"
CARD_SITREP_POINTS=3
# The words that name a sheet line, `<word>=<key>,...`: only words that name a measure.
CARD_SITREP_WORDS="landed=work.landed,pace.work-landed left=work.left remaining=work.left added=work.added \
dropped=waste.dropped,work.dropped work=pace.work-landed forecast=pace.time-used,clock.forecast \
elapsed=clock.elapsed,pace.time-used h=clock.forecast,clock.elapsed hours=clock.forecast,clock.elapsed \
suites=tests.suites-run,tests.suites-total suite=tests.suites-run,tests.suites-total green=tests.suites-run \
red=tests.suites-run total=tests.suites-total reviews=reviews review=reviews passed=reviews failed=reviews notpassed=reviews \
findings=findings.open,asks finding=findings.open,asks discarded=waste.runs-discarded \
waiting=waste.waiting-on-you,asks chain=close.chain goals=goals goal=goals met=goals notmet=goals \
notmeasured=goals oncourse=goals items=asks item=asks carried=asks rulings=asks step=steps steps=steps wave=run.wave \
criteria=goal.* discharged=goal.*"
# The words the sheet sets after its numbers.
CARD_SITREP_PLACED="green red passed failed notpassed met notmet notmeasured oncourse items carried rulings"

# _card_sitrep_sheet <sheet> -> tab-separated records: `R <key> <value>`, `S <n> <name> <state> <tasks>`,
# `T <id> <step> <state> <desc> <note>`, `A <key> <holds> <title> <raised> <blocks> <waits>` and `G <name>
# <status> <k> <n> <waived> <open> <more>`.
_card_sitrep_sheet() {
  awk '
    function fv(b, f, nxt,   s, r, e) {
      s = index(b, " " f "="); if (!s) return ""
      r = substr(b, s + length(f) + 2)
      if (nxt != "") { e = index(r, " " nxt "="); if (e) r = substr(r, 1, e - 1) }
      return r
    }
    function rec(tag, kind, fields,   b, n, a, i, out) {
      b = " " substr($0, length(kind) + 3); n = split(fields, a, " "); out = tag
      for (i = 1; i <= n; i++) out = out "\t" fv(b, a[i], (i < n) ? a[i + 1] : "")
      print out
    }
    /^(run|close)\.[A-Za-z.-]+: / { k = $0; sub(/: .*$/, "", k); v = substr($0, length(k) + 3); i = index(v, " — "); if (i) v = substr(v, 1, i - 1)
      print "R\t" k "\t" v; next }
    index($0, "step: ") == 1 { rec("S", "step", "n name state tasks"); next }
    index($0, "task: ") == 1 { rec("T", "task", "id step state desc note"); next }
    index($0, "ask: ") == 1 { rec("A", "ask", "key holds title raised blocks waits"); next }' "$1"
  plan_goal_sheet "$1"
}

# The sheet's value for a run. or close. key, `-` when none.
_card_sitrep_fact() {
  printf '%s\n' "$SR_RECS" | awk -F'\t' -v k="$1" '$1 == "R" && $2 == k { v = $3; f = 1; exit } END { print (f && v != "") ? v : "-" }'
}

# A sheet line's measured value, `-` when none.
_card_sitrep_val() {
  printf '%s\n' "$SR_VALS" | awk -F'\t' -v k="$1" '$1 == "V" && $2 == k { v = $3; f = 1; exit } END { print (f && v != "") ? v : "-" }'
}

# 0 when the text names an id as a whole word, so 4/80 never names 4/8.
_card_sitrep_names() {
  local text="$1"; shift
  printf '%s\n' "$text" | awk -v ids="$*" '
    function edge(c) { return c == "" || c !~ /[A-Za-z0-9_]/ }
    { t = t $0 "\n" }
    END {
      n = split(ids, w, " ")
      for (i = 1; i <= n; i++) {
        s = t; off = 0
        while ((p = index(s, w[i])) > 0) {
          if (edge(substr(t, off + p - 1, 1)) && edge(substr(t, off + p + length(w[i]), 1))) exit 0
          off += p; s = substr(s, p + 1)
        }
      }
      exit 1 }'
}

# The first letter capitalized, the letters spelled out so no collation drops one.
_card_sitrep_cap() {
  local lo=abcdefghijklmnopqrstuvwxyz up=ABCDEFGHIJKLMNOPQRSTUVWXYZ c="${1:0:1}" p
  case "$c" in ''|*[!abcdefghijklmnopqrstuvwxyz]*) printf '%s' "$1"; return 0 ;; esac
  p="${lo%%"$c"*}"
  printf '%s%s' "${up:${#p}:1}" "${1:1}"
}

# Every word wider than a row's room broken into pieces that fit.
_card_sitrep_break() {
  local room=$((BIONIC_LINE_WIDTH - 6))
  if [ "${#1}" -le "$room" ]; then printf '%s' "$1"; return 0; fi
  printf '%s\n' "$1" | awk -v m="$room" '{ n = split($0, w, " "); s = ""
    for (i = 1; i <= n; i++) { x = w[i]
      while (length(x) > m) { s = s (s == "" ? "" : " ") substr(x, 1, m); x = substr(x, m + 1) }
      s = s (s == "" ? "" : " ") x }
    printf "%s", s }'
}

# _card_bind -> on stdin `V <key> <value>` and `J <tag> <text>` lines; one refusal per judgment number the sheet does
# not vouch for. A number touching a letter, a slash, or a separator with a digit beyond is an id, a clock or a
# date, and no count. Each count must be held by some value; beside a placed word, one the sheet sets before it;
# beside a named word (or the nearest before it in its clause), a value of a line that word names. `k of n` is one.
_card_bind() {
  # The C locale: macOS awk mis-scans a glyph one character at a time under UTF-8.
  LC_ALL=C awk -F'\t' -v words="$CARD_SITREP_WORDS" -v placed="$CARD_SITREP_PLACED" '
    function strip(x) { sub(/^0+/, "", x); return (x == "") ? "0" : x }
    # the text as tokens: N a count, W a word (a label or id is the word #), C a comma, B a clause end
    function tokenize(s,   L, i, j, c, b, a, bb, aa) {
      nt = 0; split("", tt); split("", tv)
      s = " " tolower(s) " "
      gsub(/not met/, "notmet", s); gsub(/not measured/, "notmeasured", s); gsub(/not passed/, "notpassed", s); gsub(/on course/, "oncourse", s)
      if (judging) s = names(s)
      L = length(s); i = 1
      while (i <= L) {
        c = substr(s, i, 1)
        if (c ~ /[0-9]/) {
          j = i; while (j <= L && substr(s, j, 1) ~ /[0-9]/) j++
          b = substr(s, i - 1, 1); bb = (i > 2) ? substr(s, i - 2, 1) : ""; a = substr(s, j, 1); aa = substr(s, j + 1, 1)
          nt++
          if (b ~ /[a-z_\/]/ || a ~ /[a-z_\/]/ || (b ~ /[.:,-]/ && bb ~ /[0-9]/) || (a ~ /[.:,-]/ && aa ~ /[0-9]/)) { tt[nt] = "W"; tv[nt] = "#" }
          else { tt[nt] = "N"; tv[nt] = strip(substr(s, i, j - i)) }
          i = j; continue
        }
        if (c ~ /[a-z]/) { j = i; while (j <= L && substr(s, j, 1) ~ /[a-z]/) j++; nt++; tt[nt] = "W"; tv[nt] = substr(s, i, j - i); i = j; continue }
        if (c == ",") { nt++; tt[nt] = "C" }
        else if (c == ";" || ((c == "." || c == "!" || c == "?" || c == ":") && substr(s, i + 1, 1) == " ")) { nt++; tt[nt] = "B" }
        i++
      }
    }
    # goal names reduced to their letters, so sign-up is one word
    function names(s,   i, from, to, out, p, b, a) {
      for (i = 1; i <= ng; i++) {
        from = gtxt[i]; to = gsig[i]; if (from == to) continue
        out = ""
        while ((p = index(s, from)) > 0) {
          b = substr(s, p - 1, 1); a = substr(s, p + length(from), 1)
          if (b !~ /[a-z0-9_-]/ && a !~ /[a-z0-9_-]/) out = out substr(s, 1, p - 1) to
          else out = out substr(s, 1, p + length(from) - 1)
          s = substr(s, p + length(from))
        }
        s = out s
      }
      return s
    }
    function span(i) { return (tt[i + 1] == "W" && tv[i + 1] == "of" && tt[i + 2] == "N") ? i + 2 : i }
    function placedafter(k,   e) { for (e = k + 1; e <= nt && tt[e] == "W"; e++) if (tv[e] in pw) return tv[e]; return "" }
    BEGIN {
      n = split(words, a, " "); for (i = 1; i <= n; i++) { e = index(a[i], "="); wl[substr(a[i], 1, e - 1)] = substr(a[i], e + 1) }
      n = split(placed, a, " "); for (i = 1; i <= n; i++) pw[a[i]] = 1
    }
    $1 == "V" { tokenize($3); gk = ($2 ~ /^goal\./) ? "goal.*" : ""
      if (gk != "") {
        ng++; gtxt[ng] = tolower(substr($2, 6)); gsig[ng] = gtxt[ng]; gsub(/[^a-z]/, "", gsig[ng])
        if (gsig[ng] != "" && !(gsig[ng] in wl)) wl[gsig[ng]] = $2
        gw[gsig[ng]] = $2
      }
      for (i = 1; i <= nt; i++) {
        if (tt[i] != "N") continue
        held[tv[i]] = 1; lh[$2 SUBSEP tv[i]] = 1; lv[$2] = lv[$2] (lv[$2] == "" ? "" : ", ") tv[i]
        k = span(i)
        if (gk != "") {
          lh[gk SUBSEP tv[i]] = 1; lv[gk] = lv[gk] (lv[gk] == "" ? "" : ", ") tv[i]
          if (k > i) { held[tv[k]] = 1; lh[$2 SUBSEP tv[k]] = 1; lh[gk SUBSEP tv[k]] = 1; gp[$2 SUBSEP tv[i] SUBSEP tv[k]] = 1; gp[gk SUBSEP tv[i] SUBSEP tv[k]] = 1
            gs[$2] = gs[$2] (gs[$2] == "" ? "" : "; ") tv[i] " of " tv[k]; gs[gk] = gs[gk] (gs[gk] == "" ? "" : "; ") tv[i] " of " tv[k] }
        }
        f = placedafter(k)
        if (f == "") continue
        pl[f SUBSEP tv[i]] = 1; pn[f] = pn[f] (pn[f] == "" ? "" : ", ") tv[i]
        if (k > i) { held[tv[k]] = 1; lh[$2 SUBSEP tv[k]] = 1; pl["of:" f SUBSEP tv[k]] = 1; pn["of:" f] = pn["of:" f] (pn["of:" f] == "" ? "" : ", ") tv[k] }
      }
      next }
    $1 == "J" { judging = 1; tokenize($3); tag = $2
      for (i = 1; i <= nt; i++) {
        if (tt[i] != "N") continue
        k = span(i)
        for (x = i; x <= k; x += 2) {
          y = tv[x]
          if (said[tag SUBSEP y]++) continue
          if (!(y in held)) { printf "%s: says %s, a number no sheet value holds: a judgment states only what the sheet measures\n", tag, y; continue }
          f = placedafter(k); fk = (x == i) ? f : "of:" f
          if (f != "" && (fk in pn) && !((fk SUBSEP y) in pl)) {
            printf "%s: says %s beside \"%s\", and the sheet sets %s beside %s: a number is the value whose word stands beside it\n", tag, y, (x == i ? f : "of " y " " f), (x == i ? f : "the of-count of " f), pn[fk]
            continue
          }
          w = ""; ln = ""
          for (e = k + 1; e <= nt && tt[e] == "W"; e++) if (tv[e] in wl) { w = tv[e]; ln = wl[w]; break }
          if (ln == "") for (e = i - 1; e >= 1 && tt[e] != "B"; e--) if (tt[e] == "W" && (tv[e] in wl)) { w = tv[e]; ln = wl[w]; break }
          if (ln == "") continue
          if (ln == "goal.*") for (e = i - 1; e >= 1 && tt[e] != "B"; e--) if (tt[e] == "W" && (tv[e] in gw)) { w = tv[e]; ln = gw[w]; break }
          if (k > i && ln ~ /^goal\./) {
            if (x == i && (tv[k] in held) && !((ln SUBSEP tv[i] SUBSEP tv[k]) in gp))
              printf "%s: says %s of %s beside \"%s\", and %s holds %s: a count of criteria is the k of n a goal measures\n", tag, tv[i], tv[k], w, ln, ((ln in gs) ? gs[ln] : "nothing")
            continue
          }
          m = split(ln, ks, ","); ok = 0; hold = ""
          for (j = 1; j <= m; j++) { if ((ks[j] SUBSEP y) in lh) ok = 1; hold = hold (j > 1 ? "; " : "") ks[j] " holds " ((ks[j] in lv) ? lv[ks[j]] : "nothing") }
          if (!ok) printf "%s: says %s beside \"%s\", the word of %s: a number is the value of the line whose word stands beside it\n", tag, y, w, hold
        }
        i = k
      } }'
}

# One refusal per task a judgment calls landed, done, finished, merged or green while the sheet holds it open, or
# building, running, held or waiting while it holds it done; a word after not or never is no claim.
_card_sitrep_states() {
  LC_ALL=C awk -F'\t' '
    function lab(id) { return (substr(id, 1, 1) == "T") ? substr(id, 2) : id }
    $1 == "T" { st[$3 "/" lab($2)] = $4; st[$2] = $4; next }
    $1 == "J" { s = $3
      while (match(s, /(^|[^A-Za-z0-9_])([0-9]+\/[0-9A-Za-z_-]+|T[0-9][0-9A-Za-z_-]*)/)) {
        m = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
        if (m !~ /^[0-9T]/) m = substr(m, 2)
        if (!(m in st)) continue
        w = s
        if (match(w, /[,;:.!?]( |$)|[0-9]+\/|(^|[^A-Za-z0-9_])T[0-9]/)) w = substr(w, 1, RSTART - 1)
        n = split(tolower(w), ws, /[^a-z]+/); c = 0; prev = ""
        for (j = 1; j <= n && c < 4; j++) {
          if (ws[j] == "") continue
          c++
          neg = (prev == "not" || prev == "never" || prev == "yet")
          if (!neg && st[m] != "done" && ws[j] ~ /^(landed|done|finished|merged|green)$/)
            printf "%s: says %s %s, and the sheet holds %s as %s: an open task says what it waits on, never landed, done, finished, merged or green\n", $2, m, ws[j], m, st[m]
          else if (!neg && st[m] == "done" && ws[j] ~ /^(building|running|held|waiting)$/)
            printf "%s: says %s %s, and the sheet holds %s as done: a finished task is never building, running, held or waiting\n", $2, m, ws[j], m
          prev = ws[j]
        }
      } }'
}

# The Task list rows, `<D|O> TAB <label> TAB <text>`: a step's done tasks fold into runs no open task falls inside,
# then each open task.
_card_sitrep_tasklist() {
  printf '%s\n' "$SR_RECS" | awk -F'\t' -v dash="–" -v width="$BIONIC_LINE_WIDTH" "$_ENGLISH_AWK"'
    function lab(id) { return (substr(id, 1, 1) == "T") ? substr(id, 2) : id }
    function cap(s) { return toupper(substr(s, 1, 1)) substr(s, 2) }
    function low(s) { return (substr(s, 2, 1) ~ /[a-z]/) ? tolower(substr(s, 1, 1)) substr(s, 2) : s }
    function own(j) { return cap(td[j]) ((tn[j] == "-" || tn[j] == "") ? "" : ", " tn[j]) }
    function listed(r, room,   k, x, s, c, wd) {
      for (x = 1; x <= rn[r]; x++) wd[x] = (x == 1) ? cap(td[ri[r, x]]) : low(td[ri[r, x]])
      for (k = rn[r]; k >= 1; k--) {
        s = english_join(wd, rn[r], k)
        if (length(s) <= room || k == 1) return s
      }
    }
    $1 == "S" { ns++; sn[ns] = $2; nm[$2] = $3; ss[$2] = $4; next }
    $1 == "T" { nt++; ts[nt] = $3; tl[nt] = lab($2); tst[nt] = $4; td[nt] = $5; tn[nt] = $6; next }
    END {
      for (k = 1; k <= ns; k++) {
        s = sn[k]; no = 0; nd = 0; allnum = 1
        for (j = 1; j <= nt; j++) if (ts[j] == s) {
          if (tst[j] == "done") d[++nd] = j; else o[++no] = j
          if (tl[j] !~ /^[0-9]+$/) allnum = 0
        }
        if (no == 0 && (ss[s] == "done" || nd == 0)) { print ((ss[s] == "done") ? "D" : "O") "\t" s "\t" nm[s]; continue }
        for (j = 1; j <= nd; j++) pos[d[j]] = allnum ? tl[d[j]] + 0 : d[j]
        for (j = 1; j <= no; j++) pos[o[j]] = allnum ? tl[o[j]] + 0 : o[j]
        for (j = 2; j <= nd; j++) { x = d[j]; i = j - 1; while (i >= 1 && pos[d[i]] > pos[x]) { d[i + 1] = d[i]; i-- } d[i + 1] = x }
        nr = 0
        for (j = 1; j <= nd; j++) {
          cut = (j == 1)
          if (!cut) for (i = 1; i <= no; i++) if (pos[o[i]] > pos[d[j - 1]] && pos[o[i]] < pos[d[j]]) cut = 1
          if (cut) { nr++; rn[nr] = 0 }
          ri[nr, ++rn[nr]] = d[j]
        }
        for (r = 1; r <= nr; r++) {
          a = ri[r, 1]; b = ri[r, rn[r]]
          if (rn[r] == 1) { print "D\t" s "/" tl[a] "\t" own(a); continue }
          l = s "/" tl[a] dash s "/" tl[b]
          print "D\t" l "\t" listed(r, width - 9 - length(l) + length(dash) - 1)
        }
        for (j = 1; j <= no; j++) print "O\t" s "/" tl[o[j]] "\t" own(o[j])
      }
    }'
}

# The five Metrics rows, `<Label> TAB <values> TAB <values>`, from the sheet's values; `-` when missing.
_card_sitrep_cells() {
  printf '%s\n' "$SR_VALS" | awk -F'\t' '
    function has(k) { return (k in v) && v[k] != "" && v[k] != "-" }
    function g(k) { return has(k) ? v[k] : "-" }
    $1 == "V" { v[$2] = $3 }
    END {
      a = g("work.landed"); if (has("work.landed")) { gsub(/, /, " · ", a); i = index(a, " min"); if (i) a = substr(a, 1, i - 1) " sized min" substr(a, i + 4) }
      b = g("work.left"); if (has("work.left") && !sub(/ tasks?, /, " left · ", b)) b = b " left"
      print "Completed\t" a "\t" b
      w = g("pace.work-landed"); t = g("pace.time-used")
      a = (w ~ /^[0-9]+%$/ && t ~ /^[0-9]+%$/) ? w " of the work in " t " of the forecast time" : "work landed " w " · forecast time used " t
      b = g("work.added"); if (has("work.added")) { sub(/, .*$/, "", b); b = b " added since approval" }
      print "Pace\t" a "\t" b
      a = g("tests.suites-run"); if (has("tests.suites-run")) { sub(/^[0-9]+: /, "", a); if (!sub(/ green/, " suites green", a)) a = "suites " a }
      r = g("reviews"); if (has("reviews") && !sub(/ passed/, " reviews passed", r)) r = "reviews " r
      f = g("findings.open")
      print "Correctness\t" a " · " r "\t" ((f ~ /^[0-9]+$/) ? f " findings open" : "findings open " f)
      a = g("waste.dropped"); if (has("waste.dropped") && !sub(/ tasks?/, "& dropped", a)) a = "dropped " a
      x = g("waste.runs-discarded"); x = has("waste.runs-discarded") ? x " runs discarded" : "runs discarded -"
      b = g("waste.waiting-on-you"); if (has("waste.waiting-on-you")) { sub(/:.*$/, "", b); b = b " waiting on you" }
      print "Waste\t" a " · " x "\t" b
    }'
  printf 'Goals\t%s\t\n' "$(_card_goals_cell)"
}

# The Goals cell: `<name> <status>[, <k> of <n>[, <REQs> open]]` per goal, or `no goals`.
_card_goals_cell() {
  printf '%s\n' "$SR_RECS" | awk -F'\t' '
    $1 == "G" { e = $2 " " $3
      if ($4 != "") { e = e ", " $4 " of " $5; if ($7 != "") e = e ", " $7 " open" ($8 != "" ? " and " $8 " more" : "") }
      s = s (s == "" ? "" : " · ") e }
    END { print (s == "") ? "no goals" : s }'
}

# The Metrics table: labels at 4 in a 13-column field, the second group in its own column where every row fits.
_card_sitrep_metrics() {
  local lab a b i n=0 wa maxa=0 maxb=0 col start
  local -a L A B WA; L=(); A=(); B=(); WA=()
  while IFS="$CARD_TAB" read -r lab a b; do
    [ -n "$lab" ] || continue
    L[$n]="$lab"; A[$n]="$a"; B[$n]="$b"
    _bionic_cols_into "$a"; WA[$n]="$BIONIC_COLS"; [ "$BIONIC_COLS" -le "$maxa" ] || [ -z "$b" ] || maxa="$BIONIC_COLS"
    _bionic_cols_into "$b"; [ "$BIONIC_COLS" -le "$maxb" ] || maxb="$BIONIC_COLS"
    n=$((n + 1))
  done <<< "$(_card_sitrep_cells)"
  col=$((17 + maxa + 3)); [ $((col + maxb)) -le "$BIONIC_LINE_WIDTH" ] || col=$((BIONIC_LINE_WIDTH - maxb))
  for ((i = 0; i < n; i++)); do
    wa="${WA[$i]}"; start=$((17 + wa + 3)); [ "$start" -ge "$col" ] || start="$col"
    [ -n "${B[$i]}" ] || start=$((17 + wa))
    _card_hang 17 "    ${L[$i]}$(_card_spaces $((13 - ${#L[$i]})))${A[$i]}$(_card_spaces $((start - 17 - wa)))${B[$i]}"
  done
}

# The judgment on stdin into SJ_*, refusals in SJ_WHY, repairs in SJ_NOTE.
_card_sitrep_judge() {
  local l v t key k ks i j m miss lb held text="" seen=" " lines=""
  SJ_PURPOSE=""; SJ_NP=0; SJ_CALL=(); SJ_POINT=(); SJ_GRADE=""; SJ_NG=0; SJ_CLOSE=()
  SJ_ASK=(); SJ_AHELD=()   # each ask row the card draws, in its order, and 1 when it blocks the user
  SJ_WHY=""; SJ_NOTE=""
  local -a rows rkeys; rows=(); rkeys=()
  while IFS= read -r l || [ -n "$l" ]; do
    case "$l" in *[![:space:]]*) ;; *) continue ;; esac
    v="${l#*:}"; v="${v#"${v%%[! ]*}"}"
    case "$l" in
      purpose:*) SJ_PURPOSE="${SJ_PURPOSE:+$SJ_PURPOSE }$v"; SJ_NP=$((SJ_NP + 1)); t=purpose ;;
      call:*) SJ_CALL[${#SJ_CALL[@]}]="$v"; t=call ;;
      grade:*) SJ_GRADE="$v"; SJ_NG=$((SJ_NG + 1)); continue ;;
      point:*) SJ_POINT[${#SJ_POINT[@]}]="$v"; t=point ;;
      close:*) SJ_CLOSE[${#SJ_CLOSE[@]}]="$v"; t=close ;;
      'ask '[!+]*': '*|'ask '[!+]*:)
        key="${l#ask }"
        case "$key" in
          *': '*) v="${key#*: }"; key="${key%%: *}" ;;
          *) key="${key%:}"; v="" ;;
        esac
        v="${v#"${v%%[! ]*}"}"; ks=""
        # shellcheck disable=SC2046  # one word per key
        for k in $(printf '%s' "$key" | tr ',' ' '); do ks="${ks:+$ks }$k"; done
        rows[${#rows[@]}]="$v"; rkeys[${#rkeys[@]}]="$ks"; t="ask ${ks// /, }" ;;
      *)
        case "$l" in *:*) t="${l%%:*}:" ;; *) t="" ;; esac
        if [ -z "$t" ]; then SJ_WHY="${SJ_WHY}the line '${l:0:60}' has no tag: it takes $CARD_SITREP_TAGS"$'\n'
        else
          case "$t" in task:|metric:) m=" the card draws every task row and metric from the sheet, and" ;; *) m="" ;; esac
          SJ_WHY="${SJ_WHY}the line '${l:0:60}' has a tag the card does not know, ${t:0:30}:$m it takes $CARD_SITREP_TAGS"$'\n'
        fi
        continue ;;
    esac
    text="$text$v"$'\n'; lines="${lines}J$CARD_TAB$t$CARD_TAB$v"$'\n'
  done
  [ "$SJ_NP" -gt 0 ] || SJ_WHY="${SJ_WHY}no purpose: line: the Assessment opens on what the wave is for and whether it is on course"$'\n'
  [ "${#SJ_CALL[@]}" -gt 0 ] || SJ_WHY="${SJ_WHY}no call: line: the card opens on what the user should do now"$'\n'
  if [ "$SJ_NG" -eq 0 ]; then SJ_WHY="${SJ_WHY}no grade: line: the Assessment is graded A to F"$'\n'
  elif [ "$SJ_NG" -gt 1 ]; then SJ_WHY="${SJ_WHY}$SJ_NG grade: lines: the Assessment has one grade"$'\n'
  else case "$SJ_GRADE" in [A-F]) ;; *) SJ_WHY="${SJ_WHY}grade: '${SJ_GRADE:0:20}' is not one of A to F"$'\n' ;; esac; fi
  [ "${#SJ_CLOSE[@]}" -gt 0 ] || SJ_WHY="${SJ_WHY}no close: line: Predicted close says what the time depends on"$'\n'
  [ "${#SJ_POINT[@]}" -le "$CARD_SITREP_POINTS" ] \
    || SJ_NOTE="${SJ_NOTE}${#SJ_POINT[@]} point: lines: the Assessment takes three points, and every one is drawn"$'\n'
  _card_sitrep_call_judge
  for ((j = 0; j < ${#rows[@]}; j++)); do
    ks=""; held=0; miss=""
    for k in ${rkeys[$j]}; do
      m=-1
      for ((i = 0; i < ${#SR_AKEY[@]}; i++)); do [ "${SR_AKEY[$i]}" != "$k" ] || m=$i; done
      if [ "$m" -lt 0 ]; then
        SJ_WHY="${SJ_WHY}ask $k: names a key the register lacks: copy the key from an ask: line of the sheet"$'\n'; continue
      fi
      case "${SR_AWAIT[$m]}" in
        event*) SJ_NOTE="${SJ_NOTE}ask $k: waits on an ${SR_AWAIT[$m]}, not on you: the counted line carries it, and its row is not drawn"$'\n'; continue ;;
      esac
      case "$seen" in *" $k "*) SJ_NOTE="${SJ_NOTE}ask $k: is answered twice: the first row is drawn"$'\n'; continue ;; esac
      seen="$seen$k "; ks="${ks:+$ks }$k"
      [ "${SR_ABLOCK[$m]}" != yes ] || held=1
      while IFS= read -r lb; do
        [ -z "$lb" ] || _card_sitrep_names "${rows[$j]}" "$lb" || miss="${miss:+$miss, }$lb"
      done <<< "$(printf '%s\n' "${SR_AHOLDS[$m]}" | awk '{ s = $0; while (match(s, /[0-9]+\/[0-9A-Za-z._-]+/)) { print substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH) } }')"
    done
    [ -n "$ks" ] || continue
    SJ_ASK[${#SJ_ASK[@]}]="${rows[$j]}${miss:+ · holds $miss}"; SJ_AHELD[${#SJ_AHELD[@]}]="$held"
  done
  for ((i = 0; i < ${#SR_AKEY[@]}; i++)); do
    case "${SR_AWAIT[$i]}" in event*) continue ;; esac
    case "$seen" in *" ${SR_AKEY[$i]} "*) continue ;; esac
    v="$(_card_sitrep_cap "${SR_ATITLE[$i]}")"; [ "${SR_AHOLDS[$i]}" = nothing ] || v="$v · holds ${SR_AHOLDS[$i]}"
    SJ_ASK[${#SJ_ASK[@]}]="$v"; if [ "${SR_ABLOCK[$i]}" = yes ]; then SJ_AHELD[${#SJ_AHELD[@]}]=1; else SJ_AHELD[${#SJ_AHELD[@]}]=0; fi
  done
  SJ_WHY="$SJ_WHY$( { printf '%s\n' "$SR_VALS"; printf '%s' "$lines"; } | _card_bind)"$'\n'
  SJ_WHY="$SJ_WHY$( { printf '%s\n' "$SR_RECS" | awk -F'\t' '$1 == "T"'; printf '%s' "$lines"; } | _card_sitrep_states)"$'\n'
  SJ_WHY="$SJ_WHY$(printf '%s' "$text" | awk '{ l = " " tolower($0) " "
      while (match(l, /[^a-z](readers?|readings?|unmeasured)[^a-z]/)) {
        w = substr(l, RSTART + 1, RLENGTH - 2); l = substr(l, RSTART + RLENGTH - 1)
        r = (w == "unmeasured") ? "a goal nobody measures is not measured" : "review"
        printf "the judgment says \"%s\" (in: %s): the card says %s\n", w, substr($0, 1, 60), r } }')"
}

# A call that says nothing is owed while a blocking ask is open is refused.
_card_sitrep_call_judge() {
  local i open="" k
  for ((i = 0; i < ${#SR_AKEY[@]}; i++)); do [ "${SR_ABLOCK[$i]}" != yes ] || open="${open:+$open, }${SR_AKEY[$i]}"; done
  [ -n "$open" ] || return 0
  for ((i = 0; i < ${#SJ_CALL[@]}; i++)); do
    k="$(printf '%s\n' "${SJ_CALL[$i]}" | awk '{ l = " " tolower($0) " "
      n = split("nothing is owed|nothing owed|nothing for you|nothing tonight|no decision|no action is owed|nothing waits on you|nothing is waiting on you", p, "|")
      for (j = 1; j <= n; j++) if ((c = index(l, p[j])) > 0 && substr(l, c - 1, 1) !~ /[a-z]/ && substr(l, c + length(p[j]), 1) !~ /[a-z]/) { print p[j]; exit } }')"
    [ -z "$k" ] || SJ_WHY="${SJ_WHY}call: says \"$k\", that nothing is owed, while the register holds $open open and blocking: the call is the first of them to answer, in words"$'\n'
  done
}

_card_sitrep_row() {  # <text> -> the row at 4 columns on a bullet, folded under its text, its first letter a capital
  _card_hang 6 "    • $(_card_sitrep_cap "$(_card_sitrep_break "$1")")"
}

_card_sitrep_draw() {
  local i h rel wave icon lab text held pred end chain unsc
  rel="$(_card_sitrep_fact run.release)"; wave="$(_card_sitrep_fact run.wave)"
  h="Sitrep · $(_card_sitrep_fact run.project)"; [ "$rel" = - ] || h="$h $rel"
  [ "$wave" = - ] || h="$h · wave $wave"
  printf '%s · %s\n\n  Call to action\n' "$h" "$(_card_sitrep_fact run.now)"
  for ((i = 0; i < ${#SJ_CALL[@]}; i++)); do _card_sitrep_row "${SJ_CALL[$i]}"; done
  printf '\n  Task list\n'
  while IFS="$CARD_TAB" read -r icon lab text; do
    [ -n "$lab" ] || continue
    if [ "$icon" = D ]; then icon="✅"; else icon="⬜"; fi
    _card_hang 7 "    $icon $lab: $text"
  done <<< "$(_card_sitrep_tasklist)"
  printf '\n  Metrics\n'
  _card_sitrep_metrics
  printf '\n  Assessment: %s\n' "${SJ_GRADE:--}"
  [ -z "$SJ_PURPOSE" ] || _card_hang 6 "    • Purpose: $(_card_sitrep_break "$SJ_PURPOSE")"
  for ((i = 0; i < ${#SJ_POINT[@]}; i++)); do _card_sitrep_row "${SJ_POINT[$i]}"; done
  for ((i = 0; i < ${#SJ_ASK[@]}; i++)); do [ "${SJ_AHELD[$i]}" = 1 ] || _card_sitrep_row "$CARD_SITREP_UNHELD ${SJ_ASK[$i]}"; done
  [ -z "$SR_COUNTED" ] || _card_sitrep_row "$SR_COUNTED"
  printf '\n  Blocked on you\n'
  held=0
  for ((i = 0; i < ${#SJ_ASK[@]}; i++)); do
    [ "${SJ_AHELD[$i]}" = 1 ] || continue
    held=$((held + 1)); _card_sitrep_row "${SJ_ASK[$i]}"
  done
  [ "$held" -gt 0 ] || _card_sitrep_row "$CARD_SITREP_NOTHING${SR_NEXT:+. $SR_NEXT}"
  printf '\n  Predicted close\n'
  pred="$(_card_sitrep_fact close.predicted)"
  end="$(_card_sitrep_val clock.forecast)"; case "$end" in *'ends '*) end="${end##*ends }" ;; *) end="" ;; esac
  if [ "$pred" = - ]; then _card_sitrep_row "No close is predicted yet."
  else _card_sitrep_row "$pred${end:+, against the forecast end of $end}."; fi
  chain="$(_card_sitrep_fact close.chain)"; unsc="$(_card_sitrep_fact close.unscaled)"
  if [ "$chain" != - ]; then
    if [ "$unsc" = - ] || [ "$pred" = - ]; then unsc=""
    elif [ "$unsc" = "$pred" ]; then unsc=", with no scaling"
    else unsc=", at the pace of the landed tasks"; fi
    _card_sitrep_row "The chain left is $chain$unsc."
  fi
  for ((i = 0; i < ${#SJ_CLOSE[@]}; i++)); do _card_sitrep_row "${SJ_CLOSE[$i]}"; done
}

_card_sitrep_check() {
  local l n=0 open
  while IFS= read -r l; do
    n=$((n + 1)); _bionic_cols_into "$l"
    [ "$BIONIC_COLS" -le "$BIONIC_LINE_WIDTH" ] \
      || printf 'line %d is %d columns, over the %d the card may use: %s\n' "$n" "$BIONIC_COLS" "$BIONIC_LINE_WIDTH" "${l:0:60}"
  done <<< "$1"
  open="$(printf '%s\n' "$SR_RECS" | awk -F'\t' '$1 == "T" && $4 != "done" { id = $2; if (substr(id, 1, 1) == "T") id = substr(id, 2)
    k = $3 "/" id; if (!(k in s)) { s[k] = 1; printf "%s ", k } }')"
  printf '%s\n' "$1" | awk -v want="$CARD_SITREP_SECTIONS" -v open="$open" '
    function bad(m) { print m }
    function row_label(t,   c) { c = index(t, ": "); return c ? substr(t, 1, c - 1) : "" }
    BEGIN { ns = split(want, sec, "|") }
    NR == 1 { if (index($0, "Sitrep · ") != 1) bad("the card does not open on its head, Sitrep · …"); next }
    $0 == "" { next }
    {
      match($0, /^ */); ind = RLENGTH; t = substr($0, ind + 1)
      if (ind == 2) {
        k = t; if (index(k, "Assessment: ") == 1) k = "Assessment"
        at++; got[at] = k; cur = k; prev = "label"; rows[k] += 0; next
      }
      if (ind == 4) {
        if (cur != "Metrics" && index(t, "• ") != 1 && index(t, "✅ ") != 1 && index(t, "⬜ ") != 1) bad("a row with no bullet or icon, line " NR ": " t)
        else if (cur == "Task list" && index(t, "• ") != 1) {
          lb = row_label(substr(t, index(t, " ") + 1))
          if (lb ~ /^[0-9]+$/) above[lb] = NR
          else if ((p = index(lb, "/")) > 0) {
            st = substr(lb, 1, p - 1)
            if (st in above) bad("the step row " st ": on line " above[st] " sits above its own task " lb)
            if (index(lb, "–") == 0) cnt[lb]++
          }
        }
        if (cur == "") bad("a row before any section, line " NR ": " t)
        rows[cur]++; prev = "row"; next
      }
      if (ind >= 5 && (prev == "row" || prev == "cont")) { prev = "cont"; next }
      bad("a row with no bullet or icon, line " NR ": " t)
    }
    END {
      s = ""; for (i = 1; i <= at; i++) s = s (i > 1 ? "|" : "") got[i]
      if (s != want) bad("the sections are " (s == "" ? "none" : s) "; the card is " want ", in that order")
      for (i = 1; i <= ns; i++) if ((sec[i] in rows) && rows[sec[i]] == 0) bad("the section " sec[i] " has no row")
      n = split(open, o, " ")
      for (i = 1; i <= n; i++) {
        c = cnt[o[i]] + 0
        if (c == 0) bad("the open task " o[i] " has no row in the Task list")
        else if (c > 1) bad("the open task " o[i] " has " c " rows in the Task list; it has one")
      }
    }'
}

# _card_sitrep_load <sheet> -> SR_RECS, the asks (SR_AKEY, SR_AHOLDS, SR_ATITLE, SR_ABLOCK, SR_AWAIT), SR_VALS,
# SR_COUNTED, SR_NEXT and SR_FALSE_NONE.
_card_sitrep_load() {
  local k h t b w i first="" lead="" kinds="" chain
  SR_RECS="$(_card_sitrep_sheet "$1")"; SR_AKEY=(); SR_AHOLDS=(); SR_ATITLE=(); SR_ABLOCK=(); SR_AWAIT=()
  SR_COUNTED=""; SR_NEXT=""
  # a placeholder per empty field, so the tab-split read keeps its place
  while IFS="$CARD_TAB" read -r k h t b w; do
    [ -n "$k" ] || continue
    SR_AKEY[${#SR_AKEY[@]}]="$k"; SR_AHOLDS[${#SR_AHOLDS[@]}]="$h"; SR_ATITLE[${#SR_ATITLE[@]}]="$t"; SR_AWAIT[${#SR_AWAIT[@]}]="$w"
    [ "$b" = yes ] || b=no
    SR_ABLOCK[${#SR_ABLOCK[@]}]="$b"
  done <<< "$(printf '%s\n' "$SR_RECS" | awk -F'\t' '$1 == "A" { print $2 "\t" ($3 == "" ? "nothing" : $3) "\t" ($4 == "" ? $2 : $4) "\t" ($6 == "" ? "-" : $6) "\t" ($7 == "" ? "user" : $7) }')"
  for ((i = 0; i < ${#SR_AKEY[@]}; i++)); do
    case "${SR_AWAIT[$i]}" in event*) ;; *) continue ;; esac
    w="${SR_AWAIT[$i]#event}"; w="${w# }"
    case "${SR_AKEY[$i]}" in finding:*|carry:*) k="carried finding|carried findings" ;; hold:*) k="hold|holds" ;; *) k="ruling given|rulings given" ;; esac
    kinds="$kinds$k$CARD_TAB$w"$'\n'
    [ -n "$first" ] || first="$(_card_sitrep_cap "${SR_ATITLE[$i]}") waits on an event, ${w:-not named}."
    [ -n "$lead" ] || [ "${SR_AHOLDS[$i]}" = nothing ] || lead="$(_card_sitrep_cap "${SR_ATITLE[$i]}") waits on an event, ${w:-not named}."
  done
  SR_COUNTED="$(printf '%s' "$kinds" | awk -F'\t' 'NF { n++; split($1, p, "|"); if (!(p[1] in c)) { o[++m] = p[1]; pl[p[1]] = p[2] }; c[p[1]]++
      if ($2 !~ /(^|[^a-z])lands?$/) ev = 1 }
    END { if (!n) exit
      for (i = 2; i <= m; i++) { x = o[i]; j = i - 1; while (j >= 1 && c[o[j]] < c[x]) { o[j + 1] = o[j]; j-- } o[j + 1] = x }
      s = ""; for (i = 1; i <= m; i++) s = s (i > 1 ? ", " : "") c[o[i]] " " (c[o[i]] == 1 ? o[i] : pl[o[i]])
      print n " " (n == 1 ? "item waits" : "items wait") " on " (ev ? "events" : "landings") ", not on you: " s }')"
  SR_NEXT="${lead:-$first}"
  if [ -z "$SR_NEXT" ]; then
    chain="$(_card_sitrep_fact close.chain)"; chain="${chain%%[ ,]*}"
    case "$chain" in -|''|*:) ;; *) SR_NEXT="The run waits on an event, $chain lands." ;; esac
  fi
  SR_VALS="$(awk -v counted="$SR_COUNTED" '
    index($0, "work.left: ") == 1 { left = substr($0, 12) + 0 }
    index($0, "close.chain: ") == 1 && index(substr($0, 1, index($0, " — ")), "no task is open") { none = 1 }
    index($0, "close.predicted: ") == 1 && index($0, "basis: no task is open") { none = 1 }
    /^[a-z][a-z.-]*: / && index($0, " — ") {
      k = $0; sub(/: .*$/, "", k)
      if (k !~ /^(goal|task|step|ask|review)$/) { v = substr($0, length(k) + 3); print "V\t" k "\t" substr(v, 1, index(v, " — ") - 1); next } }
    index($0, "run.wave: ") == 1 { print "V\trun.wave\t" substr($0, 11); next }
    index($0, "step: n=") == 1 { s = substr($0, 9); sub(/ .*$/, "", s); st = st (st == "" ? "" : " ") s; next }
    END {
      print "V\tsteps\t" st
      print "V\tsheet.false-none\t" (none ? left : 0)
      if (counted != "") print "V\tasks\t" counted }' "$1")"
  SR_VALS="$SR_VALS"$'\n'"$(printf '%s\n' "$SR_RECS" | awk -F'\t' -v met="$(plan_goal_status reached)" "$_PLAN_GOAL_MEASURE_AWK"'
    $1 == "G" { if (!($3 in gc)) go[++ng] = $3; gc[$3]++; gt++
      if ($4 != "") print "V\tgoal." $2 "\t" goal_measure($4, $5, $6) ($8 != "" ? ", " $8 " more open" : "") }
    END {
      s = (gc[met] + 0) " of " (gt + 0) " " met; b = ""
      for (i = 1; i <= ng; i++) if (go[i] != met) b = b (b == "" ? "" : ", ") gc[go[i]] " " go[i]
      print "V\tgoals\t" s (b == "" ? "" : ", " b) }')"
  SR_FALSE_NONE="${SR_VALS##*$'\t'sheet.false-none$'\t'}"; SR_FALSE_NONE="${SR_FALSE_NONE%%$'\n'*}"
}

_card_sitrep() {  # <sheet file>, the judgment on stdin -> the card, or 1 and every reason on stderr, or 64
  local card why
  _card_sitrep_load "$1"
  if [ "$SR_FALSE_NONE" -gt 0 ]; then
    printf 'card.sh: sitrep sheet refused: close.chain says no task is open while work.left is %s\n' "$SR_FALSE_NONE" >&2
    return 64
  fi
  _card_sitrep_judge
  card="$(_card_sitrep_draw)"
  why="$SJ_WHY"$'\n'"$(_card_sitrep_check "$card")"
  if [ -n "${why//[[:space:]]/}" ]; then
    printf '%s\n' "$why" | awk 'NF { print "card.sh: sitrep card refused: " $0 }' >&2
    return 1
  fi
  printf '%s\n' "$card"
  [ -z "$SJ_NOTE" ] || printf '%s' "$SJ_NOTE" | awk 'NF { print "card.sh: sitrep note: " $0 }' >&2
}

# ── The command line
[ "$#" -ge 1 ] || _card_usage "no row kind"

case "$1" in
  size-room) plan_size_room "${2:-}"; exit ;;
  size-net) _card_size_net "${2:-}"; exit ;;
  budget-rule) budget_rule "${2:-}" "${3:-}"; exit ;;
  rigor)
    [ "$#" -eq 2 ] || _card_usage "rigor takes exactly one word (got $(( $# - 1 )))"
    rigor_print "$2" && exit 0
    printf "card.sh: '%s' is no review rigor — use %s\n" "$2" "$(write_gate_or "$WRITE_GATE_RIGORS")" >&2
    exit 1 ;;
  opening)
    # The version command's own line comes first, whatever follows.
    _card_open_version="$(bash "${CARD_SELF_DIR}/version.sh" 2>/dev/null </dev/null | sed -n 1p)"
    [ -n "$_card_open_version" ] || { echo "card.sh: the version command printed no line" >&2; exit 1; }
    printf '%s\n' "$_card_open_version"
    if [ "$#" -eq 1 ]; then
      printf 'Triple not yet declared.\n'
      exit 0
    fi
    [ "$#" -eq 2 ] || [ "$#" -eq 4 ] || _card_usage "opening takes a rigor word and, with it, an intent and a scale (got $(( $# - 1 )) arguments)"
    _card_open_level="$(rigor_level "$2" 2>/dev/null)"
    write_gate_has "$_card_open_level" "$WRITE_GATE_RIGORS" || { printf "card.sh: '%s' is no review rigor — use %s\n" "$2" "$(write_gate_or "$WRITE_GATE_RIGORS")" >&2; exit 1; }
    if [ "$#" -eq 4 ]; then
      printf 'Canonical SDLC engaged — %s · %s rigor · %s\n' "$3" "$_card_open_level" "$4"
    else
      printf 'Canonical SDLC engaged — %s rigor · intent and scale not yet declared\n' "$_card_open_level"
    fi
    rigor_print "$2"
    exit 0 ;;
  regression)
    [ "$#" -ge 2 ] && [ "$#" -le 3 ] || _card_usage "regression takes a scale and an optional plan (got $(( $# - 1 )) arguments)"
    if _card_regression_line "$2" "${3:-}"; then
      _card_owe 0 "${3:-}"
      exit 0
    fi
    printf "card.sh: '%s' is no scale — use %s\n" "$2" "$(write_gate_or "$WRITE_GATE_SCALES")" >&2
    exit 1 ;;
  inherited)
    [ "$#" -eq 2 ] || _card_usage "inherited takes exactly one requirements file path (got $(( $# - 1 )))"
    inh="$(_card_inherited "$2")"
    l="$(printf '%s\n' "$inh" | sed -n "s/^unknown${CARD_TAB}//p" | head -1)"
    [ -z "$l" ] || _card_inherit_refuse "$l"
    [ -z "$inh" ] || printf '%s\n' "$inh" | /usr/bin/grep -v -e "^unknown${CARD_TAB}" -e "^dropped${CARD_TAB}" || true
    exit 0 ;;
  # `<REQ-n> TAB <issue numbers, space-joined> TAB <its criteria, space-joined>` per requirement naming an issue; a
  # file the card refuses exits 2, saying why.
  issues)
    [ "$#" -eq 2 ] || _card_usage "issues takes exactly one requirements file path (got $(( $# - 1 )))"
    [ -f "$2" ] && [ -r "$2" ] || _card_usage "issues: no readable requirements file at '$2'"
    _card_load step1 "$2" || { printf 'card.sh: issues refused — %s\n' "$WCARD_ERR" >&2; exit 2; }
    for _card_l in ${WCARD_RISS[@]+"${WCARD_RISS[@]}"}; do printf '%s\n' "$_card_l"; done
    exit 0 ;;
  sitrep|sitrep-check)
    [ "$#" -eq 2 ] || _card_usage "$1 takes exactly one sheet file; the $([ "$1" = sitrep ] && echo judgment || echo card) comes on stdin (got $(( $# - 1 )))"
    [ -f "$2" ] && [ -r "$2" ] || _card_usage "$1: no readable sheet at '$2'"
    if [ "$1" = sitrep ]; then _card_sitrep "$2" && exit 0; [ $? -eq 64 ] && exit 64; exit 1; fi
    _card_sitrep_load "$2"
    _card_sitrep_why="$(_card_sitrep_check "$(cat)")"
    [ -z "$_card_sitrep_why" ] || { printf '%s\n' "$_card_sitrep_why" | sed 's/^/card.sh: sitrep card refused: /' >&2; exit 1; }
    exit 0 ;;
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
  task-cell)
    [ "$#" -ge 3 ] && [ $(( ($# - 1) % 2 )) -eq 0 ] || _card_usage "task-cell takes <id> <cell> pairs (got $(( $# - 1 )) arguments)"
    shift
    CARD_TITLE_BAD=""
    while [ "$#" -ge 2 ]; do
      _card_title_check task "$1" "$(_card_title cell "$2")"
      _card_sentence_check task "$1" "$(_card_cell_sentence "$2")" "after its title"
      shift 2
    done
    [ -z "$CARD_TITLE_BAD" ] || { printf '%s' "$CARD_TITLE_BAD" >&2; exit 1; }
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
      || { printf 'card.sh: %s: %s\n' "$1" "$(bionic_unloaded "lib/owed.sh, lib/roster.sh and lib/refuse.sh")" >&2; exit 1; }
    _card_early_ctx "$2" || { printf 'card.sh: %s: %s\n' "$1" "$CF_ERR" >&2; exit 1; }
    if declare -F _proof_facts >/dev/null 2>&1; then _proof_facts "$CF_PLAN" >/dev/null 2>&1 || :; _proof_facts_libsum || :; fi
    ! bionic_need plan-read.sh plan_read_hold || plan_read_hold "$CF_PLAN" || :
    if ! _card_early; then printf 'CARD-EARLY — %s\n' "$CARD_EARLY_WHY" >&2; exit "$(refuse_ordinary_exit card-early 1)"; fi
    printf '%s' "$CF_SETTLE" | awk 'NF && !seen[$0]++ { print "settles: " $0 }'
    exit 0 ;;
  step0|step1|step2|step3)
    case "$1" in
      step1|step2|step3) [ "$#" -ge 2 ] || _card_usage "$1 takes exactly one artifact path (got $(( $# - 1 )))" ;;
      *) [ "$#" -eq 2 ] || _card_usage "$1 takes exactly one artifact path (got $(( $# - 1 )))" ;;
    esac
    [ -f "$2" ] && [ -r "$2" ] || _card_usage "$1: no readable artifact at '$2'"
    _card_load "$1" "$2" || _card_usage "$2: ${WCARD_ERR}"
    case "$1" in step1|step2|step3) _card_titles_or_refuse "$1" ;; esac
    [ "$1" != step3 ] || { _card_runnable_or_refuse "$2"; _card_chain_read "$2"; _card_rules_or_refuse "$2"; _card_growth_or_refuse "$2"; }
    if [ "$#" -gt 2 ]; then
      case "$1" in
        step1) shift; _card_step1_view "$@" ;;
        step2) shift; _card_step2_view "$@" ;;
        step3) shift; _card_step3_view "$@" ;;
      esac
      exit 0
    fi
    _card_art="$(_card_artifact_rel "$2")"
    # The ask opens first, so the card prints the answers its record holds.
    _card_owe "${1#step}" "$2"
    case "$1" in
      step0) _card_step0 "$2" ;;
      step1) _card_step1 "$_card_art" "$2" ;;
      step2) _card_step2 "$_card_art" ;;
      step3) _card_step3 "$_card_art" "$2" ;;
    esac
    [ "${CARD_OWED:-}" != yes ] || [ "$1" = step0 ] || owed_unheard >&2 || :
    exit 0 ;;
esac

_card_spec "$1" || _card_usage "unknown row kind '$1'"
[ "$#" -le 1 ] || _card_usage "one row kind at a time (got $#)"

CARD_ROWS=()
while IFS= read -r _card_row || [ -n "${_card_row:-}" ]; do
  [ -n "$_card_row" ] || continue
  CARD_ROWS[${#CARD_ROWS[@]}]="$_card_row"
done

_card_render_batch "$1"

exit 0

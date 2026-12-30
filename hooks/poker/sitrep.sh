# shellcheck shell=bash
# hooks/poker/sitrep.sh — the situation report: the fact sheet, the scorecard, the handoff and the verbs
# landing-report, handoff, decisions, resume and sitrep. A part of hooks/session-poker.sh, which sets every
# global and loads it before any verb runs: functions only, never run by itself.

# The sheet names its words as prose, counted with the noun's number.
bionic_need english.sh english_list
# A size cell's minutes: lib/plan-read.sh `size_minutes`.
bionic_need plan-read.sh plan_row_minutes

# The landings in flight: a `ready` with no later published or returned whose carrier (`<pid>:<start>`) is alive
# by lib/slots.sh's rule. A fact for the next session; nothing here estimates when a landing ends.
handoff_landing_lines() {  # <plan> <root> -> `  - <row> landing from <tree> · ready since <time> · pid <pid>`, one per landing
  local rec now row car tr at e opens nl=$'\n' tb=$'\t'
  rec="$(_wt_proofs_path "$2" "$1" 2>/dev/null)" || return 0
  [ -n "$rec" ] && declare -F _line_entries >/dev/null 2>&1 && line_held "$rec" && bionic_need reader.sh reader_kept_read || return 0
  now="$(sitrep_now)"
  opens="$nl$(reader_kept_read "$1" state '$1 == "row" && (a = line_kv("open")) != "" { print line_kv("row") "\t" a }' 2>/dev/null)"
  while IFS='|' read -r row car tr; do
    [ -n "$row" ] || continue
    at="${opens#*"$nl$row$tb"}"; [ "$at" = "$opens" ] && at="" || at="${at%%"$nl"*}"
    e="$(iso_epoch "$at")"; [ -n "$e" ] || e="$now"
    case "$tr" in "$2"/*) tr="${tr#"$2"/}" ;; esac
    printf '  - %s landing from %s · ready since %s · pid %s\n' "$(clean "$row")" "$(clean "${tr:-—}")" \
      "$(sitrep_clock "$e" "$now")" "$(clean "${car%%:*}")"
  done <<EOF2
$(_line_entries "$rec" "" 2>/dev/null | awk -F'\t' '$1 != "" && $4 == "yes" { print $1 "|" $9 "|" $13 }')
EOF2
}
# The tree from git's porcelain (lib/worktree.sh `_wt_piece_dirt`), every uncommitted path named with what
# happened to it; outside a repository each line says so.
handoff_tree_lines() {  # <root> -> the branch:, head: and uncommitted lines
  local br h dirt
  if ! is_repo "$1"; then
    printf 'branch: none — not a git repository\nhead: none — not a git repository\n'
    printf 'uncommitted: unverified — not a git repository\n'
    return 0
  fi
  br="$(git -C "$1" symbolic-ref --short -q HEAD 2>/dev/null)" || br=""
  printf 'branch: %s\n' "${br:-none — a detached HEAD}"
  h="$(git -C "$1" log -1 --format='%H %s' 2>/dev/null)" || h=""
  printf 'head: %s\n' "${h:-none — no commit yet}"
  dirt="$(_wt_piece_dirt "$1")"
  if [ -z "$dirt" ]; then printf 'uncommitted: none\n'; return 0; fi
  printf 'uncommitted (%s):\n' "$(printf '%s\n' "$dirt" | grep -c .)"
  printf '%s\n' "$dirt" | awk 'NF {
    xy = substr($0, 1, 2); p = substr($0, 4); w = "modified"
    if (xy == "??") w = "untracked"
    else if (xy ~ /U/ || xy == "AA" || xy == "DD") w = "in conflict"
    else if (xy ~ /R/) w = "renamed"
    else if (xy ~ /D/) w = "deleted"
    else if (xy ~ /A/) w = "added"
    print "  - " p " · " w }'
}
# The runs in flight: each runs-folder log with a pid, no exit code, and a live shim (lib/alive.sh `alive_shim`).
handoff_running_lines() {  # <root> -> `  - <run id> · pid <pid> · log <path>`, one per live run
  local log pid id
  for log in "$1"/.bionic/tmp/runs/*.log; do
    [ -f "$log" ] && [ ! -L "$log" ] && [ ! -e "$log.rc" ] || continue
    pid=""; { read -r pid < "$log.pid"; } 2>/dev/null
    alive_shim "$pid" "$log" || continue
    id="${log##*/}"; id="${id%.log}"
    printf '  - %s · pid %s · log %s\n' "$(clean "$id")" "$pid" "$(clean "${log#"$1"/}")"
  done
}
# `handoff_items` is one composed section's items; `handoff_render` prints them as `<indent> TAB <text>`, written
# unfolded, the indent dropped: Summary as its four labelled lines, a missing one `(not given)`; Next numbered; a Finding
# naming no source (a path, a file:line, a URL, a commit) marked `unverified`; others as bullets; empty, `- none.`.
handoff_items() {  # <composed> <section>
  printf '%s\n' "$1" | awk -F'\t' -v s="$2" '$1 == s { sub(/^[^\t]*\t/, ""); print }'
}
handoff_render() {  # <composed> <section> [<step the Summary states>]
  handoff_items "$1" "$2" | awk -v sec="$2" -v step="${3:-}" '
    function sourced(s,   n, w, i, t) {
      if (s ~ /unverified/ || index(s, "(a copied block of ") == 1) return 1
      n = split(s, w, /[ \t]+/)
      for (i = 1; i <= n; i++) {
        t = w[i]; gsub(/^[("'"'"'`<\[]+/, "", t); gsub(/[)"'"'"'`>\],.;:]+$/, "", t)
        if (t ~ /^https?:\/\//) return 1
        if (t ~ /[A-Za-z0-9_.~-]\/[A-Za-z0-9_.-]/) return 1
        if (t ~ /^[A-Za-z0-9_.-]+\.(sh|md|log|json|jsonl|yaml|yml|txt|tsv|csv|py|js|ts|go|rs|toml|state)(:[0-9]+(-[0-9]+)?)?$/) return 1
        if (length(t) >= 7 && length(t) <= 40 && t ~ /^[0-9a-f]+$/ && t ~ /[0-9]/ && t ~ /[a-f]/) return 1
      }
      return 0
    }
    BEGIN { nk = split("Doing Learned Open First", K, " ") }
    sec == "Summary" {
      l = tolower($0)
      for (i = 1; i <= nk; i++) {
        k = tolower(K[i])
        if (index(l, k) == 1 && match(substr($0, length(k) + 1), /^[ \t]*:[ \t]*/) && !(i in V)) V[i] = substr($0, length(k) + RLENGTH + 1)
      }
      next
    }
    sec == "Next" { printf "3\t%d. %s\n", ++n, $0; next }
    sec == "Findings" && !sourced($0) { printf "2\t- %s — unverified\n", $0; n++; next }
    { printf "2\t- %s\n", $0; n++ }
    END {
      if (sec == "Summary") { for (i = 1; i <= nk; i++) printf "2\t- %s: %s\n", K[i], ((i in V) && V[i] != "") ? V[i] : "(not given)"
        if (step != "") printf "2\t- Step: %s\n", step; exit }
      if (n == 0) printf "2\t- none.\n" }'
}
# The register: every ruling and put is a decision round, read from the run's log beside design-ledger.md (a
# path handed to the readers, which no verb writes). An entry is `D<n> · <verb, "<reply>", or <verb> "<reply>"> ·
# <who> <date> · <title>`, `(untitled)` with none. `puts` adds the puts; `times` prints one tab-separated line a
# round, `D<n> verb date clock ampm wait title epoch`, for the clock readers, so the sheet parses no heading.
_sitrep_log_in() {  # <record directory> -> the run's log in it, as the reader names it; nothing when the reader cannot be loaded
  bionic_need reader.sh reader_log_in || return 0
  reader_log_in "$1"
}
_sitrep_ledger_facts() {  # <ledger> -> the reader's ledger answer for the ledger's run, one decision fact per round
  local log plan
  bionic_need reader.sh reader_q_ledger || return 0
  log="$(_sitrep_log_in "${1%/*}")"
  line_held "$log" || return 0
  # The held fold, else the bound run's, else the reader's lists: a fold shared with the command before one of its own.
  if [ -n "${_SITREP_FACTS_PLAN:-}" ] && [ -f "$_SITREP_FACTS_PLAN" ] && [ "$(reader_log "$_SITREP_FACTS_PLAN" 2>/dev/null)" = "$log" ]; then
    ( f="${_SITREP_FACTS:+$_SITREP_FACTS$'\n'}"
      reader_facts() { proof_facts_read "$_SITREP_FACTS_FILE" "$f"; }; reader_q_ledger "$_SITREP_FACTS_PLAN" ); return
  fi
  plan="${POKER_HELD_RUN:-}"
  if [ -n "$plan" ] && [ -f "$plan" ] && declare -F _proof_facts >/dev/null 2>&1 && [ "$(reader_log "$plan" 2>/dev/null)" = "$log" ] \
     && _proof_facts "$plan" >/dev/null 2>&1; then
    ( reader_facts() { proof_facts_read "$_PROOF_HELD_FOLD" "$_PROOF_FACTS"; }
      reader_q_ledger "$plan" ); return
  fi
  reader_kept_read "$log" lists '$1 == "decision" { print "run/v1|ev=decision" substr($0, 9) }'
}
decisions_list() {  # <ledger> [puts|times] -> one line per entry: D<n> · "<reply>" · <who> <date> · <title>, in the ledger's order
  # Each round's UTC instant is put on the local clock by the held zone (`sitrep_date`) in one awk, no process a
  # round; with `times` a line ends with its epoch to the minute, or empty.
  _sitrep_ledger_facts "$1" | _sitrep_epochs | while IFS=$'\t' read -r e l; do
      if [ "$e" != - ]; then
        _sitrep_local "$e" '%Y-%m-%d %-I:%M %p %Z' || _SITREP_LOCAL="$(time_local "$e" '%Y-%m-%d %-I:%M %p %Z')"
        l="${l%|at=*}|at=$_SITREP_LOCAL"$'\t'"$((e - e % 60))"
      fi
      printf '%s\n' "$l"; done | awk -F'|' -v mode="${2:-}" '
    { ep = ""; if ((k = index($0, "\t")) > 0) { ep = substr($0, k + 1); $0 = substr($0, 1, k - 1) } }
    { split("", f); for (i = 2; i <= NF; i++) { e = index($i, "="); f[substr($i, 1, e - 1)] = substr($i, e + 1) } }
    f["ev"] != "decision" { next }
    { v = f["verb"]; at = f["at"]; t = f["title"]; if (t == "") t = "(untitled)"
      date = ""; clock = ""; ap = ""
      if (match(at, /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/)) { date = substr(at, RSTART, RLENGTH); rest = substr(at, RSTART + RLENGTH)
        if (match(rest, /^ [0-9][0-9]?:[0-9][0-9] [AP]M/)) { split(substr(rest, 2, RLENGTH - 1), w, " "); clock = w[1]; ap = w[2] } } }
    mode == "times" { print f["d"] "\t" v "\t" date "\t" clock "\t" ap "\t" f["wait"] "\t" t "\t" (clock == "" ? "" : ep); next }
    v == "put" && mode != "puts" { next }
    { x = v; if ("said" in f) x = (v == "ruled") ? "\"" f["said"] "\"" : v " \"" f["said"] "\""
      print f["d"] " · " x " · " f["by"] " " date " · " t }'
}
# _sitrep_epochs -> each stdin line as `<epoch><TAB><line>`, the epoch of its last `at=` (lib/time.sh `iso2epoch`), else `-`.
_sitrep_epochs() {
  awk "$_PATROL_ISO_AWK"'{ e = -1; s = $0; i = 0
    if (s ~ /\|at=[0-9][0-9][0-9][0-9]-/ && s ~ /Z$/) { while ((j = index(substr(s, i + 1), "|at=")) > 0) i += j; e = iso2epoch(substr(s, i + 4)) }
    print ((e < 0) ? "-" : e) "\t" $0 }'
}
# decisions_rounds <ledger> -> `D<n><TAB><rounds><TAB><ruled|withdrawn|open>` per decision, in order of first entry, by
# the one rule of rounds (lib/owed.sh OWED_ROUNDS_AWK) over the ledger's entries.
decisions_rounds() { bionic_need owed.sh owed_decisions && decisions_list "$1" times | awk -F'\t' "$OWED_ROUNDS_AWK"; }

# decisions_state <plan> <ledger> -> the rounds, a ruled decision whose approval a row still waits on reading open
# (lib/owed.sh `owed_unanswered`): what the person owes, where `decisions_rounds` is what the ledger holds.
decisions_state() { decisions_rounds "$2" | owed_unanswered "$1"; }

# pages_open <plan> <ledger> -> `D<TAB>D<n><TAB><title><TAB><wait line><TAB><put clock>` per open decision, the one
#   reader the sheet and the recap share: the newest put's title, wait line and `h:mm AM|PM`, each empty when none.
pages_open() {
  local led="$2" open
  open="$(decisions_state "$1" "$led" | awk -F'\t' '$3 == "open" { printf "%s ", $1 }')"
  [ -n "$open" ] || return 0
  decisions_list "$led" times | awk -F'\t' -v open="$open" '
    $2 == "put" { t[$1] = $7; w[$1] = $6; k[$1] = ($4 == "" ? "" : $4 " " $5) }
    END { n = split(open, a, " "); for (i = 1; i <= n; i++) printf "D\t%s\t%s\t%s\t%s\n", a[i], t[a[i]], w[a[i]], k[a[i]] }'
}

# pages_owed <pages_open output> -> stdin's owed items with each open decision owed once: the store's item on its key,
# whose prompt states the answers its record holds, else `decide:D<n><TAB>-<TAB>reply to D<n><TAB>D<n> · <title>:
# reply with the option number. <wait line>`. The rest keep the store's order, each key once.
pages_owed() {
  PAGES_OPEN="$1" awk -F'\t' '
    BEGIN { n = split(ENVIRON["PAGES_OPEN"], L, "\n")
      for (i = 1; i <= n; i++) {
        if (split(L[i], f, "\t") < 2 || f[1] != "D") continue
        k = "decide:" f[2]; ord[++m] = k
        item[k] = k "\t-\treply to " f[2] "\t" f[2] " · " f[3] ": reply with your answer" ((f[4] != "") ? ". " f[4] : "")
      } }
    NF && $1 != "" { if ($1 in item) { if (!done[$1]++) print; next } if (!seen[$1]++) print }
    END { for (i = 1; i <= m; i++) if (!done[ord[i]]++) print item[ord[i]] }'
}

# sitrep_chain <plan> <units_rows output> [<weights>] [<units_edges output>] -> `chain<TAB><ids,…><TAB><min>`, `none`
# or `cycle<TAB><ids,…>`, rc 2 unread: the heaviest chain of open tasks, each at its size or its `W<TAB><id><TAB><min>`
# weight, a verify or walk task ahead of every integrate task unless that edge closes a cycle. A task's size is its
# rows' size slot read by `size_minutes`, 0 when it states none.
sitrep_chain() {
  local out n=0 l
  while IFS= read -r l; do n=$((n + 1)); done <<< "$2"  # the writer ceiling: the rows' lines, 1 for none, counted by read (a pattern pass over the bytes grows with their square)
  out="$( { printf '%s\n' "$2" | awk -F'\t' "$_PLAN_MINUTES_AWK"'
    { s = tolower($10); gsub(/[ \t]/, "", s); k = tolower($3); gsub(/[ \t]/, "", k) } s == "pending" || s == "active" {
      printf "U\t%s\t%d\t%s\n", $1, size_minutes($7) + 0, k }'
    printf '%s\n' "${3:-}"
    if [ -n "${4+x}" ]; then printf '%s\n' "$4"; else units_edges "$1" 2>/dev/null; fi | awk -F'\t' 'NF >= 2 { printf "E\t%s\t%s\n", $1, $2 }'
  } | awk -F'\t' '
      function reach(a, b,   st, n, x, m, t, i) {
        delete seen; n = 1; st[1] = a; seen[a] = 1
        while (n > 0) {
          x = st[n--]; if (x == b) return 1
          m = split(adj[x], t, " ")
          for (i = 1; i <= m; i++) if (!(t[i] in seen)) { seen[t[i]] = 1; st[++n] = t[i] }
        }
        return 0
      }
      $1 == "U" { n++; id[n] = $2; sz[$2] = $3; kd[$2] = $4; next }
      $1 == "W" { wt[$2] = $3; next }
      $1 == "E" { ne++; ef[ne] = $2; et[ne] = $3; adj[$2] = adj[$2] " " $3; has[$2 SUBSEP $3] = 1; next }
      END {
        for (i = 1; i <= n; i++) printf "N\t%s\t%d\n", id[i], (id[i] in wt) ? wt[id[i]] : sz[id[i]]
        for (i = 1; i <= ne; i++) printf "E\t%s\t%s\n", ef[i], et[i]
        for (i = 1; i <= n; i++) if (kd[id[i]] == "verify" || kd[id[i]] == "walk")
          for (j = 1; j <= n; j++) if (kd[id[j]] == "integrate") {
            v = id[i]; g = id[j]
            if (v == g || (v SUBSEP g) in has || reach(g, v)) continue
            printf "E\t%s\t%s\n", v, g; adj[v] = adj[v] " " g; has[v SUBSEP g] = 1
          }
      }' | units_chain "$n" 2>&1 )"
  case "$out" in
    chain$'\t\t'*) printf 'none\n' ;;
    chain$'\t'*) printf '%s\n' "${out%%$'\n'*}" ;;
    *'cycle among: '*) out="${out##*cycle among: }"; out="${out%%$'\n'*}"; printf 'cycle\t%s\n' "${out// /,}" ;;
    *) return 2 ;;
  esac
}

# sitrep_close_weights <units_rows output> <now epoch> <ratio n/d> <held tokens> <launches> -> `W<TAB><id><TAB><min>`
# per open task, `A<TAB><min><TAB><id>` the longest remaining running task (0 and no id with none), `H<TAB><id>` per
# task held on you. A build task is scaled by the ratio, others and a held task at face value; a running task weighs
# what it has left since its first launch, never under its cadence (else 15 min). Whole minutes, half up.
sitrep_close_weights() {
  { printf '%s\n' "$1" | awk -F'\t' "$_PLAN_MINUTES_AWK"'NF >= 10 { s = tolower($10); gsub(/[ \t]/, "", s); k = tolower($3); gsub(/[ \t]/, "", k)
      z = size_minutes($7) + 0; t = $2; gsub(/^[ \t]+|[ \t]+$/, "", t); print "U\t" $1 "\t" t "\t" k "\t" z "\t" s }'
    printf '%s\n' "$4" | awk 'NF { print "L\t" $0 }'
    printf '%s\n' "$5" | awk -F'\t' 'NF >= 2 { print "N\t" $1 "\t" $2 "\t" $3 }'
  } | awk -F'\t' -v now="$2" -v ratio="$3" "$(_sitrep_label_awk)"'
      BEGIN { split(ratio, r, "/"); sc = (r[2] + 0 > 0) ? r[1] / r[2] : 1 }
      $1 == "U" { n++; id[n] = $2; stp[n] = $3; kd[n] = $4; sz[n] = $5 + 0; st[n] = $6; at[$2] = n; next }
      $1 == "L" { held[$2] = 1; next }
      $1 == "N" { la[$2] = $3 + 0; if ($4 != "") cad[$2] = $4 + 0; next }
      END {
        a = 0; aid = ""
        for (i = 1; i <= n; i++) {
          if (st[i] != "pending" && st[i] != "active") continue
          h = (label(id[i]) in held)
          w = sz[i] * ((kd[i] == "build" && !h) ? sc : 1)
          if (st[i] == "active") {
            el = ((id[i] in la) && la[id[i]] <= now) ? (now - la[id[i]]) / 60 : 0
            c = ((id[i] in cad) && cad[id[i]] > 0) ? cad[id[i]] / 60 : 15
            w -= el; if (w < c) w = c
          }
          w = int(w + 0.5)
          printf "W\t%s\t%d\n", id[i], w
          if (h) hl = hl id[i] "\n"
          if (st[i] == "active" && w > a) { a = w; aid = id[i] }
        }
        printf "A\t%d\t%s\n", a, aid
        n = split(hl, hh, "\n"); for (i = 1; i <= n; i++) if (hh[i] != "") printf "H\t%s\n", hh[i]
      }'
}

decision_writers() {
  bionic_need fill.sh fill_held_ids || return 0
  fill_held_ids "$1" "$(units_rows "$1" 2>/dev/null | awk -F'\t' 'tolower($10) !~ /landed|dropped/ { print $1 }')" | cut -f1
}

# The wait line: what answering in an hour rather than now moves, from `decision_waiters`, so the line and the sheet
# agree. A waiter on the longest chain, the release or the merge moves the close; one off it starts an hour later. The
# waiters whose writer is open end it: `1 writer waits: T3.`
decision_wait() {  # <plan> <D<n>> [<root>] [<rows the put names>] [<live writers, one a line>] -> one sentence
  local rows waits chain cids w line="" live=" ${5:-}"
  rows="$(units_rows "$1" 2>/dev/null)"
  waits="$(decision_waiters "${@:1:4}")"
  if [ -z "$rows" ] && [ -z "$waits" ]; then printf 'Answered now or in an hour, no task moves: the plan has no task yet.\n'; return 0; fi
  chain="$(sitrep_chain "$1" "$rows")" || chain=unread
  cids=""; case "$chain" in chain$'\t'*) cids="${chain#chain$'\t'}"; cids="${cids%%$'\t'*}" ;; esac
  live="${live//$'\n'/ } "
  w="$(printf '%s\n' "$waits" | awk -v l="$live" 'NF && index(l, " " $0 " ") { n++; o = o (n > 1 ? ", " : "") $0 }
    END { if (n) printf "%d writer%s %s: %s.", n, (n > 1) ? "s" : "", (n > 1) ? "wait" : "waits", o }')"
  case "$chain" in
    cycle*) line="The predicted close is unknown: a cycle among ${chain#cycle$'\t'}." ;;
    unread) line="The predicted close is unknown: the chain could not be read." ;;
  esac
  [ -n "$line" ] || line="$(printf '%s\n' "$waits" | awk -v c=",$cids," "$_ENGLISH_AWK"'
    function list(a, m) { return english_join(a, m, m) }
    $0 == "release" || $0 == "merge" { hd[++hn] = "the " $0; next }
    NF { if (index(c, "," $0 ",")) on[++a] = $0; else off[++b] = $0 }
    END {
      if (a) { printf "Answered in an hour rather than now, the predicted close moves an hour later: %s %s on the longest chain and %s on it", list(on, a), (a > 1) ? "are" : "is", (a > 1) ? "wait" : "waits"
               m = 0; for (i = 1; i <= hn; i++) also[++m] = hd[i]; for (i = 1; i <= b; i++) also[++m] = off[i]
               if (m) printf "; %s also %s on it", list(also, m), (m > 1) ? "wait" : "waits"; printf ".\n" }
      else if (hn) { printf "Answered in an hour rather than now, the predicted close moves an hour later: %s %s on it", list(hd, hn), (hn > 1) ? "wait" : "waits"
               if (b) printf "; %s also %s on it", list(off, b), (b > 1) ? "wait" : "waits"; printf ".\n" }
      else if (b) printf "Answered in an hour rather than now, %s %s an hour later and the predicted close holds: %s off the longest chain.\n", list(off, b), (b > 1) ? "start" : "starts", (b > 1) ? "they are" : "it is"
      else printf "Answered now or in an hour, nothing moves: no task waits on it.\n" }')"
  printf '%s%s\n' "$line" "${w:+ $w}"
}

# sitrep_approval_waits <plan> -> `<row><TAB><name>` per approval a row waits on, once each, by lib/plan-read.sh
# `plan_read_waits`; every reader here of what waits on an approval asks this.
sitrep_approval_waits() {
  bionic_need plan-read.sh plan_read_waits
  plan_read_waits "$1" 2>/dev/null | awk -F'\t' '$2 == "wait" && index($3, "approval:") == 1 && !s[$1, $3]++ { print $1 "\t" substr($3, 10) }'
}

# sitrep_approval_rows <plan> <units_rows output> <name> -> the rows not landed or dropped that wait on approval:<name>
sitrep_approval_rows() {
  { printf '%s\n' "$2" | awk -F'\t' '{ s = tolower($10); gsub(/[ \t]/, "", s) } s == "landed" || s == "dropped" { print $1 }'
    printf '\034\n'; sitrep_approval_waits "$1"; } | awk -F'\t' -v k="$3" '$0 == "\034" { w = 1; next } !w { gone[$1] = 1; next }
    $2 == k && !($1 in gone) { print $1 }'
}

# What waits on D<n>: each task not landed or dropped that reads `approval:D<n>` or that the newest put holds (with
# <rows>, those instead), a landed review too while it owes a read (units.sh `units_live_held`); the release, while the
# newest release approval page puts D<n>; the merge, while a held merge names D<n> as a whole word.
decision_waiters() {  # <plan> <D<n>> [<root>] [<rows>] -> one line per waiter: task ids, then `release`, then `merge`
  local root dir page rows held id s
  rows="$(units_rows "$1" 2>/dev/null)"
  root="${3:-}"; [ -n "$root" ] || root="$(project_root "${1%/*}" 2>/dev/null)"
  if [ $# -ge 4 ]; then held="$4"
  else held="$(bionic_need owed.sh owed_held_by && owed_held_by "$1" | awk -v d="$2" '$2 == d { printf "%s ", $1 }')"
  fi
  { sitrep_approval_rows "$1" "$rows" "$2"
    printf '%s\n' "$rows" | awk -F'\t' -v h=" ${held:-} " '{ s = tolower($10); gsub(/[ \t]/, "", s) } s != "dropped" && index(h, " " $1 " ") { print $1 "\t" s }' \
      | while IFS=$'\t' read -r id s; do [ "$s" != landed ] || { units_live_held "$1" "$id" >/dev/null; [ $? = 1 ]; } || continue; printf '%s\n' "$id"; done
  } | awk 'NF && !s[$0]++'
  [ -n "$root" ] || return 0
  if declare -F docs_root >/dev/null 2>&1 && declare -F proof_plan_slug >/dev/null 2>&1; then
    dir="$(docs_root "$root")/record/$(proof_plan_slug "$1")"
    # The newest page by its time of writing, as the reply verb finds it.
    # shellcheck disable=SC2012  # page names are release-approval-<hex>[-<n>].md, or the old stem's, no blank or line break in any
    page="$(ls -t "$dir"/release-approval-*.md "$dir/$RR_OLD_VERB"-*.md 2>/dev/null | head -1)"
    if [ -n "$page" ] && [ ! -L "$page" ] && awk -v d="$2" -v old="$RR_OLD_VERB/v1|dec=" '
        index($0, "release-approval/v1|dec=") == 1 || index($0, old) == 1 { k = $0; sub(/^.*\|key=/, "", k); sub(/\|.*$/, "", k); sub(/^[^:]*:/, "", k)
          if (k == d) { y = 1; exit } }
        END { exit !y }' "$page" 2>/dev/null; then
      printf 'release\n'
    fi
  fi
  if declare -F owed_list_plan >/dev/null 2>&1 && owed_list_plan "$1" "$root" 2>/dev/null | awk -F'\t' -v d="$2" '
      function names(s,   r) { r = "(^|[^A-Za-z0-9])" d "([^0-9]|$)"; return s ~ r }
      $1 == "hold:merge" && (names($3) || names($4)) { y = 1 } END { exit !y }'; then
    printf 'merge\n'
  fi
  return 0
}

# decisions_all <docs root> -> every run's entries keyed `<wave> `, in slug order, each wave's ADRs after them as
# `ADR-<n> · <status> · <title>`, keyed by frontmatter `wave:` or their directory. The status is the frontmatter's
# `status:`; a record whose header states none states it in its body, on its first `Status:` line (bold or not) or as
# the first line under a `Status` heading, and of that the words before the first bracket, comma, semicolon or full
# stop are its status, since what follows is the date and who ratified it.
decisions_all() {
  local docs="$1" f slug out tab
  tab="$(printf '\t')"
  {
    for f in "$docs"/record/*/; do
      f="$(_sitrep_log_in "${f%/}")"
      line_held "$f" || continue
      slug="${f%/*}"; slug="${slug##*/}"
      out="$(decisions_list "${f%/*}/design-ledger.md")"
      [ -z "$out" ] || printf '%s\n' "$out" | awk -v s="$slug" '{ printf "%s\t1\t%06d\t%s %s\n", s, NR, s, $0 }'
    done
    find "$docs/adrs" -maxdepth 2 -type f -name 'adr-*.md' 2>/dev/null | while IFS= read -r f; do
      [ -L "$f" ] && continue
      awk -v d="$(basename "$(dirname "$f")")" '
        { sub(/\r$/, "") }
        NR == 1 && $0 == "---" { fm = 1; next }
        fm && $0 == "---" { fm = 0; next }
        fm && index($0, "wave:") == 1 { w = $0; sub(/^wave:[ \t]*/, "", w); next }
        fm && index($0, "status:") == 1 { st = $0; sub(/^status:[ \t]*/, "", st); next }
        !fm && h == "" && index($0, "# ") == 1 { h = substr($0, 3) }
        !fm && bst == "" {
          s = $0; gsub(/\*/, "", s); sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s)
          if (under) { if (s ~ /^#/) under = 0; else if (s != "") bst = s; next }
          hd = sub(/^#+[ \t]+/, "", s); ls = tolower(s)
          if (ls ~ /^status:?$/ && (hd || ls == "status:")) under = 1
          else if (index(ls, "status:") == 1) bst = substr(s, 8)
        }
        END {
          if (h == "") exit
          num = "ADR-?"; if (match(h, /^ADR-[0-9]+/)) num = substr(h, 1, RLENGTH)
          t = h; sub(/^ADR-[0-9]+[ \t]*(—|:)[ \t]*/, "", t)
          if (st == "" && bst != "") {
            st = bst; if (match(st, /[(,;]|\.([ \t]|$)/)) st = substr(st, 1, RSTART - 1)
            sub(/^[ \t]+/, "", st); sub(/[ \t]+$/, "", st)
          }
          if (w == "") w = d; if (st == "") st = "(no status)"
          printf "%s\t2\t%s\t%s %s · %s · %s\n", w, num, w, num, st, t
        }' "$f" 2>/dev/null
    done
  } | LC_ALL=C sort -t "$tab" -k1,1 -k2,2n -k3,3 | cut -f4-
}
# A number in a grant's words: digits, `,` grouping thousands, joined to no letter, digit or `-` (an id holds none).
_SITREP_NUM_AWK='
  function sitrep_num(w) {
    sub(/[.,;:!?)]+$/, "", w)
    if (w !~ /^[0-9]+$/ && w !~ /^[0-9][0-9]?[0-9]?(,[0-9][0-9][0-9])+$/) return ""
    gsub(/,/, "", w); sub(/^0+/, "", w); return w == "" ? "0" : w
  }
  function sitrep_nums(s,   out, pre, run, n) {
    while (match(s, /[0-9][0-9,]*/)) {
      pre = RSTART > 1 ? substr(s, RSTART - 1, 1) : ""; run = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
      sub(/,+$/, "", run)
      if (pre ~ /[A-Za-z-]/ || substr(s, 1, 1) ~ /[A-Za-z-]/ || (n = sitrep_num(run)) == "") continue
      out = out " " n
    }
    return out
  }'
# sitrep_number <words> <n> -> <n>'s number, 0; 1 it stands not in <words>; 2 <n> is none.
sitrep_number() {
  SITREP_N="${2:-}" SITREP_W="${1:-}" LC_ALL=C awk "$_SITREP_NUM_AWK"'BEGIN { n = sitrep_num(ENVIRON["SITREP_N"]); if (n == "") exit 2
    if (!index(sitrep_nums(ENVIRON["SITREP_W"]) " ", " " n " ")) exit 1; print n }'
}
# The red table reads the transcripts of the run's sessions (lib/binding.sh `bind_sessions`, in bind order, then this
# one) and their agents', for the Bash calls the CLI marked failed. A `- session:` line is plan text a hand can append,
# so each is read only when a binding act wrote it, `.bionic/tmp/loaded-<sid>.state` stands under this root, and its
# transcript is `<config>/projects/<slug>/<sid>.jsonl` for this root's slug or its load record's start cwd, by
# equality, no link.
_sitrep_loaded() {  # <sid> <root> -> the load record's path; 1 none
  local f="${2:-}/.bionic/tmp/loaded-${1:-}.state"
  [ -n "${1:-}" ] && [ -n "${2:-}" ] && [ -f "$f" ] && [ ! -L "$f" ] || return 1
  printf '%s' "$f"
}
# _sitrep_names <sid> <root> -> the project folder names its transcript may sit under: this root's, then its start cwd's.
_sitrep_names() {
  local rec cwd a b=""
  a="$(project_slug "${2:-}")" || a=""
  if rec="$(_sitrep_loaded "${1:-}" "${2:-}")"; then
    cwd="$(sed -n 's/^cwd=//p' "$rec" 2>/dev/null | head -1)"
    [ -z "$cwd" ] || b="$(project_slug "$cwd")" || b=""
  fi
  [ -z "$a" ] || printf '%s\n' "$a"
  [ -z "$b" ] || [ "$b" = "$a" ] || printf '%s\n' "$b"
}
_sitrep_transcript() {  # <sid> <root> -> its transcript's path; 1 none
  local sid="${1:-}" s f
  case "$sid" in ''|*[!A-Za-z0-9_-]*) return 1 ;; esac
  while IFS= read -r s; do
    f="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects/$s/$sid.jsonl"
    if [ -n "$s" ] && [ -f "$f" ] && [ ! -L "$f" ]; then printf '%s' "$f"; return 0; fi
  done <<SITREP_NAMES
$(_sitrep_names "$sid" "${2:-}")
SITREP_NAMES
  return 1
}
# sitrep_transcripts <plan> <root> -> each transcript the red table reads, each followed by its agents' (lib/stop.sh
# `_sg_subagents_dir`), one a line.
sitrep_transcripts() {
  local me="" rec="" sid tx f
  bionic_need detect.sh project_slug && bionic_need stop.sh _sg_subagents_dir || return 2
  me="$(session_id 2>/dev/null)" || me=""
  rec="$(bind_sessions "$1" "$2" 2>/dev/null)" || rec=""
  { [ -z "$rec" ] || printf '%s\n' "$rec"; [ -z "$me" ] || printf '%s\n' "$me"; } \
    | awk -v me="$me" '$0 == me " (no binding act)" { $0 = me } !s[$0]++' | while IFS= read -r sid; do
    case "$sid" in ''|*[!A-Za-z0-9_-]*) continue ;; esac
    _sitrep_loaded "$sid" "$2" >/dev/null && tx="$(_sitrep_transcript "$sid" "$2")" && [ -r "$tx" ] || continue
    printf '%s\n' "$tx"
    for f in "$(_sg_subagents_dir "$tx")"/*.jsonl; do
      if [ -f "$f" ] && [ ! -L "$f" ]; then printf '%s\n' "$f"; fi
    done
  done
}
# sitrep_failed <transcript>... -> per Bash call the CLI marked an error, NUL-terminated, fields joined by 0x1f: the exit
# (or -), 1 interrupted else 0, the command, the result. grep keeps the lines jq need parse: one read of the bytes.
sitrep_failed() {
  [ "$#" -gt 0 ] || return 0
  command -v jq >/dev/null 2>&1 || return 2
  LC_ALL=C grep -hF -e '"name":"Bash"' -e '"is_error":true' -- "$@" 2>/dev/null | jq -njR '
    def text: if type == "string" then . elif type == "array" then [.[] | objects | .text? | strings] | join("\n") else "" end;
    foreach (inputs | fromjson? | objects) as $e ({};
      if $e.type == "assistant" then
        reduce ($e.message.content[]? | objects | select(.type == "tool_use" and .name == "Bash")) as $u
          (.; .[($u.id // "") | tostring] = (($u.input.command // "") | tostring))
      else . end;
      . as $ids
      | if $e.type == "user" then
          $e.message.content[]? | objects | select(.type == "tool_result" and .is_error == true)
          | (.tool_use_id // "" | tostring) as $id | select($ids | has($id))
          | (.content | text) as $t
          | [(($t | capture("^Exit code (?<c>[0-9]+)") | .c) // "-"),
             (if ($t | test("^\\[(Request|Tool call) interrupted")) or ([$e.toolUseResult | objects | .interrupted == true] | any) then "1" else "0" end),
             $ids[$id], $t] | join("\u001f") + "\u0000"
        else empty end)'
}
# The red table: a failed Bash call of the run's sessions and agents (`sitrep_failed`) counts under the
# first row whose test it meets, so the order is the rule. A row is
# `<kind>|<value its test reads>|<the test>`; a test reads the text, the exit, the interruption and the result, and a
# pipe by its last segment.
SITREP_RED_TABLE='refusal|PreToolUse:Bash hook error;bionic: |the failure came from a hook: the result text starts PreToolUse:Bash hook error, or with the bionic: words a hook denies with
killed|128|exit 128+n (137, 143, 130), or the call interrupted
meant-to-fail|red|the text runs the door with a meant-to-fail declaration (BIONIC_EXPECT=red), and the exit says the suite passed (1, through the shim)
red-suite|suite|the text runs the door or a suite without a declaration, and the exit is 1
ordinary|BIONIC_ORDINARY_TABLE|the last segment is a bionic verb and the exit is in the ordinary set of that verb, with its word in the output: a row of BIONIC_ORDINARY_TABLE, its command, code and words
check|grep diff cmp test [ ls find ps pgrep|the last segment of the pipeline or list is a check: grep, diff, cmp, test/[, ls, find, ps, pgrep, and the exit is 1
not-run|126 127 128|git exit 128, command not found 127, not executable 126
other|-|anything else'

# _sitrep_red_segs -> SR_FLAST, SR_FX's last segment, and SR_FCLASS, its lib/cmd-class.sh class; once a command.
_sitrep_red_segs() {
  local l
  [ "$SR_FSEG" = no ] || return 0
  l="$(cmd_class_lines "$SR_FX" 2>/dev/null)"
  cmd_class_pick "$l"; SR_FCLASS="$CMD_CLASS_PICKED"
  l="${l##*$'\n'}"; SR_FLAST="${l#*	}"; SR_FSEG=yes
}

# _sitrep_red_runs <ordinary table command> <segment> -> 0 when the segment runs it, its fixed words in order;
# <…>, […] and ... stand for what the caller typed.
_sitrep_red_runs() {
  local w t i=0 ws toks
  [ -n "$2" ] || return 1
  read -r -a ws <<< "$1"; read -r -a toks <<< "$2"
  for w in "${ws[@]}"; do
    case "$w" in '<'*|'['*|'...') continue ;; esac
    while [ "$i" -lt "${#toks[@]}" ]; do
      t="${toks[$i]}"; i=$((i + 1))
      case "$t" in "$w"|*/"$w") continue 2 ;; esac
    done
    return 1
  done
}

# _sitrep_red_meets <kind> <value> -> 0 when the command in SR_FC, SR_FI, SR_FX and SR_FT meets that row's test.
_sitrep_red_meets() {
  local v c w ws
  case "$1" in
    refusal) ws="$2"; while [ -n "$ws" ]; do v="${ws%%;*}"; case "$SR_FT" in "$v"*) return 0 ;; esac
               [ "$ws" != "$v" ] || break; ws="${ws#*;}"; done ;;
    killed) [ "$SR_FI" = 1 ] || { [ "$SR_FC" != - ] && [ "$SR_FC" -gt "$2" ]; }; return ;;
    meant-to-fail) [ "$SR_FC" = 1 ] && [ "$(cmd_expect "$SR_FX")" = "$2" ]; return ;;
    red-suite) [ "$SR_FC" = 1 ] && _sitrep_red_segs && [ "$SR_FCLASS" = "$2" ]; return ;;
    ordinary)
      while IFS='|' read -r _ v c w _; do
        [ "$c" = "$SR_FC" ] && [ -n "$w" ] && case "$SR_FT" in *"$w"*) _sitrep_red_segs; _sitrep_red_runs "$v" "$SR_FLAST" && return 0 ;; esac
      done <<< "${!2}" ;;
    check) [ "$SR_FC" = 1 ] && _sitrep_red_segs && [ -n "$SR_FLAST" ] || return 1
      read -r -a ws <<< "$SR_FLAST"
      for v in "${ws[@]}"; do case "$v" in [A-Za-z_]*=*|'!'|'{'|'('|then|do|else) continue ;; esac; break; done
      case " $2 " in *" ${v##*/} "*) return 0 ;; esac ;;
    not-run) case " $2 " in *" $SR_FC "*) return 0 ;; esac ;;
    other) return 0 ;;
  esac
  return 1
}

# sitrep_red_count <plan> -> `<n>: <kind> <n>, …` in the table's order, or `not measured: …` with no readable
# transcript. A command no row claims counts in <n> alone.
sitrep_red_count() {
  local rec i m=0 n=0 k v out="" line plan="$1"
  local -a kinds vals counts
  if ! bionic_need cmd-class.sh cmd_expect || ! bionic_need refuse.sh refuse_ordinary; then
    printf 'not measured: lib/cmd-class.sh or lib/refuse.sh cannot be loaded'; return 0
  fi
  # the transcripts as positional parameters: an empty array is unbound under set -u in bash 3.2
  set --
  while IFS= read -r line; do [ -z "$line" ] || set -- "$@" "$line"; done <<< "$(sitrep_transcripts "$plan" "$(cd "$(project_root "$PWD")" 2>/dev/null && pwd -P)" 2>/dev/null)"
  if [ "$#" -eq 0 ]; then printf "not measured: no transcript of the run's sessions can be read"; return 0; fi
  while IFS='|' read -r k v _; do kinds[$m]="$k"; vals[$m]="$v"; counts[$m]=0; m=$((m + 1)); done <<< "$SITREP_RED_TABLE"
  while IFS= read -r -d '' rec; do
    SR_FC="${rec%%$'\x1f'*}"; rec="${rec#*$'\x1f'}"; SR_FI="${rec%%$'\x1f'*}"; rec="${rec#*$'\x1f'}"
    SR_FX="${rec%%$'\x1f'*}"; SR_FT="${rec#*$'\x1f'}"; SR_FSEG=no; n=$((n + 1))
    for ((i = 0; i < m; i++)); do
      if _sitrep_red_meets "${kinds[$i]}" "${vals[$i]}"; then counts[$i]=$((counts[$i] + 1)); break; fi
    done
  done < <(sitrep_failed "$@")
  for ((i = 0; i < m; i++)); do out="${out:+$out, }${kinds[$i]} ${counts[$i]}"; done
  printf '%s: %s' "$n" "$out"
}
# THE SCORECARD. `landing-report --scorecard [<plan>]` prints, each value beside its target and `unverified` when the
# record cannot compute it:
#   human stops (autonomous half): <n> · target 1
#   agent minutes after the final reply: <n> · target 0
#   widest landing ready→landed: <row> <m> min · target < <LINE_LANDING_BAR>
#   human-wait minutes: <n> · no target (the user's)
#   asks put to you: <n> · <m> min
# then `pace:`, `correctness:` and `waste:` from `sitrep_gather`. Stops are the register's rounds of step cards,
# amendments, the release and decisions opened after `approved-by:`; human-wait their open-to-close minutes;
# agent minutes run from the merge approval to the last launch; asks join overlapping spans once, a waiver counting
# from the page that put it. Read-only, and read before close-out wipes .bionic/tmp.
scorecard_report() {  # <plan> <project root> -> the eight lines; rc 0
  local plan="$1" root="$2" start reg rounds stops="unverified" wait="unverified" merge_at agent="unverified" widest asks="unverified"
  start="$(sitrep_approved_at "$plan")"
  reg="$(reader_q_log "$plan" --ev ask 2>/dev/null | reader_ask_rounds -)" || reg=""
  if [ -n "$start" ] && [ -n "$reg" ]; then
    rounds="$(owed_stops "$plan")"
    stops="${rounds%%	*}"; wait="${rounds#*	}"
    asks="$( { sitrep_card_puts "$plan" "$root" | awk -F'\t' '{ print "P\t" $1 "\t" $2 }'
        printf '%s\n' "$reg" | OWED_P='^(approve:step[0-9]+([.]amend)?|approve:amend|approve:release|decide:D[0-9]+|waive:.+)$' awk -F'|' "$_READER_AWK"'
          function round(k, r, st, o, c) { print "R\t" k "\t" r "\t" st "\t" o "\t" c }'"$_OWED_ROUND_AWK"
      } | awk -F'\t' -v s="$start" -v now="$(sitrep_now)" "$_PATROL_ISO_AWK"'
      function norm(x) { if (length(x) == 17 && substr(x, 17, 1) == "Z") return substr(x, 1, 16) ":00Z"; return x }
      function ep(x) { return (x == "" || x == "-") ? -1 : iso2epoch(norm(x)) }
      $1 == "P" { x = ep($3); if (x >= 0 && (!($2 in pt) || x < pt[$2])) pt[$2] = x; next }
      { k = $2; o = ep($5); e = ($4 == "open") ? now + 0 : ep($6) }
      index(k, "waive:") == 1 { if (!(k in pt) || pt[k] >= e) next; if (pt[k] > o) o = pt[k] }
      o < 0 { if (e > s) { c++; untimed = 1 } next }
      o > s { c++; if (e < o) untimed = 1; else { n++; bs[n] = o; be[n] = e } }
      END {
        for (i = 2; i <= n; i++) { x = bs[i]; y = be[i]; for (j = i - 1; j >= 1 && bs[j] > x; j--) { bs[j + 1] = bs[j]; be[j + 1] = be[j] } bs[j + 1] = x; be[j + 1] = y }
        ce = -1; for (i = 1; i <= n; i++) { if (bs[i] > ce) { t += be[i] - bs[i]; ce = be[i] } else if (be[i] > ce) { t += be[i] - ce; ce = be[i] } }
        printf "%d · %s\n", c, untimed ? "unverified" : sprintf("%d min", t / 60 + 0.5) }')"
  fi
  merge_at="$(sitrep_approved_at "$plan" merge)"
  if [ -n "$merge_at" ] && [ -n "$(handoff_dispatches_since "$plan" "$root/.bionic/tmp" "")" ]; then
    agent="$(handoff_dispatches_since "$plan" "$root/.bionic/tmp" "" | awk -F'\t' -v m="$merge_at" "$_PATROL_ISO_AWK"'
      { e = iso2epoch($2); if (e > m && e - m > d) d = e - m }
      END { printf "%d\n", (d % 60 ? int(d / 60) + 1 : d / 60) }')"
  fi
  widest="$(landing_report "$(_wt_proofs_path "$root" "$plan")" "$root" yes 2>/dev/null | awk "$_LINE_FIELDS_AWK"'
    NR > 1 && $2 == "queue" { m = line_kv("minutes"); if (m != "" && m != "-" && (b == "" || m + 0 > b + 0)) { b = m; r = $1 } }
    END { if (b != "") print r " " b " min" }')"
  sitrep_gather "$plan" "$root" sheet 2>/dev/null
  printf 'human stops (autonomous half): %s · target 1\n' "${stops:-unverified}"
  printf 'agent minutes after the final reply: %s · target 0\n' "$agent"
  printf 'widest landing ready→landed: %s · target < %s\n' "${widest:-unverified}" "$(b="$(sitrep_bar)"; printf '%s' "${b:-unverified}")"
  printf "human-wait minutes: %s · no target (the user's)\n" "${wait:-unverified}"
  printf 'asks put to you: %s\n' "${asks:-unverified}"
  printf 'pace: %s\ncorrectness: %s\nwaste: %s\n' "${SG_PACE:-unverified}" "${SG_CORRECT:-unverified}" "${SG_WASTE:-unverified}"
  return 0
}

# THE FACT SHEET. `sitrep [<plan>]` prints every fact the model needs and nothing that judges: the model weighs them
# and tells the user where the run stands in its own words, never the sheet (skills/sitrep/SKILL.md reads each key).
# The head, then one `<key>: <value>` a line, in this order:
#   run.release · run.name · run.wave · run.now · run.step · run.project · run.started · run.last-landing · run.goal
#   step: n=<0-9> name=<name> state=<done|running|pending> tasks=<k>
#   task: id=<Tn> step=<n> state=<done|running|held|failed|pending> desc=<title> note=<few words or ->
#   clock.* · work.* · stops.* · pace.* · close.* · tests.* · reviews · findings.open · turn ends out of time · waste.*   (`sitrep_sheet`)
#   run.so-far: … · own: id= title= cause= adds=<minutes> · goal: name= status= measure= [for=] · ask: key= holds= title= raised= blocks= waits=, then ask-closes: key= command= · review: …
# A list line's fields keep their order, a value running to the next ` <name>=`. A measured line is `<key>: <value> —
# <what it measures> · unit: <unit> · source: <source>`, the close's `basis:` in place of its source. `--line` prints
# the Patrol's status from the same facts. Tasks: done by landing time, in flight by place on the line, the rest in
# dependency order saying all they wait on. Sized minutes are never set against the wall clock. A value the record
# cannot compute is `-` or words; clocks are local, 12-hour; now is BIONIC_NOW_EPOCH when set.
SITREP_SHEET_HEAD="sheet/v1 — facts for the model; tell the user where the run stands in your own words, never this sheet"
SITREP_STEP_NAMES="Configure Scope Design Plan Implement Verify Review Document Integrate Close-out"

# _sitrep_label_awk -> the awk source of `label(id)`: a task's label, the row's step, a slash and its id without the
# T, from `at[id]` and `stp[index]`; an unknown id as it stands. Every place naming a task to the user uses it.
_sitrep_label_awk() {
  printf '%s' '
    function label(w) {
      if (!(w in at)) return w
      return (stp[at[w]] == "" ? "-" : stp[at[w]]) "/" ((substr(w, 1, 1) == "T") ? substr(w, 2) : w)
    }'
}

# _SITREP_QUEUE_AWK: `queue_word(candidate, outcome)`, how an open landing stands: `in its landing` once it holds a
# candidate, `stalled in its landing` when stalled, else `queued`. The sheet's row notes and the status line both say it.
_SITREP_QUEUE_AWK='
  function queue_word(c, o) {
    if (c == "-" || c == "") return "queued"
    return (o == "stalled") ? "stalled in its landing" : "in its landing"
  }'

# _SITREP_LANDED_AWK: `landed_take(<published fact>)`, which sets `land[row]`, the epoch of the row's newest publication,
# and `hand[row]`, 1 when that landing was by hand. The sheet's task rows and the status line both read it, each field
# through `line_kv_of` of lib/fields.sh (`_LINE_FIELDS_AWK` goes ahead of it).
_SITREP_LANDED_AWK='
  function landed_take(s,   r, e) { r = line_kv_of(s, "row"); e = ep(line_kv_of(s, "at")); if (r == "" || e < 0) return; land[r] = e; hand[r] = (line_kv_of(s, "kind") == "hand") }'

# _sitrep_entries <record> -> the open landings in record order as `_line_entries` prints them, the tick's own read of
# them when it has made one; nothing when the log is not held.
_sitrep_entries() {
  if [ "${TICK_CARRIERS_READ:-}" = yes ]; then printf '%s\n' "${TICK_ENTRIES:-}"; return 0; fi
  bionic_need line.sh _line_entries && line_held "$1" || return 0
  _line_entries "$1" "" 2>/dev/null
}

# sitrep_queue_says <record> <plan> <units_rows output> -> the status mode's one read of the task rows: per row not
# dropped `R<TAB>L` when landed, else `R<TAB>P`; then `T<TAB>` and the status line's tail:
# the landings in progress, the landings queued in record order and the last landed, by the sheet's labels and words,
# empty for none. One program reads the entries, the task rows and the published facts; with the facts unread, no tail.
sitrep_queue_says() {
  local ent rows="$3" tail=1
  _sitrep_facts_at "$2" || { tail=0; _PROOF_FACTS_FILE=""; _PROOF_FACTS_TEXT=""; }
  ent="$(_sitrep_entries "$1")"
  { [ -z "$ent" ] || printf 'E\t%s\n' "${ent//$'\n'/$'\n'E$'\t'}"
    [ -z "$rows" ] || printf 'U\t%s\n' "${rows//$'\n'/$'\n'U$'\t'}"
    proof_facts_read "$_PROOF_FACTS_FILE" "$_PROOF_FACTS_TEXT"
  } | LC_ALL=C awk -F'\t' -v tail="$tail" "$(_sitrep_label_awk)$_LINE_FIELDS_AWK$_PATROL_ISO_AWK$_SITREP_EPOCH_AWK$_SITREP_QUEUE_AWK$_SITREP_LANDED_AWK"'
    function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
    function say(t) { out = out (out == "" ? "" : " · ") t }
    line_kv_of($0, "ev") == "published" { landed_take($0); next }
    $1 == "U" && NF >= 11 { s = tolower(trim($11)); if (s == "dropped") next; n++; id[n] = trim($2); at[id[n]] = n; stp[n] = trim($3); st[n] = s
      print "R\t" ((s == "landed") ? "L" : "P") }
    $1 == "E" && NF >= 8 { nq++; qr[nq] = $2; qc[nq] = $7; qo[nq] = $8 }
    END {
      if (!tail) exit
      for (q = 1; q <= nq; q++) {
        i = at[qr[q]]; if (i == "" || st[i] != "active" || (i in placed)) continue
        placed[i] = 1; w = queue_word(qc[q], qo[q])
        if (w == "queued") queued = queued (queued == "" ? "" : ", ") label(qr[q]); else say(label(qr[q]) " " w)
      }
      if (queued != "") say(queued " queued")
      for (i = 1; i <= n; i++) if (st[i] == "landed" && (id[i] in land) && (last == "" || land[id[i]] + 0 >= land[id[last]] + 0)) last = i
      if (last != "") say("last landed " label(id[last]))
      print "T\t" out
    }'
}

# sitrep_task_label <units_rows output> <id> -> the label of that task, as the notes and the sheet name it
sitrep_task_label() {
  printf '%s\n' "$1" | LC_ALL=C awk -F'\t' -v w="$2" "$(_sitrep_label_awk)"'
    { x = $1; gsub(/^[ \t]+|[ \t]+$/, "", x); if (x != "") { at[x] = NR; s = $2; gsub(/^[ \t]+|[ \t]+$/, "", s); stp[NR] = s } }
    END { print label(w) }'
}


sitrep_dur() {
  awk -v m="$1" 'BEGIN { m = int(m + 0.5); h = int(m / 60); r = m - h * 60
    if (h == 0) printf "%d min\n", r; else if (r == 0) printf "%d h\n", h; else printf "%d h %d min\n", h, r }'
}

# The run's facts are lib/reader.sh's over lib/proof.sh's kept fold. `sitrep_gather` holds its plan's fold in this
# shell (`_sitrep_hold`) and every question reads that (`_sitrep_ask`), subshells too; it is taken in the calling
# shell, since a substitution's copy dies with it.
_sitrep_reader() {  # -> 0 once lib/proof.sh and the reader under it are loaded in this shell
  bionic_need proof.sh _proof_facts && _proof_reader_load
}
_SITREP_FACTS_PLAN=""; _SITREP_FACTS=""; _SITREP_FACTS_FILE=""
# A failed fold (a process refused under memory pressure) is short, so it is never held: each read exits 2.
_sitrep_hold() {  # <plan> -> 0 once the plan's fold, as it stands now, is held in this shell; 2, nothing held, when it cannot be folded
  _SITREP_FACTS_PLAN=""; _SITREP_FACTS=""; _SITREP_FACTS_FILE=""
  _sitrep_reader || return 2
  # Inside a held command the fold is held as its file (lib/proof.sh `_proof_held_facts_at`).
  if [ -f "$1" ]; then
    _proof_findings_hold "$1" || return 2
    _SITREP_FACTS_FILE="${_PROOF_HELD_FACTS_FILE:-}"; [ -n "$_SITREP_FACTS_FILE" ] || _SITREP_FACTS="${_PROOF_FACTS%$'\n'}"
  fi
  _SITREP_FACTS_PLAN="$1"
}
sitrep_facts() {  # <plan> [<event type>…] -> the run's standing facts, of those types when named, one run/v1 line each; 2 when the fold fails
  local t=" ${*:2} "
  _sitrep_reader || return 0
  _sitrep_facts_at "$1" || return 2
  _proof_facts_awk -F'|' -v t="$t" "$_READER_AWK"'NF && (t == "  " || index(t, " " ev() " "))'
}
# _sitrep_facts_at <plan> -> 0 with the facts ready as `proof_facts_at` leaves them, from the held fold when it is this
# plan's; 2 when the fold fails
_sitrep_facts_at() {
  if [ -n "$_SITREP_FACTS_PLAN" ] && [ "$_SITREP_FACTS_PLAN" = "$1" ]; then
    _PROOF_FACTS_FILE="$_SITREP_FACTS_FILE"; _PROOF_FACTS_TEXT="${_SITREP_FACTS:+$_SITREP_FACTS$'\n'}"; return 0
  fi
  proof_facts_at "$1"
}
_sitrep_ask() {  # <plan> <reader question's function> [args] -> its answer over the plan's fold; 2 when the fold fails
  local plan="$1" f; shift
  _sitrep_reader || return 1
  _sitrep_facts_at "$plan" || return 2
  ( reader_facts() { proof_facts_read "$_PROOF_FACTS_FILE" "$_PROOF_FACTS_TEXT"; }; "$@" )
}
# _SITREP_EPOCH_AWK: `ep(at)`, the epoch of a fact's UTC instant, to the minute or second; -1 for other text
_SITREP_EPOCH_AWK='
  function ep(s) { if (s !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9](:[0-9][0-9])?Z$/) return -1
    if (length(s) == 17) s = substr(s, 1, 16) ":00Z"; return iso2epoch(s) }'

# sitrep_approved_at <plan> [<key>] -> the epoch of the standing approval of <key> (default step3); 2 when unread
sitrep_approved_at() {
  _sitrep_reader || return 0
  _sitrep_facts_at "$1" || return 2
  owed_approved_ready "${2:-}"
}

# sitrep_delivered_at <plan> -> the epoch the run was delivered; else nothing; 2 when unread
sitrep_delivered_at() {
  local st
  _sitrep_reader && bionic_need past.sh past_end || return 0
  # Asked of the facts held, which starts no program: a run still open has no end to read.
  st="$(reader_main "$1" step 2>/dev/null)" || return 2
  case "$st" in *state=delivered) past_end "$1" delivered ;; esac
}

# sitrep_launches <plan> <root> -> `<row><TAB><epoch><TAB><cadence seconds or empty>`, each row's first launch on the
# rosters and that launch's cadence. sitrep_in_lineage is a function because bash 3.2 does not parse a multi-line
# compound inside the command substitution that calls it.
sitrep_in_lineage() { case "$1" in *"|$2|"*) return 0 ;; *) return 1 ;; esac; }

sitrep_launches() {
  local key="" p r a c cs seen="" pk="" sl_self sl_lineage="" sl_scope=no sl_s
  declare -F adopt_plan_key >/dev/null 2>&1 && key="$(adopt_plan_key "$1")"
  # Only the rosters of the run's lineage (lib/binding.sh `run_bind_lineage`); with no session key or plan file,
  # every roster, since a forecast missing a launch is worse than one reading wide.
  sl_self="$(session_id 2>/dev/null)" || sl_self=""
  # One line, `|a|b|self|`: bash 3.2 does not parse a newline inside a `case` word in a substitution.
  if [ -n "$sl_self" ] && [ -f "$1" ]; then sl_lineage="|$(run_bind_lineage "$1" "$sl_self" | tr '\n' '|')"; sl_scope=yes; fi
  bionic_need line.sh line_held
  while IFS='	' read -r p r a c; do
    [ -n "$r" ] || continue
    case "$seen" in *"|$p|"*) ;; *) seen="$seen|$p|"; pk="$p"; declare -F adopt_plan_key >/dev/null 2>&1 && pk="$(adopt_plan_key "$p")" ;; esac
    [ "$pk" = "${key:-$1}" ] || [ "$p" = "$1" ] || continue
    cs=""; [ -z "$c" ] || cs="$(parse_seconds "$c" 2>/dev/null)" || cs=""
    printf '%s\t%s\t%s\n' "$r" "$a" "$cs"
  done <<SITREP_LAUNCHES
$(for f in "$2"/.bionic/tmp/roster-*.state; do [ -f "$f" ] && [ ! -L "$f" ] || continue; sl_s="${f##*/}"; sl_s="${sl_s#roster-}"; sl_s="${sl_s%.state}"; [ "$sl_scope" = no ] || sitrep_in_lineage "$sl_lineage" "$sl_s" || continue; cat "$f"; done 2>/dev/null | awk -F'|' "$_PATROL_ISO_AWK$_LINE_FIELDS_AWK"'
    index($0, "roster-state/") != 1 { next }
    { p = line_kv("plan"); r = line_kv("row"); e = iso2epoch(line_kv("launched_at")); c = line_kv("cadence") }
    p == "" || p == "none" || r == "" || e < 0 { next }
    { k = p "\t" r; if (!(k in first) || e < first[k]) { first[k] = e; cad[k] = c } }
    END { for (k in first) print k "\t" first[k] "\t" cad[k] }' | LC_ALL=C sort)
SITREP_LAUNCHES
}

# sitrep_work <plan> <rec> <root> <units_rows output> <now> <sitrep_launches output> <units_growth output> -> one line of
# tab-separated whole minutes, sized (size cells) and own (lib/past.sh `past_tasks`): 1-2 planned · 3-4 added · 5-6 dropped
# · 7-8 landed · 9 live · 10-11 left · 12-14 task-time (landed and timed: count, own, sized) · 15 landed and
# not timed · 16-17 width, tasks at once: median by minute and peak, `-` with no launch · 18-20 build-time, 12-14
# for build rows · 21 `units_growth_said`'s line
sitrep_work() {
  local plan="$1" rec="$2" root="$3" rows="$4" now="$5" g="$7"
  _sitrep_reader && bionic_need past.sh past_tasks || return 0
  # Each part follows a \034 line naming it, so one awk reads them all.
  { printf '\034U\n%s\n\034G\n%s\n' "$rows" "$g"
    printf '\034T\n'; past_tasks "$plan"
    printf '\034N\n%s\n\034L\n' "$6"
    ! _sitrep_facts_at "$plan" || _proof_facts_awk -F'|' "$_READER_AWK"'NF && ev() == "published" { print line_kv("row") "\t" line_kv("at") }'
  } | awk -F'\t' -v now="$now" "$_PATROL_ISO_AWK$_PLAN_MINUTES_AWK"'
    function norm(s) { if (length(s) == 17 && substr(s, 17, 1) == "Z") return substr(s, 1, 16) ":00Z"; return s }
    substr($0, 1, 1) == "\034" { md = substr($0, 2); next }
    md == "U" { if (NF < 10) next; s = tolower($10); gsub(/[ \t]/, "", s); z = size_minutes($7)
      t = tolower($3); gsub(/[ \t]/, "", t); n++; id[n] = $1; sz[n] = z + 0; st[n] = s; kd[n] = t; next }
    md == "G" { if ($2 == "added") join[$1] = 1; next }
    md == "T" { own[$1] = $3; next }
    md == "N" { if (NF) launch[$1] = $2; next }
    md == "L" { e = iso2epoch(norm($2)); if (e >= 0 && (!($1 in land) || e > land[$1])) land[$1] = e; next }
    END {
      for (i = 1; i <= n; i++) {
        r = id[i]; m = sz[i]
        if (r in join) { an++; am += m } else { pn++; pm += m }
        if (st[i] == "dropped") { dn++; dm += m; continue }
        live += m
        if (st[i] == "landed") {
          ln++; lm += m
          if (r in own) {
            tn++; to += own[r]; ts += m
            if (kd[i] == "build") { bn++; bo += own[r]; bs += m }
          } else nolaunch++
          if ((r in launch) && (r in land) && land[r] >= launch[r]) { k++; ev[k] = launch[r] SUBSEP 1; k++; ev[k] = land[r] SUBSEP "-1" }
        } else {
          fn++; fm += m
          if (st[i] == "active" && (r in launch) && launch[r] <= now) { k++; ev[k] = launch[r] SUBSEP 1; k++; ev[k] = now SUBSEP "-1" }
        }
      }
      for (i = 2; i <= k; i++) {
        x = ev[i]; split(x, a, SUBSEP)
        for (j = i - 1; j >= 1; j--) { split(ev[j], b, SUBSEP); if (b[1] + 0 < a[1] + 0 || (b[1] + 0 == a[1] + 0 && b[2] + 0 <= a[2] + 0)) break; ev[j + 1] = ev[j] }
        ev[j + 1] = x
      }
      c = 0; peak = 0; prev = ""; run = 0
      for (i = 1; i <= k; i++) {
        split(ev[i], a, SUBSEP)
        if (prev != "" && c > 0 && a[1] > prev) { w[c] += a[1] - prev; run += a[1] - prev }
        c += a[2]; if (c > peak) peak = c; prev = a[1]
      }
      med = "-"
      if (run > 0) { acc = 0; for (c = 1; c <= peak; c++) { acc += w[c]; if (acc * 2 >= run) { med = c; break } } }
      printf "%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%s\t%s\t%d\t%d\t%d\t", pn, pm, an, am, dn, dm, ln, lm, live, fn, fm,
        tn, to + 0.5, ts, nolaunch, med, (run > 0) ? peak : "-", bn, bo + 0.5, bs
    }'
  ! declare -F units_growth_said >/dev/null || printf '%s\n' "$g" | units_growth_said | head -n 1
}

# sitrep_ledger_times <ledger> -> `<D<n>><TAB><put epoch><TAB><ruling epoch or ->` per decision put: its first put
# naming a clock, and the first entry after it that rules it.
sitrep_ledger_times() {
  decisions_list "$1" times | awk -F'\t' '
    $2 == "put" { if (!($1 in put) && $4 != "" && $8 != "") { put[$1] = $8; ord[++m] = $1 }; next }
    ($1 in put) && !($1 in rul) { rul[$1] = ($4 == "" || $8 == "") ? "-" : $8 }
    END { for (i = 1; i <= m; i++) print ord[i] "\t" put[ord[i]] "\t" ((ord[i] in rul) ? rul[ord[i]] : "-") }'
}

# sitrep_record_spans <plan> -> `<key><TAB><start ISO><TAB><end ISO or empty>` for asks the register closed with no
# `opened=`: a review waiver runs from the fail that began its failing state to the waiver; a carry
# (`carry:<record>#<n>`, unsafe characters as `:`) from the review that registered its record, with no end here.
sitrep_record_spans() {
  { _sitrep_reader && [ -f "$1" ] && [ ! -L "$1" ]; } || return 0
  { proof_readings_derived "$1" 2>/dev/null; sitrep_facts "$1" finding; } | awk -F'|' "$_READER_AWK"'
    function ckey(id) { gsub(/[^A-Za-z0-9._-]/, ":", id); return "carry:" id }
    ev() == "proof" && line_kv("kind") == "review" {
      q = line_kv("question"); r = line_kv("result"); a = line_kv("at"); e = line_kv("evidence")
      if (e != "" && !(e in rat)) rat[e] = a
      if (q == "") next
      if (r ~ /^(fail|unweighed)$/) { if (!(q in fail)) fail[q] = a } else delete fail[q]
      next }
    ev() == "finding" { f = line_kv("ref"); if (f != "") refs[f] = 1; next }
    ev() == "waiver" {
      q = line_kv("question"); w = line_kv("at"); if (w !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9:]+Z$/) w = ""
      if (q != "" && w != "") { if (q in fail) { ws["waive:" q] = fail[q]; we["waive:" q] = w } else { delete ws["waive:" q]; delete we["waive:" q] } ; delete fail[q] }
      next }
    END {
      for (f in refs) { e = f; sub(/#[0-9]+$/, "", e); if (e in rat) cs[ckey(f)] = rat[e] }
      for (k in ws) printf "%s\t%s\t%s\n", k, ws[k], we[k]
      for (k in cs) printf "%s\t%s\t\n", k, cs[k] }'
}

# sitrep_waiting <plan> <root> <units_rows output> <now> <sitrep_asks output> [<from epoch>] -> `<minutes><TAB><keys>`:
# the minutes a task waited on the user, overlapping spans joined once, and the keys counted. A span is clipped at the
# from epoch (the plan's approval), so a wait from before it counts nothing. A span runs from the ask's opening
# (else a decision's first put, else `sitrep_record_spans`) to its close or now; an event wait counts only to its
# answer (`ask_waits_on`); a waiver counts from the page that put it (`sitrep_card_puts`), not at all without one. An
# ask no record can start is counted as untimed, and the minutes said `partial`.
sitrep_waiting() {
  local plan="$1" root="$2" rows="$3" now="$4" asks="$5" from="${6:-}" reg="" led out m k spans waits
  # Each ask round as `R`, the lists' closed ones before the state's open ones: a key's last round is its newest.
  reg="$(reader_kept_read "$plan" both '
    $1 == "ask" { o = o "R\t" line_kv("key") "\topen\t" line_kv("opened") "\t\t" line_kv("answered") "\n" }
    $1 == "round" { print "R\t" line_kv("key") "\tclosed\t" line_kv("at") "\t" line_kv("opened") "\t" line_kv("answered") } END { printf "%s", o }' 2>/dev/null)" || reg=""
  led="$(docs_root "$root")/record/$(proof_plan_slug "$plan")/design-ledger.md"
  spans="$(sitrep_record_spans "$plan")"
  waits="$( ! bionic_need owed.sh owed_decisions_read || owed_decisions_read "$plan"; { printf '%s\n' "$spans" | cut -f1
      printf '%s\n' "$reg" | awk -F'\t' '$3 == "closed" { print $2 }'
    } | awk 'NF && !s[$0]++' | while IFS= read -r k; do printf 'W\t%s\t' "$k"; ask_waits_on "$k" "$plan" "$root"; done)"
  out="$( { printf '%s\n' "$asks" | awk -F'\t' 'NF >= 2 && $1 != "" { print "O\t" $1 "\t" $2 "\t" $5 }'
      printf '%s\n' "$rows" | awk -F'\t' 'NF >= 10 { s = tolower($10); gsub(/[ \t]/, "", s); k = $3; gsub(/[ \t]/, "", k)
        if (s == "dropped") next
        if (k == "integrate") print "I"
        print "U\t" $1 }'
      sitrep_approval_waits "$plan" | awk -F'\t' '{ print "V\t" $1 "\t" $2 }'
      ! bionic_need owed.sh owed_held_by || owed_held_by "$plan" all | awk '{ print "V\t" $0 }'
      sitrep_card_puts "$plan" "$root" | awk -F'\t' '{ print "P\t" $1 "\t" $2 }'
      sitrep_ledger_times "$led" | awk -F'\t' '{ print "D\tdecide:" $1 "\t" $2 "\t" $3 }'
      printf '%s\n' "$spans" | awk -F'\t' 'NF { print "S\t" $1 "\t" $2 "\t" $3 }'
      printf '%s\n' "$waits" | awk 'NF'
      printf '%s\n' "$reg"
    } | awk -F'\t' -v now="$now" -v from="${from:-0}" "$_PATROL_ISO_AWK"'
      function norm(s) { if (length(s) == 17 && substr(s, 17, 1) == "Z") return substr(s, 1, 16) ":00Z"; return s }
      function ep(s) { if (s == "" || s == "-") return -1; return iso2epoch(norm(s)) }
      function want(k) { if (!(k in seen)) { seen[k] = 1; ord[++nk] = k } }
      function held(k,   x) {
        if (k in open) return open[k] != "nothing"
        if (k ~ /^approve:step[0-9]+([.]amend)?$/ || k == "approve:amend" || index(k, "gate:") == 1) return 1
        if (k ~ /^(waive|finding|carry|row|hold):/) return integ
        if (index(k, "approve:") == 1) return ("approval:" substr(k, 9)) in rd
        if (k ~ /^decide:D[0-9]+$/) return ("approval:" substr(k, 8)) in rd
        return 0
      }
      $1 == "O" { open[$2] = $3; wt[$2] = $4; want($2); next }
      $1 == "W" { if (!($2 in wt)) wt[$2] = $3; next }
      $1 == "I" { integ = 1; next }
      $1 == "U" { live[$2] = 1; next }
      $1 == "V" { if ($2 in live) rd["approval:" $3] = 1; next }
      $1 == "D" { put[$2] = $3; rul[$2] = $4; want($2); next }
      $1 == "R" { rs[$2] = $3; ra[$2] = $4; ro[$2] = $5; rn[$2] = $6; want($2); next }
      $1 == "S" { sp[$2] = $3; se[$2] = $4; next }
      $1 == "P" { x = ep($3); if (x >= 0 && (!($2 in pt) || x < pt[$2])) pt[$2] = x; next }
      END {
        for (i = 1; i <= nk; i++) {
          k = ord[i]; if (!held(k)) continue
          s = -1; e = -1; fromrec = 0
          if (k in rs) s = ep(rs[k] == "open" ? ra[k] : ro[k])
          if (s < 0 && (k in put)) s = put[k] + 0
          if (s < 0 && (k in sp)) { s = ep(sp[k]); fromrec = 1 }
          if (k in open) e = now + 0
          else if (fromrec && ep(se[k]) >= 0) e = ep(se[k])
          else if ((k in rs) && rs[k] == "closed") e = ep(ra[k])
          else if ((k in rul) && rul[k] != "-") e = rul[k] + 0
          if ((k in wt) && wt[k] != "user") { x = (k in rn) ? ep(rn[k]) : -1; if (x < 0) continue; if (x < e) e = x }
          if (index(k, "waive:") == 1) { if (!(k in pt) || pt[k] >= e) continue; if (pt[k] > s) s = pt[k] }
          if (s < 0) { lost++; continue }
          if (s < from + 0) s = from + 0
          if (e <= s) continue
          n++; bs[n] = s; be[n] = e; bk[n] = k
        }
        for (i = 2; i <= n; i++) { x = bs[i]; y = be[i]; z = bk[i]; for (j = i - 1; j >= 1 && bs[j] > x; j--) { bs[j + 1] = bs[j]; be[j + 1] = be[j]; bk[j + 1] = bk[j] } bs[j + 1] = x; be[j + 1] = y; bk[j + 1] = z }
        t = 0; ce = -1; keys = ""
        for (i = 1; i <= n; i++) {
          if (bs[i] > ce) { t += be[i] - bs[i]; ce = be[i] } else if (be[i] > ce) { t += be[i] - ce; ce = be[i] }
          keys = keys (keys == "" ? "" : " ") bk[i]
        }
        printf "%d\t%d\t%s\n", t / 60 + 0.5, lost, keys
      }')"
  IFS='	' read -r m u k <<SITREP_WAITING
$out
SITREP_WAITING
  m="${m:-0}"; u="${u:-0}"
  if [ "$u" -gt 0 ]; then
    m="$m min partial, $u $(english_noun "$u" ask asks) not timed"
  else
    m="$m min"
  fi
  if [ -z "$k" ]; then printf '%s\n' "$m"
  else
    # shellcheck disable=SC2086
    printf '%s: %s\n' "$m" "$(english_list 99 $k)"
  fi
}

# sitrep_card_puts <plan> <root> -> `<key><TAB><ISO>` per ask a release approval page puts, at its writing.
sitrep_card_puts() {
  local dir f
  dir="$(docs_root "$2")/record/$(proof_plan_slug "$1")"
  set --
  for f in "$dir"/release-approval-*.md "$dir/$RR_OLD_VERB"-*.md; do [ -f "$f" ] && [ ! -L "$f" ] && set -- "$@" "$f"; done
  [ $# -gt 0 ] || return 0
  awk -v old="$RR_OLD_VERB/v1|" '
    FNR == 1 { at = "" }
    index($0, "release-approval/v1|plan=") == 1 || index($0, old "plan=") == 1 { at = $0; sub(/^.*\|at=/, "", at); sub(/\|.*$/, "", at) }
    (index($0, "release-approval/v1|dec=") == 1 || index($0, old "dec=") == 1) && at != "" {
      k = $0; sub(/^.*\|key=/, "", k); sub(/\|.*$/, "", k); print k "\t" at }' "$@" 2>/dev/null
}

sitrep_bar() {
  bionic_need line.sh line_held
  case "${LINE_LANDING_BAR:-}" in ''|*[!0-9]*) return 0 ;; esac
  printf '%s\n' "$LINE_LANDING_BAR"
}

# sitrep_reds <plan> -> `R<TAB><row>` per row holding a red at head: its row and suite's newest verdict, with no
# later green or landing of the row.
sitrep_reds() {
  _sitrep_reader || return 0
  sitrep_facts "$1" verdict published | awk -F'|' "$_READER_AWK"'
    { e = ev(); rk = line_kv("row") }
    e == "verdict" && line_kv("kind") == "regression" { next }   # facts of the whole run: no row holds them
    e == "verdict" && rk != "" {
      k = rk SUBSEP line_kv("suite"); if (!(k in seen)) { seen[k] = 1; ord[++n] = k }; last[k] = line_kv("result")
      next
    }
    e == "published" && rk != "" { for (i = 1; i <= n; i++) { split(ord[i], p, SUBSEP); if (p[1] == rk) last[ord[i]] = "landed" } }
    END {
      for (i = 1; i <= n; i++) if (last[ord[i]] == "red") {
        split(ord[i], p, SUBSEP)
        if (!(p[1] in said)) { said[p[1]] = 1; printf "R\t%s\n", p[1] }
      }
    }'
}

# sitrep_suites <plan> -> `<suites><TAB><green><TAB><red>`, every suite the line ran for a row by its last run, a
# `standing` event red; the whole run's verdicts are no row's (lib/proof.sh `proof_whole_text`).
sitrep_suites() {
  _sitrep_reader || { printf '0\t0\t0\n'; return 0; }
  sitrep_facts "$1" verdict standing | awk -F'|' "$_READER_AWK"'
    { e = ev() }
    e == "verdict" && line_kv("kind") == "regression" { next }
    e == "verdict" { r = line_kv("result"); if (r != "green" && r != "red") next }
    e == "standing" { r = "red" }
    { st = line_kv("suite"); sub(/.*\//, "", st); if (st != "") last[st] = r }
    END { for (st in last) { n++; if (last[st] == "green") g++; else rd++ }; printf "%d\t%d\t%d\n", n, g, rd }'
}

# sitrep_check_log <plan> <root> -> SCL_HEAD and SCL_LOG, the newest release check's head and its log under the docs
# root; 1, SCL_LOG empty, when there is none. The approval and the sheet quote it and never count a tree again.
sitrep_check_log() {
  local line ev
  SCL_HEAD=""; SCL_LOG=""
  line="$(proof_last_line "$1" check 2>/dev/null)"
  ev="${line#* evidence=}"; [ "$ev" != "$line" ] || return 1; ev="${ev%% *}"
  SCL_HEAD="${line#* head=}"; SCL_HEAD="${SCL_HEAD%% *}"
  case "$ev" in ''|/*|*..*) return 1 ;; esac
  SCL_LOG="$(docs_root "$2")/$ev"
  [ -f "$SCL_LOG" ] && [ ! -L "$SCL_LOG" ] || { SCL_LOG=""; return 1; }
}
# sitrep_check_quote <name> [<head>] -> `<name>: <reading>` from SCL_LOG's first line under <name>, with ` at <head8>`
# unless it ran at <head>; test-size's reading is its counts, and it reads the test-ratio line of a check from before it.
sitrep_check_quote() {
  local n="$1" re='.+' at=" at ${SCL_HEAD:0:8}"
  [ "$1" != test-size ] || { n='test-(size|ratio)'; re='[0-9]+(/[0-9]+)?(( chars)?( [^ ]+ limit [0-9]+)? [^ ]+ (room|over) -?[0-9]+)?'; }
  [ "${2:-}" != "$SCL_HEAD" ] || at=""
  [ -z "${SCL_LOG:-}" ] || awk -v n="$n" -v re="$re" -v at="$at" 'match($0, "^(release-check: )?" n ":? " re) {
    s = substr($0, RSTART, RLENGTH); sub(/^release-check: /, "", s); k = s; sub(/:? .*/, "", k); sub(/^[^ ]+ /, "", s)
    print k ": " s at; exit }' "$SCL_LOG" 2>/dev/null
}

# sitrep_forecast_end <plan> <units_rows output> -> `<epoch><TAB><words>`: the Step-3 approval plus the typed
# `forecast: <n>h|<n>m`, else plus the sized minutes of the tasks not dropped; nothing before the approval.
sitrep_forecast_end() {
  local appr fc span which
  appr="$(sitrep_approved_at "$1")"
  [ -n "$appr" ] || return 0
  fc="$(plan_frontmatter_get "$1" forecast 2>/dev/null | awk '
    match($0, /^[0-9]+(\.[0-9]+)?[hm]?$/) { v = $0 + 0; if (v > 0) { if ($0 ~ /m$/) print v; else print v * 60 } }')"
  if [ -n "$fc" ]; then span="$fc"; which="the $(sitrep_dur "$fc") forecast"
  else
    span="$(printf '%s\n' "$2" | awk -F'\t' "$_PLAN_MINUTES_AWK"'{ s = tolower($10); gsub(/[ \t]/, "", s) } s != "dropped" { t += size_minutes($7) } END { print t + 0 }')"
    which="the plan's $span min"
  fi
  printf '%s\t%s\n' "$(awk -v a="$appr" -v s="$span" 'BEGIN { printf "%d", a + s * 60 }')" "$which"
}

# sitrep_reviews <plan> <root> -> `<question><TAB><scope><TAB><result><TAB><at ISO or -><TAB><record><TAB><open>` per
# review proof with a question and a record, a repeated record and result once; <open> its standing findings not fixed
# or waived (lib/owed.sh `owed_findings_said`).
sitrep_reviews() {
  local plan="$1" root="$2" stand reads
  { [ -f "$plan" ] && [ ! -L "$plan" ] && _sitrep_reader; } || return 0
  stand=""; ! bionic_need owed.sh owed_findings_said || stand="$(owed_findings_said "$plan" "$root" 2>/dev/null)"
  reads="$(proof_readings_derived "$plan" "$root" 2>/dev/null | awk -F'|' "$(proof_fact_awk)"'
    proof_fact() && PROOF_KIND == "review" && PROOF_QUESTION != "" && PROOF_EVIDENCE != "" && !((PROOF_EVIDENCE SUBSEP PROOF_RESULT) in seen) {
      seen[PROOF_EVIDENCE SUBSEP PROOF_RESULT] = 1; at = line_kv("at"); if (at == "") at = "-"
      printf "%s\t%s\t%s\t%s\t%s\n", PROOF_QUESTION, (PROOF_SCOPE == "") ? "-" : PROOF_SCOPE, PROOF_RESULT, at, PROOF_EVIDENCE
    }')"
  printf '%s\n' "$reads" | SITREP_STAND="$stand" awk -F'\t' '
    BEGIN { n = split(ENVIRON["SITREP_STAND"], L, "\n")
      for (i = 1; i <= n; i++) if (split(L[i], f, " ") >= 4 && f[4] !~ /^(fixed|waived)$/) { sub(/#[^#]*$/, "", f[1]); o[f[1]]++ } }
    NF >= 5 { print $0 "\t" (o[$5] + 0) }'
}

# sitrep_holds <plan> <root> <units_rows output> <key> <reply> -> what waits on the ask, in words (five named, the
# rest counted), or `nothing`: an approval its readers, a decision `decision_waiters`, a step card the next step, an
# amendment the change to the plan, a waiver, finding, matrix row or held merge the open integrate tasks, a gate act or
# unread ruling the row named.
sitrep_holds() {
  local plan="$1" root="$2" rows="$3" key="$4" ids="" w
  local -a words=()
  case "$key" in
    decide:D[0-9]*) ids="$(decision_waiters "$plan" "${key#decide:}" "$root")" ;;
    approve:step[0-9]|approve:step[0-9][0-9]) printf 'step %s\n' "$(( ${key#approve:step} + 1 ))"; return 0 ;;
    approve:amend) printf 'the change to the plan\n'; return 0 ;;
    approve:step1.amend) printf 'the change to the requirements\n'; return 0 ;;
    approve:step2.amend) printf 'the change to the design\n'; return 0 ;;
    approve:*) ids="$(sitrep_approval_rows "$plan" "$rows" "${key#approve:}")" ;;
    waive:*|finding:*|row:*|hold:*)
      ids="$(printf '%s\n' "$rows" | awk -F'\t' '{ s = tolower($10); gsub(/[ \t]/, "", s); k = $3; gsub(/[ \t]/, "", k) }
        k == "integrate" && s != "landed" && s != "dropped" { print $1 }')" ;;
    gate:*) ids="$(printf '%s\n' "$5" | sed -n 's/.*GATE \(T[0-9A-Za-z._-]*\).*/\1/p' | head -n 1)" ;;
    ruling:*) ids="$(printf '%s\n' "$5" | sed -n 's/.*NOT-LANDED \(T[0-9A-Za-z._-]*\).*/\1/p' | head -n 1)" ;;
  esac
  while IFS= read -r w; do
    case "$w" in '') ;; release|merge) words[${#words[@]}]="the $w" ;; *) words[${#words[@]}]="$(sitrep_task_label "$rows" "$w")" ;; esac
  done <<SITREP_HOLDS
$ids
SITREP_HOLDS
  if [ "${#words[@]}" -gt 0 ]; then english_list 5 "${words[@]}"; else printf 'nothing\n'; fi
}

# sitrep_asks <plan> <root> <units_rows output> <plan_goals_read output> <now epoch> ->
# `<key><TAB><holds><TAB><title><TAB><raised><TAB><waits><TAB><opened><TAB><sends>` per open ask on the
# register, each open decision in its key's place (`pages_owed`), a reached goal's and a ruled or withdrawn decision's
# dropped. `waits` is `ask_waits_on`'s; raised is the local clock of its opening, else the put's clock, else `-`; opened is epoch or empty.
sitrep_asks() {
  local plan="$1" root="$2" rows="$3" goals="$4" now="$5" owed gk gt led pages ats="" k sent ttl rep raised e d c op n
  owed="$( { owed_list_plan "$plan" "$root" 2>/dev/null || :; } )"
  gk="$(printf '%s\n' "$goals" | awk -F'\t' '$1 == "reached" { print $2 }' | while IFS= read -r gt; do printf 'decide:goal:%s ' "$(plan_goal_slug "$gt")"; done)"
  led="$(docs_root "$root")/record/$(proof_plan_slug "$plan")/design-ledger.md"
  # answered in the ledger is closed, whether or not its ask is settled yet
  gk="$gk$(decisions_state "$plan" "$led" | awk -F'\t' '$3 != "open" { printf "decide:%s ", $1 }')"
  [ -z "$gk" ] || owed="$(printf '%s\n' "$owed" | awk -F'\t' -v ks="$gk" 'BEGIN { n = split(ks, a, " "); for (i = 1; i <= n; i++) drop[a[i]] = 1 } !($1 in drop)')"
  pages="$(pages_open "$plan" "$led")"
  owed="$(printf '%s\n' "$owed" | pages_owed "$pages")"
  # raised is the open round's opening, which a later answer does not move
  [ -z "$owed" ] || ats="$(owed_sends "$plan" "$root" 2>/dev/null)"
  while IFS='	' read -r k sent ttl rep; do
    [ -n "$k" ] || continue
    raised="-"; op=""
    IFS='	' read -r e n <<< "$(printf '%s\n' "$ats" | awk -F'\t' -v k="$k" '$1 == k { a = $2 "\t" $3 } END { print a }')"
    e="$(iso_epoch "$e" 2>/dev/null)"
    case "$e" in ''|*[!0-9]*) ;; *) op="$e"; raised="$(sitrep_clock "$e" "$now")" ;; esac
    case "$k" in
      decide:D[0-9]*)
        d="$(printf '%s\n' "$pages" | awk -F'\t' -v d="${k#decide:}" '$1 == "D" && $2 == d { print $3 "\t" $5; exit }')"
        if [ -n "$d" ]; then
          [ -z "${d%%	*}" ] || ttl="${k#decide:} · ${d%%	*}"
          c="${d#*	}"; [ "$raised" != - ] || [ -z "$c" ] || raised="$c"
        fi ;;
    esac
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$k" "$(sitrep_holds "$plan" "$root" "$rows" "$k" "$rep")" "${ttl:-$k}" "$raised" "$(ask_waits_on "$k" "$plan" "$root")" "$op" "$n"
  done <<SITREP_ASKS
$owed
SITREP_ASKS
}

# sitrep_gather <plan> <root> <sheet|line|status> -> the sheet's facts in SG_*, rc 0; `line` reads what the status, asks
# and tasks need, `status` counts the tasks. rc 2, SG_UNREAD naming what was not read, when the fold or the landings fail:
# the status prints only what the gather set, so the mark clears only once both are read. rc 2 too, SG_FALSE naming
# why, when a `sheet` would say no task is open while tasks are left (`sitrep_false_none`).
sitrep_gather() {
  local plan="$1" root="$2" mode="$3" now rec rows reds red_rows lr lr1 approvals appr_at dlv_at cur lq lwait lstate ledges edges
  local sit ty gl lab desc kind note id stp state growth="" landed=0 total=0 last_id="" last_at="" proj pr_url
  # the findings held for this gather end with it, as fresh as its fold
  local _PROOF_HELD_PLAN="" _PROOF_HELD_FINDINGS=""
  now="$(sitrep_now)"
  [ -z "${BIONIC_COUNT:-}" ] || printf 'gather sitrep_gather\n' 2>/dev/null >>"$BIONIC_COUNT" || :
  SG_UNREAD=yes; SG_FALSE=""; SG_ASKS=""; SG_TASKS=""; SG_QUEUE=""; _sitrep_hold "$plan" || return 2
  # from bash 4.4 a bare local is unset under set -u
  lq=""; cur=""
  rec="$(_wt_proofs_path "$root" "$plan")"
  rows="$(units_rows "$plan" 2>/dev/null)"
  lr="$(landing_report "$rec" "$root" yes 2>/dev/null)" || { SG_UNREAD=landings; return 2; }
  SG_UNREAD=""; lr1="${lr%%$'\n'*}"
  SG_GOALS_READ="$(plan_goals_read "$plan" "$rec" "$lr")"
  SG_ASKS="$(sitrep_asks "$plan" "$root" "$rows" "$SG_GOALS_READ" "$now")"
  appr_at="$(sitrep_approved_at "$plan")"
  dlv_at="$(sitrep_delivered_at "$plan")"
  pr_url=""
  if [ "$mode" != status ]; then
  reds="$(sitrep_reds "$plan")"
  red_rows="$(printf '%s\n' "$reds" | awk -F'\t' '$1 == "R" { print $2 }')"
  approvals="$(printf '%s\n' "$SG_ASKS" | awk -F'\t' 'index($1, "approve:") == 1 { print substr($1, 9) } $1 ~ /^decide:D[0-9]+$/ { print substr($1, 8) }')"
  cur="$(_sitrep_ask "$plan" reader_q_step "$plan" | sed -n 's/^n=\([0-9][0-9]*\).*/\1/p')"

  # ---- the tasks, in execution order
  if bionic_need line.sh _line_fold && line_held "$rec"; then
    lq="$(_line_fold "$rec" | awk -F'\t' 'NF >= 9 { printf "Q\t%s\t%s\t%s\n", $1, $5, $8 }')"
  fi
  if tick_run_pr_open "$plan" 2>/dev/null; then pr_url="$(_sitrep_ask "$plan" reader_q_pr "$plan" 2>/dev/null | sed -n 's/^url=//p')"; fi
  lwait="$(units_waiting "$plan" "$cur" 2>/dev/null | awk -F'\t' 'NF >= 3 { print "W\t" $1 "\t" $2 "\t" $3 }')"
  # An active task with no tree that did its part reads its wait (units.sh `units_state`).
  lstate="$(printf '%s\n' "$rows" | awk -F'\t' '$10 == "active" && $11 !~ /[A-Za-z0-9]/ { print $1 }' | while IFS= read -r t; do
    t2="$(units_state "$plan" "$t" 2>/dev/null)"; [ "${t2#waiting }" = "$t2" ] || printf 'S\t%s\t%s\n' "$t" "${t2#waiting }"; done)"
  fi
  edges="$(units_edges "$plan" 2>/dev/null)"
  if [ "$mode" = status ]; then
    sit="$(sitrep_queue_says "$rec" "$plan" "$rows")"
    case "$sit" in *T$'\t'*) SG_QUEUE="${sit##*T$'\t'}" ;; esac
  else
  ledges="$(printf '%s\n' "$edges" | awk -F'\t' 'NF >= 2 { print "E\t" $1 "\t" $2 }')"
  sit="$( { printf '%s\n' "$red_rows" | awk 'NF { print "X\t" $1 }'
            printf '%s\n' "$approvals" | awk 'NF { print "A\t" $1 }'
            sitrep_facts "$plan" published
            printf '%s\n' "$lq" "$lwait" "$lstate" "$ledges" | awk 'NF'
            [ -z "$pr_url" ] || printf 'Y\t%s\n' "$pr_url"
            printf '%s\n' "$rows" | awk -F'\t' 'NF >= 10 { x = $1; gsub(/^[ \t]+|[ \t]+$/, "", x); if (x != "") print x "\t" $4 }' \
              | while IFS='	' read -r id desc; do printf 'N\t%s\t%s\n' "$id" "$(plan_task_title "$desc")"; done
            sitrep_approval_waits "$plan" | awk -F'\t' '{ print "V\t" $1 "\t" $2 }'
            printf '%s\n' "$rows" | awk -F'\t' 'NF >= 10 { print "U\t" $0 }'
          } | LC_ALL=C awk -F'\t' "$(_sitrep_label_awk)$_ENGLISH_AWK$_LINE_FIELDS_AWK$_PATROL_ISO_AWK$_SITREP_EPOCH_AWK$_SITREP_QUEUE_AWK$_SITREP_LANDED_AWK"'
    function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
    function words(r,   t) {   # a read, in words: the step, the user'"'"'s approval, the reviews, the build, the merge
      sub(/^live:/, "", r); t = r; sub(/: .*$/, "", t)
      if (index(t, "step:") == 1) return "step " substr(t, 6)
      if (t ~ /^approval:D[0-9]+$/) return "your approval of " substr(t, 10)
      if (index(t, "approval:") == 1) return "your approval of the " substr(t, 10)
      if (t == "proof:review") return "the reviews"
      if (index(t, "proof:") == 1) return "the " substr(t, 7) " facts at the head"
      if (r == "head") return "the last build row landing"
      if (r == "merge") return "the merge"
      return r
    }
    function wait_on(i, e) {   # one thing task i waits on, once: words, or "@" and the writer task named at the end
      if ((i, e) in wseen) return
      wseen[i, e] = 1; wn[i]++; we[i, wn[i]] = e
    }
    function waits(i,   k, e, t) {   # everything task i waits on, joined: "A", "A and B", "A, B and C"
      for (k = 1; k <= wn[i]; k++) {
        e = we[i, k]; if (substr(e, 1, 1) == "@") e = label(substr(e, 2))
        t[k] = e
      }
      return "waits on " english_join(t, wn[i], wn[i])
    }
    function row(i, kind, note,   d) {
      if (id[i] in red && st[i] != "landed") { kind = "s"; note = "red" }
      d = ttl[id[i]]; if (d == "") d = "-"
      printf "R\t%s\t%s\t%s\t%s\t%s\t%s\n", g[i], (stp[i] == "") ? "-" : stp[i], id[i], d, kind, note
    }
    $1 == "N" { ttl[$2] = $3; next }
    $1 == "X" { red[$2] = 1; next }
    $1 == "A" { appr[$2] = 1; next }
    line_kv_of($0, "ev") == "published" { landed_take($0); next }
    $1 == "Y" { pr = $2; next }
    $1 == "Q" { nq++; qr[nq] = $2; qc[nq] = $3; qo[nq] = $4; next }
    $1 == "W" { t = $3; sub(/^live:/, "", t); sub(/: .*$/, "", t)
      w = ($4 != "" && $4 != "-" && t !~ /^(step:|approval:|proof:review$|head$|merge$)/) ? "@" $4 : words($3)
      wait_on($2, w); next }
    $1 == "E" { ne++; ef[ne] = $2; et[ne] = $3; next }
    $1 == "S" { sw[$2] = $3; next }
    $1 == "V" { na[$2]++; ap[$2, na[$2]] = $3; next }
    $1 == "U" {
      s = tolower(trim($11)); if (s == "dropped") next
      n++; id[n] = trim($2); stp[n] = trim($3); st[n] = s; at[id[n]] = n; kd[n] = tolower(trim($4))
      b = 0
      if (s != "landed") {
        if (id[n] in red) b = 1
        for (k = 1; k <= na[id[n]]; k++)
          if (ap[id[n], k] in appr) { b = 1; nb[n]++; wait_on("held:" id[n], words("approval:" ap[id[n], k])) }
      }
      g[n] = (s == "landed") ? "L" : (b ? "X" : (s == "active" ? "A" : "P"))
    }
    END {
      nl = 0
      for (i = 1; i <= n; i++) if (st[i] == "landed" && (id[i] in land)) {
        for (j = nl; j >= 1 && (land[id[lo[j]]] + 0 > land[id[i]] + 0); j--) lo[j + 1] = lo[j]
        lo[j + 1] = i; nl++
      }
      for (j = 1; j <= nl; j++) { i = lo[j]; row(i, hand[id[i]] ? "th" : "t", land[id[i]]) }
      for (i = 1; i <= n; i++) if (st[i] == "landed" && !(id[i] in land)) row(i, "s", "done, no time on record")
      prev = ""
      for (q = 1; q <= nq; q++) {
        i = at[qr[q]]; if (i == "" || st[i] != "active" || (i in placed)) continue
        placed[i] = 1
        note = queue_word(qc[q], qo[q])
        if (note == "queued") note = (prev == "") ? "next on the line" : "queued behind " label(prev)
        row(i, "s", note); prev = qr[q]
      }
      for (i = 1; i <= n; i++) if (st[i] == "active" && !(i in placed)) {
        note = (id[i] in sw) ? "waiting on " sw[id[i]] : "building"
        if (g[i] == "X" && nb[i] > 0) note = waits("held:" id[i])
        row(i, "s", note)
      }
      for (k = 1; k <= ne; k++) {
        a1 = at[ef[k]]; b1 = at[et[k]]
        if (a1 == "" || b1 == "" || a1 == b1) continue
        if (st[a1] == "landed" || st[a1] == "active" || st[b1] == "landed" || st[b1] == "active") continue
        if ((a1, b1) in dep) continue
        dep[a1, b1] = 1; indeg[b1]++
      }
      np = 0; for (i = 1; i <= n; i++) if (st[i] != "landed" && st[i] != "active") np++
      for (done = 0; done < np; ) {
        pick = 0
        for (i = 1; i <= n; i++) if (st[i] != "landed" && st[i] != "active" && !(i in out) && indeg[i] + 0 == 0) { pick = i; break }
        if (!pick) for (i = 1; i <= n; i++) if (st[i] != "landed" && st[i] != "active" && !(i in out)) { pick = i; break }   # a cycle: table order
        out[pick] = 1; done++
        for (j = 1; j <= n; j++) if ((pick, j) in dep) indeg[j]--
        if (st[pick] == "held") { row(pick, "s", "held"); continue }
        if (pr != "" && kd[pick] == "integrate" && st[pick] == "pending") { row(pick, "s", "waits on your merge of the pull request " pr); continue }
        if (st[pick] != "pending" || !wn[id[pick]]) { row(pick, "b", ""); continue }
        row(pick, "s", waits(id[pick]))
      }
    }')"
  fi
  SG_TASKS=""
  while IFS='	' read -r ty gl stp id desc kind note; do
    [ "$ty" = R ] || continue
    total=$((total + 1))
    case "$gl" in
      L) state=done; landed=$((landed + 1))
         case "$kind" in
           t|th) last_id="$id"; last_at="$note"
                 note="landed $(sitrep_clock "$note" "$now")"; [ "$kind" = t ] || note="$note by hand" ;;
         esac ;;
      A) state=running ;;
      X) if [ "$note" = red ]; then state=failed; else state=held; fi ;;
      *) if [ "$note" = held ]; then state=held; else state=pending; fi ;;
    esac
    SG_TASKS="${SG_TASKS}task: id=$id step=$stp state=$state desc=$desc note=${note:--}"$'\n'
  done <<SITREP_SIT
$sit
SITREP_SIT
  SG_TASKCOUNT="$landed of $total $(english_noun "$total" task tasks)"
  SG_LAST="-"; [ -z "$last_id" ] || SG_LAST="$last_id at $(sitrep_clock "$last_at" "$now")"

  # ---- the steps: done before current:, running at it or where a task landed or runs
  if [ "$mode" = sheet ]; then
  SG_STEPS="$(printf '%s\n' "$rows" | awk -F'\t' -v cur="$cur" -v dlv="${dlv_at:+yes}" -v names="$SITREP_STEP_NAMES" '
    { s = tolower($10); gsub(/[ \t]/, "", s); st = $2; gsub(/[ \t]/, "", st) }
    s == "dropped" || st !~ /^[0-9]+$/ { next }
    { n[st + 0]++; if (s == "landed" || s == "active") work[st + 0] = 1 }
    END {
      split(names, nm, " ")
      for (k = 0; k <= 9; k++) {
        if (dlv == "yes" || (cur != "" && k < cur + 0)) w = "done"
        else if ((cur != "" && k == cur + 0) || (k in work)) w = "running"
        else w = "pending"
        printf "step: n=%d name=%s state=%s tasks=%d\n", k, nm[k + 1], w, n[k] + 0
      }
    }')"

  # ---- the run
  SG_NOWW="$(sitrep_date "$now" '%A %-I:%M %p')"
  SG_STEP="${cur:--}"
  SG_NAME="$(proof_plan_slug "$plan")"
  SG_RELEASE="$(plan_frontmatter_get "$plan" release 2>/dev/null)"; SG_RELEASE="${SG_RELEASE:--}"
  SG_WAVE="$(printf '%s\n' "$SG_NAME" | awk 'match($0, /(^|-)wave-[0-9]+/) { s = substr($0, RSTART, RLENGTH); sub(/^.*wave-0*/, "", s); print (s == "") ? 0 : s; exit }')"
  SG_WAVE="${SG_WAVE:--}"
  proj="$(git_common_dir "$root")"
  case "$proj" in */.git) proj="${proj%/.git}"; proj="${proj##*/}" ;; *) proj="${root##*/}" ;; esac
  SG_PROJECT="$proj"
  SG_STARTED="$(sitrep_facts "$plan" step approval | awk -F'|' "$_PATROL_ISO_AWK$_SITREP_EPOCH_AWK$_READER_AWK"'
    ev() == "step" && line_kv("n") == "0" { z = ep(line_kv("at")) }
    ev() == "approval" && line_kv("key") == "step3" { a = ep(line_kv("at")) }
    END { if (z != "" && z >= 0) print z; else if (a != "" && a >= 0) print a }')"
  case "$SG_STARTED" in ''|*[!0-9]*) SG_STARTED="-" ;; *) SG_STARTED="$(sitrep_clock "$SG_STARTED" "$now")" ;; esac
  fi

  # ---- the clock, the work, the pace and the close
  local fe span wk pn pm an am dn dm ln lm live fn fm tn to ts nol wmed wpeak bn bo bs chain cids cmins clab ratio cl mins el
  local wm held launches wts wun chain1 cmins1 amin aid atop top top1 csz hrow
  SG_C_NOW="$(sitrep_clock "$now" "$now")"
  SG_C_APPR="-"; SG_C_FC="-"; SG_C_FCW="the plan's forecast:"; SG_C_EL="-"; SG_C_SHARE="-"; span=""
  if [ -n "$appr_at" ] && [ "$mode" = sheet ]; then
    SG_C_APPR="$(sitrep_clock "$appr_at" "$now")"
    fe="$(sitrep_forecast_end "$plan" "$rows")"
    if [ -n "$fe" ]; then
      span=$(( (${fe%%	*} - appr_at) / 60 ))
      SG_C_FC="$(sitrep_dur "$span"), ends $(sitrep_clock "${fe%%	*}" "$now")"
      case "${fe#*	}" in "the plan's"*) SG_C_FCW="the plan's sized minutes, as it declares no forecast:" ;; esac
    fi
    el=$(( (now - appr_at) / 60 )); [ "$el" -ge 0 ] || el=0
    SG_C_EL="$(sitrep_dur "$el")"
    [ -z "$span" ] || [ "$span" -le 0 ] || SG_C_SHARE="$(sitrep_share "$el" "$span")"
  fi
  [ "$mode" != sheet ] || { SG_STOPS="$(owed_stops "$plan")"; SG_STOPS="${SG_STOPS%%	*}"; }
  SG_TURN_ENDS="$(sitrep_turn_ends "$plan" "$now")"
  launches="$(sitrep_launches "$plan" "$root")"
  [ "$mode" != sheet ] || ! bionic_need units.sh units_growth || growth="$(units_growth "$plan" "$rows" 2>/dev/null)"
  wk="$(sitrep_work "$plan" "$rec" "$root" "$rows" "$now" "$launches" "$growth")"
  IFS='	' read -r pn pm an am dn dm ln lm live fn fm tn to ts nol wmed wpeak bn bo bs SG_W_CAUSES <<< "$wk"
  SG_W_PLANNED="$pn $(english_noun "$pn" task tasks), $pm min"
  SG_W_ADDED="$an $(english_noun "$an" task tasks), $am min"
  SG_W_DROPPED="$dn $(english_noun "$dn" task tasks), $dm min"
  SG_W_SHARE="-"; [ "${live:-0}" -le 0 ] || SG_W_SHARE="$(sitrep_share "$lm" "$live")"
  SG_W_LANDED="$ln $(english_noun "$ln" task tasks), $lm of $live min, $SG_W_SHARE"
  SG_W_LEFT="$fn $(english_noun "$fn" task tasks), $fm min"
  if [ "$wmed" = - ]; then SG_W_WIDTH="not measured: no launch of this plan on the rosters"
  else SG_W_WIDTH="median $wmed, peak $wpeak"; fi
  if [ "${ln:-0}" -eq 0 ]; then SG_W_TT="0 tasks: none has landed"
  elif [ "${tn:-0}" -eq 0 ]; then SG_W_TT="0 tasks: none of the $ln landed has both a launch and a landing on record"
  else
    SG_W_TT="$tn $(english_noun "$tn" task tasks), $to min against $ts sized min"
    [ "${nol:-0}" -eq 0 ] || SG_W_TT="$SG_W_TT; $nol landed $(english_noun "$nol" task tasks) with no launch or landing on record"
  fi
  if [ "${bn:-0}" -ge 3 ] && [ "${bs:-0}" -gt 0 ]; then ratio="$bo/$bs"; else ratio="1/1"; fi
  held="$(printf '%s\n' "$SG_ASKS" | awk -F'\t' 'NF >= 2 && $1 != "" && $5 == "user" { h = $2; gsub(/,| and /, " ", h); m = split(h, w, " "); for (i = 1; i <= m; i++) print w[i] }')"
  wts="$(sitrep_close_weights "$rows" "$now" "$ratio" "$held" "$launches")"
  chain="$(sitrep_chain "$plan" "$rows" "$wts" "$edges")" || chain=""
  cids=""; cmins=0; SG_K_CHAIN="unknown: the chain could not be read"
  case "$chain" in
    chain$'\t'*) cids="${chain#chain$'\t'}"; cmins="${cids#*$'\t'}"; cids="${cids%%$'\t'*}"; SG_K_CHAIN="$cids, $cmins min" ;;  # a chain read is never unknown; the sheet names it by label below
    cycle$'\t'*) SG_K_CHAIN="unknown: a cycle among ${chain#cycle$'\t'}" ;;
    none) SG_K_CHAIN="none: no task is open"; [ "${fn:-0}" -eq 0 ] || SG_K_CHAIN="unknown: none of the $fn tasks left is pending or active" ;;
  esac
  amin="$(printf '%s\n' "$wts" | awk -F'\t' '$1 == "A" { print $2 }')"; aid="$(printf '%s\n' "$wts" | awk -F'\t' '$1 == "A" { print $3 }')"
  hrow="$(printf '%s\n' "$wts" | awk -F'\t' '$1 == "H" { print $2 }')"
  clab=""
  if [ -n "$cids" ] && [ "$mode" = sheet ]; then
    clab="$(printf '%s\n' "$cids" | tr ',' '\n' | while IFS= read -r k; do [ -z "$k" ] || sitrep_task_label "$rows" "$k"; done | awk 'NF' | paste -sd' ' - | sed 's/ / → /g')"
    csz="$(printf '%s\n' "$rows" | awk -F'\t' -v c=",$cids," "$_PLAN_MINUTES_AWK"'index(c, "," $1 ",") { t += size_minutes($7) } END { print t + 0 }')"
    SG_K_CHAIN="$clab, $csz min"
  fi
  SG_K_UNSCALED="-"; SG_K_WAITS="no"
  SG_BASIS="clock.now plus the longer of close.chain and the longest remaining time of a running task, a running task at its size less its elapsed, build tasks"
  if [ "${bn:-0}" -ge 3 ] && [ "${bs:-0}" -gt 0 ]; then
    SG_BASIS="$SG_BASIS scaled by the $bn landed build tasks' own time over their size, $bo min over $bs sized min, every other task at face value"
  else
    SG_BASIS="$SG_BASIS at 1×: $([ "${bn:-0}" -eq 1 ] && echo "1 landed build task has" || echo "${bn:-0} landed build tasks have") a launch and a landing on record, under 3, every other task at face value"
  fi
  [ -z "$hrow" ] || SG_BASIS="$SG_BASIS; a task held on you is unscaled"
  if [ -n "$dlv_at" ]; then
    cl="$(sitrep_clock "$dlv_at" "$now")"; SG_PREDICTED="$cl"; SG_BASIS="delivered at $cl; nothing is left to forecast"
  elif [ -z "$appr_at" ]; then
    SG_PREDICTED="-"; SG_BASIS="no forecast until the plan is approved at Step 3"
  elif [ "${SG_K_CHAIN%%:*}" = unknown ]; then
    SG_PREDICTED="-"; SG_BASIS="the chain is $SG_K_CHAIN"
  elif [ -z "$cids" ]; then
    SG_PREDICTED="$SG_C_NOW"; SG_BASIS="no task is open; nothing is left to forecast"
  else
    top="$cmins"; [ "${amin:-0}" -le "$top" ] || top="$amin"
    SG_PREDICTED="$(sitrep_clock "$(awk -v n="$now" -v m="$top" 'BEGIN { printf "%d", int((n + m * 60) / 60 + 0.5) * 60 }')" "$now")"
    [ "$mode" = sheet ] || { SG_LINE_CLOSE="$SG_PREDICTED"; return 0; }
    wun="$(sitrep_close_weights "$rows" "$now" "1/1" "" "$launches")"
    chain1="$(sitrep_chain "$plan" "$rows" "$wun" "$edges")"; cmins1=0
    case "$chain1" in chain$'\t'*) cmins1="${chain1##*$'\t'}" ;; esac
    top1="$cmins1"; atop="$(printf '%s\n' "$wun" | awk -F'\t' '$1 == "A" { print $2 }')"; [ "${atop:-0}" -le "$top1" ] || top1="$atop"
    SG_K_UNSCALED="$(sitrep_clock "$(( (now + top1 * 60 + 30) / 60 * 60 ))" "$now")"
    # an ask on the user holding a task the prediction rests on, the release or the merge: assumed answered now
    k="$(printf '%s\n' "$SG_ASKS" | awk -F'\t' -v labs="$(printf '%s' "$clab" | sed 's/ → / /g') $([ -z "$aid" ] || sitrep_task_label "$rows" "$aid")" '
      BEGIN { n = split(labs, l, " "); for (i = 1; i <= n; i++) on[l[i]] = 1 }
      NF >= 2 && $1 != "" && $5 == "user" { h = $2; hit = 0; gsub(/,| and /, " ", h); m = split(h, w, " ")
        for (i = 1; i <= m; i++) if ((w[i] in on) || w[i] == "release" || w[i] == "merge") hit = 1
        if (hit) printf "%s%s", (c++ ? " " : ""), $1 }')"
    # shellcheck disable=SC2086
    [ -z "$k" ] || SG_K_WAITS="yes: $(english_list 99 $k)"
  fi
  [ "$mode" != sheet ] || SG_FALSE="$(sitrep_false_none "${fn:-0}" "$SG_K_CHAIN" "$SG_BASIS")"
  [ -z "$SG_FALSE" ] || return 2
  SG_LINE_CLOSE="$SG_PREDICTED"; [ "$SG_PREDICTED" != - ] || SG_LINE_CLOSE="not forecast"
  [ -z "$appr_at" ] || [ "${SG_K_CHAIN%%:*}" != unknown ] || SG_LINE_CLOSE="$SG_K_CHAIN"
  SG_P_TIME="$SG_C_SHARE"; SG_P_WORK="$SG_W_SHARE"
  [ "$mode" = sheet ] || return 0
  SG_SO_FAR="$(sitrep_so_far "$plan" "$growth" "$rows")"

  # ---- correctness and waste
  local k rv q sc res at ev nf passed=0 failed=0 neither=0 running=0 jhead jv jrc open idle_min rg rr rn rd rk g m st t md rdg fr u sn sg sr nsu cr
  rv="$(sitrep_reviews "$plan" "$root")"
  SG_REVIEWS=""
  # The judge's count, as the release approval marks its reviews (lib/proof.sh `facts_review_mark` at the working
  # head); an unread question is not counted. A plan the judge cannot deal counts each question and scope once by its
  # latest result.
  jhead="$(proof_branch_head "$plan" "$root" 2>/dev/null)" || jhead=""
  jv=""; jrc=2
  if [ -n "$jhead" ] && declare -F facts_reviews >/dev/null 2>&1; then jv="$(facts_reviews "$plan" "$jhead" 2>/dev/null)"; jrc=$?; fi
  if [ "$jrc" -ne 2 ]; then
    SG_T_REVIEWS_WHAT="the reviews, each question once as the judge reads it at the head"
    # cut with no case: a case pattern's ) in this here-string's substitution reads as its end
    read -r passed failed neither <<< "$(while IFS='	' read -r q _ st _; do
        [ -n "$q" ] || continue
        res=" $(proof_last_line "$plan" review "$q" 2>/dev/null)"; [ "$res" != " " ] || continue
        k="${res##* result=}"; if [ "$k" != "$res" ]; then res="${k%% *}"; else res=""; fi
        facts_review_mark "$st" "$res"
      done <<< "$jv" | awk '{ n[$1]++ } END { print n["pass"] + 0, n["fail"] + 0, n["neither"] + 0 }')"
  else
    SG_T_REVIEWS_WHAT="the reviews, each question and scope once by its latest result"
    read -r passed failed <<< "$(printf '%s\n' "$rv" | awk -F'\t' '
      function norm(s) { if (length(s) == 17 && substr(s, 17, 1) == "Z") return substr(s, 1, 16) ":00Z"; return s }
      NF >= 6 { k = $1 SUBSEP $2; a = norm($4); if (!(k in r) || a == "-" || t[k] == "-" || a >= t[k]) { r[k] = $3; t[k] = a } }
      END { for (k in r) { if (r[k] == "pass" || r[k] == "flag") p++; else if (r[k] ~ /^(fail|unweighed)$/) f++ }; print p + 0, f + 0 }')"
  fi
  while IFS='	' read -r q sc res at ev nf; do
    [ -n "$q" ] || continue
    k="$(iso_epoch "$at" 2>/dev/null)"
    case "$k" in ''|*[!0-9]*) at="-" ;; *) at="$(sitrep_clock "$k" "$now")" ;; esac
    SG_REVIEWS="${SG_REVIEWS}review: question=$q scope=$sc result=$res at=$at open-findings=$nf record=$ev"$'\n'
  done <<SITREP_RV
$rv
SITREP_RV
  while IFS= read -r k; do
    [ -n "$k" ] || continue
    running=$((running + 1))
    SG_REVIEWS="${SG_REVIEWS}review: question=$k scope=whole result=running at=- open-findings=0 record=-"$'\n'
  done <<SITREP_RUNNING
$(printf '%s\n' "$rows" | awk -F'\t' '{ s = tolower($10); gsub(/[ \t]/, "", s); k = $3; gsub(/[ \t]/, "", k) } k == "review" && s == "active" { print $1 }')
SITREP_RUNNING
  # a record read twice counts its findings once
  open="$(printf '%s\n' "$rv" | awk -F'\t' 'NF >= 6 { o[$5] = $6 } END { for (e in o) t += o[e]; print t + 0 }')"
  SG_T_REVIEWS="$passed passed, $failed failed, $running running"; SG_T_REVIEWS_UNIT="count passed, failed, running"
  if [ "${neither:-0}" -gt 0 ]; then
    SG_T_REVIEWS="$passed passed, $failed failed, $neither not passed, $running running"; SG_T_REVIEWS_UNIT="count passed, failed, not passed, running"
  fi
  SG_T_FINDINGS="$open"
  # from a variable: bash 3.2 runs a here-string substitution under the read's IFS
  k="$(sitrep_suites "$plan")"
  IFS='	' read -r sn sg sr <<< "$k"
  SG_T_RUN="${sn:-0}: ${sg:-0} green, ${sr:-0} red"
  SG_T_STANDING=""
  bionic_need line.sh line_standing_open && SG_T_STANDING="$(line_standing_open "$(line_record "$plan")" 2>/dev/null | while IFS=$'\t' read -r s h _; do [ -z "$s" ] || line_open_said standing "$s" "$h"; done)"
  nsu="$(for k in "$root"/tests/*.test.sh; do [ -f "$k" ] && printf '%s\n' "$k"; done | awk 'END { print NR }')"
  SG_T_TOTAL="$nsu"; [ "$nsu" -gt 0 ] || SG_T_TOTAL="-"
  # the whole run from lib/proof.sh `proof_whole_text`
  if [ "$(plan_regression "$plan" 2>/dev/null)" = no ]; then SG_T_WHOLE="not run (regression: no, Step 0)"
  else
    bionic_need proof.sh proof_whole_text
    SG_T_WHOLE="$(proof_whole_text "$plan" "$root" 2>/dev/null)"
    case "$SG_T_WHOLE" in none) SG_T_WHOLE="not run yet" ;; '') SG_T_WHOLE="unverified" ;; esac
  fi
  # the follower's line, from lib/follow.sh `follow_said`
  SG_T_VERSIONS=""; ! bionic_need follow.sh follow_said || SG_T_VERSIONS="$(follow_said "$plan" "$root" 2>/dev/null)"
  [ -n "$SG_T_VERSIONS" ] || SG_T_VERSIONS="unverified"
  if bionic_need run.sh plan_regression_clause; then SG_T_SCHEDULE="$(plan_regression_clause "$(plan_regression_at "$plan")" "$root")"
  else SG_T_SCHEDULE="$(bionic_unread "when the whole suite runs")"; fi
  if bionic_need follow.sh follow_run_words; then SG_T_NAME="$(follow_run_words "$root")"; else SG_T_NAME="$(bionic_unread "the whole run's command")"; fi
  # the cap as the newest release check printed it, quoted as the release approval does
  cr=""; ! sitrep_check_log "$plan" "$root" || cr="$(sitrep_check_quote test-size)"
  if [ -n "$cr" ]; then SG_T_CAP="${cr#*: }"
  else SG_T_CAP="not measured: no release check has run, or its log holds no count"; fi
  idle_min="$(sitrep_idle_minutes "$plan")"
  SG_X_NARROW="$(sitrep_narrow_minutes "$plan")"
  if [ -n "$SG_X_NARROW" ]; then SG_X_NARROW="narrow $SG_X_NARROW min"; else SG_X_NARROW="narrow not measured: the log holds no room event"; fi
  # a run killed at the gate (rc over 128) is discarded
  case "$lr1" in
    *'· runs: green='*)
      rg="${lr1#*runs: green=}"; rg="${rg%% *}"; rr="${lr1#* red=}"; rr="${rr%% *}"
      rn="${lr1#* none=}"; rn="${rn%% *}"; rd="${lr1#* discarded=}"; rd="${rd%% *}" ;;
    *) rg=0 rr=0 rn=0 rd=0 ;;
  esac
  rk="${lr1##*killed=}"; case "$rk" in ''|*[!0-9]*) rk=0 ;; esac
  SG_X_RUNS="$((rd + rk)) of $((rg + rr + rn + rd + rk))"
  if [ -n "$idle_min" ]; then SG_X_IDLE="$idle_min min"; else SG_X_IDLE="not measured: the fill record gave no idle minutes"; fi
  SG_X_WAIT="$(sitrep_waiting "$plan" "$root" "$rows" "$now" "$SG_ASKS" "$appr_at")"
  # the pace's time is the minutes since the approval less the minutes waited on the person; a count that timed only
  # some asks takes off the minutes it timed
  if [ "$SG_C_SHARE" != - ] && [ -n "$span" ] && [ "$span" -gt 0 ]; then
    wm="${SG_X_WAIT%% min*}"; case "$wm" in ''|*[!0-9]*) wm=0 ;; esac
    wm=$(( el - wm )); [ "$wm" -ge 0 ] || wm=0
    SG_P_TIME="$(sitrep_share "$wm" "$span")"
  fi
  SG_X_FAILED="$(sitrep_red_count "$plan")"
  SG_PACE="$SG_P_WORK of the live work's sized minutes landed, in $SG_P_TIME of the forecast time"
  SG_CORRECT="suites run $SG_T_RUN; whole run $SG_T_WHOLE; reviews $SG_T_REVIEWS; $SG_T_FINDINGS open $(english_noun "$SG_T_FINDINGS" finding findings)"
  SG_WASTE="dropped $SG_W_DROPPED; $SG_X_RUNS suite runs discarded; $SG_X_IDLE ready and unstarted; $SG_X_NARROW; $SG_X_WAIT waiting on you; failed commands $SG_X_FAILED"
  SG_GOAL="$(plan_goal_paragraph "$plan")"
  SG_GOAL_LINES=""; SG_GOAL_MAP=""; g=0; m=0; k=0; u=0
  # split by hand: a tab-split read closes up an empty measure
  while IFS= read -r st; do
    t="${st#*	}"; md="${t#*	}"; rdg="${md#*	}"; st="${st%%	*}"; t="${t%%	*}"; md="${md%%	*}"
    [ -n "$t" ] || continue
    # the theme's mapping is no goal: printed after the goals
    if [ "$st" = mapping ]; then SG_GOAL_MAP="${SG_GOAL_MAP}${t}"$'\n'; continue; fi
    # a theme's row ends in its opener, a fifth field
    fr=""; case "$rdg" in *'	'*) fr="${rdg#*	}"; rdg="${rdg%%	*}" ;; esac
    g=$((g + 1))
    st="$(plan_goal_status "$st")"
    case "$st" in met) m=$((m + 1)) ;; 'not measured') k=$((k + 1)) ;; unreadable) u=$((u + 1)) ;; esac
    md="$(plan_goal_measure "$md" "$rdg")"
    SG_GOAL_LINES="${SG_GOAL_LINES}goal: name=$t status=$st measure=$md${fr:+ for=$fr}"$'\n'
  done <<SITREP_GOALS
$SG_GOALS_READ
SITREP_GOALS
  SG_GOAL_LINES="${SG_GOAL_LINES}${SG_GOAL_MAP}"
  return 0
}

sitrep_share() { printf '%s%%' "$(( ($1 * 200 + $2) / ($2 * 2) ))"; }  # <part> <whole, not 0> -> the share, to the nearest percent

# sitrep_turn_ends <plan> <now> -> `<k> of <n> (<share>%)`, the turn ends out of time; nothing while the log holds none
sitrep_turn_ends() {
  local r late all
  r="$(reader_turn_ends "$1" "$2")" || { printf 'unverified\n'; return 0; }
  read -r late all <<< "$r"
  [ "${all:-0}" -eq 0 ] || printf '%s of %s (%s)\n' "$late" "$all" "$(sitrep_share "$late" "$all")"
}

# sitrep_ask_lines -> one `ask:` line per ask: `blocks=yes` only when it holds something and waits on the user;
# `waits=` stands last. The handoff's head reads this same rule; the model decides neither field. Each is followed by
# its `ask-closes:` line, the command that closes its kind (lib/owed.sh `owed_closer`), a line of its own so the
# reader of the `ask:` fields never sees it.
sitrep_ask_lines() {
  local k h t r w b
  while IFS='	' read -r k h t r w _; do
    [ -n "$k" ] || continue
    [ -n "$w" ] || w=user
    if [ "$h" != nothing ] && [ "$w" = user ]; then b=yes; else b=no; fi
    printf 'ask: key=%s holds=%s title=%s raised=%s blocks=%s waits=%s\n' "$k" "$h" "$t" "$r" "$b" "$w"
    case "$k" in decide:D*) b=', or --yes|--no' ;; *) b="" ;; esac
    printf 'ask-closes: key=%s command=%s\n' "$k" "$(owed_closer "$k")$b"
  done <<SITREP_SHEET_ASKS
$SG_ASKS
SITREP_SHEET_ASKS
}

# sitrep_so_far <plan> [<units_growth output>|--no-rows] [<units_rows output>] -> `run.so-far: <n> acts taken by hand ·
# <m> open asks`, then the own tasks' ids, and one `own:` line each, its title off SG_TASKS.
sitrep_so_far() {
  local h a o="" l n=0
  h="$(_sitrep_ask "$1" reader_q_hands "$1")" && _sitrep_reader && a="$(_proof_ask "$1" reader_q_asks "$1")" || return 2
  case "${2:-}" in ''|--no-rows) ;; *) o="$(printf '%s\n' "$SG_TASKS" "${3:-}" "$2" | awk -F'\t' "$_PLAN_MINUTES_AWK"'
      /^task: id=/ { split($0, w, " "); d = $0; sub(/^.* desc=/, "", d); sub(/ note=.*/, "", d); t[substr(w[2], 4)] = d; next }
      NF >= 10 { m[$1] = size_minutes($7); next }
      $4 == "own" { v = $3; sub(/ · .*/, "", v); l = l (c++ ? ", " : "") $1
        s = s "\nown: id=" $1 " title=" t[$1] " cause=" (v == "" ? "none recorded" : v) " adds=" m[$1] }
      END { if (c) printf "%d\t%s%s", c, l, s }')" ;; esac
  h="$(printf '%s\n' "$h" | awk -F'|' "$_READER_AWK"'NF && !(ev() == "hand" && line_kv("what") ~ '"$READER_LATE"') { n++ }
    END { print n + 0 }')"
  while IFS= read -r l; do [ -z "$l" ] || n=$((n + 1)); done <<< "$a"; a="$n"
  [ -z "$o" ] || o=" · ${o%%	*} $(english_noun "${o%%	*}" row rows) made on the orchestrator's own call: ${o#*	}"
  printf 'run.so-far: %s %s taken by hand · %s open %s%s\n' "$h" "$(english_noun "$h" act acts)" "$a" "$(english_noun "$a" ask asks)" "$o"
}

sitrep_standing() {  # <plan> -> each early yes and ruling that stands: its words, giver and local time, then its uses; 2 unread
  local r k s at w u by e
  r="$(owed_standing "$1")" && bionic_need time.sh time_local || return 2
  [ -n "$r" ] || return 0
  while IFS=$'\037' read -r k s at w u _ by; do
    e="$(iso_epoch "$at")" && at="$(time_local "$e" '%Y-%m-%d %-I:%M %p %Z')"
    printf 'standing: %s %s — %s · %s %s\n' "$k" "$s" "$w" "${by:--}" "$at"
    for e in $u; do printf '  %s covered %s · %s\n' "$k" "${e%%@*}" "${e#*@}"; done
  done <<< "$(printf '%s\n' "$r" | tr '\t' '\037')"
}

sitrep_m() { printf '%s: %s — %s · unit: %s · %s\n' "$1" "$2" "$3" "$4" "$5"; }

sitrep_sheet() {  # [<root>] -> the sheet; with the root, this session's restart line (lib/patrol.sh `restart_sheet_line`)
  printf '%s\n' "$SITREP_SHEET_HEAD"
  printf 'run.release: %s\nrun.name: %s\nrun.wave: %s\nrun.now: %s\nrun.step: %s\n' "$SG_RELEASE" "$SG_NAME" "$SG_WAVE" "$SG_NOWW" "$SG_STEP"
  printf 'run.project: %s\nrun.started: %s\nrun.last-landing: %s\n' "$SG_PROJECT" "$SG_STARTED" "$SG_LAST"
  [ -z "$SG_GOAL" ] || printf 'run.goal: %s\n' "$SG_GOAL"
  printf '%s\n' "$SG_STEPS"
  printf '%s' "$SG_TASKS"
  sitrep_m clock.now "$SG_C_NOW" "when this sheet was printed" "local time" "source: the verb's clock"
  sitrep_m clock.approved "$SG_C_APPR" "when you approved the plan at Step 3" "local time" "source: the plan's approved-by: line"
  sitrep_m clock.forecast "$SG_C_FC" "how long the plan said the run would take, and when that ends" "wall-clock hours, local time" "source: $SG_C_FCW plus clock.approved"
  sitrep_m clock.elapsed "$SG_C_EL" "wall clock since the approval" "h min" "source: clock.now less clock.approved"
  sitrep_m clock.elapsed-share "$SG_C_SHARE" "the forecast used so far by the wall clock, waiting on you included" "% of clock.forecast" "source: clock.elapsed over the forecast's hours"
  sitrep_m work.planned "$SG_W_PLANNED" "the tasks in the plan at the approval" "count, sized minutes" "source: the Tasks rows whose own line names no joining after the approval"
  sitrep_m work.added "$SG_W_ADDED" "the tasks added since the approval" "count, sized minutes" "source: the Tasks rows whose own line says task-add added them, or a split made them, after the approval"
  sitrep_m work.by-cause "$SG_W_CAUSES" "the tasks planned, the tasks now and each task added since the approval under its cause" "count" "source: the Tasks rows; each row's birth, the findings moved to it and the plan's amendments in the run's log"
  sitrep_m work.dropped "$SG_W_DROPPED" "the tasks dropped" "count, sized minutes" "source: the rows with status dropped"
  sitrep_m work.landed "$SG_W_LANDED" "the tasks landed" "count, sized minutes of the live work's sized minutes, % of them" "source: the rows with status landed"
  sitrep_m work.left "$SG_W_LEFT" "the tasks neither landed nor dropped" "count, sized minutes" "source: the remaining rows"
  sitrep_m work.width "$SG_W_WIDTH" "how many tasks ran at once, launch to landing or to now" "tasks, the median over the minutes any task ran and the peak" "source: the rosters' launches and the landing record's landed: lines"
  sitrep_m work.task-time "$SG_W_TT" "the landed tasks' own time, each launch to its cancel or the first landing, against their size" "minutes against sized minutes" "source: the run's dispatch, cancel and published events, as past runs are timed"
  sitrep_m stops.since-approval "${SG_STOPS:-unverified} · target 1" "the rounds you answered since the approval" "count" "source: the run's register"
  sitrep_m pace.time-used "$SG_P_TIME" "the share of the forecast time the run used, the time since the approval less the minutes it waited on you" "% of clock.forecast" "source: clock.elapsed less the minutes in waste.waiting-on-you, over the forecast's hours"
  sitrep_m pace.work-landed "$SG_P_WORK" "the share of the live work landed, as in work.landed" "% of the live work's sized minutes" "source: work.landed"
  sitrep_m close.chain "$SG_K_CHAIN" "the longest run of tasks left that must go one after another" "task labels, sized minutes" "source: the open rows' reads, a verify row ahead of the integrate row"
  sitrep_m close.predicted "$SG_PREDICTED" "when the run is expected to end" "local time" "basis: $SG_BASIS"
  sitrep_m close.unscaled "$SG_K_UNSCALED" "the same, with no scaling" "local time" "source: clock.now plus the same spans, every task at its sized minutes"
  sitrep_m close.waits-on-you "$SG_K_WAITS" "whether the prediction assumes you answer now" "yes or no, and which asks" "source: the open asks that hold a task on close.chain or the longest-running task, the release or the merge"
  sitrep_m tests.suites-run "$SG_T_RUN" "the suites run this wave, each by its last run" "count run: count green, count red" "source: the landing record's verdicts"
  [ -z "$SG_T_STANDING" ] || printf '%s\n' "$SG_T_STANDING"
  sitrep_m tests.suites-total "$SG_T_TOTAL" "the suites in the project" "count" "source: the project's tests/*.test.sh, every suite tests/run.sh runs"
  sitrep_m tests.whole-run "$SG_T_WHOLE" "the run of the $SG_T_NAME" "not run (and why), or green or red at a commit" "source: the plan's regression: and its proof"
  sitrep_m tests.versions "$SG_T_VERSIONS" "the working branch's newest version, the newest one a whole run proved, and the follower that runs the $SG_T_NAME (regression:, Step 0): ${SG_T_SCHEDULE}" "commits, 8 hex, and the follower's state" "source: the working branch's ref, the regression proofs and the follower's results"
  sitrep_m tests.cap "$SG_T_CAP" "the cap on tests as the release check printed it, and the head it ran at" "characters of tests, their ceiling, the room left" "source: the log of the newest release check, as the release approval quotes it"
  sitrep_m reviews "$SG_T_REVIEWS" "${SG_T_REVIEWS_WHAT:-the reviews, each question and scope once by its latest result}" "${SG_T_REVIEWS_UNIT:-count passed, failed, running}" "source: the review proofs and the review tasks in flight"
  sitrep_m findings.open "$SG_T_FINDINGS" "the review findings not yet closed" "count" "source: the review records"
  sitrep_m "turn ends out of time" "${SG_TURN_ENDS:-none recorded}" "the ends of a turn whose checks never finished, late or killed, of all the run's" "count of count, share" "source: the run's log"
  sitrep_m waste.dropped "$SG_W_DROPPED" "the tasks dropped, as work.dropped" "count, sized minutes" "source: the rows with status dropped"
  sitrep_m waste.runs-discarded "$SG_X_RUNS" "the suite runs thrown away" "count of all suite runs" "source: the landing record and the gate"
  sitrep_m waste.ready-unstarted "$SG_X_IDLE" "the minutes a ready task sat while the machine had room" "minutes" "source: the fill record"
  sitrep_m waste.narrow "${SG_X_NARROW#narrow }" "the minutes the machine had room and rows waited" "minutes" "source: the pass's room events"
  sitrep_m waste.failed-commands "$SG_X_FAILED" "the run's Bash commands that failed, each under the first test of the red table it meets" "count, then a count per kind in the table's order" "source: the transcripts of the run's sessions and of their agents"
  sitrep_m waste.waiting-on-you "$SG_X_WAIT" "the minutes a task waited on an ask, overlaps counted once" "minutes, and which asks" "source: the register's opened and closed times; a decision with no opened time, its first put in the design ledger"
  [ -z "${SG_SO_FAR:-}" ] || printf '%s\n' "$SG_SO_FAR"
  printf '%s' "$SG_GOAL_LINES"
  [ -z "${1:-}" ] || ! declare -F restart_sheet_line >/dev/null 2>&1 \
    || restart_sheet_line "$1" "${SESSION_ID:-$(session_id 2>/dev/null)}"
  sitrep_ask_lines
  ! declare -F owed_unheard >/dev/null 2>&1 || owed_unheard "$SG_ASKS" "$(sitrep_blocked_on_you)"
  printf '%s' "$SG_REVIEWS"
}

sitrep_plan_real() { printf '%s/%s\n' "$(cd "$(dirname "$1")" 2>/dev/null && pwd -P)" "${1##*/}"; }   # <plan> -> its real path

# sitrep_false_none <tasks left> <close.chain> <close.predicted's basis> -> the reason the sheet is false when the chain
# or the basis says no task is open while tasks are left, nothing otherwise: such a sheet forecasts a close over work
# still to do, so the gather prints none.
sitrep_false_none() {
  [ "${1:-0}" -gt 0 ] 2>/dev/null || return 0
  case "$2" in 'none: no task is open'*) printf 'close.chain says no task is open while work.left is %s\n' "$1"; return 0 ;; esac
  case "$3" in 'no task is open'*) printf "close.predicted's basis says no task is open while work.left is %s\n" "$1" ;; esac
}

# sitrep_status -> `<k> of <m> tasks · owed: <n> on you · <m> on events · close <time>`, then `turn ends out of time: <k>
# of <n> (<share>%)` when the log holds any, then the queue when the gather read one (`status` mode): the landings in
# progress and queued, and the last landed. An ask whose wait is not read as an event is the user's.
sitrep_status() {
  local on ev
  case "${SG_UNREAD:-}" in
    '') ;;
    landings) printf "the run's status could not be read: its landings could not be read; ask again\n"; return 2 ;;
    *) printf "the run's status could not be read: its facts did not fold; ask again\n"; return 2 ;;
  esac
  read -r on ev <<SITREP_COUNT
$(sitrep_owed_counts)
SITREP_COUNT
  printf '%s · owed: %s on you · %s on events · close %s%s%s\n' "$SG_TASKCOUNT" "$on" "$ev" "$SG_LINE_CLOSE" \
    "${SG_TURN_ENDS:+ · turn ends out of time: $SG_TURN_ENDS}" "${SG_QUEUE:+ · $SG_QUEUE}"
}

# sitrep_owed_counts -> `<on you> <on events>`, the one count the status line and the tick's rest read.
sitrep_owed_counts() {
  printf '%s\n' "${SG_ASKS:-}" | awk -F'\t' 'NF && $1 != "" { if (index($5, "event ") == 1) e++; else n++ } END { print n + 0, e + 0 }'
}

# sitrep_waits_only_on_you -> rc 0 when the asks were read, one or more is open and all wait on the user; else 1.
sitrep_waits_only_on_you() {
  local on ev
  [ "${SG_UNREAD+set}" = set ] && [ -z "$SG_UNREAD" ] || return 1
  read -r on ev <<SITREP_COUNT
$(sitrep_owed_counts)
SITREP_COUNT
  [ "${on:-0}" -ge 1 ] && [ "${ev:-0}" -eq 0 ]
}

# sitrep_blocked_on_you -> yes when an ask's `blocks=` is yes, else no; the lines are read whole first, so no reader
# quits early and the answer cannot flip under pipefail.
sitrep_blocked_on_you() {
  local lines
  lines="$(sitrep_ask_lines)"
  case "$lines" in
    *' blocks=yes waits='*) printf 'yes\n' ;;
    *) printf 'no\n' ;;
  esac
}

# _sitrep_span_minutes <plan> <stop|room> -> `<minutes> <events>` from the run's `sum` answer, exit 2 when unread: one
# slot a turn, the last meeting the answer's test owning the interval to now while the run is open.
_sitrep_span_minutes() {
  local plan="$1" FR_OPEN=no FR_SPAN
  _lr_reader || return 2
  run_open "$plan" && FR_OPEN=yes
  FR_SPAN="$(reader_kept_read "$plan" state -v want="$2" -v open="$FR_OPEN" -v now="$(time_now)" '
    $1 == "sum" && line_kv("of") == want {
      s = line_kv("t") + 0; k = line_kv("last") + 0
      if (open == "yes" && line_kv("on") + 0 == 1 && now + 0 > k) s += now - k
      print s, line_kv("n") }')" || return 2
  case "$FR_SPAN" in [0-9]*' '[0-9]*) ;; *) FR_SPAN="0 0" ;; esac
  printf '%d %s\n' "$(( (${FR_SPAN% *} + 30) / 60 ))" "${FR_SPAN#* }"
}

# sitrep_idle_minutes <plan> -> the minutes a `stop` event's idle= named a ready row left while a slot was free.
sitrep_idle_minutes() {
  local m
  m="$(_sitrep_span_minutes "$1" stop)" || return 2
  printf '%s\n' "${m% *}"
}

# sitrep_narrow_minutes <plan> -> the minutes a pass's `room` event read free room while rows waited, nothing with no
# such event. free= is the room beside the writers running, so fewer run than it allows.
sitrep_narrow_minutes() {
  local m
  m="$(_sitrep_span_minutes "$1" room)" || return 2
  [ "${m#* }" = 0 ] || printf '%s\n' "${m% *}"
}

sitrep_ask_words() {
  printf '%s\n' "$SG_ASKS" | awk -F'\t' 'NF >= 3 && $1 != "" { w = ""; if (index($5, "event ") == 1) w = " · waits on " substr($5, 7); print $3 " — holds " $2 w }'
}

# sitrep_tick_gather <plan> -> rc 0 once the tick gathered the plan at its own root; 1 with no plan or no proof
# record. Once a tick: the band's predicate and the sitrep line read the same facts.
sitrep_tick_gather() {
  local plan="${1:-}" root
  [ -z "$plan" ] || [ "${SG_TICK_PLAN:-}" != "$plan" ] || return 0
  { [ -n "$plan" ] && [ -f "$plan" ] && [ ! -L "$plan" ]; } || return 1
  bionic_need proof.sh proof_plan_slug || return 1
  root="$(cd "$(project_root "${plan%/*}")" 2>/dev/null && pwd -P)"
  [ -n "$root" ] || return 1
  sitrep_line_gather "$plan" "$root" 2>/dev/null
  SG_TICK_PLAN="$plan"
}

# sitrep_line_gather <plan> <root> -> SITREP_LINE_FACTS set in this shell, rc as sitrep_gather's `status`; inside a
# held command one reading per fact state, keyed so an append moves it.
SITREP_LINE_FACTS="SG_UNREAD SG_ASKS SG_TASKCOUNT SG_LINE_CLOSE SG_TURN_ENDS SG_QUEUE"
_sitrep_line_reading() {  # <plan> <root> -> the line's facts as assignments, from one gather
  local v
  sitrep_gather "$1" "$2" status || return
  for v in $SITREP_LINE_FACTS; do printf '%s=%q\n' "$v" "${!v:-}"; done
}
sitrep_line_gather() {
  local r
  SG_UNREAD=yes; SG_ASKS=""; SG_QUEUE=""; SG_TURN_ENDS=""
  { _sitrep_hold "$1" && _sitrep_facts_at "$1" && r="$(_proof_derive sitrep_line "$1"$'\t'"$2" _sitrep_line_reading "$1" "$2")"; } || return 2
  eval "$r"
}

# sitrep_tick_line <plan> -> `poker: sitrep <status>`, byte-equal to `--line`; silent with no plan or proof record.
sitrep_tick_line() {
  sitrep_tick_gather "${1:-}" || return 0
  say "sitrep $(sitrep_status)"
}

  # THE HANDOFF DOCUMENT, written whole by this verb to lib/handoff.sh `handoff_home_file` (the bound run's slug, else
  # the purpose's, else the branch's), never in source control: the bionic folder gets its ignore file, or the
  # handoffs folder its own. The kind line; the head: title, the run's status line when bound, `Blocked on you:` and
  # one line per open ask; then Summary · Goal · State · Findings · Decisions · Ruled out · Open · Suggested skills ·
  # Next · Resume. State is this verb's alone (clocks, tree, runs, agents, and bound the plan, step, branches, open
  # tasks and watch; a closed run's lines are close-out.sh `closed-form`'s); the rest is composed on stdin. Redacted
  # and folded; the unfolded last line is the resume command. Bound, a handoff event follows, best-effort, after the
  # file. REFUSED (2), nothing written: the path a link or directory; (1) a bound run whose step cannot
  # be read. A plan with no `## Tasks` yet is handed off: its State names the step and says no tasks are open.
  poker_verb_handoff() {
    HO_IN=""; [ -t 0 ] || HO_IN="$(cat)"
    HO_E="$(sitrep_now)"
    HO_NOW="$(epoch_iso "$HO_E")"
    HO_CF="$(mktemp "${TMPDIR:-/tmp}/bionic-handoff.XXXXXX")" || HO_CF=/dev/null
    HO_SID="$(session_id 2>/dev/null)" || HO_SID=""
    HO_MODE=none; HO_ROOT=""
    if [ -n "$HO_SID" ] && engaged_session "$(project_root "$PWD")" "$HO_SID"; then
      case "$(session_run "$(cd "$(project_root "$PWD")" 2>/dev/null && pwd -P)" "$HO_SID")" in
        'bound-open '*) HO_MODE=open ;;
        'bound-closed '*)
          HO_RUN="$(session_run "$(cd "$(project_root "$PWD")" 2>/dev/null && pwd -P)" "$HO_SID")"
          if plan_delivered "${HO_RUN#bound-closed }"; then
            HO_MODE=closed
          fi ;;
      esac
    fi
    if [ "$HO_MODE" != none ]; then
      plan_verb_open handoff closed-ok
      HO_ROOT="$PV_REPO"
      trap 'rm -f "$PV_NEW" "$PV_NEW.2" ${PV_MARK:+"$PV_MARK"} "$HO_CF"' EXIT
      if [ "$HO_MODE" = open ]; then
        [ -z "${PV_CUR_UNREAD:-}" ] || poker_unread "the run's step" "handoff with the same arguments" 1
      fi
      poker_need proof.sh proof_plan_slug "handoff with the same arguments"
      bionic_need line.sh _line_entries || :
      HO_SLUG="$(proof_plan_slug "$PV_PLAN")"
      HO_RUNWORD="$HO_SLUG"
    else
      HO_ROOT="$(project_root_or_refuse "$PWD")" || exit 2
      HO_TMP=""; trap 'rm -f ${HO_TMP:+"$HO_TMP"} "$HO_CF"' EXIT
      HO_RUNWORD="no run bound"
    fi
    HO_PURPOSE="$(printf '%s' "$HO_ARG_PATH" | tr -d '[:cntrl:]' | handoff_redact /dev/null)"
    if [ "$HO_MODE" = none ]; then
      HO_SLUG="$(handoff_slug "$HO_PURPOSE")"
      [ -n "$HO_SLUG" ] || HO_SLUG="$(handoff_slug "$(git -C "$HO_ROOT" symbolic-ref --short -q HEAD 2>/dev/null)")"
      [ -n "$HO_SLUG" ] || HO_SLUG=session
    fi
    HO_COMP="$(printf '%s\n' "$HO_IN" | handoff_compose)"
    HO_STEP=""; [ "$HO_MODE" != open ] || HO_STEP="$PV_CUR"
    if [ -n "$HO_STEP" ] && HO_TYPED="$(handoff_steps_typed "$HO_COMP" | awk -v s="$HO_STEP" '$1 != s')" && [ -n "$HO_TYPED" ]; then
      die "REFUSED — the Summary names step $(printf '%s' "$HO_TYPED" | head -n 1), and the run's log holds step $HO_STEP; the verb writes the step itself; nothing was written; run again: handoff with the step left out of the Summary."
      exit 2
    fi
    HO_FILE="$(handoff_home_file "$HO_ROOT" "$HO_SLUG")"
    HO_REL="${HO_FILE#"$HO_ROOT"/}"
    if [ -L "$HO_FILE" ] || [ -d "$HO_FILE" ] || [ -L "${HO_FILE%/*}" ]; then
      die "REFUSED — the handoff's path is a link or a directory ($HO_REL); nothing was written."
      exit 2
    fi
    # never tracked: the bionic folder with its ignore file, else the handoffs folder given one
    HO_HAD_HOME=yes; [ -d "$HO_ROOT/.bionic" ] || HO_HAD_HOME=no
    mkdir -p "${HO_FILE%/*}" 2>/dev/null || poker_unwritten "the handoffs folder ${HO_FILE%/*}" "handoff with the same arguments"
    [ "$HO_HAD_HOME" = yes ] || printf '*\n' > "$HO_ROOT/.bionic/.gitignore"
    if is_repo "$HO_ROOT" && ! git -C "$HO_ROOT" check-ignore -q "$HO_FILE" 2>/dev/null; then
      [ -e "${HO_FILE%/*}/.gitignore" ] || printf '*\n' > "${HO_FILE%/*}/.gitignore"
    fi
    HO_TREE="$(handoff_tree_lines "$HO_ROOT")"
    HO_RUNS="$(handoff_running_lines "$HO_ROOT")"
    [ "$HO_MODE" != open ] || HO_RUNS="$(printf '%s\n%s\n' "$HO_RUNS" "$(handoff_landing_lines "$PV_PLAN" "$HO_ROOT")" | awk 'NF')"
    HO_N_RUN=0; [ -z "$HO_RUNS" ] || HO_N_RUN="$(printf '%s\n' "$HO_RUNS" | grep -c .)"
    # The live agents are the harness's: the newest ListAgents answer (lib/agents.sh), less `idle` and any a later
    # TaskStop ended. An answer outdated by a dispatch, stale or absent, is replaced by the roster's open rows, marked
    # unverified.
    HO_AGENTS=""; HO_N_AG=0; HO_VER=""
    if [ -z "$HO_SID" ]; then
      HO_VER="unverified — no session key, so this session's agents cannot be read"
    else
      HO_RF="$(roster_path "$HO_ROOT" "$HO_SID")"
      HO_TR="$(session_transcript "$HO_SID")" || HO_TR=""
      HO_LRC=4; HO_SET=""; HO_SINCE=""
      if [ -n "$HO_TR" ]; then
        _la_ensure "$HO_TR" 2>/dev/null || :; HO_SET="$(live_agents_now "$HO_TR" 2>/dev/null)"; HO_LRC=$?
        [ "$HO_LRC" -ne 0 ] || HO_SINCE="$(live_agents_since_answer "$HO_TR" 2>/dev/null)"
      fi
      HO_WHY=""
      case "$HO_LRC" in
        0) HO_DISP="$(printf '%s\n' "$HO_SINCE" | awk -F'\t' '$1 == "dispatched" { print $2; exit }')"
           [ -z "$HO_DISP" ] || HO_WHY="a dispatch at $HO_DISP postdates the newest ListAgents answer" ;;
        3) HO_WHY="the newest ListAgents answer predates the last prompt" ;;
        *) HO_WHY="no ListAgents answer in this session's transcript" ;;
      esac
      if [ -z "$HO_WHY" ]; then
        HO_VER="verified by the newest ListAgents answer"
        HO_NAMES="$(printf '%s\n' "$HO_SET" | awk -F'|' -v idle="$_LA_ROW_CLOSED_STATUS" '
            $1 != "" && $3 != idle && !($1 in seen) { seen[$1] = 1; print $1 }')"
      else
        HO_VER="unverified — $HO_WHY; the roster's open rows"
        HO_NAMES="$(roster_open_names "$HO_RF" "$HO_ROOT/.bionic/tmp/sweeper-$HO_SID.state" "$HO_SID")"
      fi
      HO_UROWS=""; [ "$HO_MODE" = none ] || HO_UROWS="$(units_rows "$PV_PLAN" 2>/dev/null)"
      while IFS= read -r HO_NAME; do
        [ -n "$HO_NAME" ] || continue
        HO_ROW="$(awk -v k="|name=$HO_NAME|" 'index($0 "|", k) { l = $0 } END { print l }' "$HO_RF" 2>/dev/null)"
        HO_TYPE="$(line_field "$HO_ROW" subagent_type)"
        HO_PROG="$(line_field "$HO_ROW" progress)"
        HO_ST="no run"
        if run_load_row "$(run_row_of "$HO_RF" "$HO_NAME")" "$HO_RF"; then run_read; HO_ST="$(run_state_words)"; fi
        HO_BRIEF="in its dispatch"
        HO_ID="$(printf '%s\n' "$HO_UROWS" | awk -F'\t' -v n="$HO_NAME" '$5 == n { print $1; exit }')"
        for HO_BF in "$HO_NAME" ${HO_ID:+"$HO_ID"}; do
          [ -f "$(docs_root "$HO_ROOT")/record/$HO_SLUG/briefs/$HO_BF.md" ] || continue
          HO_BRIEF="$(docs_root "$HO_ROOT")/record/$HO_SLUG/briefs/$HO_BF.md"; HO_BRIEF="${HO_BRIEF#"$HO_ROOT"/}"; break
        done
        HO_AGENTS="${HO_AGENTS:+$HO_AGENTS
}  - $(clean "$HO_NAME") · $(clean "${HO_TYPE:-agent}") · $HO_ST · brief $(clean "$HO_BRIEF") · progress $(clean "${HO_PROG:-none named}")"
        HO_N_AG=$((HO_N_AG + 1))
      done <<< "$HO_NAMES"
    fi
    if [ "$HO_MODE" != none ]; then
      HO_PLAN_REL="${PV_PLAN#"$PV_REPO"/}"
      HO_WS="$(watch_state "$HO_ROOT" "$HO_SID" 2>/dev/null)" || HO_WS=""
      case "$HO_WS" in
        watching\ *) HO_PATROL="watching" ;;
        resting\ *)  HO_PATROL="resting, ${HO_WS#resting }" ;;
        stopped\ *)  HO_PATROL="stopped without a word; this turn's end starts another" ;;
        *)           HO_PATROL="none yet; this turn's end starts it" ;;
      esac
      if bionic_need scale.sh scale_patrol && [ "$(scale_patrol "$PV_PLAN")" = no ]; then
        HO_PATROL="none — a task-scale run has no Patrol"
      fi
      HO_LEDGER="$(docs_root "$HO_ROOT")/record/$HO_SLUG/design-ledger.md"
    fi
    if [ "$HO_MODE" = closed ]; then
      HO_CO="$(cd "$BIONIC_LIB" 2>/dev/null && pwd -P)/../close-out.sh"
      HO_CLOSED="$(bash "$HO_CO" "$PV_PLAN" closed-form 2>/dev/null)" || HO_CLOSED=""
      case "$HO_CLOSED" in
        'resume point: '*$'\n''branch: '*) : ;;
        *) die "REFUSED — a closed run's resume point is close-out.sh's to say, and its closed-form did not print it ($HO_CO); nothing was written."
           exit 2 ;;
      esac
    elif [ "$HO_MODE" = open ]; then
      HO_HEADS=""
      for HO_B in "$(plan_working_branch "$PV_PLAN")" "$(plan_integration_branch "$PV_PLAN")"; do
        HO_H=""
        [ -z "$HO_B" ] || HO_H="$(git -C "$PV_REPO" rev-parse --verify -q "refs/heads/$HO_B^{commit}" 2>/dev/null)" || HO_H=""
        HO_HEADS="${HO_HEADS:+$HO_HEADS
}$([ -n "$HO_B" ] && printf '%s' "$(clean "$HO_B")" || printf '(none named)') @ ${HO_H:-(no such branch)}"
      done
      HO_ROWS=""
    fi
    # The head is the sheet's own facts (sitrep_gather); with no run, the session's own open asks.
    HO_RUNLINE=""; HO_ASKS=""; HO_BLOCKED=no
    if [ "$HO_MODE" != none ]; then
      bionic_need proof.sh proof_plan_slug
      HO_SRR="$(cd "$(project_root "${PV_PLAN%/*}")" 2>/dev/null && pwd -P)"
      if declare -F proof_plan_slug >/dev/null 2>&1 && [ -n "$HO_SRR" ]; then
        sitrep_gather "$PV_PLAN" "$HO_SRR" line 2>/dev/null
        HO_RUNLINE="$(sitrep_status)"; HO_ASKS="$(sitrep_ask_words)"; HO_BLOCKED="$(sitrep_blocked_on_you)"
        [ -z "${SG_UNREAD:-}" ] || { HO_BLOCKED="not read"; HO_NOROWS="not read"; }
        HO_ROWS="$( { printf '%s\n' "$SG_TASKS" | awk '/^task: id=/ { id = $2; sub(/^id=/, "", id)
                          st = $4; sub(/^state=/, "", st); if (st != "done") print "S\t" id "\t" st }'
                      units_rows "$PV_PLAN" 2>/dev/null | awk -F'\t' 'NF >= 11 { print "U\t" $1 "\t" $5 "\t" $11 }'
                    } | awk -F'\t' '
          $1 == "U" { ag[$2] = ($3 == "") ? "—" : $3; wt[$2] = ($4 == "" || $4 == "-") ? "—" : $4; next }
          $1 == "S" { n++; id[n] = $2; st[n] = $3 }
          END { for (i = 1; i <= n; i++) print "  - " id[i] " · " ((id[i] in ag) ? ag[id[i]] : "—") " · " ((id[i] in wt) ? wt[id[i]] : "—") " · " st[i] }')"
      fi
    elif [ -n "$HO_SID" ] && declare -F owed_list >/dev/null 2>&1; then
      HO_ASKS="$(OWED_ROOT="$HO_ROOT" OWED_SID="$HO_SID" owed_list 2>/dev/null | awk -F'\t' 'NF >= 3 && $1 != "" { print (($3 != "") ? $3 : $1) " — holds nothing" }')"
    fi
    # every line `<indent> TAB <text>`, redacted, folded; the last line after the fold
    HO_TITLE="Handoff · $(clean "${HO_ROOT##*/}") · $(sitrep_date "$HO_E" '%A %-I:%M %p') · $HO_RUNWORD"
    [ -z "$HO_PURPOSE" ] || HO_TITLE="$HO_TITLE · for $(clean "$HO_PURPOSE")"
    if [ "$HO_MODE" = none ]; then HO_LAST="Read $HO_REL whole, then do Next 1."; else HO_LAST="/bionic:canonical-sdlc $HO_REL"; fi
    if [ "$HO_MODE" != none ]; then HO_TMP="$PV_NEW.2"
    elif bionic_need root.sh bionic_new && bionic_new "$HO_FILE.tmp"; then HO_TMP="$BIONIC_NEW"
    else poker_unwritten "a temporary file beside $HO_FILE (make ${HO_FILE%/*} writable)" "handoff with the same arguments"
    fi
    ho_state() {  # -> the State section's lines, each with its fold indent
      printf '2\twritten: %s\n' "$(sitrep_clock "$HO_E" "$HO_E")"
      printf '2\tinstant: %s\n' "$HO_NOW"
      printf '%s\n' "$HO_TREE" | awk '{ print (/^  - / ? "4" : "2") "\t" $0 }'
      if [ -n "$HO_RUNS" ]; then printf '2\trunning (%s):\n' "$HO_N_RUN"; printf '%s\n' "$HO_RUNS" | awk '{ print "4\t" $0 }'
      else printf '2\trunning: none\n'; fi
      if [ "$HO_N_AG" -gt 0 ]; then printf '2\tagents (%s): %s\n' "$HO_N_AG" "$HO_VER"; printf '%s\n' "$HO_AGENTS" | awk '{ print "4\t" $0 }'
      else printf '2\tagents: none (%s)\n' "$HO_VER"; fi
      [ "$HO_MODE" != none ] || return 0
      printf '2\tplan: %s\n' "$HO_PLAN_REL"
      if [ "$HO_MODE" = closed ]; then
        printf '2\t%s\n' "${HO_CLOSED%%$'\n'*}"
        printf '2\tworking branch: %s\n' "${HO_CLOSED#*$'\n'branch: }"
        printf '2\tcontinuation: record/%s/continuation.md\n' "$HO_SLUG"
      else
        printf '2\tstep: %s\n' "${PV_CUR:--}"
        printf '2\tworking branch: %s\n' "${HO_HEADS%%$'\n'*}"
        printf '2\tintegration: %s\n' "${HO_HEADS#*$'\n'}"
        if [ -n "$HO_ROWS" ]; then printf '2\topen tasks (%s):\n' "$(printf '%s\n' "$HO_ROWS" | grep -c .)"; printf '%s\n' "$HO_ROWS" | awk '{ print "4\t" $0 }'
        else printf '2\topen tasks: %s\n' "${HO_NOROWS:-none}"; fi
      fi
      printf '2\twatch: %s\n' "$HO_PATROL"
    }
    {
      printf 'bionic-handoff/v1\n'
      {
        printf '0\t%s\n' "$HO_TITLE"
        [ -z "$HO_RUNLINE" ] || printf '0\t%s\n' "$HO_RUNLINE"
        printf '0\tBlocked on you: %s\n' "$HO_BLOCKED"
        printf '%s\n' "$HO_ASKS" | awk 'NF { print "2\t- " $0 }'
        printf '0\t\n'
        for HO_S in Summary Goal State Findings Decisions "Ruled out" Open "Suggested skills" Next; do
          printf '0\t%s\n' "$HO_S"
          case "$HO_S" in
            State) ho_state ;;
            Decisions)
              if [ "$HO_MODE" != none ] && [ -n "$(decisions_list "$HO_LEDGER")" ]; then
                handoff_render "$HO_COMP" Decisions | awk -F'\t' '$2 != "- none."'
                HO_LOG="$(_sitrep_log_in "${HO_LEDGER%/*}")"
                printf '2\t- every ruling of this run: session-poker.sh decisions prints them, from the run'"'"'s log, %s\n' "${HO_LOG#"$HO_ROOT"/}"
              else
                handoff_render "$HO_COMP" Decisions
              fi ;;
            *) handoff_render "$HO_COMP" "$HO_S" "$HO_STEP" ;;
          esac
          printf '0\t\n'
        done
        printf '0\tResume\n'
      } | handoff_redact "$HO_CF" | cut -f2-
      printf '%s\n' "$HO_LAST"
    } >| "$HO_TMP" 2>/dev/null || poker_unwritten "the handoff at $HO_FILE" "handoff with the same arguments"
    # stdout is the resume line alone, which carries the file's path; stderr is empty on success.
    if [ "$HO_MODE" = none ]; then
      if ! mv -f "$HO_TMP" "$HO_FILE" 2>/dev/null; then
        die "REFUSED — the handoff file cannot be moved into place at $HO_FILE."
        exit 2
      fi
      printf '%s\n' "$HO_LAST"
      exit 0
    fi
    # The document first, then the event: a failed append is one line, and the verb still exits 0.
    if ! mv -f "$HO_TMP" "$HO_FILE" 2>/dev/null; then
      die "REFUSED — the handoff file cannot be moved into place at $HO_FILE."
      exit 2
    fi
    printf '%s\n' "$HO_LAST"
    if ! declare -F proof_handoff_event >/dev/null 2>&1 || ! proof_handoff_event "$PV_PLAN" "$HO_REL"; then
      say "handoff — the run's log did not take the handoff's event, so the run does not point at $HO_REL yet; run handoff again"
    fi
    exit 0
  }

  poker_verb_landing_report() {
    REPO_REAL="$(project_root_or_refuse "$PWD")" || exit 2
    LR_PLAN=""
    if [ -n "$LR_ARG" ]; then
      LR_PLAN="$(docs_path "$REPO_REAL" "$LR_ARG")"
      if [ ! -f "$LR_PLAN" ] || [ -L "$LR_PLAN" ]; then
        die "REFUSED — no plan file at $LR_ARG; name the plan whose landings to report."
        exit 2
      fi
    else
      SESSION_ID="$(session_id)" || SESSION_ID=""
      if [ -z "$SESSION_ID" ]; then
        die "REFUSED — no session key, and no plan named; a report without an operand is for THIS session's run."
        exit 3
      fi
      resolve_run "$REPO_REAL" "$SESSION_ID"
      LR_PLAN="$POKER_RUN_PLAN"
      if [ -z "$LR_PLAN" ] || [ ! -f "$LR_PLAN" ]; then
        die "REFUSED — this session has no run to report on; bind its plan first."
        exit 2
      fi
    fi
    LR_ROOT="$(cd "$(project_root "${LR_PLAN%/*}")" 2>/dev/null && pwd -P)"
    [ -n "$LR_ROOT" ] || LR_ROOT="$REPO_REAL"
    # the scorecard reads the proof record, loaded as the sitrep verb loads it
    if [ "$LR_SC" = yes ]; then
      poker_need proof.sh proof_plan_slug "landing-report with the same arguments"
      scorecard_report "$LR_PLAN" "$LR_ROOT"
      exit 0
    fi
    if [ "$LR_HH" = no ]; then
      landing_report "$LR_PLAN" "$LR_ROOT" "$LR_ROWS"
      exit
    fi
    LR_TEXT="$(landing_report "$LR_PLAN" "$LR_ROOT" "$LR_ROWS")" || exit
    printf '%s\n' "${LR_TEXT%%$'\n'*}"
    # the window's two ends: --since and --until, else the plan's approval and the release approval page
    hand_holds_verb "$(_wt_proofs_path "$LR_ROOT" "$LR_PLAN")" "$LR_ROOT" "$LR_PLAN" "$LR_SINCE" "$LR_UNTIL"
    case "$LR_TEXT" in *$'\n'*) printf '%s\n' "${LR_TEXT#*$'\n'}" ;; esac
    exit 0
  }
  # decisions_settle <plan> <ledger> -> 0, silent: closes on the register the ask of each decision `decisions_state`
  # reads answered, before every `decisions` read or put.
  decisions_settle() {
    local d st open
    declare -F owed_close >/dev/null 2>&1 || return 0
    [ ! -L "$2" ] || return 0
    # one register read, and a close only where the ask still stands open
    open="$(OWED_ROOT="$REPO_REAL" OWED_PLAN="$1" owed_rounds 'decide:.+' 2>/dev/null | awk -F'\t' '$3 == "open" { printf " %s ", $1 }')"
    [ -n "$open" ] || return 0
    decisions_state "$1" "$2" | while IFS='	' read -r d _ st; do
      [ "$st" != open ] || continue
      case "$open" in *" decide:$d "*) OWED_ROOT="$REPO_REAL" OWED_PLAN="$1" owed_close "decide:$d" "$st" >/dev/null 2>&1 ;; esac
    done
    return 0
  }
  # decisions_append <plan> <field>=<value>… -> one decision event through lib/proof.sh `proof_decision_event`; the
  # design ledger is a person's file, never written. 1, the refusal said, when the log refuses.
  decisions_append() {
    local plan="$1"; shift
    proof_decision_event "$plan" "$@" || poker_unwritten "this round in the run's log (no record for the plan, or a value holding a |)" "decisions with the same arguments" 1
  }
  # decisions_plan_shown <plan> <root> -> the plan's sum while its open amendment showed that text; else 1.
  decisions_plan_shown() {
    local s
    s="$(cksum < "$1")" && [ "$(owed_drawn approve:amend "$1" "$2" 2>/dev/null)" = "$s" ] && printf '%s' "$s"
  }
  # decisions_marked <words> -> 0 when formatted text would draw one of them as a mark: a part holds words alone, so
  # none can break the frame it stands in.
  decisions_marked() {
    local lead='^(#{1,6}( |$)|>|[-+]( |$)|---|[0-9]{1,9}[.)]( |$)| )' side='(^|[^[:alnum:]])_|_([^[:alnum:]]|$)'
    case "$1" in *'*'*|*'`'*|*'~'*|*\\*|*']('*|*'<'[A-Za-z!/]*) return 0 ;; esac
    [[ "$1" =~ $lead ]] || [[ "$1" =~ $side ]]
  }
  decisions_no() { die "REFUSED — $1; nothing is written. Fix: $2"; }  # <what is wrong> <how to write it>
  # decisions_parts <D<n>> <round> <the put's form> <what is decided> <option recommended> [<part>=<words>]…
  # -> DP_OPTS the count of options, DP_ASKED the words; 1, the refusal said. A put holding `undo=` is one of the form
  # without measures, put again from the log: it is held to the parts that form had. DP_KEPT set marks words the log kept.
  decisions_parts() {
    local d="$1" round="$2" cmd="$3" title="$4" rec="$5" g k v i j cap holds facts=0 none="" changed="" patch="" seen=" " lacks="" max
    local old="" yn="" levels=0 m=0 need="title recommends principle facts option level measure why changed"
    local -a names=() have=()
    shift 5; max="$(decision_line "$REPO_REAL")"; DP_OPTS=0; DP_ASKED=""
    for g in "$@"; do case "$g" in undo=*) old=yes; need="title recommends principle facts option undo why changed" ;;
      yes=*|no=*) yn=yes; need="title recommends principle facts yes no level why changed" ;; esac; done
    for g in "title=$title" "$@"; do
      k="${g%%=*}"; v="${g#*=}"
      case "$k:$v" in
        opt*|fact[1-9]*|measure[1-9]*|answer[0-9]*) ;;
        *:) continue ;;
        patch:*) patch=",$v"; DP_ASKED="$DP_ASKED$g"; continue ;;
        facts:*) none="$v" ;;
        changed:*) changed=yes ;;
      esac
      seen="$seen$k "; [ "$k" = changed ] || DP_ASKED="$DP_ASKED$g"$'\n'
      cap=$max; holds="a line of the frame holds $max, the setting decision-line: in .bionic/config.yaml"
      case "$k" in
        opt*) DP_OPTS=$((DP_OPTS + 1)); k="option ${k#opt}" ;;
        fact[1-9]*) facts=$((facts + 1)); k="fact ${k#fact}" ;;
        measure*) m=$((m + 1)); names[m]="$v"; k="measure ${k#measure}"; cap=24; holds="a measure's name holds 24" ;;
        answer*) i="${k#answer}"; j="${i#*-}"; i="${i%-*}"; have[i]=$j; k="option $i's answer $j" ;;
        title) k="<what is decided>" ;;
        changed) k="--changed"; cap=60; holds="what changed holds 60" ;;
        easy|costly|never) levels=$((levels + 1)); k="--$k" ;;
        *) k="--$k" ;;
      esac
      case "$v" in ''|*'|'*|*[[:cntrl:]]*) decisions_no "$k is one line of words, with no |" "$cmd"; return 1 ;; esac
      if [ -z "$old" ] && decisions_marked "$v"; then
        decisions_no "$k holds a Markdown mark, which would break the frame" "say it in plain words, with no * \` ~ \\ _ link or <tag>, and no heading, quote or list mark at its start: $cmd"
        return 1
      fi
      case "${DP_KEPT:-}$k:$v" in "fact "*:[[:upper:]]*)
        decisions_no "$k opens on a capital letter, and it ends the sentence 'The answer changes if …'" "open it on a small letter: $cmd"; return 1 ;; esac
      case "$k:$v" in "measure "*:[Aa]' '[Yy][Ee][Ss]' '[Aa][Ll][Ss][Oo]' '[Gg][Rr][Aa][Nn][Tt][Ss])
        decisions_no "'$v' is the line the tool writes for what a yes grants" "give the measure another name: $cmd"; return 1 ;; esac
      i="$(bionic_chars "$v")"; [ "$i" -le "$cap" ] && continue
      decisions_no "$k is $i characters and $holds" "say it in fewer words, or split the decision: one that does not fit is two."
      return 1
    done
    [ -z "$rec" ] || seen="${seen}recommends "; [ "$DP_OPTS" -lt 2 ] || seen="${seen}option "; [ "$facts" -eq 0 ] || seen="${seen}facts "; [ "$round" -gt 1 ] || seen="${seen}changed "
    [ "$levels" -eq 0 ] || seen="${seen}level "; [ "$m" -eq 0 ] || seen="${seen}measure "
    case "$seen" in *" easy "*) seen="${seen}principle " ;; esac
    for k in $need; do
      case "$seen" in *" $k "*) continue ;; esac
      case "$k" in title) k="<what is decided>" ;; option) k="--option or --patch, two or more of them" ;; level) k="--easy, --costly or --never" ;; measure) k="--measure, two to four of them" ;; *) k="--$k" ;; esac
      lacks="${lacks:+$lacks, }$k"
    done
    k=""
    if [ -z "$old" ] && [ "$m" -ge 2 ] && [ "$m" -le 4 ]; then
      for ((i = 1; i <= DP_OPTS; i++)); do
        j=${have[i]:-0}
        [ "$j" -ge "$m" ] || lacks="${lacks:+$lacks, }option $i's answer to ${names[j + 1]}"
        [ "$j" -le "$m" ] || k="option $i has $j answers and the decision has $m measures"
      done
    fi
    if [ -n "$lacks" ]; then
      case "$lacks" in *--principle*) lacks="$lacks; the principle is the answer to this question: $FIRST_PRINCIPLES"$'\n'"Nothing is written" ;; *) lacks="$lacks; nothing is written" ;; esac
      die "REFUSED — $d lacks $lacks. Fix: $cmd"
      return 1
    fi
    [ -z "${have[0]:-}" ] || k="--answer follows the --option or --patch it answers"
    [ "$m" -eq 0 ] || { [ "$m" -ge 2 ] && [ "$m" -le 4 ]; } || k="$d takes two to four --measure"
    [ "$levels" -le 1 ] || k="$d takes one of --easy, --costly and --never"
    [ -z "$changed" ] || [ "$round" -gt 1 ] || k="$d has no round before this one, so --changed has nothing to say"
    case "$facts:$none" in [1-3]:|0:none) ;; *) k="$d takes up to three --fact, or --facts none" ;; esac
    case "$patch" in ,1|,1,*) v="${patch//[!,]/}"; [ "${#v}" -eq "$DP_OPTS" ] || k="option 1 is a patch while another option is none: put the clean design first" ;; esac
    case "$rec" in 0*|*[!0-9]*) i=0 ;; *) i="$rec" ;; esac
    if [ -z "$yn" ]; then
      [ "$i" -ge 1 ] && [ "$i" -le "$DP_OPTS" ] || k="--recommends takes the number of one of its $DP_OPTS options"
    else
      case "$rec" in yes|no) ;; *) k="--recommends takes yes or no" ;; esac
      [ "$DP_OPTS$m${#have[@]}" = 000 ] || k="$d takes --yes and --no, or options and measures, never both"
    fi
    [ -z "$k" ] || { decisions_no "$k" "$cmd"; return 1; }
  }
  # THE PUT: one round, by orchestrator, with its parts, the rows it holds (a sealed plan cannot gain an approval
  # read, so the put names them), its wait line and grants, then an ask on the register; prints the frame last.
  # REFUSED (1), nothing written: a bad part, grant or number, no such row, a live writer and no row named.
  decisions_put() {  # <plan> <ledger> <D<n>|next> <title> <rows, space-separated> <grants, a line each> <option recommended> [<part>=<words>]…
    local plan="$1" led="$2" d="$3" title="$4" holds="${5:-}" gs="${6:-}" rec="${7:-}" round g wait r ids=" " h rows live none="" cmd ans="" i gl="" ov=""
    [ "$d" != next ] || d="$(decision_next "$plan" "$REPO_REAL")" || poker_unread "the numbers the run's log holds" "decisions with the same arguments" 1
    case "$d" in D[1-9]*) case "${d#D}" in *[!0-9]*) d="" ;; esac ;; *) d="" ;; esac
    if [ -z "$d" ]; then
      die "REFUSED — '$(clean "$3")' is not a decision's number: name it D<n>, as in D7, or next; nothing is written."
      exit 1
    fi
    shift 7; cmd="$DC_FORM"; h='<option>'
    for g in "$@"; do case "$g" in yes=*|no=*) cmd="$DC_YN_FORM"; h=yes ;; esac; done
    local gk="$h"; cmd="bash ${HOOK_DIR}/session-poker.sh ${cmd/"<D<n>|next>"/$d}"
    poker_need width.sh bionic_chars "decisions with the same arguments"
    poker_need roots.sh decision_line "decisions with the same arguments"
    poker_need opinion.sh opinion_prompt "decisions with the same arguments"
    round="$(decisions_rounds "$led" | awk -F'\t' -v d="$d" '$1 == d { print $2 }')"; round=$(( ${round:-0} + 1 ))
    decisions_parts "$d" "$round" "$cmd" "$title" "$rec" "$@" || exit 1
    # The run's rejected sentences, whatever their number: one put as next is the same question.
    h="$(_sitrep_ledger_facts "$led" | T="$title" awk -F'|' "$_READER_AWK"'function same(s) { gsub(/[[:space:]]/, "", s); return tolower(s) }
      line_kv("verb") == "withdrawn" && same(line_kv("title")) == same(ENVIRON["T"]) { print line_kv("d"); exit }')"
    [ -z "$h" ] || { decisions_no "the person rejected this question as framed, as $h" "ask it in new words: $cmd"; exit 1; }
    h="$(owed_numbers "$plan" "$REPO_REAL" | awk -F'\t' -v n="${d#D}" '$1 == n && $2 !~ /^(decide:|design$)/ { print $2; exit }')"
    [ -z "$h" ] || { die "REFUSED — $d is the number of $h; nothing is written. Fix: put it as next, which is $(decision_next "$plan" "$REPO_REAL"): $cmd"; exit 1; }
    # The recommended option is the ask's first answer, which yes takes: owed_open states it for a proposal.
    ans="$rec"; for ((i = 1; i <= DP_OPTS; i++)); do [ "$i" = "$rec" ] || ans="$ans;$i"; done
    [ "$gk" != yes ] || ans="yes;no"
    [ "$holds" != "--holds none" ] || { holds=""; none=yes; }
    while IFS= read -r g; do
      [ -n "$g" ] || continue
      h="${g#*=}"; h="${h%%:*}"
      case "$gk:${g%%=*}" in yes:yes) ;; yes:*|*:|*:0*|*:*[!0-9]*) h="" ;; esac
      # The grant keeps the sum of the text shown, so the ruling adopts no other.
      if [ -n "$h" ] && [ "${g#*=}" = plan ]; then
        i="$(decisions_plan_shown "$plan" "$REPO_REAL")" || {
          die "REFUSED — no change to the plan stands shown as the plan reads now, so no option can adopt it; nothing is written. Fix: show the change, session-poker.sh plan-amend --why '<reason>', then put $d with the same arguments"; exit 1; }
        case ";$gl;" in *";$g:$i;"*) ;; *) gl="${gl:+$gl;}$g:$i" ;; esac
        continue
      fi
      if [ -n "$h" ] && [ "${g#*=}" = release-over ]; then
        [ -n "$ov" ] || ov="$(decisions_over_shown "$plan" "$REPO_REAL")" || {
          die "REFUSED — no option can release over a bad result: $ov; nothing is written. Fix: put $d again once that has changed: $cmd"; exit 1; }
        case ";$gl;" in *";$g:"*) ;; *) gl="${gl:+$gl;}$g:${ov%%$'\n'*}" ;; esac
        continue
      fi
      case "$g" in *'|'*|*';'*|*$'\r'*|*=*:) h="" ;; *=*:*) ;; *) h="" ;; esac
      case "$h" in plan|release|release-over|step[0-3]|D[1-9]*) h="" ;; finding) case "$g" in *:fix|*:defer) decisions_cause_ok "$plan" "$d" "$g" "$gl" ;; *) h="" ;; esac ;; raise) decisions_raise_ok "$plan" "${g#*=raise:}" || h="" ;;
        *) case $'\n'"$(units_approval_names "$plan" 2>/dev/null)"$'\n' in *$'\n'"$h"$'\n'*) ;; *) h="" ;; esac ;; esac
      if [ -z "$h" ]; then
        die "REFUSED — --grants takes $gk=<approval a row reads>:<words>, $gk=raise:<allowance the plan states>:<number>, $gk=plan, $gk=release-over, $gk=finding:<record>#<n>:<fix|defer>, no | ; or line break; nothing is written. Fix: --grants ${gk/<option>/1}=<approval>:<words>, in $cmd"
        exit 1
      fi
      if [ "$h" = size-room ] && ! sitrep_number "${g#*:}" "${g#*:}" >/dev/null; then
        die "REFUSED — --grants takes size-room:<one number, the room>, not words around it; nothing is written. Fix: --grants ${g%%=*}=size-room:22,000, in $cmd"
        exit 1
      fi
      gl="${gl:+$gl;}$g"
    done <<< "$gs"
    case "$gl" in *=finding:*=release-over:*|*=release-over:*=finding:*)
      die "REFUSED — a cause the person has yet to call is no result known yet, so $d cannot call it and release over bad results; nothing is written. Fix: put the cause first"; exit 1 ;; esac
    # a row's id is its `id` cell as `units_field_v` gives it: no second reading of the table
    rows="$(units_rows "$plan" 2>/dev/null)"
    while IFS= read -r r; do
      units_field_v h "$r" id
      [ -z "$h" ] || ids="$ids$h "
    done <<< "$rows"
    # the refusal on its own line: on the case line its words would read as a match
    for h in $holds; do
      case "$ids" in *" $h "*) continue ;; esac
      die "REFUSED — the plan has no row '$(clean "$h")' for $d to hold; nothing is written; needs: the orchestrator — a row of the plan's ## Tasks table, in $cmd"
      exit 1
    done
    live="$(decision_writers "$plan")"
    if [ -z "$holds" ] && [ -z "$none" ] && [ -n "$live" ]; then
      die "REFUSED — ${live//$'\n'/ } has a live writer and $d names no row it holds; nothing is written; needs: the orchestrator — its rows, or --holds none, in $cmd"
      exit 1
    fi
    i=0; while IFS= read -r g; do i=$((i + 1)); [ "$i" -lt 2 ] || set -- "$@" "over$((i - 1))=$(log_text "$g")"; done <<< "$ov"
    wait="$(decision_wait "$plan" "$d" "$REPO_REAL" "$holds" "$live")"
    # A put asks anew, so the approval the last answer wrote goes first: no task starts on it while the question is open.
    ! proof_approved "$plan" "$d" || proof_approval_cancel "$plan" "$d" by=orchestrator \
      || poker_unwritten "the cancel of $d's approval in the run's log of $plan" "decisions with the same arguments" 1
    decisions_append "$plan" "d=$d" verb=put by=orchestrator "title=$title" ${wait:+"wait=$wait"} ${holds:+"holds=$holds"} ${gl:+"grants=$gl"} "rec=$rec" "$@" || exit 1
    if declare -F owed_open >/dev/null 2>&1; then
      OWED_ROOT="$REPO_REAL" OWED_PLAN="$plan" owed_open --answers "$ans" --proposes "decide:$d" "reply to $d" "$d · $title: $wait" "$(cksum <<< "$DP_ASKED$gl")" >/dev/null 2>&1 || :
    fi
    printf 'put: %s · round %s · %s\n' "$d" "$round" "$title"
    printf 'wait: %s\n' "$wait"
    proof_head "$plan" "$REPO_REAL" 2>/dev/null | sed 's/^/ran: /'
    ! declare -F owed_unheard >/dev/null 2>&1 || owed_unheard
    echo; decision_frame "$led" "$d" "$plan"
    exit 0
  }

  # decisions_cause_ok <plan> <D<n>> <option>=finding:<record>#<n>:<fix|defer> <the grants before it> -> 0 when that
  # option may call that cause: a registered review holds it, unfixed, and no other open decision asks it.
  decisions_cause_ok() {
    local id="${3#*=finding:}" w=""
    id="${id%:*}"
    if ! finding_read "$1" "$REPO_REAL" "$id"; then w="$FR_WHY"
    elif [ "$FR_P" = asked ] && [ "$_PROOF_ASKED" != "$2" ]; then w="$id is asked as $_PROOF_ASKED: $(finding_decide "$id")"
    elif ! w="$(proof_findings_standing "$1" "$REPO_REAL" 2>/dev/null)"; then w="$(bionic_unread "the causes that stand")"
    else case $'\n'"$w" in *$'\n'"$id "*" fixed \""*) w="$id is fixed" ;; *) w="" ;; esac; fi
    case ";$4;" in *";${3%:*}:fix;"*|*";${3%:*}:defer;"*) w="${w:-one option makes one call on $id}" ;; esac
    [ -z "$w" ] || { die "REFUSED — $w; nothing is written. Fix: name a cause that stands, once an option, in $cmd"; exit 1; }
  }

  # decisions_over_shown <plan> <root> -> the working head and the sum of its bad results, `<head>:<sum>`, then each,
  # `<ground> <words>`; 1 with why none can be released over, one still missing among them: a yes covers what is shown.
  decisions_over_shown() {
    local h l rc
    h="$(proof_branch_head "$1" "$2" 2>/dev/null)" || { echo "the working branch names no version"; return 1; }
    l="$(release_grounds "$1" "$h" "$2" 2>/dev/null)"; rc=$?
    case "$rc:"$'\n'"$l" in
      1:*) echo "no bad result holds ${h:0:12}"; return 1 ;;
      0:*$'\n'missing*) printf '%s has results missing: %s\n' "${h:0:12}" "$(sed -n $'s/^missing\t[^\t]*\t//p' <<< "$l" | paste -sd';' -)"; return 1 ;;
      0:*) l="$(sed $'s/^red\t//; s/\t/ /' <<< "$l")"; rc="$(cksum <<< "$l")"; printf '%s:%s\n%s\n' "$h" "${rc%% *}" "$l" ;;
      *) echo "what holds ${h:0:12} could not be read"; return 1 ;;
    esac
  }

  # decisions_room <plan> <allowance> <to> -> in words, the room a grant moves: what it stands at, when the plan states
  # or the person set a figure, and what it goes to.
  decisions_room() {
    local w="$2" u="" from=""
    case "$2" in
      size-room) w="size room" ;; passes) w="review passes" ;; live-spend) w="live spend"; u='$' ;;
      overrun-*) w="${2#overrun-}"; w="${w%s} overrun" ;;
    esac
    bionic_need plan-read.sh allowance_value && allowance_value "$1" "$2" >/dev/null && from="$ALLOWANCE_N"
    printf '%s %s%s\n' "$w" "${from:+$u$from to }" "$u${3//,/}"
  }
  # decisions_granted <plan> <the put's line> -> `<option> TAB <words>` per thing a ruling of an option grants, written
  # from the put's grants and from no words of its writer's.
  decisions_granted() {
    local gs g v a
    gs="$(awk -F'|' "$_READER_AWK"'{ print line_kv("grants") }' <<< "$2")"
    while IFS= read -r g; do
      [ -n "$g" ] || continue
      v="${g#*=}"; printf '%s\t' "${g%%=*}"
      case "$v" in
        plan:*) printf '%s\n' "the plan's change" ;;
        release-over:*) awk -F'|' -v h="${v:13:12}" "$_READER_AWK"'{ for (k = 1; (w = line_kv("over" k)) != ""; k++) { sub(/^[^ ]* /, "", w); s = s "; " w }
          print "the release of " h " over: " substr(s, 3) }' <<< "$2" ;;
        raise:*) a="${v#raise:}"; decisions_room "$1" "${a%%:*}" "${a#*:}" ;;
        size-room:*) decisions_room "$1" size-room "${v#*:}" ;;
        finding:*) FINDING_SAYS="${v#finding:}"; finding_says "$1" "$REPO_REAL" "${FINDING_SAYS%:*}" "${v##*:}"; printf '%s\n' "$FINDING_SAYS" ;;
        *) printf 'approval %s\n' "${v%%:*}" ;;
      esac
    done <<< "${gs//;/$'\n'}"
  }
  # decision_frame <ledger> <D<n>> <plan> [<line of parts>] -> the newest put of D<n>, or the parts given, as the
  # person reads it, formatted text with bold only on the path through it; 1 for a put with no options and no yes or
  # no. DF_WAY the word its answer takes. The choices come first and the recommendation follows them; a blank line
  # stands between two groups and never inside one, so what is near belongs together. A surface may run the lines of a
  # group on, so each sentence ends on its mark. A put with no measures is read too, its word on undoing as a cost.
  decision_frame() {
    local r="" l="${4:-}" more
    DF_WAY='<k>'
    [ -n "$l" ] || {
      r="$(decisions_rounds "$1" | awk -F'\t' -v d="$2" '$1 == d { print $2 }')"
      l="$(_sitrep_ledger_facts "$1" | awk -F'|' -v d="$2" "$_READER_AWK"'
        line_kv("d") == d && line_kv("verb") == "put" { l = $0 }
        END { $0 = l; if (line_kv("opt1") line_kv("yes") == "") exit 1; print l }')" || return 1
    }
    case "$l" in *'|yes='*) DF_WAY='<yes|no>' ;; esac
    more="$(decisions_state "$3" "$1" | awk -F'\t' -v d="$2" '$3 == "open" && $1 != d { n = 1 } END { print n + 0 }')"
    GRANTED="$(decisions_granted "$3" "$l")" LC_ALL=C awk -F'|' -v d="$2" -v r="$r" -v more="$more" "$_READER_AWK"'
      function end(s) { return s (s ~ /[.?!]$/ ? "" : ".") }
      { p = "," line_kv("patch") ","
        while ((v = line_kv("opt" (n + 1))) != "") { n++; o[n] = v; mark[n] = index(p, "," n ",") ? " (a patch)" : "" }
        while ((v = line_kv("measure" (m + 1))) != "") { m++; name[m] = v; for (i = 1; i <= n; i++) a[i, m] = line_kv("answer" i "-" m) }
        c = split(ENVIRON["GRANTED"], G, "\n")
        for (i = 1; i <= c; i++) if ((t = index(G[i], "\t")) > 0) { k = substr(G[i], 1, t - 1) + 0; w[k] = (k in w ? w[k] "; " : "") substr(G[i], t + 1); all = all (granted ? "; " : "") substr(G[i], t + 1); granted = 1 }
        if (granted) { m++; name[m] = "A yes also grants"; for (i = 1; i <= n; i++) a[i, m] = (i in w) ? w[i] : "nothing" }
        print "### " d " · " line_kv("title")
        if ((yes = line_kv("yes")) != "") print "\n- **Yes:** " end(yes) "\n- **No:** " end(line_kv("no")) (granted ? "\n- A yes also grants: " end(all) : "")
        for (i = 1; i <= n; i++) { print "\n**" i ". " o[i] "**" mark[i]; for (j = 1; j <= m; j++) print "- " name[j] ": " a[i, j] }
        print "\n**Recommended: " (yes == "" ? "option " : "") line_kv("rec") ".** " end(line_kv("why")) "\n"
        if ((u = line_kv("easy")) != "") print "Easy to undo: " end(u)
        else if ((u = line_kv("never")) != "") print "Cannot be undone: " end(u)
        else print "Costly to undo: " end(line_kv("costly") line_kv("undo"))
        if (line_kv("easy") == "" && (v = line_kv("principle")) != "") print end(v)
        if (line_kv("fact2") == "") { if ((v = line_kv("fact1")) != "") print "The answer changes if " end(v) }
        else { print "The answer changes if:"; for (i = 1; (v = line_kv("fact" i)) != ""; i++) { sub(/[.]$/, "", v); print "- " v } }
        if (r > 1 && (v = line_kv("changed")) != "") print "\nRound " r ": " end(v)
        q = more + 0 ? d ": " : ""
        for (i = 1; i <= n; i++) x = x (i == 1 ? "" : (i == n ? " or " : ", ")) "**" q i "**"
        print "\nReply " (yes == "" ? x : "**" q "yes** or **" q "no**") }' <<< "$l"
  }

  # decisions_judge <plan> <root> <D<n>> <option> | <rule> own | <words> reframe -> 0 with its caller's led, reply, who,
  # opt and g set, or decisions_rule's refusal: whatever would refuse the ruling is found here, before anything is written.
  decisions_judge() {
    local plan="$1" root="$2" d="$3" st sq gn asks="" way='--option <k>'
    reply="${4:-}" who=orchestrator g="" opt=""
    case "$d" in D[1-9]*) case "${d#D}" in *[!0-9]*) d="" ;; esac ;; *) d="" ;; esac
    if [ -z "$d" ]; then
      die "REFUSED — '$(clean "$3")' is not a decision's number: name it D<n>, as in D7; nothing is written."
      return 1
    fi
    led="$(docs_root "$root")/record/$(proof_plan_slug "$plan")/design-ledger.md"
    # The newest put's form says which word answers it.
    ! _sitrep_ledger_facts "$led" | awk -F'|' -v d="$d" "$_READER_AWK"'line_kv("d") == d && line_kv("verb") == "put" { y = line_kv("yes") } END { exit y == "" }' \
      || way='--yes, or --no'
    [ -n "${5:-}" ] || case "$way:${reply#"$d": }" in
      --yes*:yes|--yes*:no) ;;
      --yes*|*:yes|*:no) die "REFUSED — $d is not answered that way; nothing is written. Fix: session-poker.sh decisions rule $d $way"; return 1 ;;
    esac
    st="$(decisions_rounds "$led" | awk -F'\t' -v d="$d" '$1 == d { print $3 }')"
    [ "${5:-}" = own ] || case "${5:-}"$'\n'"$(owed_answers_of "decide:$d" "$plan" "$root" 2>/dev/null)"$'\n' in
      reframe$'\n'?*$'\n'|*$'\n'"$reply"$'\n'*|*$'\n'"$d: $reply"$'\n'*) asks=yes ;; esac
    case "$asks:$st" in
      *:withdrawn)
        die "REFUSED — $d was rejected as framed and takes no answer; nothing is written. Fix: put it in new words: session-poker.sh decisions put $d"
        return 1 ;;
      :ruled)
        die "REFUSED — $d is already $st: $(decisions_list "$led" | awk -F' · ' -v d="$d" '$1 == d { l = $0 } END { print l }'); put it again to open a new round; nothing is written."
        return 3 ;;
    esac
    if [ -z "$asks" ] && [ "${5:-}" = reframe ]; then
      die "REFUSED — $d has no open question to reject; nothing is written. Fix: session-poker.sh decisions open"; return 1
    elif [ -n "${5:-}" ]; then reply="$(ruling_clean "$reply")"
    elif [ -z "$asks" ]; then
      die "REFUSED — $d's ask states no option $(clean "$reply"); nothing is written. Fix: rule it on one of its options: session-poker.sh decisions rule $d $way"; return 1
    fi
    sq="'"; reply="${reply//\"/$sq}"; reply="$(log_text "$reply")"
    if [ "${5:-}" != own ]; then
      person_name "$root" || { die "$PERSON_SAID"; return 1; }; who="$PERSON_NAME"
      opt="${reply#"$d": }"; case "${5:-}$opt" in yes|no) ;; ''|*[!0-9]*) opt="" ;; esac
    fi
    # Each grant the ruled option carries, `<name>:<words> TAB <number>`, as the newest put of <d> records it.
    [ -z "$opt" ] || g="$(_sitrep_ledger_facts "$led" | O="$opt" LC_ALL=C awk -F'|' -v d="$d" "$_READER_AWK$_SITREP_NUM_AWK"'
      index($0, "|d=" d "|") && index($0, "|verb=put|") { n = split(line_kv("grants"), G, ";") }
      END { for (i = 1; i <= n; i++) { v = G[i]; if (ENVIRON["O"] != substr(v, 1, index(v, "=") - 1)) continue
        v = substr(v, index(v, "=") + 1); w = substr(v, index(v, ":") + 1); if (index(v, "raise:") == 1) w = substr(w, index(w, ":") + 1)
        print v "\t" sitrep_num(w) } }')"
    # A grant the writer would refuse is refused before the ruling is written, so no ruling stands without its grant.
    while IFS=$'\t' read -r gn _; do
      [ -n "$gn" ] || continue
      case "$gn" in plan:*) [ "$(decisions_plan_shown "$plan" "$root")" != "${gn#*:}" ] || continue
        die "REFUSED — the plan is not the text whose change $d was put with, so option $opt would adopt words the person was not shown; $d is not ruled. Fix: show the change, session-poker.sh plan-amend --why '<reason>', then session-poker.sh decisions put $d again"
        return 1 ;;
      release-over:*) st="$(decisions_over_shown "$plan" "$root")"
        [ "release-over:${st%%$'\n'*}" = "$gn" ] || { die "REFUSED — the version or its bad results are not those $d was put with; $d is not ruled. Fix: session-poker.sh decisions put $d again"; return 1; }
        st="over $d:${gn##*:}" ;;
      finding:*) st="calls $d:${gn#*:}" ;; *) st="" ;; esac
      if [ -n "$st" ]; then
        acts_shown "$plan" "${st%% *}" "${st#* }" && continue
        die "REFUSED — Claude Code's prompt did not show the person what this answer does, so no yes to it is known; $d is not ruled. Fix: type the ruling again, alone"; return 1
      fi
      proof_room_standing "$plan" "${gn%%:*}"; [ $? -ne 1 ] || continue
      die "${PROOF_ROOM_WORDS:-REFUSED — the size room of the run could not be read.} $d is not ruled. Fix: answer otherwise, session-poker.sh decisions rule $d $way"
      return 1
    done <<< "$g"
  }
  # THE RULING (`decisions rule`): one ruled round titled as the newest put, the register settled (`decide:D<n>`), a
  # double quote made single. With nothing after it <reply> is the person's option, one its ask states; `own` is a call
  # (lib/roster.sh `ruling_call`) and grants nothing. The person's option writes the approval of <D<n>> a task may wait
  # on, here alone, for `decisions rule` and `approve` both, and grants the put's approval, the put's text its `grant=`,
  # never theirs. A ruled decision whose ask still states the option is the person's to rule yet: the orchestrator's own
  # ruling did not answer it. `reframe` is the person's words rejecting the question: a withdrawn round, and nothing
  # approved or granted. 0 ruled; 1 refused or objected; 2 the call refused; 3 the round closed.
  decisions_rule() {  # <plan> <root> <D<n>> <option> | <rule> own <k=v>… | <words> reframe
    local plan="$1" root="$2" d="$3" reply led who title sq g opt head
    decisions_judge "${@:1:5}" || return
    title="$(decisions_list "$led" puts | awk -F' · ' -v d="$d" '$1 == d && $2 == "put" {
      t = $0; for (i = 0; i < 3; i++) t = substr(t, index(t, " · ") + length(" · ")) } END { print t }')"
    if [ "${5:-}" = own ]; then
      RUN_DEFAULT="bash ${HOOK_DIR}/session-poker.sh decisions rule $d --own '<rule>' --cause '<why>' --belongs '<where>'"
      ruling_call "$plan" - "$reply" "d=$d" "${@:6}" by=decision >/dev/null || return
    fi
    if [ "${5:-}" = reframe ]; then
      decisions_append "$plan" "d=$d" verb=withdrawn "said=$reply" "by=$who" ${title:+"title=$title"} || return 1
      REPO_REAL="$root" decisions_settle "$plan" "$led"
      printf 'rejected: %s · "%s" · put it again in new words\n' "$d" "$reply"
      return 0
    fi
    decisions_append "$plan" "d=$d" verb=ruled "said=$reply" "by=$who" ${title:+"title=$title"} || return 1
    # A no is no approval: a task waiting on D<n> stays waiting.
    if [ "${5:-}" != own ] && [ "$reply" != no ]; then
      head="$(proof_branch_head "$plan" "$root" 2>/dev/null)" || head=""; case "$head" in *[!0-9a-f]*) head="" ;; esac
      proof_approval_event "$plan" "$d" "by=$who" ${head:+"head=$head"} "said=$reply" || {
        die "REFUSED — $d is ruled; its approval is not written. Fix: make the record directory beside the plan writable, then run this again."
        return 1; }
    fi
    decisions_grant "$plan" "$root" "$d" "$who" "$reply" "$g" || return 1
    REPO_REAL="$root" decisions_settle "$plan" "$led"
    if [ "${5:-}" = own ]; then printf 'ruled: %s · "%s" · %s\n' "$d" "$reply" "${title:-(untitled)}"
    else case "$opt" in '') sq="the person's answer" ;; yes|no) sq="$opt" ;; *) sq="option $opt" ;; esac; printf 'ruled: %s · %s · %s\n' "$d" "$sq" "${title:-(untitled)}"; fi
    [ -z "$DG_SAID" ] || printf '%s\n' "$DG_SAID"
    poker_undo "session-poker.sh decisions" "<D>=$d"
    return 0
  }
  # decisions_rule_all <plan> <root> <ledger> <D<n>.<round>=<option>>… -> each ruled as it names, once all are judged; 1
  # refused, nothing written, unless those named are the open ones, each once at its round.
  decisions_rule_all() {
    local plan="$1" root="$2" open named p all="" led reply who opt g
    open="$(decisions_state "$1" "$3" | awk -F'\t' '$3 == "open" { print $1 "." $2 }' | sort)"; shift 3
    named="$(printf '%s\n' "${@%=*}" | sort)"
    if [ "$open" != "$named" ]; then
      open="${open//$'\n'/, }"
      die "REFUSED — open now: ${open:-none}; answered: ${named//$'\n'/, }. Answer each; nothing is written. Fix: session-poker.sh decisions open"
      return 1
    fi
    for p in "$@"; do
      decisions_judge "$plan" "$root" "${p%%.*}" "${p#*=}" || { die "Nothing is written."; return 1; }
      all="$all$g"$'\n'
    done
    # The first of two such grants written would refuse the second.
    if g="$(cut -d: -f1 <<< "$all" | sort | uniq -d | /usr/bin/grep -xE 'size-room|plan|release-over')"; then
      die "REFUSED — two answers grant $g, which one can; nothing is written. Fix: answer one otherwise"
      return 1
    fi
    for p in "$@"; do decisions_rule "$plan" "$root" "${p%%.*}" "${p#*=}" || return; done
  }
  # decisions_open <plan> <root> <ledger>: each open decision's frame, those that hold work first, the command that answers
  # them, then a line for each other ask that waits on the person; one rejected is named first. It keeps no list, so a
  # reply names each round.
  decisions_open() {
    local asks k t all=""
    owed_lines "$1" "$2" >/dev/null || poker_unread "the run's questions" "decisions open" 1
    asks="$(sitrep_asks "$1" "$2" "" "" "$(sitrep_now)" | awk -F'\t' '{ l = $1 FS $3 "\n" }
      $1 ~ /^decide:D/ { if ($2 == "nothing") b = b l; else a = a l; next }
      $5 == "user" { c = c l } END { print a b "-\n" c }')"
    decisions_rounds "$3" | awk -F'\t' '$3 == "withdrawn" { print $1 " was rejected as framed: it comes back in new words.\n" }'
    [ "$asks" != - ] || { say "no question waits on you"; return 0; }
    while IFS=$'\t' read -r k t; do
      case "$k" in
        decide:D*) k="${k#*:}"; decision_frame "$3" "$k" "$1" || owed_question "decide:$k" "$1" "$2" || echo "$t"
          all="$all $k.$(decisions_rounds "$3" | awk -F'\t' -v d="$k" '$1 == d { print $2 }')=$DF_WAY"; echo ;;
        -) [ -z "$all" ] || printf 'To answer all: bash %s/session-poker.sh decisions rule --all%s\n\n' "$HOOK_DIR" "$all" ;;
        *) owed_question "$k" "$1" "$2" ;;
      esac
    done <<< "$asks" | sed 's/<[A-Za-z!/][^<>]*>/`&`/g'   # formatted text hides a <placeholder> outside code
  }
  # decisions_raise_ok <plan> <allowance>:<number> -> 0 when the plan states the allowance, which a raise moves, and the
  # number is one.
  decisions_raise_ok() {
    local a="${2%%:*}" n="${2#*:}"
    case "$2" in *:*) ;; *) return 1 ;; esac
    sitrep_number "$n" "$n" >/dev/null && bionic_need plan-read.sh allowance_value \
      && allowance_value "$1" "$a" >/dev/null
  }
  # decisions_grant <plan> <root> <D<n>> <who> <reply> <grants> -> each grant performed: an approval written
  # by <D<n>> and its ask closed; the plan's change adopted by `approve plan`; a raise named
  # as its command. DG_SAID the lines saying so. 1 refused.
  decisions_grant() {
    local g n a
    DG_SAID=""
    while IFS=$'\t' read -r g n; do
      [ -n "$g" ] || continue
      case "$g" in
        release-over:*) DG_SAID="${DG_SAID:+$DG_SAID$'\n'}release over: each bad result shown is waived once this call returns" ;;
        finding:*) DG_SAID="${DG_SAID:+$DG_SAID$'\n'}call: ${g#*:} stands once this call returns" ;;
        raise:*) a="${g#raise:}"; a="${a%%:*}"
          DG_SAID="${DG_SAID:+$DG_SAID$'\n'}raise: $a to $n · via $3, asked as a raise is: bash ${HOOK_DIR}/session-poker.sh approve raise $a --to $n --adds 0" ;;
        plan:*) a="$(VERB=approve; AP_NAME=plan; AP_REPLY="$3: ${5#"$3: "}"; AP_WHY=""; AP_RAISE=""; AP_UNDO=""; AP_OPT=""; AP_NUM=""
            if [ -f "${POKER_HOLD:-}" ]; then approve_lines; else poker_verb_approve; fi 2>&1)" || {
            die "REFUSED — $3 is ruled; the plan's change is not adopted: ${a#poker: } Fix: session-poker.sh approve plan"
            return 1; }
          DG_SAID="${DG_SAID:+$DG_SAID$'\n'}$a" ;;
        *) if ! proof_approval_event "$1" "${g%%:*}" "by=$4" "said=$5" "grant=${g#*:}" ${n:+"n=$n"} "via=$3"; then
            die "REFUSED — $3 is ruled; its grant is not written. Fix: session-poker.sh approve ${g%%:*}"
            return 1
          fi
          poker_owed_close "$2" "approve:${g%%:*}" "$3"
          DG_SAID="${DG_SAID:+$DG_SAID$'\n'}approved: ${g%%:*} · grant \"${g#*:}\" · via $3" ;;
      esac
    done <<< "$6"
  }
  # decisions_again <plan> <ledger> <D<n>>: the newest put of D<n> put again, its parts as they were, so the decision
  # reads open as before its ruling.
  decisions_again() {
    local l t="" h="" g="" r="" why="nothing: it is put again as it was" DP_KEPT=yes
    local -a a=()
    while IFS= read -r l; do
      case "$l" in title=*) t="${l#*=}" ;; holds=*) h="${l#*=}" ;; grants=*) g="${l#*=}" ;; rec=*) r="${l#*=}" ;; ?*) a+=("$l") ;; esac
    done <<< "$(_sitrep_ledger_facts "$2" | awk -F'|' -v d="$3" "$_READER_AWK"'line_kv("d") == d && line_kv("verb") == "put" { l = $0 }
      END { $0 = l; if (line_kv("opt1") line_kv("yes") != "") for (i = 2; i <= NF; i++) if ($i !~ /^(ev|entry|d|verb|by|wait|changed|at|over[0-9]+)=/) print $i }')"
    [ -n "$t" ] || { die "REFUSED — no put of $(clean "$3") holds its parts, so it cannot be put again; nothing is written. Fix: bash ${HOOK_DIR}/session-poker.sh ${DC_FORM/"<D<n>|next>"/$3}"; exit 1; }
    [ "$(decisions_rounds "$2" | awk -F'\t' -v d="$3" '$1 == d { print $3 }')" = open ] || why="its ruling is undone"
    # A plan's change adopted already is no option's to adopt.
    g="$(printf '%s\n' "${g//;/$'\n'}" | sed 's/=plan:.*/=plan/; s/=release-over:.*/=release-over/')"
    decisions_plan_shown "$1" "$REPO_REAL" >/dev/null || g="$(sed '/=plan$/d' <<< "$g")"
    decisions_put "$1" "$2" "$3" "$t" "${h:---holds none}" "$g" "$r" "${a[@]}" "changed=$why"
  }
  # `decisions` lists the bound run's rulings, then what is open; `--all` every run's with the ADRs. 1 naming the
  # log when the run has no round; 2 with no run. `open` lists what is open; `put` and `rule` write.
  poker_verb_decisions() {
    REPO_REAL="$(project_root_or_refuse "$PWD")" || exit 2
    DC_DOCS="$(docs_root "$REPO_REAL")"
    if [ "$DC_ALL" = yes ]; then
      decisions_all "$DC_DOCS"
      exit 0
    fi
    SESSION_ID="$(session_id)" || SESSION_ID=""
    if [ -z "$SESSION_ID" ]; then
      die "REFUSED — no session key; decisions without --all reads THIS session's run."
      exit 3
    fi
    resolve_run "$REPO_REAL" "$SESSION_ID"
    DC_PLAN="$POKER_RUN_PLAN"
    if [ -z "$DC_PLAN" ] || [ ! -f "$DC_PLAN" ]; then
      die "REFUSED — this session has no run to read; bind its plan first, or read every run's: decisions --all."
      exit 2
    fi
    poker_need proof.sh proof_plan_slug "decisions with the same arguments"
    DC_LEDGER="$DC_DOCS/record/$(proof_plan_slug "$DC_PLAN")/design-ledger.md"
    decisions_settle "$DC_PLAN" "$DC_LEDGER"
    [ "${DC_TITLE:-}" != again ] || decisions_again "$DC_PLAN" "$DC_LEDGER" "$DC_PUT"
    [ -z "${DC_PUT:-}" ] || decisions_put "$DC_PLAN" "$DC_LEDGER" "$DC_PUT" "${DC_TITLE:-}" "${DC_HOLDS:-}" "${DC_GRANT:-}" "${DC_REC:-}" ${DC_PARTS[@]+"${DC_PARTS[@]}"}
    case "$DC_ALL" in open|rule_all) "decisions_$DC_ALL" "$DC_PLAN" "$REPO_REAL" "$DC_LEDGER" ${DC_PARTS[@]+"${DC_PARTS[@]}"}; exit ;; esac
    if [ -n "${DC_RULE:-}" ]; then
      decisions_rule "$DC_PLAN" "$REPO_REAL" "$DC_RULE" "${DC_REPLY:-}" ${DC_OWN:+"$DC_OWN"} ${RULE_PARTS[@]+"${RULE_PARTS[@]}"} && exit 0
      [ $? -eq 2 ] && exit 2; exit 1
    fi
    DC_OUT="$(decisions_list "$DC_LEDGER"
      pages_open "$DC_PLAN" "$DC_LEDGER" | awk -F'\t' '{ print $2 " · open, waits for your answer · " $3 }')"
    if [ -z "$DC_OUT" ]; then
      DC_LOG="$(_sitrep_log_in "${DC_LEDGER%/*}")"
      say "no ruling in the run's log, ${DC_LOG#"$REPO_REAL"/} — this run has recorded no ruling"
      exit 1
    fi
    printf '%s\n' "$DC_OUT"
    exit 0
  }

  # `asks close <key> --why '<reason>'` closes one open question of the bound run's register on its own say, the reason
  # kept as the close's reply. It asks nothing, and the opener undoes it: the question opens again with its next act.
  # A decision is ruled by `decisions rule`, which writes the ruling its ask stands for. 1 refused, 2 unwritten.
  poker_verb_asks() {
    local key open
    poker_needs_open_run "whose question to close"
    REPO_REAL="${REPO_REAL:-$(project_root "$PWD")}"
    key="$(owed_key "$AK_KEY")"
    case "$key" in
      decide:D[0-9]*) die "REFUSED — $key is a decision, and closing its ask rules nothing: rule it with decisions rule ${key#decide:}. Nothing was closed."; exit 1 ;;
    esac
    open="$(owed_list_plan "$POKER_RUN_PLAN" "$REPO_REAL" 2>/dev/null | cut -f1)"
    case $'\n'"$open"$'\n' in
      *$'\n'"$key"$'\n'*) ;;
      *) die "REFUSED — no question $key is open on this run's register; nothing was closed. Fix: name one of the sheet's ask: keys (open now: $(printf '%s' "$open" | paste -sd' ' -)), then asks close <key> --why '<reason>'."
         exit 1 ;;
    esac
    OWED_ROOT="$REPO_REAL" OWED_PLAN="$POKER_RUN_PLAN" owed_close "$key" "asks close: $AK_WHY" >/dev/null 2>&1 \
      || poker_unwritten "the close of $key in the run's log" "asks close $key --why '<reason>'"
    say "asks close — $key closed: $AK_WHY. Its kind's own command is $(owed_closer "$key"); the question opens again at its next act."
    exit 0
  }

  # THE ONE DOOR. /bionic:canonical-sdlc <handoff.md> runs this and does what it prints: engage, bind, adopt and tick,
  # each through its own verb as this session, then the task list to create (the harness's list is unreadable by
  # script) and the recap: the settled rulings, the open decisions, what only the user can give, the branch, plan,
  # checkout and step file. A closed or parked run resumes nothing; a file naming no plan prints its Next. Refusals
  # change nothing: no file or kind line (2), a missing plan or an unengageable session (1); a sub-verb's refusal
  # stops the ritual with its code.
  poker_verb_resume() {
    REPO_REAL="$(project_root_or_refuse "$PWD")" || exit 2
    RS_DOCS="$(docs_root "$REPO_REAL")"
    RS_FILE="$(docs_path "$REPO_REAL" "$RS_ARG")"
    RS_SHOWN="$(printf '%s' "${RS_ARG:0:160}" | tr -d '[:cntrl:]')"
    if [ ! -f "$RS_FILE" ] || [ -L "$RS_FILE" ]; then
      die "REFUSED — no handoff file at '$RS_SHOWN'; write one with: bash ${HOOK_DIR}/session-poker.sh handoff, and resume from the path its last line names. Nothing was bound."
      exit 2
    fi
    if ! handoff_is_one "$RS_FILE" link-ok; then
      die "REFUSED — '$RS_SHOWN' is not a handoff file: its first line is not bionic-handoff/v1. Write one with: bash ${HOOK_DIR}/session-poker.sh handoff. Nothing was bound."
      exit 2
    fi
    RS_L2="$(handoff_line "$RS_FILE" "resume point")"
    case "$RS_L2" in
      'resume point: NONE — DELIVERED'*)
        say "resume — '$RS_SHOWN' is the closed form: the run is delivered, so there is nothing to resume; nothing was bound or adopted."
        printf '%s\n' "$RS_L2"
        for RS_K in plan branch "working branch" continuation; do handoff_line "$RS_FILE" "$RS_K"; done
        exit 0 ;;
      'resume point: PARKED on '*)
        say "resume — '$RS_SHOWN' is the closed form, and the run is parked: its work is kept on its branch, not merged; the plan's Wake Note says what it waits on. Nothing was bound or adopted."
        printf '%s\n' "$RS_L2"
        for RS_K in plan branch "working branch" continuation; do handoff_line "$RS_FILE" "$RS_K"; done
        exit 0 ;;
    esac
    RS_PLAN_REL="$(handoff_line "$RS_FILE" plan)"; RS_PLAN_REL="${RS_PLAN_REL#plan: }"
    if [ -z "$RS_PLAN_REL" ]; then
      say "resume — '$RS_SHOWN' was written with no run bound: nothing to bind or adopt. Read it whole, then do Next 1:"
      awk '$0 == "Next" { f = 1; next } f && $0 == "" { exit } f { print }' "$RS_FILE"
      exit 0
    fi
    case "$RS_PLAN_REL" in /*) RS_PLAN="$RS_PLAN_REL" ;; *) RS_PLAN="$REPO_REAL/$RS_PLAN_REL" ;; esac
    if [ ! -f "$RS_PLAN" ] || [ -L "$RS_PLAN" ]; then
      die "REFUSED — the plan '$RS_SHOWN' names is missing: $RS_PLAN. Check out the branch that holds it, or bind the run by hand (bash ${HOOK_DIR}/session-poker.sh bind <plan>). Nothing was bound."
      exit 1
    fi
    SESSION_ID="$(session_id 2>/dev/null)" || SESSION_ID=""
    if [ -z "$SESSION_ID" ]; then
      die "REFUSED — no session key (CLAUDE_CODE_SESSION_ID is unset or empty); a resume binds ONE session."
      exit 3
    fi
    poker_need proof.sh proof_plan_slug "resume with the same arguments"
    # Every line from here, sub-verbs included, goes to the run's resume-recap.md, rewritten each resume; the
    # terminal gets about a dozen lines and its path, and a refusal names it on stderr.
    RS_RECAP="$RS_DOCS/record/$(proof_plan_slug "$RS_PLAN")/resume-recap.md"
    RS_RECAP_REL="${RS_RECAP#"$REPO_REAL"/}"
    if ! mkdir -p "${RS_RECAP%/*}" 2>/dev/null || [ -L "$RS_RECAP" ] || ! : > "$RS_RECAP" 2>/dev/null; then
      poker_unwritten "the recap file at $RS_RECAP_REL (nothing was bound)" "resume with the same arguments"
    fi
    exec 3>&1 >> "$RS_RECAP"
    rs_sub() { ( cd "$REPO_REAL" && CLAUDE_CODE_SESSION_ID="$SESSION_ID" "${BASH:-bash}" "$HOOK_DIR/session-poker.sh" "$@" ) 2>&1; }
    rs_said() { say "resume — step: $1" >&3; }  # <step> -> one line to the terminal, written where the step starts and before any line of the step's own
    rs_step() {  # <codes it may exit with, comma-joined> <verb> [args] -> runs it; any other code stops the ritual with it
      local ok="$1" rc=0; shift
      rs_said "$1"
      rs_sub "$@" || rc=$?
      case ",$ok," in *",$rc,"*) return 0 ;; esac
      die "resume stopped at $1 (exit $rc): its lines are in $RS_RECAP_REL; the steps after it did not run."
      tail -n 3 "$RS_RECAP" >&2
      exit "$rc"
    }
    say "resume — $RS_SHOWN ($(handoff_line "$RS_FILE" written | sed 's/^written: //')): engage, bind and adopt, then the task list, the recap, the step file and the tick"
    # typing the resume is the consent: an unengaged session is engaged through hooks/engage.sh --root
    RS_ENGAGED=already
    if ! engaged_session "$REPO_REAL" "$SESSION_ID"; then
      rs_said engage
      ( cd "$REPO_REAL" && CLAUDE_CODE_SESSION_ID="$SESSION_ID" "${BASH:-bash}" "$HOOK_DIR/engage.sh" --root "$REPO_REAL" ) 2>&1
      if ! engaged_session "$REPO_REAL" "$SESSION_ID"; then
        die "REFUSED — this session could not be engaged: hooks/engage.sh --root $REPO_REAL left no marker (its lines are in $RS_RECAP_REL). Nothing was bound."
        exit 1
      fi
      RS_ENGAGED=now
    fi
    RS_PATROL=yes
    if bionic_need scale.sh scale_patrol && [ "$(scale_patrol "$RS_PLAN")" = no ]; then
      RS_PATROL=no
    fi
    rs_step 0 bind "$RS_PLAN"
    # adopt's 1 is open rows found, never a refusal
    rs_step 0,1 adopt --why "the session was cleared and its predecessor's agents were taken over by the resume"
    # the steps from current:, then each ## Tasks row with its status
    rs_said "task list"
    RS_CUR=""; RS_UNREAD=""; if _fill_current_load "$RS_PLAN"; then RS_CUR="$_FILL_CURRENT_VALUE"; else RS_UNREAD=1; fi; RS_CURN="${RS_CUR%%[!0-9]*}"
    awk -v cur="$RS_CURN" 'BEGIN {
      n = split("Configure Scope Design Plan Implement Verify Review Document Integrate Close-out", nm, " ")
      for (i = 0; i < n; i++)
        printf "task-list: %d: %s · %s\n", i, nm[i + 1], (cur == "" || i > cur + 0) ? "pending" : ((i < cur + 0) ? "completed" : "in_progress") }'
    units_rows "$RS_PLAN" 2>/dev/null | awk -F'\t' "$_ROW_SHORT_AWK"'
      function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
      NF >= 10 { st = tolower(trim($10)); if (st == "dropped") next
                 printf "task-list: %s/%s: %s · %s\n", trim($2), trim($1), row_short($4), (st == "landed") ? "completed" : ((st == "active") ? "in_progress" : "pending") }'
    rs_said recap
    RS_LEDGER="$RS_DOCS/record/$(proof_plan_slug "$RS_PLAN")/design-ledger.md"
    RS_SET=""
    RS_SET="$(decisions_list "$RS_LEDGER")"; RS_LOG="$(_sitrep_log_in "${RS_LEDGER%/*}")"
    if [ -n "$RS_SET" ]; then printf '%s\n' "$RS_SET" | sed 's/^/settled: /'
    else printf 'settled: none — no ruling in the run'"'"'s log, %s\n' "${RS_LOG#"$REPO_REAL"/}"; fi
    RS_OWED="$( { bind_sessions "$RS_PLAN" 2>/dev/null; printf '%s\n' "$SESSION_ID"; } | awk 'NF && !s[$0]++' \
      | while IFS= read -r RS_S; do OWED_ROOT="$REPO_REAL" OWED_SID="$RS_S" owed_list 2>/dev/null; done | awk -F'\t' 'NF && !k[$1]++')"
    RS_PAGES="$(pages_open "$RS_PLAN" "$RS_LEDGER")"
    RS_OWED="$(printf '%s\n' "$RS_OWED" | pages_owed "$RS_PAGES")"
    RS_OPEN="$(printf '%s\n' "$RS_OWED" | awk -F'\t' 'NF && $1 != "" { k = $1; r = $4; sub(/^poker: /, "", r); if (r == "") r = $3
      if (k ~ /^decide:D[0-9]+$/ && $3 == "reply to " substr(k, 8)) { k = substr(k, 8); sub(/^D[0-9]+ · /, "", r) }
      print "open: " k " — " r }')"
    if [ -n "$RS_OPEN" ]; then printf '%s\n' "$RS_OPEN"; else printf 'open: none — no decision is open\n'; fi
    RS_OWN="$(printf '%s\n' "$RS_OPEN" | awk '{ k = $2 } k ~ /^(approve|waive|finding|gate):/ { sub(/^open: /, "owned-by-user: "); print }')"
    RS_APPR="$(units_waiting "$RS_PLAN" "$(fill_step_token "$RS_PLAN" 2>/dev/null)" 2>/dev/null | awk -F'\t' -v have="$(printf '%s\n' "$RS_OWED" | cut -f1 | tr '\n' ' ')" '
      { r = $2; sub(/^live:/, "", r); if (r !~ /^approval:[A-Za-z0-9][A-Za-z0-9._-]*$/) next
        nmv = substr(r, 10); if (index(" " have, " approve:" nmv " ") || index(" " have, " decide:" nmv " ")) next
        if (!(nmv in ids)) { ord[++n] = nmv; ids[nmv] = $1 } else if (index(", " ids[nmv] ", ", ", " $1 ", ") == 0) ids[nmv] = ids[nmv] ", " $1 }
      END { for (i = 1; i <= n; i++) print "owned-by-user: approval:" ord[i] " — " ids[ord[i]] " wait on it; record it: approve " ord[i] }')"
    RS_OWN="$(printf '%s\n%s\n' "$RS_OWN" "$RS_APPR" | awk 'NF')"
    if [ -n "$RS_OWN" ]; then printf '%s\n' "$RS_OWN"; else printf 'owned-by-user: none — nothing waits on you\n'; fi
    RS_BR="$(handoff_line "$RS_FILE" "working branch")"
    [ -n "$RS_BR" ] || RS_BR="$(handoff_line "$RS_FILE" branch)"
    printf '%s\n' "${RS_BR:-branch: (the file names none)}"
    printf 'plan: %s\n' "$RS_PLAN_REL"
    RS_HEAD="$(git -C "$REPO_REAL" symbolic-ref --short -q HEAD 2>/dev/null)" || RS_HEAD=""
    printf 'tree: %s (checked out: %s)\n' "$REPO_REAL" "${RS_HEAD:-a detached HEAD}"
    rs_said "step file"
    RS_PROOT="$(cd "$HOOK_DIR/.." 2>/dev/null && pwd -P)"
    case "$RS_UNREAD$RS_CURN" in
      1*) printf 'step-file: none — the run'"'"'s step is unreadable\n' ;;
      [0-9]|[0-9][0-9]) printf 'step-file: %s/skills/canonical-sdlc/steps/%s.md\n' "$RS_PROOT" "$RS_CURN" ;;
      *) printf 'step-file: none — the plan'"'"'s current: (%s) names no step\n' "${RS_CUR:-unset}" ;;
    esac
    if [ "$RS_PATROL" = yes ]; then
      RS_RC=0
      rs_said tick
      rs_sub tick || RS_RC=$?
      case "$RS_RC" in
        0|1) : ;;
        *) die "resume stopped at tick (exit $RS_RC): its lines are in $RS_RECAP_REL."; exit "$RS_RC" ;;
      esac
    fi
    # the status line and the asks, one gather a resume
    sitrep_line_gather "$RS_PLAN" "$(cd "$(project_root "${RS_PLAN%/*}")" 2>/dev/null && pwd -P)" 2>/dev/null
    printf 'run: %s\n' "$(sitrep_status)"
    RS_ASKW="$(sitrep_ask_words)"
    if [ -n "$RS_ASKW" ]; then printf '%s\n' "$RS_ASKW" | sed 's/^/ask: /'
    elif [ -n "${SG_UNREAD:-}" ]; then printf "ask: not read — the run's facts could not be read\n"; else printf 'ask: none — nothing holds on you\n'; fi
    if [ "$RS_PATROL" = yes ]; then
      say "resume — done: bound, adopted, ticked. Yours now: rebuild the task list from the task-list: lines (TaskList first) and read the step-file:; this turn's end starts the watch."
    else
      say "resume — done: bound and adopted; a task-scale run has no Patrol, so nothing ticks. Yours now: rebuild the task list from the task-list: lines (TaskList first) and read the step-file:."
    fi
    exec 1>&3 3>&-
    # The terminal: bound, the step, the open agents and for how long, what landed since the handoff, the one thing
    # owed now, the watch, and the recap's path.
    RS_NOW="$(now_epoch)"
    if [ "$RS_ENGAGED" = now ]; then say "resume — engaged this session and bound it to $RS_PLAN_REL"
    else say "resume — bound this session to $RS_PLAN_REL"; fi
    bionic_need log.sh log_moved_say && log_moved_say "$RS_PLAN" || :
    printf 'step: %s\n' "$(awk -v cur="$RS_CURN" 'BEGIN { split("Configure Scope Design Plan Implement Verify Review Document Integrate Close-out", nm, " ")
      if (cur == "") print "none named"; else print cur " " nm[cur + 1] }')"
    RS_RF="$(roster_path "$REPO_REAL" "$SESSION_ID")"
    RS_UROWS="$(units_rows "$RS_PLAN" 2>/dev/null)"
    RS_AG=""
    while IFS= read -r RS_NAME; do
      [ -n "$RS_NAME" ] || continue
      RS_ROW="$(awk -v k="|name=$RS_NAME|" 'index($0 "|", k) { l = $0 } END { print l }' "$RS_RF" 2>/dev/null)"
      RS_WHAT="$(printf '%s\n' "$RS_UROWS" | awk -F'\t' -v n="$RS_NAME" "$_ROW_SHORT_AWK"'$5 == n { print $1 " " row_short($4); exit }')"
      [ -n "$RS_WHAT" ] || RS_WHAT="$(line_field "$RS_ROW" subagent_type)"
      RS_E="$(iso_epoch "$(line_field "$RS_ROW" launched_at)")"
      RS_FOR="for an unrecorded time"
      [ -z "$RS_E" ] || RS_FOR="for $(sitrep_dur $(( (RS_NOW - RS_E) / 60 )))"
      RS_AG="${RS_AG:+$RS_AG
}  - $(clean "$RS_NAME") · $(clean "${RS_WHAT:-agent}") · $RS_FOR"
    done <<< "$(roster_open_names "$RS_RF" "$REPO_REAL/.bionic/tmp/sweeper-$SESSION_ID.state" "$SESSION_ID")"
    if [ -n "$RS_AG" ]; then printf 'running (%s):\n%s\n' "$(printf '%s\n' "$RS_AG" | grep -c .)" "$RS_AG"
    else printf 'running: none\n'; fi
    RS_AT="$(handoff_line "$RS_FILE" instant)"; RS_AT="${RS_AT#instant: }"
    [ -n "$RS_AT" ] || { RS_AT="$(handoff_line "$RS_FILE" written)"; RS_AT="${RS_AT#written: }"; }
    if { [ "$_SITREP_FACTS_PLAN" = "$RS_PLAN" ] || _sitrep_hold "$RS_PLAN"; } && RS_PUB="$(sitrep_facts "$RS_PLAN" published)"; then
      RS_LANDED="$(printf '%s\n' "$RS_PUB" | awk -F'|' -v at="$RS_AT" "$_READER_AWK"'
        { r = line_kv("row"); t = line_kv("at") }
        r != "" && t != "" && (at == "" || t > at) && !(r in s) { s[r] = 1; out = out (out == "" ? "" : ", ") r }
        END { print out }')"
      printf 'landed since the handoff: %s\n' "${RS_LANDED:-none}"
    else
      printf 'landed since the handoff: unread — the run'"'"'s facts cannot be folded\n'
    fi
    RS_FIRST="$(printf '%s\n' "$RS_OWN" | awk 'NF { sub(/^owned-by-user: /, ""); print; exit }')"
    [ -n "$RS_FIRST" ] || RS_FIRST="$(printf '%s\n' "$RS_OPEN" | awk 'NF { sub(/^open: /, ""); print; exit }')"
    printf 'owed now: %s\n' "${RS_FIRST:-nothing waits on you}"
    # Each standing instruction in the form the start's push hands every agent.
    RS_IN="$(_sitrep_ask "$RS_PLAN" reader_instruct_lines "$RS_PLAN" 2>/dev/null)" || RS_IN=""
    printf '%s\n' "${RS_IN:-instructions: none standing}"
    sitrep_standing "$RS_PLAN"
    if [ "$RS_PATROL" = yes ]; then printf "watch: this turn's end starts it\n"
    else printf 'watch: none — a task-scale run has no Patrol\n'; fi
    printf 'recap: %s — the task list, the rulings and open decisions, the step file and the tick\n' "$RS_RECAP_REL"
    exit 0
  }

  # A run whose plan is gone: a standing seal names its log, so the head, the plan's path and the asks are read
  # there. 1, nothing printed, with no seal.
  sitrep_gone() {  # <plan> <root>
    bionic_need proof.sh proof_plan_slug || return 1
    SG_ASKS="$(sitrep_asks "$1" "$2" "" "" "$(sitrep_now)")"
    [ -n "$SG_ASKS" ] || return 1
    printf '%s\nrun.plan-gone: %s\n' "$SITREP_SHEET_HEAD" "$1"
    sitrep_ask_lines
  }

  # THE SITUATION REPORT: the sheet, or `--line` the status. The plan is the named one, else the bound run; the register
  # is settled first (`decisions_settle`).
  poker_verb_sitrep() {
    REPO_REAL="$(project_root_or_refuse "$PWD")" || exit 2
    SR_PLAN=""
    if [ -n "$SR_ARG" ]; then
      SR_PLAN="$(docs_path "$REPO_REAL" "$SR_ARG")"
      if [ ! -f "$SR_PLAN" ] || [ -L "$SR_PLAN" ]; then
        die "REFUSED — no plan file at $SR_ARG; name the plan whose situation to report."
        exit 2
      fi
    else
      SESSION_ID="$(session_id)" || SESSION_ID=""
      if [ -z "$SESSION_ID" ]; then
        die "REFUSED — no session key, and no plan named; a report without an operand is for THIS session's run."
        exit 3
      fi
      resolve_run "$REPO_REAL" "$SESSION_ID"
      SR_PLAN="$POKER_RUN_PLAN"
      if [ -n "$SR_PLAN" ] && [ ! -f "$SR_PLAN" ] && [ "$SR_LINE" = no ] && sitrep_gone "$SR_PLAN" "$REPO_REAL"; then exit 0; fi
      if [ -z "$SR_PLAN" ] || [ ! -f "$SR_PLAN" ]; then
        die "REFUSED — this session has no run to report on; bind its plan first, or name it: sitrep <plan>."
        exit 2
      fi
    fi
    poker_need proof.sh proof_plan_slug "sitrep with the same arguments"
    SR_ROOT="$(cd "$(project_root "${SR_PLAN%/*}")" 2>/dev/null && pwd -P)"
    [ -n "$SR_ROOT" ] || SR_ROOT="$REPO_REAL"
    REPO_REAL="$SR_ROOT" decisions_settle "$SR_PLAN" "$(docs_root "$SR_ROOT")/record/$(proof_plan_slug "$SR_PLAN")/design-ledger.md"
    if [ "$SR_LINE" = yes ]; then
      sitrep_gather "$SR_PLAN" "$SR_ROOT" status || { sitrep_status; exit 2; }
      sitrep_status
      exit 0
    fi
    sitrep_gather "$SR_PLAN" "$SR_ROOT" sheet || {
      if [ -n "${SG_FALSE:-}" ]; then die "REFUSED — no sheet is printed, as it would be false: $SG_FALSE; the gather is at fault, so report it."
      else die "$(line_untold "no sheet is printed; run again: bash ${HOOK_DIR}/session-poker.sh sitrep $SR_PLAN")"; fi
      exit 2; }
    sitrep_sheet "$SR_ROOT"
    exit 0
  }

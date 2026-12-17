#!/bin/bash
# payload/scripts/lib/handoff.sh — where a handoff document goes, how it is found, and the two filters every
# composed section passes through. One file per run or session per day under the docs record's handoffs folder.
#
#     handoff_home_file <root> <slug>   <root>/<handoffs folder>/<local date of now>-<slug>.md
#     handoff_slug <text>               lower case, other characters one hyphen, none at the ends, at most 48
#     handoff_pointer_of <plan> [<root>]  the absolute path the run's latest handoff event names, else nothing; rc 0
#     handoff_default_of <plan> [<root>]  handoff_home_file of the plan's slug; rc 1 when it leaves none
#     handoff_line <file> <label>       the first `<label>: ` line, its fold joined back
#     handoff_is_one <file> <no-link|link-ok>  rc 0 for a regular file whose first line is `bionic-handoff/v1`;
#                                       no-link also refuses a symlink
#     handoff_compose                   stdin sections to `<section> TAB <item>` lines (below)
#     handoff_steps_typed <composed>    each step number the Summary's prose names, one a line
#     handoff_redact <count file>       stdin to stdout with secrets and mail addresses replaced (below)
#
# <root> defaults to the project root of the plan's directory, physical. Needs lib/root.sh and lib/roots.sh.
# Sourced, never executed; bash 3.2.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need time.sh _time_epoch || :
HANDOFF_HOME=".bionic/docs/record/handoffs"
HANDOFF_SECTIONS="Summary|Goal|State|Findings|Decisions|Ruled out|Open|Suggested skills|Next|Resume"

_handoff_root() {  # <plan> [<root>] -> the root the pointer resolves against
  if [ -n "${2:-}" ]; then printf '%s' "$2"; return 0; fi
  ( cd "$(project_root "$(dirname "$1")")" 2>/dev/null && pwd -P )
}

handoff_home_file() {  # <root> <slug>
  local e day
  e="$(time_now)"
  day="$(time_local "$e" %Y-%m-%d)"
  printf '%s/%s/%s-%s.md\n' "$1" "$HANDOFF_HOME" "$day" "$2"
}

handoff_slug() {  # <text>
  printf '%s' "${1:-}" | LC_ALL=C tr 'A-Z' 'a-z' | LC_ALL=C tr -c 'a-z0-9' '-' | tr -s '-' \
    | sed -e 's/^-//' -e 's/-$//' | cut -c1-48 | sed 's/-$//'
}

handoff_pointer_of() {  # <plan> [<root>]
  local rel root
  [ -f "${1:-}" ] || return 0
  bionic_need reader.sh reader_main || return 0
  rel="$(reader_main "$1" handoff 2>/dev/null)" || return 0
  rel="$(printf '%s\n' "$rel" | sed -n 's/^path=//p')"
  [ -n "$rel" ] || return 0
  case "$rel" in
    /*) printf '%s\n' "$rel" ;;
    *) root="$(_handoff_root "$1" "${2:-}")"
       [ -n "$root" ] && printf '%s/%s\n' "$root" "$rel" ;;
  esac
  return 0
}

handoff_default_of() {  # <plan> [<root>]
  local root slug
  bionic_need proof.sh proof_plan_slug
  slug="$(proof_plan_slug "${1:-}")" || return 1
  root="$(_handoff_root "${1:-}" "${2:-}")"
  [ -n "$root" ] || return 1
  handoff_home_file "$root" "$slug"
}

# THE COMPOSED HALF. A heading line is a section's name; an item opens on `- `, `* ` or `<n>. ` (dropped),
# indentation ignored; another line continues the open item or opens one; a blank line closes it. A fenced block
# becomes one item naming its line count, since a settled artifact is named by its path. Lines before any heading
# are dropped. Out: `<section> TAB <item>` in input order, then `@ TAB left=<blocks left out> stray=<lines dropped>`.
handoff_compose() {
  awk -v secs="$HANDOFF_SECTIONS" '
    BEGIN { n = split(secs, h, "|"); for (i = 1; i <= n; i++) H[h[i]] = 1 }
    function close_block() {
      if (sec == "") { stray += nb; return }
      S[++m] = sec; T[m] = "(a copied block of " nb " line" (nb == 1 ? "" : "s") " was left out: name its file by path)"
      left++; open = 0
    }
    { sub(/\r$/, ""); t = $0; sub(/^[ \t]+/, "", t); sub(/[ \t]+$/, "", t) }
    fence { if (t ~ /^```/) { fence = 0; close_block() } else nb++; next }
    t ~ /^```/ { fence = 1; nb = 0; next }
    (t in H) { sec = t; open = 0; next }
    t == "" { open = 0; next }
    sec == "" { stray++; next }
    t ~ /^([-*]|[0-9]+[.)])[ \t]+/ { sub(/^([-*]|[0-9]+[.)])[ \t]+/, "", t); if (t != "") { S[++m] = sec; T[m] = t; open = 1 }; next }
    open { T[m] = T[m] " " t; next }
    { S[++m] = sec; T[m] = t; open = 1 }
    END {
      if (fence) close_block()
      for (i = 1; i <= m; i++) printf "%s\t%s\n", S[i], T[i]
      printf "@\tleft=%d stray=%d\n", left, stray }'
}

# A step the Summary names in words, `step 3` or `step: 3`, any case: the run's log is the only source of the step.
handoff_steps_typed() {  # <composed> -> each number named, in order
  printf '%s\n' "$1" | awk -F'\t' '$1 == "Summary" {
    t = tolower($2)
    while (match(t, /(^|[^a-z0-9_])step[ \t]*:?[ \t]*[0-9]+/)) {
      m = substr(t, RSTART, RLENGTH); t = substr(t, RSTART + RLENGTH)
      gsub(/[^0-9]/, "", m); print m + 0
    } }'
}

# THE REDACTION. Model, service, GitHub, AWS and Slack tokens, JSON web tokens, a bearer value, a key, token, secret
# or password assignment's value and a private key's armour line become `[redacted]`; a mail address becomes
# `[address redacted]`. Each shape starts at a word's edge and has a minimum length; a commit id is kept.
handoff_redact() {  # <count file>
  LC_ALL=C awk -v cf="${1:-/dev/null}" '
    function sweep(s, re, least, rep,    out, m, c) {
      out = ""
      while (match(s, re)) {
        m = substr(s, RSTART, RLENGTH); c = ""
        if (substr(m, 1, 1) ~ /[^A-Za-z0-9_]/) { c = substr(m, 1, 1); m = substr(m, 2) }
        if (length(m) >= least) { out = out substr(s, 1, RSTART - 1) c rep; red++ }
        else out = out substr(s, 1, RSTART + RLENGTH - 1)
        s = substr(s, RSTART + RLENGTH)
      }
      return out s
    }
    function assign(s,    out, low, k, v) {
      out = ""
      while (1) {
        low = tolower(s)
        if (!match(low, /(^|[^a-z0-9])(api[_-]?key|access[_-]?key|secret|token|password|passwd)[a-z_]*[ ]*=[ ]*[^ ]+/)) break
        k = substr(s, RSTART, RLENGTH); v = k; sub(/^[^=]*=[ ]*/, "", v); sub(/[ ]*=.*$/, "", k)
        if (length(v) >= 6) { out = out substr(s, 1, RSTART - 1) k "=[redacted]"; red++ }
        else out = out substr(s, 1, RSTART + RLENGTH - 1)
        s = substr(s, RSTART + RLENGTH)
      }
      return out s
    }
    {
      s = $0
      if (s ~ /-----BEGIN [A-Z ]*PRIVATE KEY-----/) { print "[redacted]"; red++; next }
      s = sweep(s, "(^|[^A-Za-z0-9_])sk-ant-[A-Za-z0-9_-]+", 20, "[redacted]")
      s = sweep(s, "(^|[^A-Za-z0-9_-])sk-[A-Za-z0-9_-]+", 24, "[redacted]")
      s = sweep(s, "(^|[^A-Za-z0-9_])gh[pousr]_[A-Za-z0-9]+", 24, "[redacted]")
      s = sweep(s, "(^|[^A-Za-z0-9_])github_pat_[A-Za-z0-9_]+", 30, "[redacted]")
      s = sweep(s, "(^|[^A-Za-z0-9_])AKIA[0-9A-Z]+", 20, "[redacted]")
      s = sweep(s, "(^|[^A-Za-z0-9_])xox[abposr]-[A-Za-z0-9-]+", 15, "[redacted]")
      s = sweep(s, "(^|[^A-Za-z0-9_])eyJ[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+", 30, "[redacted]")
      s = sweep(s, "[Bb]earer [A-Za-z0-9._~+/=-]+", 23, "Bearer [redacted]")
      s = assign(s)
      s = sweep(s, "[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z][A-Za-z]+", 6, "[address redacted]")
      print s
    }
    END { printf "%d\n", red > cf }'
}

handoff_line() {
  awk -v k="$2: " '
    f && /^ / && !/^  - / { t = $0; sub(/^ +/, "", t); l = l " " t; next }
    f { exit }
    index($0, k) == 1 { f = 1; l = $0 }
    END { if (f) print l }' "$1" 2>/dev/null
}

handoff_is_one() {
  [ -f "${1:-}" ] || return 1
  [ "${2:-}" = link-ok ] || [ ! -L "$1" ] || return 1
  [ "$(head -n 1 "$1" 2>/dev/null)" = "bionic-handoff/v1" ]
}

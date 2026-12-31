#!/bin/bash
# payload/scripts/lib/write-gate.sh — the words of the write hook's refusals, so a test calls a function and
# compares text. hooks/canonical-sdlc-governing-skill.sh finds the facts and calls here when one breaks the contract.
#
#   write_gate_say <key> <basename> <path> [<fact>...]
#       Sets WG_FACT, WG_FIX and WG_DETAIL for the refusal <key> names; the facts are the values its branch
#       quotes, in order. rc 0; rc 2 and the three empty for an unknown key.
#   write_gate_refuse <key> <basename> <path> [<fact>...]
#       write_gate_say, then `refuse exit2 write` with what it set. It does not return.
#
# The words `intent:`, `rigor:` and `scale:` may take are spelt here once, for the refusals, the header check,
# lib/scale.sh and the card; here, not in lib/scale.sh, because the write hook loads this file fail-closed.
#
# Sourced, never executed; nothing runs at source time. Needs `refuse` (lib/refuse.sh) for write_gate_refuse
# and lib/run.sh for write_gate_header_fault.

WRITE_GATE_INTENTS="build bugfix refactor tune spike incident-response"
WRITE_GATE_RIGORS="single double"
WRITE_GATE_SCALES="task wave epic"

# write_gate_pipe <list> -> the words joined by `|`, no newline (`task|wave|epic`).
write_gate_pipe() {
  local w out=""
  for w in $1; do out="${out:+$out|}$w"; done
  printf '%s' "$out"
}

# write_gate_or <list> -> the words as prose, no newline: `single or double`, `task, wave or epic`.
write_gate_or() {
  local w out="" prev=""
  for w in $1; do
    [ -z "$prev" ] || out="${out:+$out, }$prev"
    prev="$w"
  done
  printf '%s' "${out:+$out or }$prev"
}

# write_gate_has <word> <list> -> 0 when the word is one of the list's words, whole; else 1.
write_gate_has() {
  local w
  for w in $2; do [ "$w" = "$1" ] && return 0; done
  return 1
}

write_gate_say() {
  local key="${1:-}" BASENAME="${2-}" FILE_PATH="${3-}"
  WG_FACT=""; WG_FIX=""; WG_DETAIL=""
  [ "$#" -ge 3 ] || return 2
  shift 3
  case "$key" in
    memory)  # <tool> <path> <projects>
      WG_FACT="this writes the memory store"; WG_FIX="use record/<wave>/assumptions.md"
      WG_DETAIL="This $1 writes $2, inside the auto-memory store ($3/*/memory).
An engaged run keeps what it learns where the run can see it: a judgment call goes in
record/<wave>/assumptions.md, and a correction that should outlive the run goes to the user
as a rule proposal (record/<wave>/user-rules-proposed.md), for the rules file that owns it.
Nothing that gates or reviews this run reads the store. Reading it stays open." ;;
    seal-home)  # <tool> <path> <home>
      WG_FACT="this changes the seal's home"; WG_FIX="only the tool writes there"
      WG_DETAIL="This $1 changes $2, in the seal's home ($3).
The home holds the seals and bindings that vouch for each run, and only the tool's own writers
change it, engaged or not. Reading the home stays open." ;;
    misplaced)  # <docs root> <subdir>
      WG_FACT="this artifact is outside the docs root"; WG_FIX="write it under the docs root"
      WG_DETAIL="canonical-sdlc artifact '$BASENAME' is misplaced.
Path: $FILE_PATH
It declares canonical-sdlc frontmatter but does not live under this project's docs root.
Docs root: $1
Fix: write it under $1/$2/ instead." ;;
    unpinned)  # <target .bionic> <pinned .bionic>
      WG_FACT="this write targets an unpinned .bionic root"; WG_FIX="write under the pinned root"
      WG_DETAIL="artifact write targets '$1', not this project's pinned .bionic root.
Path: $FILE_PATH
Pinned root: $2
Fix: write under $2 instead — the .bionic tree is pinned to the main repository root at Step 0 and is never re-derived from a worktree or subdirectory copy." ;;
    no-content)
      WG_FACT="this artifact has no content to validate"; WG_FIX="create it with Write"
      WG_DETAIL="canonical-sdlc artifact '$BASENAME' has no content to validate.
Path: $FILE_PATH
Fix: use Write to create the artifact with governing-skill frontmatter." ;;
    no-frontmatter)  # <the version line's value>
      WG_FACT="this artifact has no frontmatter block"; WG_FIX="prepend a frontmatter block"
      WG_DETAIL="canonical-sdlc artifact '$BASENAME' is missing a YAML frontmatter block.
Path: $FILE_PATH
Fix: prepend:
  ---
  governing-skill: <skill-id for the step that produced this artifact>
  sdlc-step: <step number>
  epic: epic-NN-<slug>
  wave: wave-NN-<slug>   # omit for epic-level and continuation
  canonical_sdlc_version: $1
  intent: <$(write_gate_pipe "$WRITE_GATE_INTENTS")>
  rigor: <$(write_gate_pipe "$WRITE_GATE_RIGORS")>
  scale: <$(write_gate_pipe "$WRITE_GATE_SCALES")>
  ---" ;;
    no-temp-file)
      WG_FACT="this artifact could not be read"; WG_FIX="retry the write"
      WG_DETAIL="canonical-sdlc artifact '$BASENAME': no temporary file could be made to read it through the plan parser.
Path: $FILE_PATH" ;;
    no-governing)
      WG_FACT="this artifact declares no governing skill"; WG_FIX="add a 'governing-skill:' line"
      WG_DETAIL="canonical-sdlc artifact '$BASENAME' is missing a 'governing-skill:' frontmatter field.
Path: $FILE_PATH
Fix: add a non-empty 'governing-skill: <skill-id>' line to the frontmatter block." ;;
    bad-version)  # <declared version> <the values it may declare, quoted>
      WG_FACT="this artifact declares an unsupported version"; WG_FIX="set the supported version"
      WG_DETAIL="canonical-sdlc artifact '$BASENAME' declares canonical_sdlc_version: '$1'.
Path: $FILE_PATH
Fix: set 'canonical_sdlc_version:' to $2: a plan is written at 15, and a document that is no plan may declare 14 or 15, or keep the older one it has on disk." ;;
    new-14)
      WG_FACT="this new plan declares version 14"; WG_FIX="write it at version 15"
      WG_DETAIL="canonical-sdlc plan '$BASENAME' is new and declares canonical_sdlc_version: 14: a new plan is written at 15.
Path: $FILE_PATH
Fix: set 'canonical_sdlc_version: 15', and write the plan in that shape: its header, '## Goal', '## Tasks' and one section per row." ;;
    lowered)  # <the version this write declares>
      WG_FACT="this write lowers a plan at 15"; WG_FIX="leave its version at 15"
      WG_DETAIL="canonical-sdlc plan '$BASENAME' declares canonical_sdlc_version: 15 on disk, and this write declares canonical_sdlc_version: $1: a plan at 15 stays at 15, and one below it is an older run's document that no gate judges.
Path: $FILE_PATH
Fix: leave 'canonical_sdlc_version: 15' as it stands, and write the change in the version-15 shape." ;;
    mode)
      _write_gate_frame "this artifact declares mode:" "declare intent:, rigor: and scale:" \
        "artifacts declare intent:/rigor:/scale:, never mode:" ;;
    no-intent)
      _write_gate_frame "this artifact declares no intent:" "add an intent: line" \
        "requires intent: ($(write_gate_pipe "$WRITE_GATE_INTENTS"))" ;;
    no-rigor)  # <rigor set>
      _write_gate_frame "this artifact declares no rigor:" "add a rigor: line" \
        "requires rigor: $(write_gate_or "$WRITE_GATE_RIGORS"):$1" ;;
    no-scale)
      _write_gate_frame "this artifact declares no scale:" "add a scale: line" \
        "requires scale: ($(write_gate_pipe "$WRITE_GATE_SCALES"))" ;;
    bad-intent)  # <intent>
      _write_gate_frame "that intent is not one of the six" "pick an allowed intent" \
        "invalid intent: '$1' — allowed: $(write_gate_pipe "$WRITE_GATE_INTENTS")" ;;
    bad-rigor)  # <rigor> <rigor set>
      _write_gate_frame "that rigor is not single or double" "pick an allowed rigor" \
        "invalid rigor: '$1' — allowed: $(write_gate_or "$WRITE_GATE_RIGORS"):$2" ;;
    bad-scale)  # <scale>
      _write_gate_frame "that scale is not task, wave or epic" "pick an allowed scale" \
        "invalid scale: '$1' — allowed: $(write_gate_pipe "$WRITE_GATE_SCALES")" ;;
    bad-cadence)  # <review-cadence>
      _write_gate_frame "that review-cadence is not once" "use once" \
        "invalid review-cadence: '$1' — allowed: once" ;;
    policy-empty)  # <fix-policy vocabulary, space-joined>
      _write_gate_frame "this fix-policy names no rating" "${1// /,}" \
        "invalid fix-policy: '' — it names no rating; allowed, comma-joined: $1" ;;
    policy-word)  # <fix-policy> <the word that is no rating> <vocabulary>
      _write_gate_frame "a fix-policy word is no rating" "${3// /,}" \
        "invalid fix-policy: '$1' — '$2' is no rating; allowed, comma-joined: $3" ;;
    bad-owed)  # <walk or architecture> <its value>
      _write_gate_frame "that $1 is not required or exempt" "use required or exempt" \
        "invalid $1: '$2' — allowed: required|exempt" ;;
    bad-regression)  # <regression>
      _write_gate_frame "that regression is not $(write_gate_or "$PLAN_REGRESSION_WORDS")" "use one of these" \
        "invalid regression: '$1' — allowed: $(write_gate_pipe "$PLAN_REGRESSION_WORDS")" ;;
    alias-project)  # <the alias map's sentence> <project root>
      _write_gate_frame "$1" "rename the key" \
        "$2/.bionic/config.yaml still carries the old key; its value is not read" ;;
    alias-epic)  # <the alias map's sentence> <docs root> <epic>
      _write_gate_frame "$1" "rename the key" \
        "the frontmatter of $2/plans/$3/epic.plan.md still carries the old key; its value is not read" ;;
    lease)  # <cwd> <worktree> <main checkout>
      WG_FACT="this plan is written from a worktree"; WG_FIX="write it from the main checkout"
      WG_DETAIL="canonical-sdlc plan '$BASENAME' is being written from inside a linked worktree.

    cwd:           $1
    worktree:      $2
    main checkout: $3

The plan is the run's own artifact and it lives in the main checkout: written here
it lands on the tree's branch, where every hook that reads the active run cannot
see it until the lease ends.

Fix: write the plan from $3. A dispatched agent working in its own tree
may write there — this refusal is the main thread's alone." ;;
    missing-flags)  # <missing flags> <discriminator flags>
      WG_FACT="this plan is missing frontmatter flags"; WG_FIX="run Step 0 to set them"
      WG_DETAIL="canonical-sdlc plan '$BASENAME' is missing required frontmatter flags: $1
Path: $FILE_PATH
Fix: run Step 0 (Configure) to set these explicitly. See SKILL.md §Step 0.
Required discriminator flags: $2
Required:                     model_plan" ;;
    tasks-invalid)  # <sdlc-step> <the violations> [1 at version 15]
      WG_FACT="this plan's Tasks table is invalid"; WG_FIX="fix the row the detail names"
      WG_DETAIL="canonical-sdlc plan '$BASENAME' (sdlc-step $1) has a '## Tasks' table that breaks the Task invariants:
$2
Path: $FILE_PATH
Fix: repair each row named above; the columns are $(units_columns "${3:-0}")" ;;
    version-15)  # <the parts version 15 has no place for>
      WG_FACT="this plan holds what version 15 does not"; WG_FIX="remove each part named"
      WG_DETAIL="canonical-sdlc plan '$BASENAME' declares canonical_sdlc_version: 15, and version 15 has no place for:
$1
Path: $FILE_PATH
Fix: remove each part named; a version-15 run's state is read from its log, not from its plan." ;;
    criterion-task)  # <each criterion's task token no Tasks row carries>
      WG_FACT="a criterion names a task the Tasks table lacks"; WG_FIX="name a task the table holds"
      WG_DETAIL="canonical-sdlc plan '$BASENAME': a criterion's Task cell in '## Test design' names no row of '## Tasks':
$1
Path: $FILE_PATH
Fix: write in each named Task cell a task id the table holds, several joined by commas, or 9 alone for the close." ;;
    design)  # <scale> <what went wrong>
      # One row for four arms: each says no design is named; <what went wrong> says which route was tried.
      WG_FACT="this spec names no '## Design' anywhere"; WG_FIX="add a '## Design' section"
      WG_DETAIL="canonical-sdlc spec '$BASENAME' (scale: $1): $2
Path: $FILE_PATH
A wave- or epic-scale spec must satisfy one of three:
  (a) a flush-left '## Design' section in this spec;
  (b) frontmatter 'design: <path>' naming a file that carries a flush-left '## Design';
  (c) frontmatter 'design-waived: <user> <date> <reason>' — a user-only move." ;;
    adrs-climb)  # <sdlc-step> <adrs: entry>
      WG_FACT="the adrs: path climbs out with '..'"; WG_FIX="name it under the docs root"
      WG_DETAIL="canonical-sdlc spec '$BASENAME' (sdlc-step $1): adrs: '$2' climbs out with a '..' component and is refused.
Path: $FILE_PATH" ;;
    adrs-missing)  # <sdlc-step> <adrs: entry> <resolved path>
      WG_FACT="the adrs: path names no file"; WG_FIX="draft the ADR at that path"
      WG_DETAIL="canonical-sdlc spec '$BASENAME' (sdlc-step $1): adrs: '$2' names no file (resolved to $3).
Path: $FILE_PATH
Fix: draft the ADR at that path, or correct the adrs: pointer." ;;
    goal-empty)  # <scale>
      WG_FACT="this artifact's Goal section is empty"; WG_FIX="write a paragraph under '## Goal'"
      WG_DETAIL="canonical-sdlc artifact '$BASENAME' (scale: $1): the 'Goal' section is empty.
Path: $FILE_PATH
Fix: write one concise paragraph describing the goal under '## Goal'." ;;
    goal-first)  # <scale>
      WG_FACT="the first section is not '## Goal'"; WG_FIX="open with a '## Goal' section"
      WG_DETAIL="canonical-sdlc artifact '$BASENAME' (scale: $1): the first section after the title is not '## Goal'.
Path: $FILE_PATH
Fix: open with a '## Goal' section — one concise paragraph — immediately after the title." ;;
    theme)  # <the theme fault: kind TAB what> <scale>
      local what="${1#*	}"
      case "${1%%	*}" in
        flat)  WG_FACT="$what is under '## Requirements', no theme" ;;
        none)  WG_FACT="$what is under no ## section" ;;
        count) WG_FACT="$what theme sections, not 3 to 6" ;;
        *)     [ "${#what}" -le 24 ] || what="${what:0:23}…"
               WG_FACT="'$what' opens on no sentence" ;;
      esac
      WG_FIX="theme rule: 3-6 ## themes"
      WG_DETAIL="canonical-sdlc requirements '$BASENAME' (scale: $2): $WG_FACT.
Path: $FILE_PATH
Fix: group the REQs under three to six '## <theme>' sections, each opening on one sentence that says what the run is for in that respect, the '### REQ-' headings under them." ;;
    *) return 2 ;;
  esac
}

# write_gate_header_fault <mode> <intent> <rigor> <scale> <walk> <has cadence 0|1> <cadence> <has policy> <policy> [<regression>] [<architecture>]
#     The header refusals, in this order: a declared `mode:`; the triple missing, then outside its sets; a
#     present review-cadence: or fix-policy: outside lib/run.sh's vocabulary; a walk:, architecture: or
#     regression: not its words. rc 0 with WG_FAULT the refusal key and its facts, for write_gate_refuse; rc 1 and WG_FAULT empty when
#     the header holds none.
write_gate_header_fault() {
  local mode="$1" intent="$2" rigor="$3" scale="$4" walk="$5" cad="$7" pol="$9" reg="${10:-}" set bad w
  WG_FAULT=()
  [ -z "$mode" ] || { WG_FAULT=(mode); return 0; }
  [ -n "$intent" ] || { WG_FAULT=(no-intent); return 0; }
  set=""
  for w in $WRITE_GATE_RIGORS; do set="$set"$'\n  '"$(rigor_print "$w")"; done
  [ -n "$rigor" ] || { WG_FAULT=(no-rigor "$set"); return 0; }
  [ -n "$scale" ] || { WG_FAULT=(no-scale); return 0; }
  write_gate_has "$intent" "$WRITE_GATE_INTENTS" || { WG_FAULT=(bad-intent "$intent"); return 0; }
  rigor_level "$rigor" >/dev/null || { WG_FAULT=(bad-rigor "$rigor" "$set"); return 0; }
  write_gate_has "$scale" "$WRITE_GATE_SCALES" || { WG_FAULT=(bad-scale "$scale"); return 0; }
  if [ "$6" = 1 ]; then
    review_cadence_level "$cad" >/dev/null || { WG_FAULT=(bad-cadence "$cad"); return 0; }
  fi
  if [ "$8" = 1 ]; then
    if bad=$(fix_policy_bad "$pol"); then :
    elif [ -z "${pol//[[:space:]]/}" ]; then WG_FAULT=(policy-empty "$FIX_POLICY_VOCAB"); return 0
    else WG_FAULT=(policy-word "$pol" "$bad" "$FIX_POLICY_VOCAB"); return 0
    fi
  fi
  [ -z "$walk" ] || plan_owed_word "$walk" || { WG_FAULT=(bad-owed walk "$walk"); return 0; }
  [ -z "${11:-}" ] || plan_owed_word "${11}" || { WG_FAULT=(bad-owed architecture "${11}"); return 0; }
  [ -z "$reg" ] || plan_regression_ok "$reg" || { WG_FAULT=(bad-regression "$reg"); return 0; }
  return 1
}

# _write_gate_frame <fact> <fix> <what went wrong> — the fact and fix are the user line; the artifact, its path
# and the sentence are the detail.
_write_gate_frame() {
  WG_FACT="$1"; WG_FIX="$2"
  WG_DETAIL="canonical-sdlc artifact '$BASENAME': $3
Path: $FILE_PATH"
}

# write_gate_in_seal_home <home> <W|D> <path> — rc 0 when the path, resolved where it lies, is the
# seal's home or under it, or, for a delete, a directory that holds the home: removing `.git` removes
# every seal with it. A sibling that only shares the home's name as a prefix is outside.
write_gate_in_seal_home() {
  local p="${3%/}"
  case "$p/" in "$1"/*) return 0 ;; esac
  [ "$2" = D ] || return 1
  case "$1/" in "$p"/*) return 0 ;; esac
  return 1
}

# write_gate_settings <root> <path> — rc 0 when the path is the project's settings file, its folder or the one that holds
# it, as the file system will resolve it, though the file does not exist yet: a link followed to its missing target, a
# `..` past a missing folder folded, and the name in any case where the folder folds case, which also reads `ﬁ`, one
# letter, as `fi`.
write_gate_settings() {
  local d="$1/.bionic" p="${2/#\~\//$HOME/}"
  path_normal "$p"
  for p in "$p" "$PATH_NORMAL"; do
    [[ $p/.bionic -ef $d || $p -ef $d || $p -ef $d/config.yaml ]] && return
    [ -L "$p" ] && bionic_need grant.sh grant_resolve && p="$(grant_resolve "$p")"
    [ "${p%/*}" -ef "$d" ] || continue
    p="${p##*/}"
    bionic_need cmd-class.sh cmd_case_blind && cmd_case_blind "$d" && cmd_word_fold "${p/ﬁ/fi}" && p="$CMD_WORD_FOLDED"
    [ "$p" != config.yaml ] || return 0
  done
  return 1
}

# One literal jq split and join over the file read whole: no replacement syntax to quote,
# and no shell substitution whose cost on a large plan passes the 10 s timeout. Parts: 1
# absent, 2 unique. The applied flag is the output's last byte.
# [WALL: tests/canonical-sdlc-governing-skill.test.sh §SPLICE]
# [WALL: tests/hook-timeout.test.sh]
write_gate_edit() {  # <file> -> CONTENT, the file as BIONIC_INPUT's Edit leaves it, and EDIT_APPLIED
  local _gs_out
  _gs_out=$(printf '%s' "$BIONIC_INPUT" | jq -j --rawfile c "$1" '
    (.tool_input.old_string // "") as $o
    | (.tool_input.new_string // "") as $n
    | ((.tool_input.replace_all // false) | tostring) as $all
    | (if $o == "" then [$c] else ($c | split($o)) end) as $p
    | if ($p | length) > 1 and ($all == "true" or ($p | length) == 2)
      then ($p | join($n)) + "1"
      elif $o + $c == "" then $n + "1"
      else $c + "0"
      end' 2>/dev/null) || _gs_out=""
  case "$_gs_out" in
    *1) EDIT_APPLIED=1 ;;
    *)  EDIT_APPLIED=0 ;;
  esac
  CONTENT="${_gs_out%?}"
}

write_gate_refuse() {
  write_gate_say "$@" || { WG_FACT="this write breaks the rule ${1:-?}"; WG_FIX="repair each line named"
    WG_DETAIL="canonical-sdlc '${2-}' breaks the rule '${1:-?}', which has no words of its own:"$'\n'"${*:4}"$'\n'"Path: ${3-}"; }
  LIFT_SAID=""
  ! bionic_need acts.sh lift_stands || ! lift_stands "$(session_plan "$BIONIC_ROOT" "$BIONIC_SID" 2>/dev/null)" "write $1" || ! lift_spend || exit 0
  ( refuse exit2 write "$WG_FACT" "$WG_FIX" "$WG_DETAIL" ) || :
  [ -z "$LIFT_SAID" ] || printf '%s\n' "$LIFT_SAID" >&2
  exit 2
}

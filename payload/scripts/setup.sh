#!/bin/bash
# setup.sh — `/bionic:setup`: everything a machine needs for bionic, in one idempotent pass, the plugin install first
# (a cold box adds bionic's marketplace by hand first). Facts are detect.sh's and deps.sh's, installs deps.sh's, the
# roster checks.sh's; this script orders the steps, asks and reports. The steps, each above its function: plugin,
# dependencies, tools, extras, environment, shell function, legacy alias, legacy-channel hooks, legacy skill copy,
# legacy hook files, legacy agent copies, permission mode, working principles, notifications; after the plugin, the
# load state and (only when there are some) duplicates. No step walks class `when-needed`.
# Every mutation is gated per item on a `y` on stdin (deps.sh `_dep_consent`), run from the string the question
# printed; no assume-yes knob, and a closed stdin declines all. A step that cannot finish appends an action line for
# the summary (no `set -e`). A fact that needs a missing jq reads `unknown` and is never mutated on.
# Exit 0 when setup worked, declines included; 1 an incomplete payload; 2 a refused flag. Roots, read at call time:
# BIONIC_LIB_DIR, BIONIC_PLUGIN_ROOT, BIONIC_CLAUDE_HOME, BIONIC_SETTINGS_FILE, BIONIC_INSTALLED_PLUGINS_FILE,
# BIONIC_SHELL_RC. Flags, none an answer: --list, --only <name> (that item alone), --all (one question over a plan).

set -uo pipefail

# No `dirname`: a half-broken machine is where this has to run.
_setup_self_dir() {
  local self="${BASH_SOURCE[0]}"
  case "$self" in */*) echo "${self%/*}" ;; *) echo "." ;; esac
}

SETUP_LIB_DIR="${BIONIC_LIB_DIR:-$(_setup_self_dir)/lib}"

# checks.sh carries the roster and soft-sources patrol.sh: a payload missing either refuses here.
for _setup_lib in deps.sh detect.sh hooks.sh jit.sh env.sh markers.sh width.sh checks.sh patrol.sh; do
  if [ ! -f "${SETUP_LIB_DIR}/${_setup_lib}" ]; then
    echo "setup.sh: cannot find ${SETUP_LIB_DIR}/${_setup_lib} — the payload looks incomplete." >&2
    echo "          reinstall with: claude plugin install bionic@bionic" >&2
    exit 1
  fi
done

# The flags are lexed before any library loads: a refusal sources none (tests/loader.test.sh §S).
say()    { printf '%s\n' "$*"; }

# The terminal invocation, as a real path: consent comes only on stdin, so an action line asking for one names it.
_setup_self_path() {
  local dir
  dir="$(cd "$(_setup_self_dir)" 2>/dev/null && pwd -P)" || dir="$(_setup_self_dir)"
  echo "${dir}/${BASH_SOURCE[0]##*/}"
}
SETUP_SELF_CMD="bash $(_setup_self_path)"

SETUP_ONLY=""
SETUP_LIST=0
setup_all=0
while [ $# -gt 0 ]; do
  case "$1" in
    --list)
      SETUP_LIST=1; shift ;;
    --all)
      setup_all=1; shift ;;
    --only|--only=)
      # `--only=` is a bare flag: an empty value names no item.
      if [ "$1" = "--only=" ] || [ $# -lt 2 ] || [ -z "${2:-}" ]; then
        say "setup: --only needs the name of the one item to set up."
        say "       run ${SETUP_SELF_CMD} --list to see the names."
        exit 2
      fi
      SETUP_ONLY="$2"; shift 2 ;;
    --only=*)
      SETUP_ONLY="${1#--only=}"; shift ;;
    *)
      say "setup: ${1} is not something this command takes."
      say "       run ${SETUP_SELF_CMD} --list to see what can be set up one item at a time."
      exit 2 ;;
  esac
done

# --all and --only cannot both apply: refused before anything is printed.
if [ "$setup_all" = "1" ] && [ -n "$SETUP_ONLY" ]; then
  say "setup: --all and --only cannot be combined — --all does every item, --only does exactly one."
  say "       run ${SETUP_SELF_CMD} --list to see the names --only takes."
  exit 2
fi

# shellcheck source=/dev/null
. "${SETUP_LIB_DIR}/deps.sh"
# shellcheck source=/dev/null
. "${SETUP_LIB_DIR}/detect.sh"
# shellcheck source=/dev/null
. "${SETUP_LIB_DIR}/hooks.sh"
# env.sh: the names bionic sets (`ENV_KEYS`) are written to settings.json's `env` through env_set.
# shellcheck source=/dev/null
. "${SETUP_LIB_DIR}/env.sh"
# markers.sh: the marker-block walk (env.sh soft-sources it too).
# shellcheck source=/dev/null
. "${SETUP_LIB_DIR}/markers.sh"
# checks.sh: every item id, its predicate and who repairs it; doctor reads the same rows.
# shellcheck source=/dev/null
. "${SETUP_LIB_DIR}/checks.sh"
# jit.sh for `_jit_fix_line`: an action line names the same command a yes would run.
# shellcheck source=/dev/null
. "${SETUP_LIB_DIR}/jit.sh"
# width.sh: doctor's column budget and truncator, shared.
# shellcheck source=/dev/null
. "${SETUP_LIB_DIR}/width.sh"


# The depth setup's blocks sit at, shared with the install prose deps.sh prints between them.
BIONIC_DEP_INDENT="   "

SETUP_DEP_MARKETPLACE="${BIONIC_DEP_MARKETPLACE:-bionic}"
# `dep_plugin_id` (deps.sh) owns the plugin id; the bare catalog above is for the per-dependency ids.
SETUP_PLUGIN_ID="$(dep_plugin_id)"

# The alias block's markers and pre-marker lines are detect.sh's (BIONIC_ALIAS_*, `bionic_legacy_alias_ours`).

# Actions accumulate in one newline-delimited string: an empty array under `set -u` is unbound on bash 3.2.

SETUP_ACTIONS=""
# What this run brought up to date without asking (the principles span): one line each, read by the summary.
SETUP_UPDATED=""

# `--only <name>` aims the one piped answer: exactly that item runs and nothing else is asked. It narrows which
# question is asked, never whether. `_setup_item_ids` is the one roster --list prints and --only checks; a name is
# the question's own words (`permission-mode`, `tool:git`).

# 1 once the user said yes to the `--all` plan: later questions find the answer given.
SETUP_ALL=0
SETUP_PLUGIN_CHANGED=no
# `_dep_consent` grants on SETUP_ALL or RM_ALL: both are zeroed here, so the only value this run sees is its own.
RM_ALL=0

_setup_item_ids() {
  bionic_check_items
}

# True during a whole pass, and in a narrowed run only for the named item; each step asks before its header.
_setup_wants() {  # <name>
  [ -z "$SETUP_ONLY" ] || [ "$SETUP_ONLY" = "$1" ]
}

# True when a tools step should run: always in a whole pass, else only the step holding the named tool.
_setup_class_wanted() {  # <class>
  [ -z "$SETUP_ONLY" ] && return 0
  case "$SETUP_ONLY" in tool:*) ;; *) return 1 ;; esac
  [ "$(dep_field "${SETUP_ONLY#tool:}" class)" = "$1" ]
}

# The `--all` plan: each item that would be asked, with what it changes, under one question, from the same roster
# and the same `_setup_item_pending` each step asks; nothing runs that was not on it.

# What one item changes, in its own question's words.
_setup_item_verb() {  # <name>
  case "${1:-}" in
    plugin)             say "install the bionic plugin (claude plugin install)" ;;
    duplicate:*)        say "settle the two copies of ${1#duplicate:} installed from different catalogs" ;;
    dependency:*)       say "enable the plugin ${1#dependency:}, which is installed but switched off" ;;
    tool:*)
      # A stale row reads as a re-sync, a row restorable from the plugin cache as a restore.
      if dep_registry_row_restorable "${1#tool:}"; then
        say "restore ${1#tool:}'s entry from the plugin cache, downloading nothing"
        return 0
      fi
      _setup_verb_present="$(check_dep "${1#tool:}" 2>/dev/null)" || _setup_verb_present=""
      _setup_verb_present="${_setup_verb_present#present=}"
      _setup_verb_present="${_setup_verb_present%%|*}"
      if [ "$_setup_verb_present" = "stale" ]; then
        say "re-sync ${1#tool:}, which is stale against the shipped lockfile"
      else
        say "install ${1#tool:}"
      fi ;;
    environment)        say "write bionic's environment settings to $(_dep_settings_file)" ;;
    claude-proxy)       say "add bionic's claude() shell function to $(rc_file 2>/dev/null || echo 'the shell rc')" ;;
    legacy-alias)
      # Only the block is ever offered: a bare line is named, never taken out.
      say "remove the retired shell alias block from $(_detect_shell_rc)" ;;
    legacy-hooks)       say "remove the retired hook entries from $(_dep_settings_file)" ;;
    legacy-skill-copy)  say "remove the pre-plugin skill copy at $(_setup_legacy_skill_dir)" ;;
    legacy-hook-files)
      _setup_verb_line="$(detect_legacy_hook_files)"
      _setup_verb_count="${_setup_verb_line#*count=}"; _setup_verb_count="${_setup_verb_count%% *}"
      _setup_verb_dir="${_setup_verb_line#*path=}";    _setup_verb_dir="${_setup_verb_dir%% *}"
      say "remove ${_setup_verb_count} pre-plugin hook file(s) from ${_setup_verb_dir}" ;;
    legacy-agent-copies)
      _setup_verb_line="$(detect_installed_agent_copies)"
      _setup_verb_count="${_setup_verb_line#*drift=}"; _setup_verb_count="${_setup_verb_count%% *}"
      say "remove ${_setup_verb_count} installed agent role file(s) that no longer match the payload, from $(_setup_agent_copies_dir)" ;;
    legacy-permission-block) say "remove bionic's retired permission block from $(_dep_settings_file)" ;;
    permission-mode)    say "set Claude Code's default permission mode to ${BIONIC_DEFAULT_PERMISSION_MODE}" ;;
    working-principles)
      # An absent block is shown and asked about again before writing; an edited span is replaced without asking.
      case "$(principles_state)" in
        edited) say "update bionic's working principles span without asking, in $(principles_file)" ;;
        *)      say "show bionic's working principles and ask again before adding them to $(principles_file)" ;;
      esac ;;
    notify)             say "declare the notification channel in $(notify_file) (its topic read from ${BIONIC_NOTIFY_TOPIC_FROM%%:*}) and send one test notification" ;;
    *)                  return 1 ;;
  esac
  return 0
}

# The directory the agent-copies step names: `detect_installed_agent_copies` reports no path.
_setup_agent_copies_dir() {
  printf '%s/agents' "$(_dep_claude_home)"
}

# The directory the legacy-skill step offers to remove, from the fact function that owns it.
_setup_legacy_skill_dir() {
  local line
  line="$(detect_legacy_skill_copy)"
  printf '%s' "${line##*path=}"
}

# Whether this item would ask a question on this machine; read-only.
_setup_item_pending() {  # <name> -> 0 when the item has something to ask about
  bionic_check_item_pending "${1:-}"
}

# The whole page. Non-zero: nothing to print, a machine with nothing left to set up.
_setup_print_plan() {
  local id verb prefix lines=""
  prefix="  • "
  # fd 3: the standard input belongs to the question this page is printed for.
  while IFS= read -r id <&3; do
    [ -n "$id" ] || continue
    _setup_item_pending "$id" || continue
    verb="$(_setup_item_verb "$id")" || continue
    lines="${lines}$(bionic_line "$prefix" "$verb")"$'\n'
  done 3< <(_setup_item_ids)
  [ -n "$lines" ] || return 1
  say "bionic would:"
  printf '%s' "$lines"
  say ""
  return 0
}

# How to say yes to one item: its name and an invocation that delivers one answer.
SETUP_YES_PIPE="printf 'y\\n' | "

_setup_answer_yes() {  # <name>
  printf 'answer yes to %s with: %s%s --only %s' "$1" "$SETUP_YES_PIPE" "$SETUP_SELF_CMD" "$1"
}

# One line per item, a symbol in column one: ✓ done · ✗ could not · – skipped or declined. Three bytes each, so the
# label column stays straight.
SETUP_OK='✓'
SETUP_BAD='✗'
SETUP_NIL='–'
# ? outstanding: the question was printed and could not be answered.
SETUP_ASK='?'

# Lines are held to doctor's column budget by lib/width.sh `bionic_line`.

item() { printf '%s\n' "$(bionic_line "$(printf '   %s %-22s ' "$1" "$2")" "${3:-}")"; }
action() { SETUP_ACTIONS="${SETUP_ACTIONS}${1}"$'\n'; }
# deps.sh owns the one prompt shape: `install_dep` and `install_plugin_native` ask through it directly.
consent() { _dep_consent "$1"; }

# `_dep_consent`'s 2 (nothing could ask) and 1 (a no), passed first, become the leading word.
_setup_say_declined() {  # <rc> <tail sentence, already worded for "declined —">
  local rc="$1" tail="$2"
  if [ "$rc" = "2" ]; then
    say "   ${SETUP_ASK} not asked — ${tail}"
  else
    say "   ${SETUP_NIL} declined — ${tail}"
  fi
}

# An rc rewrite stages a new file under `umask 077` (lib/root.sh `bionic_new`), writes it, then gives it the target's
# mode (`_markers_file_mode`) and renames it over the resolved target (`bionic_link_target`): a copy that may hold
# tokens is never wider than 0600, and a symlinked rc keeps its link. remove.sh keeps the same order.
_setup_stage_tmp() {  # <prefix> -> SETUP_TMP, a new empty file beside <prefix> at 0600; the caller writes, then publishes
  local um rc
  SETUP_TMP=""
  bionic_need root.sh bionic_new || return 1
  um="$(umask)"; umask 077
  bionic_new "$1"; rc=$?
  umask "$um"
  [ "$rc" -eq 0 ] || return 1
  SETUP_TMP="$BIONIC_NEW"
}

# Widen <tmp> to <file>'s mode, then rename it over <file>, the resolved target.
_setup_publish_tmp() {  # <tmp> <file>
  local tmp="$1" file="$2" mode
  mode="$(_markers_file_mode "$file")"
  [ -n "$mode" ] && chmod "$mode" "$tmp"
  mv "$tmp" "$file"
}


setup_plugin_install() {
  _setup_wants plugin || return 0
  say ""
  say "1. Plugin"
  local state id
  IFS='|' read -r state id <<< "$(bionic_cli_plugin_state bionic)"

  case "$state" in
    enabled|disabled)
      item "$SETUP_OK" "plugin" "already installed (${id}) — nothing to do"
      return 0 ;;
    unknown)
      item "$SETUP_NIL" "plugin" "install state unknown — the claude CLI or jq could not read it"
      action "install jq (and make sure the claude CLI is on PATH), then re-run /bionic:setup — the plugin install state read as unknown"
      return 0 ;;
  esac

  # deps.sh asks and installs, the same function a just-in-time offer calls.
  if ! install_plugin_native bionic; then
    action "run: claude plugin install ${SETUP_PLUGIN_ID} --scope user --yes (add bionic's marketplace first if it is not registered) — $(_setup_answer_yes plugin)"
  fi
  return 0
}

# After step 1: whether the CLI loads bionic, which the install's exit code cannot say. Asked of the CLI's listing,
# bounded by `detect_bounded`; a timeout reads `unknown`. Printed at step 1's indentation.
setup_load_state() {
  # Not an item: it asks and changes nothing, so it belongs to a whole pass only.
  [ -z "$SETUP_ONLY" ] || return 0
  local line state err cause rc
  line="$(detect_bounded "$(detect_probe_seconds)" detect_plugin_load_state "$SETUP_PLUGIN_ID")"
  rc=$?
  if [ "$rc" = "124" ] || [ -z "$line" ]; then
    line="load-state=unknown error=- cause=the plugin listing did not answer within $(detect_probe_seconds) seconds"
  fi
  state="${line#load-state=}"; state="${state%% *}"
  err="${line#*error=}";       err="${err%% cause=*}"
  case "$line" in *cause=*) cause="${line#*cause=}" ;; *) cause="" ;; esac

  case "$state" in
    loaded)
      item "$SETUP_OK" "load state" "loaded"
      ;;
    failed)
      # The CLI's words first, unedited, then deps.sh's repair route (tests/fresh-home.test.sh Group 14).
      say "   bionic is installed but did not load. The CLI reports:"
      say "   ${err}"
      say "   Fix: install what the message names, then start a new session — or reinstall bionic's dependencies: $(dep_core_repair_route)"
      action "bionic did not load: ${err}"
      ;;
    absent)
      # Step 1 owns the install and its action line.
      item "$SETUP_NIL" "load state" "not in the plugin list, so nothing is loaded here yet"
      ;;
    *)
      item "$SETUP_NIL" "load state" "unknown — ${cause}"
      action "check that bionic is loading: run claude plugin list and read the Status line for bionic"
      ;;
  esac
  return 0
}

# After the load state: one plugin name from two catalogs, silent when there is none. Yes consolidates; no leaves
# both. `dup=unknown` offers nothing and says the registry could not be read.
# The ids to uninstall, only when every piece of the fix clause is `claude plugin uninstall <id>` with a registry-key
# id: no composed string reaches a shell, and anything else is reported, not run.
_setup_dup_uninstall_ids() {  # <fix-clause>
  local fix="${1:-}" piece id out=""
  [ -n "$fix" ] || return 1
  while IFS= read -r piece; do
    [ -n "$piece" ] || continue
    case "$piece" in
      "claude plugin uninstall "*) id="${piece#claude plugin uninstall }" ;;
      *) return 1 ;;
    esac
    case "$id" in
      ''|*[!A-Za-z0-9@._-]*) return 1 ;;
    esac
    out="${out}${id}
"
  done <<< "${fix//; /$'\n'}"
  [ -n "$out" ] || return 1
  printf '%s' "$out"
  return 0
}

setup_duplicates() {
  case "$SETUP_ONLY" in ''|duplicate:*) ;; *) return 0 ;; esac
  local line bare ids fix cause header=0 id losers
  # fd 3, not stdin: the consent prompt below reads stdin.
  while IFS= read -r line <&3; do
    [ -n "$line" ] || continue
    bare="${line#dup=}"; bare="${bare%% *}"
    ids="${line#*ids=}"; ids="${ids%% *}"
    fix="${line#*fix=}"; fix="${fix%% cause=*}"
    case "$line" in *cause=*) cause="${line#*cause=}" ;; *) cause="" ;; esac
    _setup_wants "duplicate:${bare}" || continue

    if [ "$header" = "0" ]; then say ""; say "Duplicates"; header=1; fi

    if [ "$bare" = "unknown" ]; then
      # The action carries the read's own cause, never a guess at it.
      item "$SETUP_NIL" "duplicates" "could not check — ${cause}"
      action "duplicate copies were not checked for — ${cause}; /bionic:doctor lists them once bionic can read the plugin registry"
      continue
    fi

    say "   ${bare} is installed twice (${ids}) — a session loads one, and you did not choose which."
    if ! losers="$(_setup_dup_uninstall_ids "$fix")"; then
      # Both copies are another catalog's: bionic names the choice and does not offer to make it.
      say "   ${fix}"
      action "settle the duplicate copies of ${bare}: ${fix}"
      continue
    fi
    say "   bionic would run: ${fix}   (no lets them coexist; bionic asks again next run)"
    consent "   Consolidate — remove the copy bionic did not install?"; _setup_consent_rc=$?
    if [ "$_setup_consent_rc" -ne 0 ]; then
      _setup_say_declined "$_setup_consent_rc" "left as they are."
      action "settle the duplicate copies of ${bare}: ${fix} — $(_setup_answer_yes "duplicate:${bare}")"
      continue
    fi
    while IFS= read -r id; do
      [ -n "$id" ] || continue
      if claude plugin uninstall "$id"; then
        item "$SETUP_OK" "duplicate" "removed ${id}"
      else
        item "$SETUP_BAD" "duplicate" "${id} could not be removed"
        action "remove the duplicate copy by hand: claude plugin uninstall ${id}"
      fi
    done <<< "$losers"
  done 3< <(bionic_check_duplicate_lines)
  return 0
}

# Step 2: the core dependencies, present and enabled; a disabled one is enabled, never reinstalled.

setup_dep_enable_verify() {
  case "$SETUP_ONLY" in ''|dependency:*) ;; *) return 0 ;; esac
  say ""
  say "2. Dependencies"
  local name line present state id
  # Read on fd 3: a `done < <(list)` loop feeds the body's stdin, and the prompt would read a name as its answer.
  while IFS= read -r name <&3; do
    [ -n "$name" ] || continue
    _setup_wants "dependency:${name}" || continue
    line="$(detect_dep "$name")" || continue
    present="${line#*present=}"; present="${present%% *}"
    IFS='|' read -r state id <<< "$(bionic_cli_plugin_state "$name")"
    [ -n "$id" ] || id="${name}@${SETUP_DEP_MARKETPLACE}"

    case "$state" in
      enabled)
        item "$SETUP_OK" "$name" "installed and enabled"
        ;;
      disabled)
        item "$SETUP_BAD" "$name" "installed but DISABLED — bionic would run: claude plugin enable ${id}"
        consent "   Enable ${name} now?"; _setup_consent_rc=$?
        if [ "$_setup_consent_rc" -ne 0 ]; then
          _setup_say_declined "$_setup_consent_rc" "${name} stays disabled."
          action "run: claude plugin enable ${id} — $(_setup_answer_yes "dependency:${name}")"
        elif claude plugin enable "$id"; then
          item "$SETUP_OK" "$name" "enabled"
        else
          action "run: claude plugin enable ${id}"
        fi
        ;;
      absent)
        # Text only: setup installs no native row. The route is deps.sh's, the one doctor and step 1 render.
        item "$SETUP_BAD" "$name" "not installed — it shipped with bionic, so this install is incomplete"
        action "reinstall bionic's dependencies: $(dep_core_repair_route) (${name} is missing)"
        ;;
      *)
        item "$SETUP_NIL" "$name" "enabled-state unknown — the claude CLI or jq could not read it"
        action "install jq, then re-run /bionic:setup — ${name}'s enabled-state read as unknown"
        ;;
    esac
  done 3< <(dep_names_class core)
  return 0
}

# Steps 3 and 4: one walk taking a class. `unknown` presence gets an offer, named as unknown. A native row goes to
# `install_plugin_native`; `install_dep` refuses native rows by design.
_setup_install_one() {  # <name>
  if [ "$(dep_field "$1" kind)" = "native" ]; then
    install_plugin_native "$1"
  else
    install_dep "$1"
  fi
}

_setup_install_class() {  # <class>
  local name raw present _setup_prev_all
  # fd 3, not stdin: install_dep prompts.
  while IFS= read -r name <&3; do
    [ -n "$name" ] || continue
    _setup_wants "tool:${name}" || continue
    raw="$(check_dep "$name")" || continue
    present="${raw#present=}"; present="${present%%|*}"
    # The why-sentence prints only where a question is live; under --all the page already carried it.
    [ "$present" != "yes" ] && [ "$(dep_field "$name" class)" = "extra" ] && [ "$SETUP_ALL" != "1" ] \
      && say "   ${name} — $(_setup_extra_why "$name")"
    case "$present" in
      yes)
        item "$SETUP_OK" "$name" "present"
        ;;
      stale)
        # Re-synced, not re-offered. SETUP_ALL (install_dep's skip) is raised and put back by hand: a prefix
        # assignment on a function call does not reliably unset, and would answer yes to every remaining row.
        item "$SETUP_NIL" "$name" "stale against the shipped uv.lock — re-syncing"
        _setup_prev_all="$SETUP_ALL"
        SETUP_ALL=1
        if _setup_install_one "$name"; then
          SETUP_ALL="$_setup_prev_all"
          item "$SETUP_OK" "$name" "re-synced"
        else
          SETUP_ALL="$_setup_prev_all"
          action "re-sync ${name} by hand: $(_jit_fix_line "$name")"
        fi
        ;;
      unknown)
        [ "$SETUP_ALL" = "1" ] || item "$SETUP_NIL" "$name" "presence unknown — bionic cannot read whether this one is here"
        if _setup_install_one "$name"; then
          [ "$SETUP_ALL" = "1" ] && item "$SETUP_OK" "$name" "installed — $(_setup_extra_why "$name")"
        else
          action "install ${name} by hand: $(_jit_fix_line "$name") — bionic could not confirm whether it is already there; $(_setup_answer_yes "tool:${name}")"
        fi
        ;;
      *)
        if _setup_install_one "$name"; then
          [ "$SETUP_ALL" = "1" ] && item "$SETUP_OK" "$name" "installed — $(_setup_extra_why "$name")"
        else
          action "install ${name} by hand: $(_jit_fix_line "$name") — $(_setup_answer_yes "tool:${name}")"
        fi
        ;;
    esac
  done 3< <(dep_names_class "$1")
  return 0
}

# What an extra is, in one sentence: the one part the dependency table cannot supply.
_setup_extra_why() {  # <name>
  case "${1:-}" in
    ccstatusline)    echo "a status line in Claude Code showing the model, context use and session cost." ;;
    notebooklm)      echo "a command-line client for Google NotebookLM, for research passes over sources." ;;
    context7)        echo "up-to-date documentation for libraries, fetched on demand inside a session." ;;
    '@pencil.dev/cli') echo "the Pencil design tool's command line, for turning design files into code." ;;
    # Each names the work it unblocks.
    '@playwright/cli') echo "the browser driver bionic's verification route uses; without it, browser checks are skipped rather than run." ;;
    chrome-devtools) echo "the deep-inspection browser server (Lighthouse, traces, profiling) the verification route escalates to." ;;
    playwright-chromium) echo "the headless Chromium build the diagram renderer drives; without it, diagrams cannot be rendered." ;;
    motion)          echo "an animation library pre-warmed into the pnpm store so design work does not stop to fetch it." ;;
    impeccable)      echo "the design skill pack every UI route uses; without it, design work runs on defaults." ;;
    excalidraw-renderer) echo "the synced uv project that renders excalidraw diagrams to PNG, kept at a stable machine-local path that survives a plugin update; without it, diagrams cannot be rendered." ;;
    humanizer)       echo "a skill that rewrites text so it stops reading as though a model wrote it." ;;
    document-skills) echo "skills for reading and writing Word, Excel, PowerPoint and PDF files." ;;
    example-skills)  echo "Anthropic's own example skills — art, canvas design, brand guidelines and more." ;;
    *)               echo "an optional extra; bionic ships no description for it." ;;
  esac
}

setup_tools_loop() {
  _setup_class_wanted basic || return 0
  say ""
  say "3. Tools"
  _setup_install_class basic
}

setup_extras_loop() {
  _setup_class_wanted extra || return 0
  say ""
  say "4. Workflow tools"
  [ "$SETUP_ALL" = "1" ] || say "   Each is offered once with a line of what it is; the answer is No unless you say yes."
  _setup_install_class extra
}

# Step 5: bionic's environment settings, written to settings.json, which the CLI reads however a session starts.
# One question for the whole set (env.sh `ENV_KEYS`), with what gets written stated first.
setup_environment() {
  _setup_wants environment || return 0
  say ""
  say "5. Environment"
  local settings key want have missing="" wrote=0
  settings="$(_dep_settings_file)"

  for key in $ENV_KEYS; do
    want="$(env_default "$key")" || continue
    have="$(env_get "$key" 2>/dev/null)" || have=""
    [ "$have" = "$want" ] && continue
    missing="${missing}${missing:+ }${key}"
  done

  # Each gate stays one tagged line, so a mutation can delete it without breaking the file's syntax.
  [ -n "$missing" ] || { item "$SETUP_OK" "environment" "already written to ${settings} — nothing to do"; return 0; }  # idempotence guard: settings env

  say "   ${settings} does not carry all of bionic's environment settings:"
  for key in $missing; do
    say "   ${key}=$(env_default "$key") — $(_setup_env_why "$key")"
  done
  consent "   Write bionic's environment settings to ${settings}?"; _setup_consent_rc=$?
  if [ "$_setup_consent_rc" -ne 0 ]; then _setup_say_declined "$_setup_consent_rc" "${settings} is unchanged."; action "write bionic's environment settings to ${settings} — $(_setup_answer_yes environment)"; return 0; fi  # consent gate: settings env

  for key in $missing; do
    if env_set "$key" "$(env_default "$key")"; then
      wrote=$((wrote + 1))
    else
      item "$SETUP_BAD" "environment" "could not write ${settings}"
      action "write bionic's environment settings to ${settings} (bionic could not write the file)"
      return 0
    fi
  done
  # A value written now reaches the next session, and the result line says so.
  item "$SETUP_OK" "environment" "set — takes effect in a new session"
  return 0
}

# What each name is for, in the user's words: env.sh owns the values, this file the prose a person reads.
_setup_env_why() {  # <key>
  case "${1:-}" in
    CLAUDE_CODE_ENABLE_TODO_TOOLS)        echo "the task list a plan's steps are tracked in" ;;
    BASH_MAX_TIMEOUT_MS)                  echo "how long a command may run before it is taken away from whoever started it" ;;
    CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS) echo "the channel a dispatched agent reports back through" ;;
    CLAUDE_CODE_DISABLE_AUTO_MEMORY)      echo "auto memory off: it loads unreviewed notes into every session" ;;
    *)                                    echo "a setting bionic needs" ;;
  esac
}

# Step 6: the claude() shell function, a line of shell only the user's rc can hold; written only on a yes. The roster
# and the write are env.sh's (`RC_ITEMS`, `rc_*`). A block the user changed is never asked about, only named.

setup_claude_proxy() {
  _setup_wants claude-proxy || return 0
  say ""
  say "6. Shell function"
  local rc item_name missing="" changed="" wrote=0

  # A shell bionic has no rc name for is reported, never guessed at.
  if ! rc="$(rc_file 2>/dev/null)"; then
    item "$SETUP_NIL" "claude() function" "${SHELL:-the shell} is not one bionic writes an rc for"
    return 0
  fi

  # The rc's state is markers.sh's, read before anything is asked: no file, or unpaired markers, refuse here.
  if ! markers_regular "$rc" >/dev/null; then _setup_say_not_a_file "claude() function" "$rc"; return 0; fi
  if ! markers_check "$rc" "$RC_START" "$RC_END" >/dev/null; then _setup_rc_say_malformed "$rc"; return 0; fi

  for item_name in $RC_ITEMS; do
    rc_default "$item_name" >/dev/null 2>&1 || continue
    case "$(rc_state "$item_name")" in
      written) continue ;;
      changed) _setup_rc_say_changed "$rc" "$item_name"; changed=1; continue ;;
    esac
    missing="${missing}${missing:+ }${item_name}"
  done

  # One line, as step 5's gates are. A changed block has said its own line.
  [ -n "$missing" ] || { [ -n "$changed" ] || item "$SETUP_OK" "claude() function" "already in ${rc} — nothing to do"; return 0; }  # idempotence guard: rc item

  say "   ${rc} does not carry bionic's claude() shell function:"
  for item_name in $missing; do
    while IFS= read -r _setup_rc_line; do say "   ${_setup_rc_line}"; done <<< "$(rc_default "$item_name")"
    _setup_rc_lead="   — "
    while IFS= read -r _setup_rc_line; do say "${_setup_rc_lead}${_setup_rc_line}"; _setup_rc_lead="     "; done <<< "$(_setup_rc_why "$item_name")"
  done
  consent "   Add it to ${rc}?"; _setup_consent_rc=$?
  if [ "$_setup_consent_rc" -ne 0 ]; then _setup_say_declined "$_setup_consent_rc" "${rc} is unchanged."; action "add bionic's claude() shell function to ${rc} — $(_setup_answer_yes claude-proxy)"; return 0; fi  # consent gate: rc item

  # The writer's exit code is its reason (lib/markers.sh); a refused rc is left as it was.
  for item_name in $missing; do
    rc_set "$item_name"; _setup_rc_set_rc=$?
    case "$_setup_rc_set_rc" in
      0) wrote=$((wrote + 1)); continue ;;
      2) _setup_rc_say_malformed "$rc" ;;
      3) item "$SETUP_NIL" "claude() function" "read-only — not written"
         action "make ${rc} writable to add bionic's claude() shell function — bionic does not write a read-only file" ;;
      4) _setup_say_not_a_file "claude() function" "$rc" ;;
      5) _setup_rc_say_changed "$rc" "$item_name" ;;
      *) item "$SETUP_BAD" "claude() function" "could not write ${rc} — it is as it was"
         action "add bionic's claude() shell function to ${rc} (bionic could not write the file)" ;;
    esac
    return 0
  done
  # An rc is read when a shell starts: the function is in the next terminal.
  item "$SETUP_OK" "claude() function" "added to ${rc} — takes effect in a new shell"
  return 0
}

# A block the user changed since bionic wrote it: named by its lines and left; bionic's own lines are printed.
_setup_rc_say_changed() {  # <rc> <item>
  local range words line a
  range="$(rc_block_range)"
  words="lines ${range% *} to ${range#* }"
  item "$SETUP_NIL" "claude() function" "bionic's block, left: ${words} of ${1}"
  say "     it changed since bionic wrote it, so bionic leaves it as it is; bionic's lines are:"
  while IFS= read -r line; do say "     ${line}"; done <<< "$(rc_default "$2")"
  a="$(bionic_line "   - " "edit ${words} of ${1}" " by hand — bionic's block, changed since bionic wrote it")"
  action "${a#   - }"
}

# Every rc item whose block the user changed, said as the step says it; rc 1 when there is none.
_setup_rc_changed_left() {
  local rc item_name said=1
  rc="$(rc_file 2>/dev/null)" || return 1
  for item_name in $RC_ITEMS; do
    [ "$(rc_state "$item_name" 2>/dev/null)" = "changed" ] || continue
    _setup_rc_say_changed "$rc" "$item_name"; said=0
  done
  return "$said"
}

# The rc's markers do not pair up: what markers_check found and the hand fix; label and markers are the caller's.
_setup_rc_say_malformed() {  # <rc> [<item label> <start> <end>]
  local label="${2:-claude() function}" start="${3:-$RC_START}" end="${4:-$RC_END}"
  item "$SETUP_BAD" "$label" "markers do not pair up — nothing written"
  say "     in ${1}:"
  markers_check "$1" "$start" "$end" | while IFS= read -r _setup_where_line; do say "     ${_setup_where_line}"; done
  action "fix bionic's markers in ${1} by hand"
}

# A target bionic cannot read as text (markers.sh `markers_regular`): the item fails with what the path is, and the
# others run. A shared hand fix is listed once.
_setup_say_not_a_file() {  # <item label> <path>
  local what fix
  what="$(markers_regular "$2")"
  item "$SETUP_BAD" "$1" "$(markers_regular_cell "$what") — nothing written"
  say "     ${2} is ${what:-not a regular file}; bionic reads and writes only a regular text file it can read."
  fix="${2} is yours to change by hand — bionic writes nothing inside it or beside it"
  case "$SETUP_ACTIONS" in *"$fix"*) ;; *) action "$fix" ;; esac
}

# What each rc item is for, in the user's words: env.sh owns the line, this file the prose.
_setup_rc_why() {  # <item>
  case "${1:-}" in
    # Printed with no truncator: each line keeps under the column budget by its length.
    claude-proxy) echo "keeps bypass selectable in the shift+tab cycle; the session still starts in your default mode"
                  echo "in a bionic checkout, the session runs that checkout's plugin instead of the installed one" ;;
    *)            echo "a shell line bionic needs" ;;
  esac
}


setup_legacy_alias() {
  _setup_wants legacy-alias || return 0
  say ""
  say "7. Legacy shell alias"
  local rc line present
  rc="$(_detect_shell_rc)"
  line="$(detect_zshrc_legacy_block)"; present="${line#*present=}"

  # The state is detect.sh's (`markers_check`): a fault is refused before anything is asked, and `markers_strip`'s
  # refusals leave the rc byte-identical.
  case "$present" in
    not-a-file) _setup_say_not_a_file "legacy alias block" "$rc"; return 0 ;;
    malformed)  _setup_rc_say_malformed "$rc" "legacy alias block" "$BIONIC_ALIAS_START" "$BIONIC_ALIAS_END"; return 0 ;;
  esac

  # A read-only rc is not asked about.
  if _setup_legacy_alias_read_only "$rc"; then
    _setup_legacy_alias_left "$rc"
    return 0
  fi

  # A block that, taken out, would change the user's own code is named, not asked about.
  if [ "$present" = "yes" ] && ! _setup_legacy_alias_block_alone "$rc"; then
    _setup_legacy_alias_left "$rc"
    return 0
  fi

  if [ "$present" = "yes" ]; then
    say "   ${rc} carries the retired bionic alias block — auto mode is the safer equivalent now."
    consent "   Remove the legacy alias block from ${rc}?"; _setup_consent_rc=$?
    if [ "$_setup_consent_rc" -ne 0 ]; then
      _setup_say_declined "$_setup_consent_rc" "the block stays."
      action "remove the legacy bionic alias block from ${rc} — $(_setup_answer_yes legacy-alias)"
      return 0
    fi
    # Decided again on the file as it is now: a block that no longer stands alone is not written.
    if markers_check "$rc" "$BIONIC_ALIAS_START" "$BIONIC_ALIAS_END" >/dev/null && ! _setup_legacy_alias_block_alone "$rc"; then
      _setup_strip_rc=5
    else
      markers_strip "$rc" "$BIONIC_ALIAS_START" "$BIONIC_ALIAS_END"; _setup_strip_rc=$?
    fi
    case "$_setup_strip_rc" in
      0) item "$SETUP_OK" "legacy alias block" "removed" ;;
      5) item "$SETUP_BAD" "legacy alias block" "changed while setup ran, so nothing was written: ${rc}"
         action "${rc} changed while setup ran; remove the retired alias block — $(_setup_answer_yes legacy-alias)" ;;
      2) _setup_rc_say_malformed "$rc" "legacy alias block" "$BIONIC_ALIAS_START" "$BIONIC_ALIAS_END" ;;
      3) item "$SETUP_NIL" "legacy alias block" "read-only — not changed"
         action "make ${rc} writable to remove the retired alias block — bionic does not write a read-only file" ;;
      4) _setup_say_not_a_file "legacy alias block" "$rc" ;;
      *) item "$SETUP_BAD" "legacy alias block" "could not write ${rc} — it is as it was"
         action "remove the legacy bionic alias block from ${rc} by hand (bionic could not write the file)" ;;
    esac
    # Bionic's bare lines beside the block stay, named.
    _setup_legacy_alias_left "$rc"
    return 0
  fi

  # A bare line is never taken out, only named by number; the step is not done while one is there.
  _setup_legacy_alias_left "$rc" && return 0
  item "$SETUP_NIL" "legacy alias block" "none in ${rc} — nothing to remove"
  return 0
}

# The alias block is there and the rc is read-only: rc 0. The page leaves the step off and the step asks nothing.
_setup_legacy_alias_read_only() {  # <rc>
  local line
  [ -f "$1" ] || return 1
  markers_writable "$1" && return 1
  line="$(detect_zshrc_legacy_block)"
  [ "${line#*present=}" = "yes" ]
}

# The retired alias block stands as commands of their own, as one unit (markers.sh `markers_block_alone`).
_setup_legacy_alias_block_alone() {  # <rc>
  case "$(markers_block_alone "$1" "$BIONIC_ALIAS_START" "$BIONIC_ALIAS_END")" in alone=yes*) return 0 ;; esac
  return 1
}

# What the step leaves in the rc, each named by line number: a read-only or left block, bionic's bare line, and a
# line that only mentions the alias. rc 1 when there is none.
_setup_legacy_alias_left() {  # <rc>
  local scan bound why theirs words said=1 alone
  if _setup_legacy_alias_read_only "$1"; then
    item "$SETUP_NIL" "legacy alias block" "read-only — not changed"
    action "make ${1} writable to remove the retired alias block — bionic does not write a read-only file"
    said=0
  elif [ "$(detect_zshrc_legacy_block)" = "env:zshrc-legacy present=yes" ] && ! _setup_legacy_alias_block_alone "$1"; then
    alone="$(markers_block_alone "$1" "$BIONIC_ALIAS_START" "$BIONIC_ALIAS_END")"
    why="${alone#* why=}"; why="${why%% *}"
    words="${alone#* first=}"; words="lines ${words%% *} to ${alone##* last=}"
    item "$SETUP_NIL" "legacy alias block" "bionic's block, left: ${words} of ${1}"
    action "edit ${words} of ${1} by hand if you want the retired alias gone — bionic's block, $(bionic_rc_left_reason "$why" "$1")"
    said=0
  fi
  scan="$(bionic_legacy_alias_lines "$1")"
  bound="${scan#* bound=}"; bound="${bound%% *}"
  why="${scan#* why=}"; why="${why%% *}"
  theirs="${scan#* theirs=}"
  if [ -n "$bound" ]; then
    words="$(bionic_line_numbers_words "$bound")"
    item "$SETUP_NIL" "legacy alias" "bionic's line, left: ${words} of ${1}"
    action "edit ${words} of ${1} by hand if you want the retired alias gone — bionic's line, $(bionic_rc_left_reason "$why" "$1")"
    said=0
  fi
  if [ -n "$theirs" ]; then
    words="$(bionic_line_numbers_words "$theirs")"
    item "$SETUP_NIL" "legacy alias" "not in a form bionic wrote: ${words} of ${1} — left as it is"
    action "edit ${words} of ${1} by hand if you want the retired alias gone — bionic takes out only what stands between its markers"
    said=0
  fi
  return "$said"
}

# Step 8: legacy-channel hook entries, counted here and rewritten by hooks.sh; other hooks are untouched.

setup_legacy_channel_hooks() {
  _setup_wants legacy-hooks || return 0
  say ""
  say "8. Legacy-channel managed-hook entries"
  local line count settings registered
  line="$(detect_legacy_channel_hooks)"; count="${line#*count=}"
  settings="$(_dep_settings_file)"
  line="$(detect_plugin_registered)";    registered="${line#*registered=}"

  case "$count" in
    0)
      item "$SETUP_NIL" "legacy-channel hooks" "no legacy-channel managed-hook entries — nothing to remove"
      return 0 ;;
    unknown)
      item "$SETUP_NIL" "legacy-channel hooks" "count unknown — jq is unavailable, so ${settings} was not parsed"
      action "install jq, then re-run /bionic:setup — legacy-channel managed-hook entries could not be counted"
      return 0 ;;
  esac

  # The pre-plugin hooks directory is named without an installed-path literal.
  say "   ${count} hook entr(ies) in ${settings} still point into the pre-plugin hooks directory."
  # Removing them is safe only when the plugin channel carries the same hooks; `unknown` takes the cautious line.
  if [ "$registered" = "yes" ]; then
    say "   The plugin registers its own copy of each, so the same hooks keep firing once these are gone."
  else
    say "   The plugin is NOT registered here, so removing these leaves those hooks not firing at all."
  fi
  consent "   Remove the legacy-channel entries from ${settings}?"; _setup_consent_rc=$?
  if [ "$_setup_consent_rc" -ne 0 ]; then
    _setup_say_declined "$_setup_consent_rc" "${settings} is unchanged."
    action "remove ${count} legacy-channel managed-hook entr(ies) from ${settings} — $(_setup_answer_yes legacy-hooks)"
    return 0
  fi

  if hooks_strip_legacy_channel "$settings"; then
    item "$SETUP_OK" "legacy-channel hooks" "removed"
  else
    item "$SETUP_BAD" "legacy-channel hooks" "could not rewrite ${settings}"
    action "remove ${count} legacy-channel managed-hook entr(ies) from ${settings} by hand"
  fi
  return 0
}

# Step 9: the pre-plugin skill copy, a second canonical-sdlc arming the walls twice. Only the named path is removed.

setup_legacy_skill_copy() {
  _setup_wants legacy-skill-copy || return 0
  say ""
  say "9. Legacy installed skill copy"
  local line present dir
  line="$(detect_legacy_skill_copy)"
  present="${line#*present=}"; present="${present%% *}"
  dir="${line##*path=}"

  if [ "$present" != "yes" ]; then
    item "$SETUP_NIL" "legacy skill copy" "no pre-plugin skill copy — nothing to remove"
    return 0
  fi

  say "   ${dir} is a pre-plugin copy of a skill this payload ships — a session that loads it"
  say "   arms the same walls twice, once from the plugin and once from the retired copy."
  # The gate is one line, so a mutation can delete it whole.
  consent "   Remove ${dir} and everything under it?"; _setup_consent_rc=$?
  if [ "$_setup_consent_rc" -ne 0 ]; then _setup_say_declined "$_setup_consent_rc" "${dir} is unchanged."; action "remove the pre-plugin skill copy at ${dir} — $(_setup_answer_yes legacy-skill-copy)"; return 0; fi  # consent gate: legacy skill copy

  # The only recursive delete, on a path the environment controls: both conditions are read again.
  if [ -n "$dir" ] && [ -d "$dir" ] && [ -f "${dir}/SKILL.md" ]; then
    rm -rf "$dir" 2>/dev/null
  fi
  if [ ! -e "$dir" ]; then
    item "$SETUP_OK" "legacy skill copy" "removed ${dir}"
  else
    item "$SETUP_BAD" "legacy skill copy" "could not remove ${dir}"
    action "remove the pre-plugin skill copy at ${dir} by hand"
  fi
  return 0
}

# Step 10: the pre-plugin hook files doctor counts. Only the `names=` matched against this payload's hooks/ go; any
# other `.sh` is the owner's own.

setup_legacy_hook_files() {
  _setup_wants legacy-hook-files || return 0
  say ""
  say "10. Legacy installed hook files"
  local line count dir names left removed=0
  line="$(detect_legacy_hook_files)"
  count="${line#*count=}"; count="${count%% *}"
  dir="${line#*path=}";    dir="${dir%% *}"
  names="${line##*names=}"

  case "$count" in
    0)
      item "$SETUP_NIL" "legacy hook files" "no pre-plugin hook files — nothing to remove"
      return 0 ;;
    unknown)
      item "$SETUP_NIL" "legacy hook files" "count unknown — ${line##*cause=}"
      return 0 ;;
  esac

  say "   ${count} file(s) in ${dir} are pre-plugin copies of hooks this payload ships."
  say "   They fire nothing while the plugin channel is live, and they are an older build of"
  say "   every wall bionic ships, under a path the retired installer told people to invoke."
  consent "   Remove those ${count} file(s) from ${dir}?"; _setup_consent_rc=$?
  if [ "$_setup_consent_rc" -ne 0 ]; then
    _setup_say_declined "$_setup_consent_rc" "${dir} is unchanged."
    action "remove ${count} pre-plugin hook file(s) from ${dir} — $(_setup_answer_yes legacy-hook-files)"
    return 0
  fi

  # One name at a time, only from the list: deps.sh `_dep_rm_named_files` splits it under `set -f`.
  removed="$(_dep_rm_named_files "$dir" "$names")"

  # The verdict is measured again: a file that would not delete is a ✗ with a by-hand action.
  line="$(detect_legacy_hook_files)"; left="${line#*count=}"; left="${left%% *}"
  if [ "$left" = "0" ]; then
    item "$SETUP_OK" "legacy hook files" "removed ${removed} file(s) from ${dir}"
  else
    item "$SETUP_BAD" "legacy hook files" "${left} of ${count} are still in ${dir}"
    action "remove the remaining pre-plugin hook file(s) from ${dir} by hand"
  fi
  return 0
}

# Step 11: installed agent role files that differ from the payload's (`detect_installed_agent_copies`): a drifted
# copy is what a dispatched agent runs. Payload-side names only.

setup_legacy_agent_copies() {
  _setup_wants legacy-agent-copies || return 0
  say ""
  say "11. Legacy installed agent copies"
  local line state total drift names dir left removed=0
  line="$(detect_installed_agent_copies)"
  state="${line#*state=}"; state="${state%% *}"
  total="${line#*total=}"; total="${total%% *}"
  drift="${line#*drift=}"; drift="${drift%% *}"
  names="${line#*names=}"; names="${names%% *}"
  dir="$(_setup_agent_copies_dir)"

  case "$state" in
    unknown)
      item "$SETUP_NIL" "legacy agent copies" "state unknown — ${line##*cause=}"
      return 0 ;;
    absent)
      item "$SETUP_NIL" "legacy agent copies" "no installed agent copies — nothing to remove"
      return 0 ;;
  esac
  if [ "$drift" = "0" ]; then
    item "$SETUP_NIL" "legacy agent copies" "${total} installed copy(ies), all matching this payload"
    return 0
  fi

  say "   ${drift} of the ${total} role file(s) in ${dir} no longer match the ones this payload"
  say "   ships. A dispatched agent reads the installed copy, so the stale one is what runs."
  consent "   Remove those ${drift} file(s) from ${dir}?"; _setup_consent_rc=$?
  if [ "$_setup_consent_rc" -ne 0 ]; then
    _setup_say_declined "$_setup_consent_rc" "${dir} is unchanged."
    action "remove ${drift} drifted agent role file(s) from ${dir} — $(_setup_answer_yes legacy-agent-copies)"
    return 0
  fi

  # The same helper as step 10.
  removed="$(_dep_rm_named_files "$dir" "$names")"

  line="$(detect_installed_agent_copies)"; left="${line#*drift=}"; left="${left%% *}"
  if [ "$left" = "0" ]; then
    item "$SETUP_OK" "legacy agent copies" "removed ${removed} file(s) from ${dir}"
  else
    item "$SETUP_BAD" "legacy agent copies" "${left} of ${drift} are still in ${dir}"
    action "remove the remaining drifted agent role file(s) from ${dir} by hand"
  fi
  return 0
}

# Step 12: two independent decisions, the leftover block and the mode.

setup_permission_mode() {
  _setup_wants legacy-permission-block || _setup_wants permission-mode || return 0
  say ""
  say "12. Permission mode"
  _setup_wants legacy-permission-block && _setup_legacy_permission_block
  _setup_wants permission-mode && _setup_default_mode
  return 0
}

# The retired allow-list bionic once rendered, offered for removal; nothing writes it now. Silent where absent.
_setup_legacy_permission_block() {
  local settings
  settings="$(_dep_settings_file)"
  bionic_has_permission_block "$settings" || return 0

  say "   ${settings} carries bionic's retired permission block — an allow-list bionic no"
  say "   longer ships. Removing it leaves every rule outside the block untouched."
  consent "   Remove the retired permission block from ${settings}?"; _setup_consent_rc=$?
  if [ "$_setup_consent_rc" -ne 0 ]; then _setup_say_declined "$_setup_consent_rc" "${settings} is unchanged."; action "remove the retired permission block from ${settings} — $(_setup_answer_yes legacy-permission-block)"; return 0; fi  # consent gate: legacy permission block

  if bionic_strip_permission_block "$settings"; then
    item "$SETUP_OK" "retired permission block" "removed"
  else
    item "$SETUP_BAD" "retired permission block" "could not be removed"
    action "remove the retired permission block from ${settings} by hand (jq is required to edit it safely)"
  fi
  return 0
}

# The default permission mode: never assumed, and not asked when already set; without jq nothing is written.
_setup_default_mode() {
  local settings mode want
  settings="$(_dep_settings_file)"
  want="$BIONIC_DEFAULT_PERMISSION_MODE"

  if ! command -v jq >/dev/null 2>&1; then
    item "$SETUP_NIL" "permission mode" "unknown — jq is unavailable, so ${settings} was not parsed"
    action "install jq, then re-run /bionic:setup — the default permission mode could not be read"
    return 0
  fi

  if [ -f "$settings" ]; then
    mode="$(jq -r '.permissions.defaultMode // ""' "$settings" 2>/dev/null)" || mode=""
  else
    mode=""
  fi

  # The value is deps.sh's, the one remove.sh resets; `--arg` keeps a quote out of the jq program.
  if [ "$mode" = "$want" ]; then item "$SETUP_OK" "permission mode" "already ${want} — nothing to do"; return 0; fi  # idempotence guard: default mode

  consent "   Set Claude Code's default permission mode to ${want}? Recommended — you approve once, not on every command."; _setup_consent_rc=$?
  # The Remote Control note follows the question whichever way it was answered.
  say "   ${BIONIC_PERMISSION_MODE_RC_NOTE}"
  if [ "$_setup_consent_rc" -ne 0 ]; then _setup_say_declined "$_setup_consent_rc" "the default permission mode is unchanged."; action "set Claude Code's default permission mode to ${want} in ${settings} — $(_setup_answer_yes permission-mode)"; return 0; fi  # consent gate: default mode

  # Created only after consent: a declined run leaves no settings file where there was none.
  [ -f "$settings" ] || echo '{}' > "$settings"
  if _dep_settings_write_jq "$settings" '.permissions.defaultMode = $m' --arg m "$want"; then
    item "$SETUP_OK" "permission mode" "set to ${want}"
  else
    item "$SETUP_BAD" "permission mode" "could not be set"
    action "set Claude Code's default permission mode to ${want} in ${settings} by hand"
  fi
  return 0
}

# Step 13: the working principles in `<claude home>/CLAUDE.md`, between bionic's markers (env.sh `principles_*`).
# An absent block is shown whole and asked about, even under `--all`; a span that differs from the shipped text is
# bionic's and replaced without asking. Malformed markers and a read-only file are refused.

setup_working_principles() {
  _setup_wants working-principles || return 0
  say ""
  say "13. Working principles"
  local file state rc
  file="$(principles_file)"
  state="$(principles_state)"

  [ "$state" != "present" ] || { item "$SETUP_OK" "working principles" "already in ${file} — nothing to do"; return 0; }  # idempotence guard: principles item

  if [ "$state" = "not-a-file" ]; then
    _setup_say_not_a_file "working principles" "$file"
    return 0
  fi
  if [ "$state" = "malformed" ]; then
    item "$SETUP_BAD" "working principles" "markers do not pair up — nothing written"
    say "     in ${file}:"
    principles_where | while IFS= read -r _setup_where_line; do say "     ${_setup_where_line}"; done
    action "fix bionic's working-principles markers in ${file} by hand — bionic writes nothing to a block it cannot find the edges of"
    return 0
  fi
  if ! markers_writable "$file"; then
    item "$SETUP_NIL" "working principles" "read-only — not written"
    say "     ${file} is read-only, and bionic leaves a file you made read-only alone."
    action "make ${file} writable to add bionic's working principles — bionic does not write a read-only file"
    return 0
  fi

  # An edited span falls straight through to the write: it is bionic's, and nothing is asked.
  if [ "$state" != "edited" ]; then
    say "   bionic's working principles are not in ${file}."
    say "   This is the text bionic would add, between its markers:"
    say ""
    # Folded to the page's width: the text's paragraphs are one line each.
    principles_text | fold -s -w 94 | while IFS= read -r _setup_text_line || [ -n "$_setup_text_line" ]; do
      say "     ${_setup_text_line}"
    done
    say ""
    say "   — seven short rules for how a session works. One of them, \"Decide what is yours\", lets"
    say "     an agent make a call it can revert without asking you first."
    [ -e "$file" ] || say "   ${file} does not exist yet: bionic would create it."
    SETUP_ALL=0 RM_ALL=0 consent "   Add them to ${file}, between bionic's markers?"; _setup_consent_rc=$?
    if [ "$_setup_consent_rc" -ne 0 ]; then _setup_say_declined "$_setup_consent_rc" "${file} is unchanged."; action "add bionic's working principles to ${file} — $(_setup_answer_yes working-principles)"; return 0; fi  # consent gate: principles item
  fi

  principles_set; rc=$?
  case "$rc" in
    0) if [ "$state" = "edited" ]; then
         item "$SETUP_OK" "working principles" "updated in ${file} — bionic's span now carries the current text; new sessions read it"
         SETUP_UPDATED="${SETUP_UPDATED}working-principles span in ${file}"$'\n'
       else
         item "$SETUP_OK" "working principles" "written to ${file} — new sessions read them"
       fi ;;
    2) item "$SETUP_BAD" "working principles" "markers do not pair up — nothing written"
       action "fix bionic's working-principles markers in ${file} by hand" ;;
    3) item "$SETUP_NIL" "working principles" "read-only — not written"
       action "make ${file} writable to add bionic's working principles — bionic does not write a read-only file" ;;
    4) _setup_say_not_a_file "working principles" "$file" ;;
    *) item "$SETUP_BAD" "working principles" "could not write ${file} — it is as it was"
       action "add bionic's working principles to ${file} (bionic could not write the file)" ;;
  esac
  return 0
}

# Step 14: the notification channel, `<claude home>/bionic/notify`: where the topic is read (never copied) and a
# title prefix. One question for the file and one test send; with no topic a whole pass is silent. A failed test
# send is not a failed step.
setup_notify() {
  _setup_wants notify || return 0
  local file src var from state
  file="$(notify_file 2>/dev/null)" || return 0
  from="$BIONIC_NOTIFY_TOPIC_FROM"; src="${from%%:*}"; var="${from#*:}"
  state="$(bionic_check_notify_state)"
  if [ "$state" = "absent" ] && [ -z "$SETUP_ONLY" ]; then return 0; fi
  say ""
  say "14. Notifications"
  if [ "$state" = "declared" ]; then
    item "$SETUP_OK" "notifications" "already declared in ${file} — nothing to do"  # idempotence guard: notify item
    return 0
  fi
  if [ "$state" = "absent" ]; then
    item "$SETUP_NIL" "notifications" "no ${var} in ${file%/bionic/notify}/${src} — nothing to declare yet"
    action "to be told when the run needs you, set ${var}=<your ntfy topic> in ${file%/bionic/notify}/${src}, then run ${SETUP_SELF_CMD} --only notify"
    return 0
  fi

  say "   bionic can tell you when a run is waiting on you (an approval, a gate act, a delivery)."
  say "   It would write ${file}:"
  say "     topic-from=${from}"
  say "     title-prefix=bionic"
  say "   The topic stays in ${src}; it is read when a notification is sent, and never copied."
  consent "   Declare the channel, and send one test notification now?"; _setup_consent_rc=$?
  if [ "$_setup_consent_rc" -ne 0 ]; then _setup_say_declined "$_setup_consent_rc" "${file} is not written and nothing is sent."; action "declare the notification channel in ${file} and send one test notification — $(_setup_answer_yes notify)"; return 0; fi  # consent gate: notify item

  SETUP_TMP=""
  if ! { mkdir -p "${file%/*}" && _setup_stage_tmp "${file}.setup" \
         && printf 'topic-from=%s\ntitle-prefix=bionic\n' "$from" >| "$SETUP_TMP" \
         && _setup_publish_tmp "$SETUP_TMP" "$file"; } 2>/dev/null; then
    [ -z "$SETUP_TMP" ] || rm -f "$SETUP_TMP" 2>/dev/null
    item "$SETUP_BAD" "notifications" "could not write ${file} — it is as it was"
    action "declare the notification channel in ${file} (bionic could not write the file)"
    return 0
  fi
  notify_send "setup test" "bionic setup: this is the one test notification. If you can read it, the run can reach you here."
  case "${NOTIFY_RC:-1}" in
    0) item "$SETUP_OK" "notifications" "declared in ${file} — one test notification sent" ;;
    *) item "$SETUP_NIL" "notifications" "declared in ${file} — the test notification did not go"
       action "check that ${var} in ${file%/bionic/notify}/${src} is your ntfy topic and the network is up — the channel is declared, the test notification did not go" ;;
  esac
  return 0
}


setup_summary() {
  say ""
  say "Summary"
  # The restart note comes first, only when this run needs one; it is not an action line.
  [ "${SETUP_PLUGIN_CHANGED:-}" = "yes" ] && \
    say "   newly installed plugins take effect after /reload-plugins or a new session."
  # What this run updated without asking, one line each.
  if [ -n "$SETUP_UPDATED" ]; then
    local u
    while IFS= read -r u; do
      [ -n "$u" ] && say "   updated — ${u}"
    done <<< "$SETUP_UPDATED"
  fi
  if [ -z "$SETUP_ACTIONS" ]; then
    # A narrowed run may not claim the whole machine.
    if [ -n "$SETUP_ONLY" ]; then
      say "   nothing left to do for ${SETUP_ONLY}."
    else
      say "   nothing left to do — this machine is set up."
    fi
    return 0
  fi
  local a
  while IFS= read -r a; do
    [ -n "$a" ] && say "   - ${a}"
  done <<< "$SETUP_ACTIONS"
  return 0
}

# The name is checked against the roster: an unknown one stops the run before anything is printed.
if [ "$SETUP_LIST" = "1" ]; then
  _setup_item_ids
  exit 0
fi

if [ -n "$SETUP_ONLY" ]; then
  setup_known=""
  while IFS= read -r setup_id <&3; do
    [ "$setup_id" = "$SETUP_ONLY" ] && { setup_known=1; break; }
  done 3< <(_setup_item_ids)
  if [ -z "$setup_known" ]; then
    say "setup: there is nothing called ${SETUP_ONLY} to set up on this machine."
    say "       run ${SETUP_SELF_CMD} --list to see the names."
    exit 2
  fi
fi

# The header says which mode this is: one question over the whole list, or one per item.
if [ "$setup_all" = "1" ]; then
  say "bionic setup"
else
  say "bionic setup — every change below is asked for first, one item at a time;"
  say "the one exception is bionic's own working-principles span, which setup updates without asking."
fi

# Under `--all` the page is printed and answered here; a no, or nobody, leaves the machine as it was.
if [ "$setup_all" = "1" ]; then
  say ""
  # The page is built with stdin closed: a probe that read it would eat the one `y` this run asks for.
  if ! _setup_print_plan < /dev/null; then
    # No step runs, so what the shell-function and alias steps would name is named here.
    _setup_left=1
    _setup_rc_changed_left && _setup_left=0
    _setup_legacy_alias_left "$(_detect_shell_rc)" && _setup_left=0
    if [ "$_setup_left" = "0" ]; then setup_summary; exit 0; fi
    say "   nothing left to do — this machine is set up."
    exit 0
  fi
  # A read-only rc keeps the retired alias off the page; the page says why.
  if _setup_legacy_alias_read_only "$(_detect_shell_rc)"; then
    say "   $(_detect_shell_rc) is read-only, so bionic leaves the retired alias in it — make it writable to remove it"
  fi
  consent "Do all of the above?"; setup_all_rc=$?
  case "$setup_all_rc" in
    0) SETUP_ALL=1 ;;
    2) exit 0 ;;   # nobody could answer: the question stands on screen for the relaying command to put
    *) say "   nothing changed."; exit 0 ;;
  esac
fi

setup_plugin_install
setup_load_state
setup_duplicates
setup_dep_enable_verify
setup_tools_loop
setup_extras_loop
setup_environment
setup_claude_proxy
setup_legacy_alias
setup_legacy_channel_hooks
setup_legacy_skill_copy
setup_legacy_hook_files
setup_legacy_agent_copies
setup_permission_mode
setup_working_principles
setup_notify
setup_summary

exit 0

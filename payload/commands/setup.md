---
allowed-tools: Bash(bash ${CLAUDE_PLUGIN_ROOT}/scripts/setup.sh:*)
description: Set this machine up for bionic — idempotent, consented, one item at a time.
disable-model-invocation: true
---
<!-- GENERATED FILE — DO NOT EDIT.
     Rendered from agents-src/templates/commands/setup.md.tmpl and the shared blocks in
     agents-src/blocks/. Edit those, then re-render; the render check goes red whenever
     this file and its sources disagree. -->

<!-- VOICE-CONTRACT-BEGIN -->
Presentation contract — what the principal sees from this tool:
- Leave Claude Code's questions to its own prompt; pass the principal's answer as given.
  Never answer for the principal, never editorialize.
- Show the tool's answer exactly as it came back, inside a single fenced code
  block, unchanged — never retype, trim, reorder or summarize it, and never let it
  render as plain markdown prose: the tool pads and indents its own columns, and
  only a fenced block keeps that whitespace intact. Add NO closing line of your own:
  its last line is the conclusion, and restating it is the repetition the
  principal reads as noise. Say nothing about shells, stdin, pipes, re-runs, events, tool
  calls, or what you did.
- On a real error show the error verbatim and the fix, inside a fenced code block.
  Never paraphrase an error away or bury it under a summary.
- At most one caveat line, only if it changes what the principal should do next
  (e.g. "Takes effect after /reload-plugins or a new session.").
- Product words only. Never print internal names: lanes, letter-number codes,
  event or function names, step identifiers.
<!-- VOICE-CONTRACT-END -->

Run this once, with no flags:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/setup.sh
```

It asks about one item at a time and treats every question it cannot put to a person as a
no, so a first run changes nothing and reports what it would have asked. Show the user each
question it printed, word for word, one at a time, and wait for their answer. Never answer
one for them and never guess which one they meant.

When the user says yes to a question, do that one item and nothing else. Every question
names its own item, and each declined line repeats the name beside the command that runs it:

```bash
printf 'y\n' | bash ${CLAUDE_PLUGIN_ROOT}/scripts/setup.sh --only <item>
```

The notify item's test notification carries a word only the user sees. Pipe what they type
in place of `y`; never look for it yourself.

`bash ${CLAUDE_PLUGIN_ROOT}/scripts/setup.sh --list` prints the item names on their own.

When the user asks for the whole setup rather than one item, one run can carry it:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/setup.sh --all
```

It prints everything it would do and ends with its one question over that list. Do not
repeat that question; wait for the user's answer. On a yes:

```bash
printf 'y\n' | bash ${CLAUDE_PLUGIN_ROOT}/scripts/setup.sh --all
```

A no is finished: never work around it, never re-ask it, and never run an item the user did
not accept.

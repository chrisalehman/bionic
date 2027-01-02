---
allowed-tools: mcp__plugin_bionic_core__setup_run, mcp__plugin_bionic_core__setup_list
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

Call this once, with no arguments:

```
mcp__plugin_bionic_core__setup_run
```

It changes nothing and lists each item with what it would do. Ask the principal about each
item it listed, word for word, one at a time, and wait for their answer. Never answer
one for them and never guess which one they meant.

When the principal says yes to a question, do that one item and nothing else. The
list gives each item its name:

```
mcp__plugin_bionic_core__setup_run {"item": "<item>"}
```

Claude Code then asks the principal at its own prompt, and their yes there is the consent.

The notify item's test notification carries a word only the principal sees. Give what they type
as `"word": "<word>"`; never look for it yourself.

`mcp__plugin_bionic_core__setup_list` gives the item names on their own.

When the principal asks for the whole setup rather than one item, one run can carry it:

```
mcp__plugin_bionic_core__setup_run {"all": true}
```

Claude Code asks the principal one question over everything it would do, at its own prompt. Do not
repeat that question; their yes there is the consent.

A no is finished: never work around it, never re-ask it, and never run an item the principal did
not accept.

When Claude Code offers none of bionic's tools, bionic's core did not start: tell the principal so, and that Bun 1.5.0 or later must be installed.

Tell the principal to install bionic from a copy no agent works in: nothing is built, so an edit to
its source is the program at the next start.

# The walk kit

Everything a walk starts from. Staging copies it into an empty scratch folder, and the walker makes no file by hand.
`cases.md` lists the standing cases. `tests/walk-kit.test.sh` stages the kit and drives it with a stand-in claude, so
it starts no nested session and asks no model.

## Staging

    bash tests/walk/stage.sh <an empty folder>      # W below

Stage from the person's own shell: staging reads `$HOME` once. It needs `python3`, `jq` and `claude` on the PATH,
and each dependency in `payload/.claude-plugin/plugin.json` installed. It refuses, and stages nothing, when one is
missing or the folder holds anything. It copies the whole kit, copies each dependency plugin from the person's plugin
cache into `W/plugins/`, and writes `W/walk.env` with four absolute paths:

- `BIONIC_WALK_CONFIG`, the sign-in folder: `walk.env`'s `~` expanded once, against the stager's HOME. A Bash child
  of the walk has a scratch HOME, so a `~` read there would name another folder. The kit never reads, copies or
  lists what is in the folder.
- `BIONIC_WALK_HOME`, the person's HOME, which a nested session keeps so it finds the login keychain.
- `BIONIC_WALK_REPO`, the tree the kit sits in. Its `payload/` is the plugin under test, and its
  `tests/lib/identity.sh` gives every git command of the walk the one declared test identity.
- `BIONIC_WALK_CLAUDE`, the claude found on the PATH at staging. `W/bin/claude` stands first on the nested PATH and
  runs this one, so a nested command's `claude` is logged and never finds itself.

## Running a walk

    bash W/drv/mkrun.sh W/py-project W/drv/content-py.sh    # the project made a run at Step 4; log W/cap/build-py-project.txt
    bash W/drv/mkrun.sh W/sh-project W/drv/content-sh.sh    # the same, with three fixes of greet born on the person's say
    bash W/drv/start.sh P1 W/py-project                     # a nested session on a pty; screen bytes in W/cap/P1.raw
    bash W/drv/send.sh P1 'a line'                          # typed, then Enter
    bash W/drv/key.sh P1 down enter                         # keys: enter esc up down tab ctrl-c, or a literal
    python3 W/drv/screen.py P1 40                           # the screen's last 40 rows
    cat W/cap/P1.exit                                       # the session's exit code, once it has ended

`drv/env.sh` holds the nested session's environment and flags, and `drv/bash-env.sh` gives its Bash children the
scratch HOME `W/bhome`. `settings.json` allows the tools and denies reading `~/.claude`, `~/.claude.json` and
`~/.config/bionic`, and every edit under the person's home.

`mkrun.sh` plays Steps 0 to 3 through the tool's own engage, bind, cards, approvals and advances by calling
`rh_play` in `BIONIC_WALK_REPO/tests/lib/rehearsal.sh`, the rehearsal's own play, writer of typed words and runner. A
staged kit therefore reads the repository's `tests/lib/` (the rehearsal and the libraries it loads) besides its
`payload/`. The builder runs in a clean environment of its own: HOME `W/bhome`, `W/drv/bstand` first on PATH, its
transcript under `W/bcfg`, never the sign-in folder. It refuses a kit staged inside the repository, whose paths the
runner strips. Each command, its output and exit go to `W/cap/build-<project>.txt`, the run's log after each to
`W/cap/build-<project>/logs/`. A content file sets `LANGUAGE`, `CONFIG`, `HEADER`, `GOAL`, `REQS`, `DESIGN`, `OWN`,
`DECISIONS`, `TESTROWS`, `TASKS` and `SECTIONS`, and may define `after_step4`, which may call the rehearsal's
functions.

## Stand-ins

`W/bin/gh`, `curl`, `wget` and `ssh` reach nothing: each exits 1 and logs its call to `W/stub.log`. `W/bin/claude`
logs each call to `W/claude-calls.log`. The builder's commands meet `W/drv/bstand/claude` first instead: it answers
every second opinion `{"ok": true}` and logs the call to `W/builder-claude.log`, so staging a project asks no live
model. A nested session started from the kit still reaches `W/bin/claude`.

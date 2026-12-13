#!/bin/bash
# tests/run.sh [--only <suite>.test.sh]: every suite beside it, or the one named; non-zero when one fails.
cd "$(dirname "$0")" || exit 1
if [ "${1:-}" = --only ]; then set -- "${2:?--only takes a suite}"; else set -- ./*.test.sh; fi
rc=0
for s in "$@"; do bash "$s" || rc=1; done
exit $rc

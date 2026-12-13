#!/bin/bash
. "$(dirname "$0")/env.sh" || exit 1
n="$1"; p="$2"; shift 2
python3 "$W/drv/drive.py" "$n" "$p" env -i "${NESTED_ENV[@]}" "$BIONIC_WALK_CLAUDE" "${NESTED_FLAGS[@]}" --debug-file "$W/cap/debug-$n.log" "$@"
sleep 1; echo "started $n pid=$(cat "$W/cap/$n.pid" 2>/dev/null)"

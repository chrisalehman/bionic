#!/bin/bash
W="$(cd "$(dirname "$0")/.." && pwd)"; printf '%s' "$2" > "$W/in/$1/$(python3 -c 'import time; print(time.time_ns())').txt"

#!/bin/bash
W="$(cd "$(dirname "$0")/.." && pwd)"
for k in "${@:2}"; do
  case "$k" in enter) b=$'\r' ;; esc) b=$'\e' ;; up) b=$'\e[A' ;; down) b=$'\e[B' ;; tab) b=$'\t' ;; ctrl-c) b=$'\003' ;; *) b="$k" ;; esac
  printf '%s' "$b" > "$W/in/$1/$(python3 -c 'import time; print(time.time_ns())').key"; sleep 0.5
done

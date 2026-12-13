#!/bin/bash
. "$(dirname "$0")/../greet.sh"
[ "$(greet Ann)" = "hello, Ann" ] && [ "$(greet)" = "hello, world" ] && echo "greet: ok" || { echo "greet: FAIL"; exit 1; }

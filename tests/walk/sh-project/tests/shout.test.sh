#!/bin/bash
. "$(dirname "$0")/../greet.sh"
[ "$(shout Ann)" = "HELLO, ANN" ] && echo "shout: ok" || { echo "shout: FAIL"; exit 1; }

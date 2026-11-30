#!/bin/bash
# reader.sh <plan> <question> [args]: runs lib/reader.sh `reader_main`, whose header gives the answer forms.

set -uo pipefail

case "${BASH_SOURCE[0]}" in */*) _reader_dir="${BASH_SOURCE[0]%/*}" ;; *) _reader_dir="." ;; esac
# shellcheck source=/dev/null
. "$(cd "$_reader_dir" && pwd -P)/lib/reader.sh" || exit 2
reader_main "$@"

#!/bin/bash
# payload/scripts/lib/debt.sh — the one grammar of a carried debt line, each field one token with no blank, `|` or `"`:
#   debt: <concept> <kind> "<path>:<line>[, <path>:<line>…]" touches=<N> raised-by=<record> from=<wave>

# The debt table's kinds, in payload/context/severity.md's order, then `hole`, which only a record declares.
DEBT_TABLE_KINDS="duplicate unpinned-pair one-case-abstraction workaround"
DEBT_KINDS="$DEBT_TABLE_KINDS hole"
DEBT_LINE_ERE='^debt:[[:blank:]]+[^[:blank:]|"]+[[:blank:]]+('"${DEBT_KINDS// /|}"')[[:blank:]]+"[^[:blank:],|"]+:[0-9]+(, [^[:blank:],|"]+:[0-9]+)*"[[:blank:]]+touches=[0-9]+[[:blank:]]+raised-by=[^[:blank:]|"]+[[:blank:]]+from=[^[:blank:]|"]+[[:blank:]]*$'

# debt_line_ok <line> -> 0 when the line is in the grammar; awk reads the same ERE as ENVIRON["DEBT_LINE_ERE"].
debt_line_ok() {
  [[ ${1-} =~ $DEBT_LINE_ERE ]]
}

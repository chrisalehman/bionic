# A small project tested by shell suites: two words, one suite each.
greet() { printf 'hello, %s\n' "${1:-world}"; }
shout() { greet "$@" | tr '[:lower:]' '[:upper:]'; }

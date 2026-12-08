# The test identity, in git's environment scope: no config file holds it.
BIONIC_TEST_NAME=bionic-test
BIONIC_TEST_EMAIL=test@bionic.invalid
_id_n="${GIT_CONFIG_COUNT:-0}"
export GIT_AUTHOR_NAME="$BIONIC_TEST_NAME" GIT_AUTHOR_EMAIL="$BIONIC_TEST_EMAIL" GIT_COMMITTER_NAME="$BIONIC_TEST_NAME" \
  GIT_COMMITTER_EMAIL="$BIONIC_TEST_EMAIL" "GIT_CONFIG_KEY_$_id_n=user.name" "GIT_CONFIG_VALUE_$_id_n=$BIONIC_TEST_NAME" \
  "GIT_CONFIG_KEY_$((_id_n + 1))=user.email" "GIT_CONFIG_VALUE_$((_id_n + 1))=$BIONIC_TEST_EMAIL" GIT_CONFIG_COUNT="$((_id_n + 2))"
# identity_refused <range> -> a line per commit by it or at a reserved domain; 1 if any
identity_refused() {
  local l
  l="$(git log --format='%H%x09%an%x09%ae%x09%cn%x09%ce' "$1" --)" || { echo "identity: $1 unreadable"; return 2; }
  printf '%s\n' "$l" | LC_ALL=C awk -F'\t' -v N="$BIONIC_TEST_NAME" -v E="$BIONIC_TEST_EMAIL" '
    function bad(n, e) { e = tolower(e); return n == N || e == E || e ~ /@(.*\.)?(invalid|test|example(\.(com|org|net))?)$/ }
    bad($2, $3) || bad($4, $5) { print "identity: refused — commit " substr($1, 1, 12) " is by " $2 " <" $3 ">, committed by " $4 " <" $5 ">"; r = 1 }
    END { exit r }'
}
# git_reads_no_machine -> a test's git reads no config, prompt or repository of the machine's
git_reads_no_machine() {
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0; unset GIT_DIR GIT_WORK_TREE
}
# A silent claude first on PATH, so no suite reaches a model; a section that wants an answer puts its own first.
case "${BASH_SOURCE[0]}" in /*) _id_lib="${BASH_SOURCE[0]%/*}" ;; */*) _id_lib="$PWD/${BASH_SOURCE[0]%/*}" ;; *) _id_lib="$PWD" ;; esac
export PATH="$_id_lib/stub-bin:$PATH"

# The test identity, sourced by tests/lib/assert.sh: the author of every repository a test makes, and the user.name a script
# under test reads, through git's environment scope, which no config file can receive. tests/lib/lint.sh reads the lines below.
BIONIC_TEST_NAME=bionic-test
BIONIC_TEST_EMAIL=test@bionic.invalid
_id_n="${GIT_CONFIG_COUNT:-0}"
export GIT_AUTHOR_NAME="$BIONIC_TEST_NAME" GIT_AUTHOR_EMAIL="$BIONIC_TEST_EMAIL" GIT_COMMITTER_NAME="$BIONIC_TEST_NAME" \
  GIT_COMMITTER_EMAIL="$BIONIC_TEST_EMAIL" "GIT_CONFIG_KEY_$_id_n=user.name" "GIT_CONFIG_VALUE_$_id_n=$BIONIC_TEST_NAME" \
  "GIT_CONFIG_KEY_$((_id_n + 1))=user.email" "GIT_CONFIG_VALUE_$((_id_n + 1))=$BIONIC_TEST_EMAIL" GIT_CONFIG_COUNT="$((_id_n + 2))"

# identity_refused <range> -> each commit an author or committer of which is this identity or at a reserved domain; 1 when
# any, 2 when the range cannot be read
identity_refused() {
  local l
  l="$(git log --format='%H%x09%an%x09%ae%x09%cn%x09%ce' "$1" --)" || { echo "identity: the range $1 cannot be read"; return 2; }
  printf '%s\n' "$l" | LC_ALL=C awk -F'\t' -v N="$BIONIC_TEST_NAME" -v E="$BIONIC_TEST_EMAIL" '
    function bad(n, e) { e = tolower(e); return n == N || e == E || e ~ /@(.*\.)?(invalid|test|example|example\.(com|org|net))$/ }
    bad($2, $3) || bad($4, $5) { print "identity: refused — commit " substr($1, 1, 12) " is by " $2 " <" $3 ">, committed by " $4 " <" $5 ">"; r = 1 }
    END { exit r }'
}

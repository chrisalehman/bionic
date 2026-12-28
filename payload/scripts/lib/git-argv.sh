# git-argv.sh — read a Bash command line as the shell splits it, for every wall. Each body the shell runs is a
# segment, one argv each; heredoc bodies are none; front programs come off (_git_argv_skip); text a shell is handed
# is re-read (git_argv_expand). Quotes are honoured, never deleted; a command is classed by argv position, never by
# substring. A wall that cannot load this file refuses.
# Bash 3.2: token lists travel as US-separated (\037) strings.

if [ -n "${GIT_ARGV_LIB_LOADED:-}" ]; then
  return 0 2>/dev/null || true
fi
GIT_ARGV_LIB_LOADED=1

GIT_ARGV_US=$'\037'
GIT_ARGV_RS=$'\036'

# git_argv_split_on / _off: IFS=US with globbing off around one `set --`, then both restored.
_GIT_ARGV_SAVED_IFS=""; _GIT_ARGV_SAVED_F=0
git_argv_split_on() {
  _GIT_ARGV_SAVED_IFS="$IFS"; _GIT_ARGV_SAVED_F=0
  case "$-" in *f*) _GIT_ARGV_SAVED_F=1 ;; esac
  set -f
  IFS="$GIT_ARGV_US"
}
git_argv_split_off() {
  IFS="$_GIT_ARGV_SAVED_IFS"
  [ "$_GIT_ARGV_SAVED_F" -eq 1 ] || set +f
}

# git_argv_words -> GIT_ARGV_WORDS, the words of GIT_ARGV_REST; 1 when it has none.
git_argv_words() {
  GIT_ARGV_WORDS=()
  [ -n "$GIT_ARGV_REST" ] || return 1
  git_argv_split_on
  # shellcheck disable=SC2206  # deliberate split on US with globbing disabled
  GIT_ARGV_WORDS=($GIT_ARGV_REST)
  git_argv_split_off
  [ ${#GIT_ARGV_WORDS[@]} -gt 0 ]
}

# One reading of a quote, a heredoc's tag and a redirection, included by the scanner and each reader in cmd-class.sh.
# cmdnorm_qend(s, i, q, esc): the index of the quote closing the one q opened at i, or length + 1. A backslash hides the
# next character with esc in "…", always in a $'…' word: ANSI is 1 for one, told by a $ before it that no backslash or
# other $ takes. index(), never match(): macOS awk aborts a match() starting inside a character. ansi(s): the text of a
# $'…' word, ODD when a character was spelled by its number; `$` stands for one it does not read. hd_tag(s, i): the index
# past the heredoc tag at i, HDT its text, HDQ 1 when quoted; hd_ends(l, t, d): l ends the body of t. redir_op(s, i, w, q): its
# length at s[i], 0 at `<(` or `>(`. RDO the operator; RDF w, if an unquoted descriptor; RDK t (a target), h (a
# heredoc tag), s (a here-string word) or c (a copy, RDC). redir_lead(s): the length of one leading s, else 0.
GIT_ARGV_REDIR_AWK=""
IFS= read -r -d '' GIT_ARGV_REDIR_AWK <<'GITARGVREDIR' || true
function cmdnorm_qend(s, i, q, esc,   t, j, k, b) {
  ANSI = 0
  if (q == "'") {
    for (j = i - 1; j > 0 && substr(s, j, 1) == "$"; j--) ;
    for (k = j; k > 0 && substr(s, k, 1) == "\\"; k--) ;
    ANSI = esc = ((i - 1 - j - (j - k) % 2) % 2 == 1)
  }
  j = i + 1
  for (;;) {
    t = substr(s, j); k = index(t, q)
    if (esc) { b = index(t, "\\"); if (b > 0 && (k == 0 || b < k)) { j += b + 1; continue } }
    return (k == 0 ? length(s) + 1 : j + k - 1)
  }
}
function ansi(s,   o, c, k, n, v, b) {
  while ((k = index(s, "\\"))) {
    o = o substr(s, 1, k - 1); s = substr(s, k + 1); c = substr(s, 1, 1); n = 1
    if ((k = index("abefnrtvE", c))) c = substr("\007\010\033\014\n\r\t\013\033", k, 1)
    else if (match(s, /^([0-7][0-7]?[0-7]?|[xuU][0-9A-Fa-f]+)/)) {
      b = (c ~ /[0-7]/ ? 8 : 16); n = (c == "x" ? 3 : c == "u" ? 5 : 9); if (n > RLENGTH) n = RLENGTH
      v = 0; for (k = 1 + (b == 16); k <= n; k++) v = v * b + index("0123456789abcdef", tolower(substr(s, k, 1))) - 1
      ODD = 1; c = (v ? sprintf("%c", v) : "$")
    } else if (!index("\\'\"?", c)) c = "\\" c
    o = o c; s = substr(s, n + 1)
  }
  o = o s; gsub(/[\034-\037]/, " ", o)
  return o
}
function hd_tag(s, i,   j, c) {
  HDT = ""; HDQ = 0
  while ((c = substr(s, i, 1)) == " " || c == "\t") i++
  for (; (c = substr(s, i, 1)) != "" && !index(" \t\n;&|<>()", c); i++) {
    if (c == "$" && substr(s, i + 1, 1) ~ /['"]/) continue
    if (c == "\\") { c = substr(s, ++i, 1); HDQ = 1 }
    else if (c == "'" || c == "\"") {
      j = cmdnorm_qend(s, i, c, 1); c = substr(s, i + 1, j - i - 1); if (ANSI) c = ansi(c)
      HDQ = 1; i = j
    }
    HDT = HDT c
  }
  return i
}
function hd_ends(l, t, d) { if (d) sub(/^\t+/, "", l); return l == t }
function redir_op(s, i, w, q,   n, j, c) {
  RDO = RDF = RDC = ""; RDK = "t"
  if (substr(s, i + 1, 1) == "(" && substr(s, i, 1) != "&") return 0
  if (!RDN) RDN = split("&>> <<< <<- &> << <> <& >> >| >& < >", RDOP, " ")
  for (n = 1; n <= RDN && substr(s, i, length(RDOP[n])) != RDOP[n]; n++) ;
  if (n > RDN) return 0
  RDO = RDOP[n]; n = length(RDO)
  if (!q && RDO !~ /^&/ && (w ~ /^[0-9]+$/ || w ~ /^\{[A-Za-z_][A-Za-z0-9_]*\}$/)) RDF = w
  if (RDO == "<<<") RDK = "s"
  else if (RDO ~ /^<</) RDK = "h"
  else if (RDO ~ /&$/) {
    for (j = i + n; substr(s, j, 1) ~ /[0-9]/; j++) ;
    if (substr(s, j, 1) == "-") j++
    c = substr(s, j, 1)
    if (j > i + n && (c == "" || index(" \t\r\n;&|<>()", c))) { RDC = substr(s, i + n, j - i - n); RDK = "c"; n = j - i }
  }
  return n
}
function redir_lead(s,   n, k) {
  match(s, /^[^ \t\r\n<>&|;()]*/); n = RLENGTH
  k = redir_op(s, n + 1, substr(s, 1, n), 0)
  return (k && (!n || RDF != "")) ? n + k : 0
}
GITARGVREDIR

# The scanner: one awk process per command, in a quoted heredoc so apostrophes are safe. A substitution's body is read
# at a level of its own and prints first, as bash runs it. With GIT_ARGV_FED set, a line carries after RS (\036) what
# its segment reads on its input: `<text`, or `|` and the line piping into it. A newline in a word is GS (\035). Its exit
# is 1 when it met what may read otherwise in the shell or runs a body: an open quote, `$[`, `{`, `(`, a substitution.
GIT_ARGV_AWK=""
IFS= read -r -d '' GIT_ARGV_AWK <<'GITARGVAWK' || true
BEGIN {
  US = sprintf("%c", 31); RSC = sprintf("%c", 30); GSC = sprintf("%c", 29); FSC = sprintf("%c", 28)
  FEDOUT = (ENVIRON["GIT_ARGV_FED"] != "")
  body = ENVIRON["GIT_ARGV_CMD"]
  gsub(US, " ", body); gsub(RSC, " ", body); gsub(FSC, " ", body); gsub(GSC, "\n", body)
  gsub(/\r/, "", body)
  Ln = length(body)
  LV = 0; HN = 0; HR = 0; OBN = 0
  level(0, "")
  scan(1)
  word(); endseg()
  while (HR < HN) HB[++HR] = ""
  flush_out()
  exit ODD
}

function level(lv, ends) {
  T[lv] = ""; H[lv] = 0; QW[lv] = 0; SG[lv] = ""; SN[lv] = 0; GD[lv] = 0; CS[lv] = ""; DR[lv] = 0; HS[lv] = 0
  FE[lv] = ""; FK[lv] = 0; AD[lv] = 0; PD[lv] = 0; PP[lv] = ""; LS[lv] = ""; OP[lv] = 1; CL[lv] = ends
}

function nested(i, ends,   j) {
  ODD = 1
  level(++LV, ends)
  j = scan(i)
  word(); endseg()
  LV--
  return j
}

# scan(i) -> the index past this level's close. CS holds the open cases: h (header), p (patterns) or c (an arm).
function scan(i,   c, nx, j, k, top, cl) {
  cl = CL[LV]
  while (i <= Ln) {
    c = substr(body, i, 1); nx = substr(body, i + 1, 1)
    top = substr(CS[LV], length(CS[LV]))
    if (c == "\\") {
      if (nx == "`" && cl == "\\`") return i + 2
      if (nx == "`" && cl == "`") { j = nested(i + 2, "\\`"); addraw(i, j); i = j; continue }
      if (nx != "" && nx != "\n") { T[LV] = T[LV] nx; H[LV] = QW[LV] = 1 }
      i += 2; continue
    }
    if (c == "$" && nx == "$") { T[LV] = T[LV] "$$"; H[LV] = 1; i += 2; continue }
    if (c == "$" && (nx == "'" || nx == "\"")) { i++; continue }
    if (c == "'") {
      j = cmdnorm_qend(body, i, c, 1); k = substr(body, i + 1, j - i - 1); if (j > Ln) ODD = 1
      T[LV] = T[LV] (ANSI ? ansi(k) : k); H[LV] = QW[LV] = 1; i = j + 1; continue
    }
    if (c == "(" || c == "{" || (c == "$" && nx == "[")) ODD = 1
    if (c == "\"") { i = dq(i + 1); H[LV] = QW[LV] = 1; continue }
    if (c == "`") {
      if (cl == "`") return i + 1
      j = nested(i + 1, "`"); addraw(i, j); i = j; continue
    }
    if (c == "$" && nx == "(") { i = subst(i, 1); continue }
    if (c == "#" && !H[LV]) { while (i <= Ln && substr(body, i, 1) != "\n") i++; continue }
    if ((c == "<" || c == ">") && nx == "(") { j = nested(i + 2, ")"); addraw(i, j); i = j; continue }
    if (c == "<" || c == ">" || (c == "&" && nx == ">")) { i = redir(i); continue }
    if (c == " " || c == "\t") { word(); i++; continue }
    if (c == "\n") {
      word()
      if (top != "h" && top != "p") endseg()
      i = bodies(i + 1); continue
    }
    if (c == ";") {
      word()
      if (top == "h" || top == "p") { i++; continue }
      if (top == "c" && (nx == ";" || nx == "&")) {
        endseg(); casetop("p"); i += 2
        if (nx == ";" && substr(body, i, 1) == "&") i++
        continue
      }
      endseg(); i++; continue
    }
    if (c == "|") {
      word()
      if (top == "p") { i++; continue }
      if (nx == "|") { endseg(); i += 2; continue }
      endseg(); PP[LV] = LS[LV]; i++
      if (substr(body, i, 1) == "&") i++
      continue
    }
    if (c == "&") { word(); endseg(); i += (nx == "&" ? 2 : 1); continue }
    if (c == "(") {
      if (top == "p") { if (H[LV]) { T[LV] = T[LV] c; PD[LV]++ } i++; continue }
      for (j = i + 1; substr(body, j, 1) == " " || substr(body, j, 1) == "\t"; j++) ;
      if (substr(body, j, 1) == ")" && fname()) { i = j + 1; continue }
      if (H[LV]) { if (T[LV] ~ /=$/) AD[LV]++; T[LV] = T[LV] c; i++; continue }
      if (nx == "(" && (k = arith_end(i))) { subs_in(i + 2, k - 2); i = k; continue }
      endseg(); GD[LV]++; i++; continue
    }
    if (c == ")") {
      if (top == "p") {
        if (PD[LV]) { T[LV] = T[LV] c; PD[LV]--; i++; continue }
        T[LV] = ""; H[LV] = QW[LV] = 0; SG[LV] = ""; SN[LV] = 0; OP[LV] = 1; casetop("c"); i++; continue
      }
      if (AD[LV]) { T[LV] = T[LV] c; AD[LV]--; i++; continue }
      if (GD[LV] || cl == ")") {
        word(); endseg()
        if (!GD[LV]) return i + 1
        GD[LV]--; i++; continue
      }
    }
    T[LV] = T[LV] c; H[LV] = 1; i++
  }
  return i
}

function dq(i,   c, j) {
  while (i <= Ln) {
    c = substr(body, i, 1)
    if (c == "\\") { if (substr(body, i + 1, 1) != "\n") T[LV] = T[LV] substr(body, i + 1, 1); i += 2; continue }
    if (c == "\"") return i + 1
    if (c == "$" && substr(body, i + 1, 1) == "(") { i = subst(i, 1); continue }
    if (c == "`") { j = nested(i + 1, "`"); addraw(i, j); i = j; continue }
    if (c == "$" && substr(body, i + 1, 1) ~ /[[{]/) ODD = 1
    T[LV] = T[LV] c; i++
  }
  ODD = 1
  return i
}

function subst(i, keep,   j) {
  ODD = 1
  if (substr(body, i + 2, 1) == "(" && (j = arith_end(i + 1))) subs_in(i + 3, j - 2)
  else j = nested(i + 2, ")")
  if (keep) addraw(i, j)
  return j
}
function addraw(a, b) { T[LV] = T[LV] substr(body, a, b - a); H[LV] = 1 }

# arith_end(p) -> the index past the `))` of the `((` at p when it is arithmetic, else 0.
function arith_end(p,   d, k, q, c) {
  d = 0; q = 0
  for (k = p; k <= Ln; k++) {
    c = substr(body, k, 1)
    if (c == "(") d++
    else if (c == ")") { if (--d == 1) q = k; if (!d) break }
  }
  return (!d && q == k - 1) ? k + 1 : 0
}

function subs_in(a, b,   c) {
  while (a < b && a <= Ln) {
    c = substr(body, a, 1)
    if (c == "\\") a += 2
    else if (c == "`") a = nested(a + 1, "`")
    else if (c == "$" && substr(body, a + 1, 1) == "(") a = subst(a, 0)
    else a++
  }
}

# fname() -> 1 when the `()` at hand ends a function's name, which comes off.
function fname(   nm) {
  nm = "^[A-Za-z_][A-Za-z0-9_.:-]*$"
  if (H[LV]) { if (T[LV] !~ nm) return 0; T[LV] = ""; H[LV] = 0; FK[LV] = 0; return 1 }
  if (SN[LV] == 1 && SG[LV] ~ nm) { SG[LV] = ""; SN[LV] = 0; OP[LV] = 1; return 1 }
  return SN[LV] == 0
}

function casetop(m) { CS[LV] = substr(CS[LV], 1, length(CS[LV]) - 1) m }

# word(): a redirection's target and a case's patterns come off; a here-string's text, or a `< <(…)`, is what its
# segment reads.
function word(   w, top) {
  if (!H[LV]) return
  w = T[LV]; T[LV] = ""; H[LV] = QW[LV] = 0
  if (DR[LV]) { if (DR[LV] > 1 && w ~ /^<\(/) FE[LV] = "<" w; DR[LV] = 0; return }
  if (HS[LV]) { HS[LV] = 0; FE[LV] = "<" w; return }
  top = substr(CS[LV], length(CS[LV]))
  if (top == "p") { if (w == "esac") casetop(""); return }
  if (top == "h") { addw(w); if (w == "in" && SN[LV] >= 3) { endseg(); casetop("p") } return }
  if (FK[LV]) { FK[LV] = 0; return }
  if (OP[LV]) {
    if (w == "case") { endseg(); addw(w); CS[LV] = CS[LV] "h"; return }
    if (w == "esac" && top == "c") { endseg(); casetop(""); return }
    if (w == "function") { endseg(); FK[LV] = 1; return }
    if (w !~ /^(\{|!|then|else|elif|do|if|while|until|time)$/) OP[LV] = 0
  }
  addw(w)
}
function addw(w) { gsub(/\n/, GSC, w); SG[LV] = (SN[LV]++ ? SG[LV] US w : w) }

function endseg(   line, f) {
  if (SN[LV]) {
    line = SG[LV]
    if (FEDOUT) {
      f = (FE[LV] != "" ? FE[LV] : (PP[LV] != "" ? "|" PP[LV] : ""))
      if (f != "") { gsub(/\n/, GSC, f); line = line RSC f }
    }
    LS[LV] = line
    if (HR < HN || OBN) OB[++OBN] = line
    else print line
  }
  SG[LV] = ""; SN[LV] = 0; FE[LV] = ""; PP[LV] = ""; DR[LV] = 0; HS[LV] = 0; OP[LV] = 1; FK[LV] = 0
}

# redir(i) -> the index past a redirection; a heredoc's tag is taken here.
function redir(i) {
  i += redir_op(body, i, T[LV], QW[LV])
  if (RDF != "") { T[LV] = ""; H[LV] = QW[LV] = 0 } else word()
  if (RDK == "s") HS[LV] = 1
  if (RDK == "t") DR[LV] = 1 + (RDO == "<")
  if (RDK != "h") return i
  HD[HN + 1] = (RDO == "<<-"); i = hd_tag(body, i)
  if (HDT == "" && !HDQ) return i
  HT[++HN] = HDT; HQ[HN] = HDQ; HB[HN] = ""; FE[LV] = "<" FSC HN FSC
  return i
}

# bodies(i) -> the index past the heredoc bodies at i, each to the line that is its tag, as bash reads them.
function bodies(i,   k, s, e, hit, ls) {
  if (HR >= HN) return i
  while (HR < HN) {
    k = ++HR; s = i; hit = 0
    while (i <= Ln) {
      ls = i
      for (e = i; e <= Ln && substr(body, e, 1) != "\n"; e++) ;
      i = e + 1
      if (hd_ends(substr(body, ls, e - ls), HT[k], HD[k])) { hit = 1; break }
    }
    HB[k] = hit ? substr(body, s, ls - s) : substr(body, s)
    if (!HQ[k]) subs_text(HB[k])
    gsub(/\n/, GSC, HB[k])
  }
  flush_out()
  return i
}

function subs_text(s,   ob, oln) { ob = body; oln = Ln; body = s; Ln = length(s); subs_in(1, Ln + 1); body = ob; Ln = oln }

function flush_out(   n, line, out, a, b) {
  for (n = 1; n <= OBN; n++) {
    line = OB[n]; out = ""
    while ((a = index(line, FSC))) {
      b = index(substr(line, a + 1), FSC)
      out = out substr(line, 1, a - 1) HB[substr(line, a + 1, b - 1) + 0]
      line = substr(line, a + b + 1)
    }
    print out line
  }
  OBN = 0
}
GITARGVAWK
GIT_ARGV_AWK="$GIT_ARGV_REDIR_AWK$GIT_ARGV_AWK"

# git_argv_segments <command> -> one line per non-empty segment, its argv words US-separated.
git_argv_segments() {
  GIT_ARGV_CMD="$1" awk "$GIT_ARGV_AWK"
}
_git_argv_fed_segments() { GIT_ARGV_FED=1 GIT_ARGV_CMD="$1" awk "$GIT_ARGV_AWK"; }

# The front programs, read by cmd-class.sh too: `<name> TAB <value options> TAB <host|time|exec|bg|env|lock>`. A
# lock program's first operand is its lock file, and flock's `-c <text>` after it is a shell's.
GIT_ARGV_FRONT='command
exec	-a
nohup		bg
setsid		bg
time
nice	-n --adjustment
sudo	-u -g -p -U -C -r -t -h -D -R
doas	-u -g -p -U -C -r -t -h -D -R
xargs	-I -i -n -L -P -s -E -a -d --replace --max-args --max-procs --max-lines --arg-file --delimiter --eof
timeout	-s -k --signal --kill-after	time
gtimeout	-s -k --signal --kill-after	time
ssh	-o -p -i -l -F -L -R -D -b -c -e -m -O -Q -S -W -w -J -E -B -I	host
find		exec
env	-u -P -C -S -L -U -a --chdir --split-string --unset --argv0	env
lockf	-t	lock
flock	-w -E --wait --timeout --conflict-exit-code	lock'

# Package runners, `<name> TAB <launch words> TAB <value options>`. cmd-class.sh skips python's: `python -m pytest`
# carries no class there.
GIT_ARGV_LAUNCH='python	-m	-W -X
ruby	-S	-I -r -C -E
pipx	run	--python --spec --pip-args --index-url -i
uvx		--from -w --with -p --python --with-editable --with-requirements --env-file --index --default-index -i --index-url -c
npx		-p --package -w --workspace
pnpx		-p --package
bunx		-p --package
npm	exec x dlx	-p --package -w --workspace --prefix
pnpm	exec dlx	--package -C --dir -F --filter --reporter
yarn	exec dlx	-p --package --cwd
bun	x exec dlx	-p --package --cwd
bundle	exec
uv	run	--with -w -p --python'
# The tools whose writes are reserved.
GIT_ARGV_HOSTS="gh npm pnpm yarn cargo gem twine security terraform kubectl vercel aws gcloud az"

# _git_argv_bare <word> -> GIT_ARGV_WORD, a tool's name without the version after it.
_git_argv_bare() {
  local b="${1##*/}" v
  v="${b%%==*}"; v="${v%%[<>~\![]*}"; v="${v%@*}"
  GIT_ARGV_WORD="${1%"$b"}${v:-$b}"
}

# _git_argv_tool <word>... -> 0 with _GIT_ARGV_TOOL, the words from a runner's tool on; 1 none. A text is no tool.
# After an option the table lacks, which may take a value, it is the first reserved name, if any.
_git_argv_tool() {
  local n w v r u=""
  cmd_word_fold "${1##*/}"; n="${CMD_WORD_FOLDED%@*}"; shift
  case "$n" in python*|pypy*) n=python ;; bundler) n=bundle ;; uv) [ "${1-} ${2-}" != 'tool run' ] || { n=uvx; shift 2; } ;; esac
  r=$'\n'"$GIT_ARGV_LAUNCH"$'\n'
  case "$r" in *$'\n'"$n"$'\t'*) ;; *) return 1 ;; esac
  r="${r#*$'\n'"$n"$'\t'}"; r="${r%%$'\n'*}"; w="${r%%$'\t'*}"; v=" ${r#"$w"} "; v="${v//$'\t'/ }"
  while [ $# -gt 0 ]; do
    case " $w " in *" $1 "*) w=""; shift; continue ;; esac
    case "$w:$1" in
      -m:-[WX]?*) ;;
      -m:-m?*|-m:-[!-]*m?*) set -- "${1#*m}" "${@:2}"; w=""; continue ;;
      -m:-[!-]*m|-S:-[!-]*S) w=""; shift; continue ;;
      *:-*) case "$v$1" in *" $1 "*) [ $# -lt 2 ] || shift ;; *=*|*-y|*--yes) ;; *) u=1 ;; esac ;;
      :*|-*) break ;;
      *) [ -n "$u" ] || break ;;
    esac
    shift
  done
  [ -z "$w" ] && [ $# -gt 0 ] || return 1
  n=0; [ -z "$u" ] || for r in "$@"; do
    _git_argv_bare "$r"; cmd_word_fold "${GIT_ARGV_WORD##*/}"
    case " git $GIT_ARGV_HOSTS " in *" $CMD_WORD_FOLDED "*) shift "$n"; break ;; esac
    n=$((n + 1))
  done
  case "$1" in *[[:space:]]*) return 1 ;; esac
  _git_argv_bare "$1"; shift
  _GIT_ARGV_TOOL=("$GIT_ARGV_WORD" "$@")
}

# _git_argv_skip <segment-line> -> GIT_ARGV_REST from the real argv[0]; GIT_ARGV_ENV_CHDIR, _ENV_SPLIT, _SSH and _XI,
# the word xargs puts its input in, or US under xargs with none; _RAN, the last front program it took off.
GIT_ARGV_XI=""
GIT_ARGV_RAN=""
GIT_ARGV_ENV_CHDIR=""
GIT_ARGV_ENV_SPLIT=""
GIT_ARGV_SSH=""
_git_argv_skip() {
  local _line="$1" _oldifs="$IFS" _o _c _v _r _t=$'\t' _nl=$'\n'
  GIT_ARGV_ENV_CHDIR=""
  GIT_ARGV_ENV_SPLIT=""
  GIT_ARGV_SSH=""
  GIT_ARGV_XI=""
  GIT_ARGV_RAN=""

  git_argv_split_on
  # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
  set -- $_line
  git_argv_split_off

  while [ $# -gt 0 ]; do
    # Openers match as typed, like bash; the other arms compare the folded word.
    case "$1" in
      '('|')'|'{'|'}'|'!'|then|else|elif|do|done|fi|if|while|until)
        shift
        continue
        ;;
      *=*)
        case "${1%%=*}" in
          ""|*[!A-Za-z0-9_]*) break ;;
          *) shift; continue ;;
        esac
        ;;
    esac
    cmd_word_fold "$1"; _c="${CMD_WORD_FOLDED##*/}"
    case "$_nl$GIT_ARGV_FRONT$_nl" in
      *"$_nl$_c$_nl"*|*"$_nl$_c$_t"*) GIT_ARGV_RAN="$_c" ;;
      *) _git_argv_tool "$@" || break; set -- "${_GIT_ARGV_TOOL[@]}"; continue ;;
    esac
    _r="$_nl$GIT_ARGV_FRONT$_nl"; _r="${_r#*"$_nl$_c"}"; _r="${_r%%"$_nl"*}"; _r="${_r#"$_t"}"
    _v=" ${_r%%"$_t"*} "; case "$_r" in *"$_t"*) _r="${_r#*"$_t"}" ;; *) _r="" ;; esac
    shift
    case "$_r" in
      exec)
        while [ $# -gt 0 ]; do case "$1" in -exec|-execdir|-ok|-okdir) shift; break ;; esac; shift; done
        continue ;;
      env)
        while [ $# -gt 0 ]; do
          case "$1" in
            --) shift; break ;;
            -) shift ;;
            --chdir=*) GIT_ARGV_ENV_CHDIR="${1#--chdir=}"; shift ;;
            --split-string=*) GIT_ARGV_ENV_SPLIT="${1#--split-string=}"; shift ;;
            --chdir|--split-string|--unset|--argv0)
              _o="$1"; shift
              _v=""
              if [ $# -gt 0 ]; then _v="$1"; shift; fi
              case "$_o" in
                --chdir) GIT_ARGV_ENV_CHDIR="$_v" ;;
                --split-string) GIT_ARGV_ENV_SPLIT="$_v" ;;
              esac
              ;;
            --*) shift ;;
            -*)
              # A short cluster: the first value flag takes the rest of the word, or the next word.
              _o="${1#-}"; shift
              while [ -n "$_o" ]; do
                _c="${_o%"${_o#?}"}"; _o="${_o#?}"
                case "$_c" in
                  u|P|C|S|L|U|a)
                    if [ -n "$_o" ]; then _v="$_o"; _o=""
                    elif [ $# -gt 0 ]; then _v="$1"; shift
                    else _v=""; fi
                    case "$_c" in
                      C) GIT_ARGV_ENV_CHDIR="$_v" ;;
                      S) GIT_ARGV_ENV_SPLIT="$_v" ;;
                    esac
                    ;;
                esac
              done
              ;;
            *) break ;;
          esac
        done
        continue ;;
    esac
    [ "$_c" != xargs ] || GIT_ARGV_XI="$GIT_ARGV_US"
    while [ $# -gt 0 ]; do
      case "$1" in
        --) shift; break ;;
        -*)
          case "$_c$1" in xargs-[Ii]*) GIT_ARGV_XI="${1#-?}"; GIT_ARGV_XI="${GIT_ARGV_XI:-${2-}}" ;; esac
          case "$_v" in *" $1 "*) [ $# -lt 2 ] || shift ;; esac; shift ;;
        *) break ;;
      esac
    done
    case "$_r" in
      host) [ $# -eq 0 ] || { shift; GIT_ARGV_SSH=1; } ;;
      lock) [ $# -eq 0 ] || shift; case "${1:-}" in -c|--command) set -- sh "$@" ;; esac ;;
      time) case "${1:-}" in [0-9]*) shift ;; esac ;;
    esac
  done

  IFS="$GIT_ARGV_US"
  GIT_ARGV_REST="$*"
  IFS="$_oldifs"
  return 0
}

# cmd_word_fold <word> -> CMD_WORD_FOLDED: a command name lower-cased as macOS's case-blind filesystem resolves it
# (`SUDO` runs sudo), off zsh's `=`; never the builtins and reserved words below, which run capitalised as nothing.
CMD_WORD_FOLDED=""
cmd_word_fold() {
  CMD_WORD_FOLDED="${1#=}"
  case "$1" in *[ABCDEFGHIJKLMNOPQRSTUVWXYZ]*) ;; *) return 0 ;; esac
  local _w="${1#=}"
  _w="${_w//A/a}"; _w="${_w//B/b}"; _w="${_w//C/c}"; _w="${_w//D/d}"; _w="${_w//E/e}"
  _w="${_w//F/f}"; _w="${_w//G/g}"; _w="${_w//H/h}"; _w="${_w//I/i}"; _w="${_w//J/j}"
  _w="${_w//K/k}"; _w="${_w//L/l}"; _w="${_w//M/m}"; _w="${_w//N/n}"; _w="${_w//O/o}"
  _w="${_w//P/p}"; _w="${_w//Q/q}"; _w="${_w//R/r}"; _w="${_w//S/s}"; _w="${_w//T/t}"
  _w="${_w//U/u}"; _w="${_w//V/v}"; _w="${_w//W/w}"; _w="${_w//X/x}"; _w="${_w//Y/y}"
  _w="${_w//Z/z}"
  case "$_w" in
    cd|pushd|popd|wait|exit|return|exec|eval|source) return 0 ;;
    if|then|else|elif|fi|case|esac|for|select|while|until|do|done|in|function) return 0 ;;
  esac
  CMD_WORD_FOLDED="$_w"
}

# git_argv_is_git <word> -> 0 for git or */git in any case, else 1; the subcommand stays case-exact.
git_argv_is_git() {
  cmd_word_fold "$1"
  case "$CMD_WORD_FOLDED" in
    git|*/git) return 0 ;;
  esac
  return 1
}

# git_argv_parse <segment-line> -> 0 with GIT_SUB and GIT_ARGS (US-separated) when the segment
# runs git, else 1. git's global options come off, a value-taking one with its value, into GIT_OPTS.
git_argv_parse() {
  GIT_SUB=""; GIT_OPTS=""
  GIT_ARGS=""
  local _n=0 _a

  _git_argv_skip "$1"
  git_argv_words || return 1
  set -- "${GIT_ARGV_WORDS[@]}"
  git_argv_is_git "$1" || return 1
  shift

  while [ $# -gt 0 ]; do
    case "$1" in
      -C|-c|--namespace|--git-dir|--work-tree|--exec-path|--config-env|--super-prefix)
        GIT_OPTS="$GIT_OPTS$1$GIT_ARGV_US${2-}$GIT_ARGV_US"
        shift
        if [ $# -gt 0 ]; then shift; fi
        ;;
      -*) GIT_OPTS="$GIT_OPTS$1$GIT_ARGV_US"; shift ;;
      *) break ;;
    esac
  done

  [ $# -gt 0 ] || return 1
  GIT_SUB="$1"
  shift
  for _a in "$@"; do
    if [ "$_n" -eq 0 ]; then GIT_ARGS="$_a"; else GIT_ARGS="$GIT_ARGS$GIT_ARGV_US$_a"; fi
    _n=$((_n + 1))
  done
  return 0
}

# The shells, and the interpreters as `<name>:<language>` for acts.sh's launch words.
GIT_ARGV_SHELLS=" sh bash zsh dash ksh ash mksh fish csh tcsh "
GIT_ARGV_INTERPS=" python:python node:js nodejs:js deno:js bun:js perl:perl ruby:ruby php:php osascript:osascript lua:lua rscript:rscript tclsh:tclsh awk:awk gawk:awk mawk:awk nawk:awk sed:sed vim:vim nvim:vim ex:vim "
# Programs that run the commands their input gives, as `<name> TAB <regex>` their words after the name, each led by
# a space, match when they do; a front program with no command after it has no words.
GIT_ARGV_FEEDERS='at	^( [^ -][^ ]*| -[^ cdflr]*)*$
batch	^( [^ -][^ ]*| -[^ cdflr]*)*$
su	^
crontab	^( -)?$
script	^( -[^ c]*)*( [^ -][^ ]*)?$
make	 (-f ?|--file[= ]|--makefile[= ])(-|/dev/stdin)( |$)
ssh	^$
sudo	^$'
# A word that runs what it is fed; for acts.sh's screen, one after a pipe, before a substitution or with no words after.
_w="eval|source"
for _r in $GIT_ARGV_SHELLS $GIT_ARGV_INTERPS; do case "$_r" in *:awk|*:sed|*:vim) ;; *) _w="$_w|${_r%:*}" ;; esac; done
_x=$'\n'; _r="$GIT_ARGV_FEEDERS$_x"
while [ -n "$_r" ]; do _w="$_w|${_r%%	*}"; _r="${_r#*"$_x"}"; done
GIT_ARGV_RUNS_RE="(^|[^[:alnum:]_.-])($_w)[0-9.]*([^[:alnum:]_.-]|$)"
GIT_ARGV_FEEDS_RE="\|[^|;&]*$GIT_ARGV_RUNS_RE|$GIT_ARGV_RUNS_RE[^|;&]*([\$<]\(|\`)|(^|[^[:alnum:]_.-])($_w)[0-9.]*[[:space:]]*[;&|)}]"
# A sed -n script that only prints lines it addresses.
GIT_ARGV_PRINT_RE='^(([0-9]+|\$|/[^/]*/)(,([0-9]+|\$|/[^/]*/))?p[[:space:];]*)+$'
GIT_ARGV_LANG=""
git_argv_lang() {
  cmd_word_fold "${1##*/}"
  GIT_ARGV_LANG="${GIT_ARGV_INTERPS#*" ${CMD_WORD_FOLDED%%[0-9]*}:"}"
  [ "$GIT_ARGV_LANG" != "$GIT_ARGV_INTERPS" ] || { GIT_ARGV_LANG=""; return 1; }
  GIT_ARGV_LANG="${GIT_ARGV_LANG%% *}"
}

# git_argv_inner <segment-line> -> GIT_ARGV_INNER, 0: what a shell's text or input, `eval`, `env -S` or ssh runs; 2: a
# `<program> US <text>` it does not read, RS-led text when it is unknown output; 1 else. A text or script word that is a
# whole substitution is fed what it prints. A long line is cut only when it has RS: bash 3.2 cuts it slowly.
GIT_ARGV_INNER=""
git_argv_inner() {
  local _b _c=0 _s=0 _fed="" _seg="$1" _o="$IFS" _r _x
  GIT_ARGV_INNER=""
  case "$1" in *"$GIT_ARGV_RS"*) _seg="${1%%"$GIT_ARGV_RS"*}"; _fed="${1#*"$GIT_ARGV_RS"}" ;; esac
  _git_argv_skip "$_seg"
  # A `;` in an env -S string is read as a separator: it can only find more commands.
  if [ -n "$GIT_ARGV_ENV_SPLIT" ]; then
    GIT_ARGV_INNER="$GIT_ARGV_ENV_SPLIT"
    [ -z "$GIT_ARGV_REST" ] || GIT_ARGV_INNER="$GIT_ARGV_INNER ${GIT_ARGV_REST//"$GIT_ARGV_US"/ }"
    return 0
  fi
  # A front program with no command after it is the program.
  if git_argv_words; then set -- "${GIT_ARGV_WORDS[@]}"; else [ -n "$GIT_ARGV_RAN" ] || return 1; set -- "$GIT_ARGV_RAN"; fi
  # ssh's words are one text for the remote shell; with no shell syntax they are the program it is fed to, none ssh's.
  if [ "$GIT_ARGV_SSH" = 1 ]; then
    [ "$1" != -- ] || shift; [ $# -gt 0 ] || set -- ssh
    IFS="$GIT_ARGV_US"; GIT_ARGV_INNER="$*"; IFS="$_o"
    case "$GIT_ARGV_INNER" in *[[:space:]\;\&\|\<\>]*) GIT_ARGV_INNER="${GIT_ARGV_INNER//"$GIT_ARGV_US"/ }"; return 0 ;; esac
  fi
  cmd_word_fold "${1##*/}"
  [ "$CMD_WORD_FOLDED" != busybox ] || { shift; [ $# -gt 0 ] || return 1; cmd_word_fold "${1##*/}"; }
  _b="$CMD_WORD_FOLDED"
  # A program that runs its input when its words match is read as a shell given no words.
  _x=$'\n'; _r="$_x$GIT_ARGV_FEEDERS"
  case "$_r" in *"$_x$_b	"*)
    _r="${_r#*"$_x$_b	"}"; _r="${_r%%"$_x"*}"; shift; IFS=' '; _x="${*:+ $*}"; IFS="$_o"
    [[ $_x =~ $_r ]] || return 1; set -- "$_b"; _r="$_b " ;; *) _r="" ;; esac
  case "$GIT_ARGV_SHELLS. source eval $_r" in
    *" ${_b%%[0-9]*} "*)
      shift
      [ "$_b" != eval ] || { [ $# -gt 0 ] || return 1; IFS=' '; set -- -- "$*"; IFS="$_o"; _c=1; }
      while [ $# -gt 0 ]; do
        case "$1" in
          --) shift; break ;;
          -o|+o|-O|+O|--rcfile|--init-file) shift; [ $# -eq 0 ] || shift ;;
          -C|--command|--init-command) _c=1; shift ;;
          --version|--help) return 1 ;;
          --*) shift ;;
          -*[oO]) case "$1" in -*c*) _c=1 ;; esac; shift; [ $# -eq 0 ] || shift ;;
          -*c*) _c=1; shift ;;
          -*s*) _s=1; shift ;;
          [-+]*) shift ;;
          *) break ;;
        esac
      done
      # Its program is its input with no text or script word (under xargs, the script words are input), a stdin
      # path, or under xargs a text that is its replace word or none; input not shown to be known text or a file's own
      # is fed by its input.
      if [ "$_c" = 0 ]; then
        [ $# -gt 0 ] || [ -z "$GIT_ARGV_XI" ] || return 1
        [ $# -eq 0 ] || [ "$_s" = 1 ] || case "$1" in /dev/stdin|/dev/fd/0) ;; *) _git_argv_sub "$1" || return 1 ;; esac
      elif [ "${1-$GIT_ARGV_XI}" != "$GIT_ARGV_XI" ]; then
        _git_argv_sub "$1" || { GIT_ARGV_INNER="$1"; return 0; }
      fi
      _git_argv_fed "$_fed"
      case $? in
        0) GIT_ARGV_INNER="$GIT_ARGV_FED_TEXT"; return 0 ;;
        1) GIT_ARGV_INNER="$_b$GIT_ARGV_US$GIT_ARGV_FED_TEXT"; return 2 ;;
        2) GIT_ARGV_INNER="$_b$GIT_ARGV_US$GIT_ARGV_RS"; return 2 ;;
      esac
      return 1
      ;;
  esac
  git_argv_lang "$_b" || return 1
  shift
  # awk, sed and vim take their program among their words.
  case "$GIT_ARGV_LANG" in awk|sed|vim) IFS=' '; _s="$*"; IFS="$_o"; _c=1; set -- ;; esac
  while [ $# -gt 0 ]; do
    case "$1" in
      -c|-e|-E|-r|-p|--eval|--print|-[!-]*[ce]) _git_argv_sub "${2-}" && break; _s="${2-}"; _c=1; break ;;
      -m) return 1 ;;
      -) break ;;
      -*) shift ;;
      *) _git_argv_sub "$1" && break; return 1 ;;
    esac
  done
  # A program among its words is marked with what its input is fed, after a second US: none when nothing is known fed.
  _git_argv_fed "$_fed" || [ $? = 1 ] || { [ "$_c" = 1 ] || return 1; GIT_ARGV_FED_TEXT=""; }
  [ "$_c" = 0 ] || GIT_ARGV_FED_TEXT="$_s$GIT_ARGV_US$GIT_ARGV_FED_TEXT"
  GIT_ARGV_INNER="$_b$GIT_ARGV_US$GIT_ARGV_FED_TEXT"
  return 2
}

# _git_argv_sub <word> -> 0 with the caller's _fed what a whole `$(…)` or `<(…)` feeds: `|` and its one segment, or
# itself, unknown, when it holds more; a bare cat leaves the caller's input. 1 not one.
_git_argv_sub() {
  local s
  case "$1" in '<('*')'|'$('*')') s="$(_git_argv_fed_segments "${1:2:${#1}-3}")" ;; *) return 1 ;; esac
  case "$s" in ''|cat) return 0 ;; *$'\n'*) s="$1" ;; esac
  _fed="|$s"
}

# _git_argv_fed <fed part> -> GIT_ARGV_FED_TEXT: 0 known (a heredoc, what echo, printf or cat pass); 1 unknown, RS and
# the upstream's words; 2 nothing fed; 3 a named file's own text (cat or sed -n printing it), a script by name.
GIT_ARGV_FED_TEXT=""
_git_argv_fed() {
  local _up="${1#?}" _upfed="" _o="$IFS" _fed
  GIT_ARGV_FED_TEXT=""
  case "${1:-}" in
    "<"*) ! _git_argv_sub "$_up" || { _git_argv_fed "$_fed"; return; }; GIT_ARGV_FED_TEXT="$_up"; return 0 ;;
    "|"*) ;;
    *) return 2 ;;
  esac
  case "$_up" in *"$GIT_ARGV_RS"*) _upfed="${_up#*"$GIT_ARGV_RS"}"; _up="${_up%%"$GIT_ARGV_RS"*}" ;; esac
  _git_argv_skip "$_up"
  git_argv_words || return 2
  set -- "${GIT_ARGV_WORDS[@]}"
  cmd_word_fold "${1##*/}"
  case "$CMD_WORD_FOLDED" in
    echo)
      shift
      while [ $# -gt 0 ]; do case "$1" in -n|-e|-E|-ne|-en) shift ;; *) break ;; esac; done
      IFS=' '; GIT_ARGV_FED_TEXT="$*"; IFS="$_o"
      return 0 ;;
    printf)
      shift
      [ "${1:-}" != -v ] || shift 2
      IFS=$'\035'; GIT_ARGV_FED_TEXT="$*"; IFS="$_o"
      return 0 ;;
    cat)
      if [ $# -eq 1 ] || { [ $# -eq 2 ] && [ "$2" = - ]; }; then _git_argv_fed "$_upfed"; return; fi
      case " $*" in *" -"*) ;; *) return 3 ;; esac ;;
    sed) [ "${2-}" = -n ] && [ $# -gt 3 ] && [[ $3 =~ $GIT_ARGV_PRINT_RE ]] && return 3 ;;
  esac
  GIT_ARGV_FED_TEXT="$GIT_ARGV_RS${_up//"$GIT_ARGV_US"/ }"
  return 1
}

# git_argv_expand <command> -> its segments plus those of text a shell is handed, to depth 2. A line opening with RS
# is text it did not read: `RS<program> US <text>`; _git_argv_expand_at's third, k, keeps each line's feed; its
# fourth, a segment line, fed part kept, is read in place of the command's own.
git_argv_expand() {
  _git_argv_expand_at "$1" 0
}

_git_argv_expand_at() {
  local _cmd="$1" _depth="$2" _line _inner _rc
  while IFS= read -r _line; do
    [ -n "$_line" ] || continue
    case "${3-}$_line" in k*) printf '%s\n' "$_line" ;; *"$GIT_ARGV_RS"*) printf '%s\n' "${_line%%"$GIT_ARGV_RS"*}" ;; *) printf '%s\n' "$_line" ;; esac
    git_argv_inner "$_line"
    _rc=$?; _inner="$GIT_ARGV_INNER"
    case "$_rc" in
      0)
        [ -n "$_inner" ] || continue
        if [ "$_depth" -lt 2 ]; then _git_argv_expand_at "$_inner" $((_depth + 1)) "${3-}"
        else printf '%s%s%s%s\n' "$GIT_ARGV_RS" "${_line%%"$GIT_ARGV_US"*}" "$GIT_ARGV_US" "$_inner"; fi ;;
      2) printf '%s%s\n' "$GIT_ARGV_RS" "$_inner" ;;
    esac
  done <<< "${4-$(_git_argv_fed_segments "$_cmd")}"
  return 0
}

# git_argv_has_sub <command> <sub> -> 0 if a segment runs `git <sub>`, GIT_SUB/GIT_ARGS from it.
git_argv_has_sub() {
  local _cmd="$1" _want="$2" _line
  while IFS= read -r _line; do
    [ -n "$_line" ] || continue
    git_argv_parse "$_line" || continue
    if [ "$GIT_SUB" = "$_want" ]; then return 0; fi
  done <<< "$(git_argv_expand "$_cmd")"
  return 1
}

# git_argv_has_any_sub <command> <subs, space-separated> -> as git_argv_has_sub, for any whole verb.
git_argv_has_any_sub() {
  local _cmd="$1" _want=" $2 " _line
  while IFS= read -r _line; do
    [ -n "$_line" ] || continue
    git_argv_parse "$_line" || continue
    case "$_want" in
      *" $GIT_SUB "*) return 0 ;;
    esac
  done <<< "$(git_argv_expand "$_cmd")"
  return 1
}

# git_push_targets: 0 when the segment git_argv_parse read sends refs to a host, and what it sends, the one reading of a
# push's words. GIT_REMOTE, its first; GIT_REFSPECS, each `<source>:<destination>`, US-separated, the destination led by
# refs/heads/ or refs/tags/ where the words say its kind, `*` the pattern of every branch; GIT_FORCE, GIT_DELETE,
# GIT_TAGS and GIT_DRY, 1 or 0. An option is read as git reads it: cut short, joined to others, never out of another's
# value. A `--no-` takes back a dry run alone, so none hides a force. A word the shell or xargs fills in, quoted or
# not, may be any: it sets GIT_FILLED. It, an option git lacks or submodules add GIT_PUSH_UNNAMED and end a dry run.
GIT_PUSH_SUBS="push send-pack http-push"
GIT_PUSH_LONG=" all atomic branches delete dry-run exec follow-tags force force-if-includes force-with-lease help helper-status ipv4 ipv6 mirror porcelain progress prune push-option quiet receive-pack recurse-submodules remote repo set-upstream signed stateless-rpc stdin tags thin verbose verify "
GIT_PUSH_UNNAMED="a ref bionic cannot name"
git_push_targets() {
  local _w _d _o _n _t="" _every="" _un=""
  GIT_REMOTE=""; GIT_REFSPECS=""; GIT_FORCE=0; GIT_DELETE=0; GIT_TAGS=0; GIT_DRY=0; GIT_FILLED=0
  case " $GIT_PUSH_SUBS " in *" $GIT_SUB "*) ;; *) return 1 ;; esac
  git_argv_split_on
  # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
  set -- $GIT_ARGS
  git_argv_split_off
  while [ $# -gt 0 ]; do
    _w="$1"; shift
    case "$_w" in
      ""|--) ;;
      --*)
        _o="${_w%%=*}"; _o="${_o#--}"; _n=""
        case "$_o" in no-*) _n=no-; _o="${_o#no-}" ;; esac
        case "$GIT_PUSH_LONG" in
          *" $_o "*) ;;
          *" $_o"*" $_o"*) _o="" ;;
          *" $_o"*) _d="${GIT_PUSH_LONG#*" $_o"}"; _o="$_o${_d%% *}" ;;
          *) _o="" ;;
        esac
        case "$_n$_o" in
          "$_n") _un=1 ;;
          no-dry-run) GIT_DRY=0 ;;
          no-*) ;;
          dry-run) GIT_DRY=1 ;;
          force*) GIT_FORCE=1 ;;
          mirror) GIT_FORCE=1; _every=1 ;;
          all|branches|stdin) _every=1 ;;
          delete|prune) GIT_DELETE=1 ;;
          *tags) GIT_TAGS=1 ;;
          rec*|exec|push-option|re[mp]o*)
            case "$_w" in *=*) _d="${_w#*=}" ;; *) _d="${1-}"; [ $# -eq 0 ] || shift ;; esac
            case "$_o$_d" in recurse*check|recurse*no) ;; recurse*) _un=1 ;; esac ;;
        esac ;;
      -?*)
        while _w="${_w#?}"; [ -n "$_w" ]; do
          case "$_w" in
            f*) GIT_FORCE=1 ;;
            [dD]*) GIT_DELETE=1 ;;
            n*) GIT_DRY=1 ;;
            o*) [ "$_w" != o ] || [ $# -eq 0 ] || shift; break ;;
            [!vqu46h]*) _un=1 ;;
          esac
        done ;;
      *)
        [ -n "$GIT_REMOTE" ] || { GIT_REMOTE="$_w"; continue; }
        [ "$_t$_w" != tag ] || { _t=refs/tags/; continue; }
        case "$_w" in +*) GIT_FORCE=1; _w="${_w#+}" ;; esac
        case "$_w" in :) _every=1; continue ;; :*) GIT_DELETE=1 ;; esac
        _w="$_t$_w"; _t=""; _d="${_w##*:}"; _d="${_d:-${_w%%:*}}"
        case "$_d" in heads/*|tags/*) _d="refs/$_d" ;; esac
        GIT_REFSPECS="$GIT_REFSPECS${GIT_REFSPECS:+$GIT_ARGV_US}${_w%%:*}:$_d" ;;
    esac
  done
  # With no ref named, only `push` keeps to the current branch.
  [ -n "$GIT_REFSPECS" ] || [ "$GIT_SUB" = push ] || _every=1
  [ -z "$_every" ] || GIT_REFSPECS="*:refs/heads/*${GIT_REFSPECS:+$GIT_ARGV_US$GIT_REFSPECS}"
  case "${GIT_ARGV_XI:+\$}$GIT_ARGV_US$GIT_OPTS$GIT_ARGS" in *[\$\`{*?[]*|*"$GIT_ARGV_US~"*) _un=1; GIT_FILLED=1 ;; esac
  [ -z "$_un" ] || { GIT_DRY=0; GIT_REFSPECS="$GIT_REFSPECS${GIT_REFSPECS:+$GIT_ARGV_US}:$GIT_PUSH_UNNAMED"; }
}

# git_commit_stage <command> -> one line per act that stages for the call's commits, in git's
# order: the words after `git`, US-joined, led by the segment's `-C <dir>` pairs. A commit's `-a`
# is `add -u`, its paths an `add` of them; an interactive commit stages nothing here.
git_commit_stage() {
  local _line _out="" _pend="" _c _w _all _x _pf _paths _u="$GIT_ARGV_US"
  while IFS= read -r _line; do
    [ -n "$_line" ] || continue
    git_argv_parse "$_line" || continue
    case "$GIT_SUB" in add|stage|commit) ;; *) continue ;; esac
    _git_argv_skip "$_line"
    git_argv_split_on
    # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
    set -- $GIT_ARGV_REST
    git_argv_split_off
    shift; _c=""
    while [ $# -gt 0 ]; do
      case "$1" in
        -C) _c="$_c-C$_u${2-}$_u"; shift; [ $# -eq 0 ] || shift ;;
        -c|--namespace|--git-dir|--work-tree|--exec-path|--config-env|--super-prefix) shift; [ $# -eq 0 ] || shift ;;
        -*) shift ;;
        *) break ;;
      esac
    done
    if [ "$GIT_SUB" != commit ]; then _pend="$_pend${_c}add${GIT_ARGS:+$_u$GIT_ARGS}"$'\n'; continue; fi
    git_argv_split_on
    # shellcheck disable=SC2086  # deliberate split on US with globbing disabled
    set -- $GIT_ARGS
    git_argv_split_off
    _all=0; _x=0; _pf=""; _paths=""
    while [ $# -gt 0 ]; do
      _w="$1"; shift
      case "$_w" in
        --) for _w in "$@"; do _paths="$_paths$_u$_w"; done; break ;;
        --all) _all=1 ;;
        --patch|--interactive) _x=1 ;;
        --pathspec-from-file) _pf="$_pf$_u$_w$_u${1-}"; [ $# -eq 0 ] || shift ;;
        --pathspec-from-file=*|--pathspec-file-nul) _pf="$_pf$_u$_w" ;;
        --message|--file|--reuse-message|--reedit-message|--fixup|--squash|--author|--date|--template|--cleanup|--trailer)
          [ $# -eq 0 ] || shift ;;
        --*) ;;
        -?*)
          _w="${_w#-}"
          while [ -n "$_w" ]; do
            case "$_w" in
              a*) _all=1 ;;
              p*) _x=1 ;;
              [mFCct]*) [ -n "${_w#?}" ] || { [ $# -eq 0 ] || shift; }; break ;;
              [uS]*) break ;;
            esac
            _w="${_w#?}"
          done ;;
        *) _paths="$_paths$_u$_w" ;;
      esac
    done
    if [ "$_x" -eq 0 ] && [ "$_all" -eq 1 ] && [ -z "$_pf$_paths" ]; then
      _pend="$_pend${_c}add${_u}-u"$'\n'
    elif [ "$_x" -eq 0 ] && [ "$_all" -eq 0 ] && [ -n "$_pf$_paths" ]; then
      _pend="$_pend${_c}add$_pf${_paths:+$_u--$_paths}"$'\n'
    fi
    _out="$_out$_pend"; _pend=""
  done <<< "$(git_argv_expand "$1")"
  printf '%s' "$_out"
}

# git_branch_protected <branch name, or a push's pattern of names> -> 0 when it is or takes in `main` or `master`.
git_branch_protected() {
  # shellcheck disable=SC2254  # the name is the pattern
  case main in ${1:-}) return 0 ;; esac
  # shellcheck disable=SC2254
  case master in ${1:-}) return 0 ;; esac
  return 1
}

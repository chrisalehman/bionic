// The masking of a command's text, and the helpers for text. Their list is held to them by tests/shape/helpers.ts. What the shell at the final build already does,
// which is to mask a secret and to read a span of time, is held to the shell itself.
import "./preload.ts";
import { describe, expect, expectTypeOf, test } from "bun:test";
import type { RawText } from "../payload/ts/core/calls.ts";
import type { FactValue } from "../payload/ts/core/rule.ts";
import { commandsOf, readOf, type Word } from "../payload/ts/core/command-words.ts";
import { isCovered, maskCommand, type MaskedText, maskPage } from "../payload/ts/core/mask.ts";
import { type Digest, digestOf, digestOfValue } from "../payload/ts/core/text/digest.ts";
import { short } from "../payload/ts/core/text/commit.ts";
import { type Json, jsonFile, jsonLine } from "../payload/ts/core/text/json.ts";
import { isBlank, trimmed } from "../payload/ts/core/text/blanks.ts";
import { counted } from "../payload/ts/core/text/count.ts";
import { together } from "../payload/ts/core/text/lists.ts";
import { endNumber } from "../payload/ts/core/text/numbers.ts";
import { byBytes } from "../payload/ts/core/text/order.ts";
import { paragraphs } from "../payload/ts/core/text/paragraphs.ts";
import { climbs, folderOf, goingBy, isUnder, isWithin, nameIn, unfolded } from "../payload/ts/core/text/paths.ts";
import { shellWord } from "../payload/ts/core/text/shell-word.ts";
import { parseMinutes, parseSpan } from "../payload/ts/core/text/span.ts";
import { typedIn } from "../payload/ts/core/text/typed-command.ts";
import { columnsOf } from "../payload/ts/system/bun.ts";
import { FINAL_BUILD } from "../tools/ts/recorded.ts";
import { comparison } from "./compare/tool.ts";
import { seeded } from "./support/seeded.ts";
import { valueOf } from "./support/value-of.ts";

// ---- the masking

const masked = (raw: string): string => maskCommand({ raw });
/** A value no pattern knows by its shape: only the place it stands in gives it away. */
const PLAIN = "hunter-two";

describe("MASKED", () => {
  test("a text says of itself whether a part of it was covered", () => {
    for (const [raw, is] of [[`deploy --token ${PLAIN} --to live`, true], ["deploy --to live", false], ["", false]] as const) expect([raw, isCovered(masked(raw))]).toEqual([raw, is]);
    expect(isCovered(maskPage("write to a@b.invalid"))).toBe(true);
  });
  /** The place, a command with a secret there, and what is kept of it. */
  const PLACES: readonly (readonly [string, string, string])[] = [
    ["after an option, with a space", `deploy --token ${PLAIN} --to live`, "deploy --token [masked] --to live"],
    ["after an option, with =", `deploy --token=${PLAIN} --to live`, "deploy --token=[masked] --to live"],
    ["after --password", `login --password ${PLAIN} --user me`, "login --password [masked] --user me"],
    ["after an option of a longer name", `app --client-secret '${PLAIN} x' run`, "app --client-secret [masked] run"],
    ["after an option for a secret key", `app --secret-key ${PLAIN} run`, "app --secret-key [masked] run"],
    ["after an option with capitals", `app --clientSecret ${PLAIN} run`, "app --clientSecret [masked] run"],
    ["after an option for a passphrase", `app --passphrase ${PLAIN} run`, "app --passphrase [masked] run"],
    ["after an option cut by the line's end", `login --password\\\n ${PLAIN} now`, "login --password\\\n [masked] now"],
    ["an option in a command in quotes, with quotes of its own", `out="$(login --password "${PLAIN} x" --user me)"`, "out=\"$(login --password [masked] --user me)\""],
    ["curl's user in a command in quotes, with quotes of its own", `r="$(curl -s -u "me:${PLAIN}" https://host.invalid/a)"`, "r=\"$(curl -s -u [masked] https://host.invalid/a)\""],
    ["an option in backquotes in quotes, with quotes of its own", `out="\`login --password "${PLAIN} x" --user me\`"`, "out=\"`login --password [masked] --user me`\""],
    ["an option in backquotes in quotes, its quotes escaped", `out="\`login --password \\"a ${PLAIN}\\" --user me\`"`, "out=\"`login --password [masked] --user me`\""],
    ["an option in a command in quotes, two deep", `a="$(b "$(login --password "a ${PLAIN}")" c)"`, "a=\"$(b \"$(login --password [masked])\" c)\""],
    ["an option in backquotes in backquotes", `a=\`b \\\`login --password "a ${PLAIN}"\\\` c\``, "a=`b \\`login --password [masked]\\` c`"],
    ["an option in a command for another shell, its quotes escaped", `bash -c "login --password \\"a ${PLAIN}\\" --user me"`, "bash -c \"login --password [masked] --user me\""],
    ["an option in a variable's other value", `a="\${b:-$(login --password "a ${PLAIN}")}"`, "a=\"\${b:-$(login --password [masked])}\""],
    ["an option after a bracket inside a command", `a="$( (b); login --password "a ${PLAIN}")"`, "a=\"$( (b); login --password [masked])\""],
    ["an assignment from a command in quotes, with quotes of its own", `API_TOKEN="$(echo "a ${PLAIN}")" run`, "API_TOKEN=[masked] run"],
    ["an authorization header from a command, with quotes of its own", `curl -H "Authorization: Bearer $(echo "a ${PLAIN}")" https://host.invalid/a`, "curl -H \"Authorization: [masked]\" https://host.invalid/a"],
    ["an option in a command for another shell, in quotes side by side", `bash -c 'login --password '\\''a ${PLAIN}'\\'' b'`, "bash -c 'login --password '\\[masked]' b'"],
    ["an option in quotes", `login "--password" ${PLAIN} now`, "login \"--password\" [masked] now"],
    ["curl's user in quotes, its option with it", `curl "-ume:${PLAIN} x" https://host.invalid/a`, "curl \"-u[masked]\" https://host.invalid/a"],
    ["an assignment in quotes", `run -e "API_TOKEN=a ${PLAIN}" b`, "run -e \"API_TOKEN=[masked]\" b"],
    ["an assignment to a key in quotes", `run -e 'SIGNING_KEY=a ${PLAIN}' b`, "run -e 'SIGNING_KEY=[masked]' b"],
    ["an assignment whose name is in pieces", `export API"_TOKEN"="a ${PLAIN}"`, "export [masked]"],
    ["a header in quotes side by side", `curl -H "Authorization: token "'a ${PLAIN}' b`, "curl -H [masked] b"],
    ["after an option, in quotes that hold an escape", `login --password $'a\\'${PLAIN} b' now`, "login --password [masked] now"],
    ["after an option, on the next line", `login --password \\\n  ${PLAIN} now`, "login --password \\\n  [masked] now"],
    ["an option's value of several quotings", `login --password ab"${PLAIN} c"'d e' now`, "login --password [masked] now"],
    ["an authorization header", `curl -H "Authorization: token ${PLAIN}" https://host.invalid/a`, "curl -H \"Authorization: [masked]\" https://host.invalid/a"],
    ["an authorization header in single quotes", `curl -H 'authorization: Basic ${PLAIN}' https://host.invalid/a`, "curl -H 'authorization: [masked]' https://host.invalid/a"],
    ["an authorization header with no quotes", `curl -H Authorization:\\ Basic\\ ${PLAIN}`, "curl -H Authorization:[masked]"],
    ["a header named for a token", `curl -H "Private-Token: ${PLAIN}" https://host.invalid/a`, "curl -H \"Private-Token: [masked]\" https://host.invalid/a"],
    ["a bearer's value", "say Bearer abcdefghijklmnop", "say Bearer [masked]"],
    ["the password of an address", `git clone https://me:${PLAIN}@host.invalid/a.git`, "git clone https://me:[masked]@host.invalid/a.git"],
    ["the password of a database's address", `psql postgres://me:${PLAIN}@db.invalid/a`, "psql postgres://me:[masked]@db.invalid/a"],
    ["an address with a token for its user", `git clone https://${PLAIN}@host.invalid/a.git`, "git clone https://[masked]@host.invalid/a.git"],
    ["after curl's -u", `curl -u me:${PLAIN} https://host.invalid/a`, "curl -u [masked] https://host.invalid/a"],
    ["after curl's -u among other flags", `/usr/bin/curl -sSu me:${PLAIN} https://host.invalid/a`, "/usr/bin/curl -sSu [masked] https://host.invalid/a"],
    ["at curl's -u, with no space", `curl -ume:${PLAIN} https://host.invalid/a`, "curl -u[masked] https://host.invalid/a"],
    ["after curl's --user, past a redirection", `curl 2>&1 --user "me:${PLAIN}" https://host.invalid/a`, "curl 2>&1 --user [masked] https://host.invalid/a"],
    ["an assignment before a command", `API_TOKEN=${PLAIN} deploy`, "API_TOKEN=[masked] deploy"],
    ["an assignment of several quotings", `API_TOKEN=ab"${PLAIN} c" deploy`, "API_TOKEN=[masked] deploy"],
    ["an assignment whose value holds a mark of the shell", `PGPASSWORD='a;${PLAIN}' psql`, "PGPASSWORD=[masked] psql"],
    ["an assignment to a key", `SIGNING_KEY=${PLAIN} sign`, "SIGNING_KEY=[masked] sign"],
    ["an assignment to a key, of several quotings", `SIGNING_KEY=ab"${PLAIN} c" sign`, "SIGNING_KEY=[masked] sign"],
    ["an assignment to a password by its short name", `MYSQL_PWD=${PLAIN} mysql`, "MYSQL_PWD=[masked] mysql"],
    ["an assignment from a command", `GH_TOKEN=$(echo ${PLAIN}) gh pr list`, "GH_TOKEN=[masked] gh pr list"],
    ["an export", `export DB_PASSWORD="${PLAIN} x"; run`, "export DB_PASSWORD=[masked]; run"],
    ["the query of an address", `curl "https://host.invalid/a?page=2&access_token=${PLAIN}&b=1"`, "curl \"https://host.invalid/a?page=2&access_token=[masked]&b=1\""],
    ["a credential in the query of an address", `curl 'https://host.invalid/a?authorization=${PLAIN}&b=1'`, "curl 'https://host.invalid/a?authorization=[masked]&b=1'"],
    ["a key in the query of an address", `curl 'https://host.invalid/a?key=${PLAIN}&b=1'`, "curl 'https://host.invalid/a?key=[masked]&b=1'"],
    ["a signature in the query of an address", `curl 'https://host.invalid/a?X-Amz-Signature=${PLAIN}&b=1'`, "curl 'https://host.invalid/a?X-Amz-Signature=[masked]&b=1'"],
    ["a member of a JSON text, and what follows it with no blank", `curl -d '{"token":"${PLAIN} x","b":1}' https://host.invalid/a`, "curl -d '{\"token\":[masked]}' https://host.invalid/a"],
    ["a member of a JSON text with its quotes escaped", `curl -d "{\\"password\\": \\"${PLAIN} x\\", \\"b\\": 1}"`, "curl -d \"{\\\"password\\\": [masked], \\\"b\\\": 1}\""],
    ["a member of a JSON text that is a key", `curl -d '{"SIGNING_KEY": "${PLAIN}"}'`, "curl -d '{\"SIGNING_KEY\": [masked]}'"],
    ["a line of a here-document, after an apostrophe", `cat > a.env <<END\n# don't\nAPI_TOKEN=${PLAIN}\nport=1\nEND`, "cat > a.env <<END\n# don't\nAPI_TOKEN=[masked]\nport=1\nEND"],
    ["an assignment in lines of a command in quotes", `bash -c "API_TOKEN=${PLAIN}\nls -l"`, "bash -c [masked]\nls -l\""],
    ["an assignment whose value is of several lines", `API_TOKEN=a"b\n${PLAIN}" run`, "API_TOKEN=[masked] run"],
    ["a line of a command in quotes, after an apostrophe", `bash -c "# don't\nlogin --password 'a ${PLAIN}'"`, "bash -c \"# don't\nlogin --password [masked]"],
    ["an authorization header in a line of a here-document", `cat <<END\nAuthorization: Basic ${PLAIN}\nport: 1\nEND`, "cat <<END\nAuthorization: [masked]\nport: 1\nEND"],
    ["a line of a here-document with a colon", `cat <<END\npassword: ${PLAIN}\nport: 1\nEND`, "cat <<END\npassword: [masked]\nport: 1\nEND"],
    ["a command in a quoted text", `ssh box "curl -u me:${PLAIN} https://host.invalid && login --password ${PLAIN}"`, "ssh box \"curl -u [masked] https://host.invalid && login --password [masked]\""],
    ["a private key", `printf '%s' "-----BEGIN OPENSSH PRIVATE KEY-----\n${PLAIN}\n-----END OPENSSH PRIVATE KEY-----" > id`, "printf '%s' \"[masked]\" > id"],
    ["a private key with no end", `cat <<END\n-----BEGIN PRIVATE KEY-----\n${PLAIN}\n`, "cat <<END\n[masked]"],
  ];
  test.each(PLACES)("%s", (_, raw, kept) => {
    expect(masked(raw)).toBe(kept);
  });

  /** What stands before the place and, for some, after it. */
  const ROUND: readonly (readonly [string, string, string?])[] = [
    ["a comment with an apostrophe before it", "# don't\n"], ["an apostrophe in quotes before it", "echo \"don't\"; "], ["a quoted text before it", "echo 'a b' \"c d\" && "], ["an escaped quote before it", "echo \\\" \\'; "], ["a here-document before it", "cat <<END\nit's\nEND\n"],
    ["an apostrophe in the lines before and after it", "# don't\n", "\n# don't"], ["a pipe", "echo a | "], ["a line that goes on", "cd a && \\\n "],
  ];
  test.each(ROUND.map(([what, before, after = ""]) => [what, before, after] as const))("in each place, with %s", (_, before, after) => {
    for (const [place, raw] of PLACES) expect([place, masked(before + raw + after).includes(PLAIN)]).toEqual([place, false]);
  });

  /** Each way one command stands inside another, as it is written, with what of it the writer has to escape. */
  const escaped = (text: string, marks: RegExp): string => text.replace(marks, "\\$&");
  const INSIDE: readonly ((command: string) => string)[] = [
    (one) => `out=$(${one})`, (one) => `out="$(${one})"`, (one) => `a "b $(c; ${one}) d" e`, (one) => `( cd a && ${one} )`, (one) => `a "\${b:-$(${one})}"`, (one) => `a <(${one})`,
    (one) => `out=\`${escaped(one, /[\\`$]/g)}\``, (one) => `out="\`${escaped(escaped(one, /[\\`$]/g), /["]/g)}\`"`, (one) => `bash -c "${escaped(one, /[\\"`$]/g)}"`, (one) => `bash -c '${one.replaceAll("'", "'\\''")}'`,
  ];
  test("however deep the command stands, and in whatever", () => {
    const placed = [`login --password "a ${PLAIN}" --user me`, `curl -s -u "me:${PLAIN} b" https://host.invalid/a`, `API_TOKEN="a ${PLAIN}" run`, `curl -H "Authorization: token ${PLAIN}" b`, `login --password 'a "${PLAIN}' b`, `run -e "API_TOKEN=a ${PLAIN}" b`];
    const deep = (commands: readonly string[], levels: number): readonly string[] => (levels === 0 ? commands : deep(commands.flatMap((one) => INSIDE.map((put) => put(one))), levels - 1));
    expect(deep(PLACES.map(([, raw]) => raw), 1).filter((raw) => masked(raw).includes(PLAIN))).toEqual([]);
    for (const levels of [1, 2, 3]) expect(deep(placed, levels).filter((raw) => masked(raw).includes(PLAIN))).toEqual([]);
    expect(deep(placed, 3)).toHaveLength(6000);
  });

  test("deeper than anyone writes, all of it is covered", () => {
    let raw = `echo ${PLAIN}`;
    for (let i = 0; i < 30; i++) raw = `a $(${raw})`;
    expect(masked(raw)).toContain("a $(a $([masked])");
    expect(masked(raw)).not.toContain(PLAIN);
  });

  test("each line of a command in quotes is read by itself too, when an apostrophe stands before it", () => {
    expect(masked(`bash -c "# don't\nlogin --password \\"a b's ${PLAIN}\\""`)).toBe("bash -c \"# don't\nlogin --password [masked]");
  });

  test("it ends, however many texts are opened", () => {
    for (const opening of ["$(", "`", "\"", "'", "${", "\"$(", "\"`", "$'", "a $("]) {
      for (let depth = 1; depth < 50; depth++) for (const last of ["", " ", "a", "[", "[masked]"]) expect(masked(masked(`[${opening.repeat(depth)}${last}`))).toBe(masked(`[${opening.repeat(depth)}${last}`));
    }
    expect(masked(`[${"$(".repeat(21)}`)).toBe(`[${"$(".repeat(21)}`);
  });

  /** What a token looks like, by who gives it out, at the shortest the shell takes for one. */
  const SHAPES: readonly (readonly [string, string])[] = [
    ["a model's key", `sk-ant-${"a".repeat(13)}`], ["a service's key", `sk-${"b".repeat(21)}`],
    ...["p", "o", "u", "s", "r"].map((kind) => [`a code host's token, gh${kind}_`, `gh${kind}_${"c".repeat(20)}`] as const),
    ["a code host's long token", `github_pat_${"d".repeat(19)}`], ["a cloud's key", `AKIA${"E".repeat(16)}`],
    ...["a", "b", "p", "o", "s", "r"].map((kind) => [`a chat's token, xox${kind}-`, `xox${kind}-${"f".repeat(10)}`] as const),
    ["a web token", `eyJ${"g".repeat(9)}.${"h".repeat(8)}.${"i".repeat(8)}`], ["32 hexadecimal digits", "0a".repeat(16)],
  ];
  test.each(SHAPES)("%s, standing alone", (_, token) => {
    expect(masked(`send ${token} now`)).toBe("send [masked] now");
    expect(masked(`echo "a:${token}"`)).toBe("echo \"a:[masked]\"");
  });

  test("a command with no secret is kept as it was typed", () => {
    for (const raw of [
      "", "git push -u origin main", "sort -u a.txt | head -n 3", "curl -sS https://host.invalid/a?page=2 && docker run -u 1000:1000 a", "git fetch ssh://git@host.invalid/a.git",
      "git commit -m \"The key of a map, and a user's tokens\"", "ls --color=auto 2>&1", "PWD=/a OLDPWD=/b run", "docker login --password-stdin host", "curl a; sudo -u me ls", "curl a\nsudo -u me ls",
      "echo sk-short gho_short AKIA1 xoxb-1 1234567890abcdef", "deploy --token", "API_TOKEN= run", "git show 08aa47c7a", "echo bearer of news", "deploy --token; ls", "echo 'not ended",
    ]) expect(masked(raw)).toBe(raw);
  });

  test("masked text masked again is the same text, whatever stood in it", () => {
    const parts = ["--token", "TOKEN=", "password", ":", "=", "==", " ", "\n", "\\", "\"", "'", "`", "$(", ")", "&", ";", "a", "curl", "-u", "://", "@", "/", "?", "key=", "Bearer ", "0123456789abcdef".repeat(2), "[masked]", "Authorization:", "-----BEGIN PRIVATE KEY-----", "é", "[", "]", "{", "}", ",", "${", "$'", "\\\""];
    const { below: draw } = seeded(7);
    for (let i = 0; i < 20_000; i++) {
      const once = masked(Array.from({ length: 1 + draw(12) }, () => parts[draw(parts.length)]).join(""));
      expect(masked(once)).toBe(once);
    }
  });

  test("a long command costs no more than its length", () => {
    for (const part of ["a", "token", "token ", "TOKEN=", "--token ", "\"", "'\"", "$(", "://", "https://localhost:", "?key", "-----BEGIN PRIVATE KEY-----", "eyJ.", "eyJa.", "sk-", "authorization ", "authorization:", "\\", "curl -u ", "Bearer ", "`", "${", "\"$(", "\"`", "\\\"", "$'", "a(", "$(a \"b\") ", "TOKEN=$(", "'\\''", "\\\n", "\n", "a\n"]) {
      const before = performance.now();
      masked(part.repeat(Math.ceil(300_000 / part.length)));
      expect(`${part}: ${performance.now() - before < 2000}`).toBe(`${part}: true`);
    }
  });

  test("nor does one long name or one long run of marks", () => {
    for (const raw of [`${"token".repeat(60_000)}=a`, `${"token".repeat(60_000)}-=a`, `"${"token-".repeat(50_000)}: a"`, `a${"\\\\".repeat(150_000)}"b`, `"${"'".repeat(300_000)}"b`, `curl ${"/".repeat(300_000)}`, `--${"token".repeat(60_000)} a`]) {
      const before = performance.now();
      masked(raw);
      expect(`${raw.slice(0, 9)}: ${performance.now() - before < 2000}`).toBe(`${raw.slice(0, 9)}: true`);
    }
  });

  test("masked text may stand in a fact, and no other text may stand for it", () => {
    expectTypeOf(maskCommand).returns.toEqualTypeOf<MaskedText>();
    expectTypeOf<MaskedText>().toExtend<FactValue>();
    expectTypeOf<string>().not.toExtend<MaskedText>();
    expectTypeOf<RawText>().not.toExtend<MaskedText>();
  });

  describe("what the shell hides is hidden", () => {
    comparison<string, readonly string[]>({
      commit: FINAL_BUILD,
      load: ["payload/scripts/lib/handoff.sh"],
      // The first stands inside another function, so its own lines are taken from the file.
      ask: "eval \"$(sed -n '/^scrub_secrets() {/,/^}/p' \"$SHELL_TREE/payload/scripts/lib/walls.sh\")\"; printf '%s\\n' \"$1\" | scrub_secrets; echo ==; printf '%s\\n' \"$1\" | handoff_redact",
      inputs: [
        ...SHAPES.map(([, token]) => `send ${token} now`),
        "API_KEY=hunter-two run", "MY_TOKEN=hunter-two run", "A_SECRET=hunter-two run", "api_key = hunter-two", "access-key=hunter-two", "x secret=hunter-two", "the_password = hunter-two",
        "passwd=hunter-two", "token_value=hunter-two", "say Bearer hunter-two-hunter", "say bearer hunter-two-hunter",
      ],
      given: (raw) => ({ args: [raw] }),
      // Each word of the input that holds the secret and is not left as it was by one of the shell's two maskings.
      read: ({ out }) => [out.split("==\n").every((text) => text.includes("hunter-two") || SHAPES.some(([, token]) => text.includes(token))) ? "shown" : "hidden"],
      ours: (raw) => [masked(raw) === raw || masked(raw).includes("hunter-two") ? "shown" : "hidden"],
      fault: () => ["shown"],
    });
  });
});

// ---- the words of a command

describe("WORDS", () => {
  const read = (text: string): readonly (readonly Word[])[] => commandsOf(readOf(text)).commands.flatMap((one) => (one.is === "command" ? [one.words] : []));
  const words = (text: string): readonly (readonly string[])[] => read(text).map((command) => command.map((word) => word.text));

  const COMMANDS: readonly (readonly [string, string, readonly (readonly string[])[]])[] = [
    ["commands parted by each mark that ends one", "a b; c && d || e | f & g\nh", [["a", "b"], ["c"], ["d"], ["e"], ["f"], ["g"], ["h"]]],
    ["a redirection, which ends no command", "a 2>&1 b &> c <&3 d", [["a", "b", "d"]]],
    ["a group", "(a b) c", [["a", "b"], ["c"]]],
    ["quotes side by side", "a b\"c d\"'e f'g h", [["a", "b\"c d\"'e f'g", "h"]]],
    ["a command with quotes of its own", "a=\"$(b \"c d\" e)\" f", [["a=\"$(b \"c d\" e)\"", "f"]]],
    ["a command two deep, each with quotes of its own", "a=\"$(b \"$(c \")\" d)\" e)\" f", [["a=\"$(b \"$(c \")\" d)\" e)\"", "f"]]],
    ["an apostrophe between backquotes", "`a ' b` c", [["`a ' b`", "c"]]],
    ["a bracket inside a command", "a=$( (b) c) d", [["a=$( (b) c)", "d"]]],
    ["an escaped blank and an escaped quote", "a b\\ c \\\"d e", [["a", "b\\ c", "\\\"d", "e"]]],
    ["a line that goes on", "a \\\n b", [["a", "b"]]],
    ["a quote nothing closes", "a 'b c", [["a", "'b c"]]],
    ["a mark at the end", "a \\", [["a"]]],
    ["nothing", " ;\n", []],
  ];
  test.each(COMMANDS)("%s", (_, text, expected) => {
    expect(words(text)).toEqual(expected);
  });

  test("each word, and each character that is read of it, has its place", () => {
    const text = "ab c$(d 'e')\"f\\\"\"g";
    const [, word] = read(text)[0] ?? [];
    expect(word).toEqual({
      from: 3, to: 18, text: text.slice(3), read: { text: "c$(d 'e')f\"g", places: [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17] },
      holds: [{ by: "$(", from: 4, to: 12, read: { text: "d 'e'", places: [6, 7, 8, 9, 10] }, commands: commandsOf({ text: "d 'e'", places: [6, 7, 8, 9, 10] }), holds: [] }],
      closed: true,
    });
  });

  const READ: readonly (readonly [string, string, string])[] = [
    ["single quotes, as it stands", "'a \\\" b'", "a \\\" b"],
    ["double quotes, less one level", "\"a \\\"b\\\" \\$c \\d\\\ne\"", "a \"b\" $c \\de"],
    ["double quotes, of three the last two", "\"a \\\\\\\"b\"", "a \\\"b"],
    ["a command in double quotes, as it stands", "\"\\\" $(a \\\"b) \\\"\"", "\" $(a \\\"b) \""],
    ["backquotes in double quotes, less those of a quote", "\"`a \\\"b \\\\\\\"c \\`d`\"", "`a \"b \\\\\"c \\`d`"],
    ["an apostrophe in a variable's value in double quotes", "\"${a:-it's} b\"", "${a:-it's} b"],
    ["backquotes in no quotes, as it stands", "`a \\`b`", "`a \\`b`"],
    ["quotes that hold an escape", "$'a\\'b'", "a'b"],
    ["quotes side by side, as one text", "'a '\\''b'\\'", "a 'b'"],
    ["an escaped blank and a line that goes on", "a\\ b\\\nc", "a bc"],
    ["a quote nothing closes", "\"a b\\", "a b\\"],
  ];
  test.each(READ)("what is read of %s", (_, text, expected) => {
    expect(read(text).flat().map((word) => word.read.text)).toEqual([expected]);
    expect(read(text).flat().flatMap((word) => word.read.places.map((at) => text[at])).join("")).toBe(expected);
  });

  test.each([
    ["a command", "$(a \\\"b (c) \")\")", "$(", "a \\\"b (c) \")\""], ["a command between backquotes, less their own", "`a \\`b\\` \\\"c \\\\\\`d`", "`", "a `b` \\\"c \\`d"], ["a variable's value", "${a:-$(b \"}\")}", "${", "a:-$(b \"}\")"],
  ])("what a word holds of %s", (_, text, by, expected) => {
    expect(read(text).flat().flatMap(({ holds }) => holds.map((one) => [one.by, one.read.text]))).toEqual([[by, expected]]);
  });
});

// ---- the masking of a comment and of a here-document

describe("MASKED-TEXTS", () => {
  const TEXTS: readonly (readonly [string, string, string])[] = [
    ["a command put aside in a comment", `make # login --password ${PLAIN} --user me`, "make # login --password [masked] --user me"],
    ["a command put aside twice", `## # login --password "a ${PLAIN}"\nmake`, "## # login --password [masked]\nmake"],
    ["a comment in a command in quotes", `a="$(b # login --password ${PLAIN}\n)"`, "a=\"$(b # login --password [masked]\n)\""],
    ["a here-document for a shell", `bash <<END\nlogin --password "a ${PLAIN}" --user me\nEND\nmake`, "bash <<END\nlogin --password [masked] --user me\nEND\nmake"],
    ["a command of several lines in a here-document with an apostrophe", `bash <<'END'\n# don't\nbash -c "a\nlogin --password \\"b's ${PLAIN}\\" --user me"\nEND`, "bash <<'END'\n# don't\nbash -c \"a\nlogin --password [masked]\nEND"],
    ["a command of several lines after a comment with an apostrophe", `# don't\nbash -c "a\nlogin --password \\"b's ${PLAIN}\\" --user me"`, "# don't\nbash -c \"a\nlogin --password [masked]"],
    ["a command of several lines after a here-document with an apostrophe", `cat <<END\nit's\nEND\nbash -c "a\nlogin --password \\"b's ${PLAIN}\\" --user me"`, "cat <<END\nit's\nEND\nbash -c \"a\nlogin --password [masked]"],
    ["the word after an option, past a redirection", `curl -u 2>/dev/null me:${PLAIN} https://host.invalid/a`, "curl -u 2>/dev/null [masked] https://host.invalid/a"],
    ["a line of a text in quotes, after one with an apostrophe", `write $'it\\'s\\nlogin --password \\'a ${PLAIN}\\' --user me'`, "write $'it\\'s\\nlogin --password \\[masked] --user me'"],
    ["a here-string", `bash <<< "login --password '${PLAIN} a'"`, "bash <<< \"login --password [masked]\""],
    ["a list in braces and a pattern beside it", `login {a,b} *.txt --password ${PLAIN} $c ~/d`, "login {a,b} *.txt --password [masked] $c ~/d"],
  ];
  test.each(TEXTS)("%s", (_, raw, kept) => {
    expect(masked(raw)).toBe(kept);
  });
});

describe("MASKED-PAGE", () => {
  const TEXTS: readonly (readonly [what: string, text: string, kept: string])[] = [
    ["a mail address in a sentence", "ask ada.b+shop@shop.example.org, or nobody", "ask [masked], or nobody"],
    ["two in one line, one in angles", "Ada <ada@shop.invalid> and bo@shop.invalid.", "Ada <[masked]> and [masked]."],
    ["two that stand against each other", "ada@shop.invalid.b+c@shop.invalid+d@shop.invalid", "[masked].[masked]+[masked]"],
    ["one after a dot, a percent sign and a hyphen", ".ada@shop.invalid %bo@shop.invalid -c@shop.invalid", ".[masked] %[masked] -[masked]"],
    ["a secret beside one", `ada@shop.invalid token=${PLAIN}`, "[masked] token=[masked]"],
    ["a password in a web address, whose end looks like a mail address", `https://me:${PLAIN}@shop.invalid/a`, "https://me:[masked]@shop.invalid/a"],
    ["an address of git's", "git@shop.invalid:shop/shop.git", "[masked]:shop/shop.git"],
    ["a text with neither", "the total of 2@3 is a@b, src/bill.ts", "the total of 2@3 is a@b, src/bill.ts"],
  ];
  test.each(TEXTS)("%s", (_, text, kept) => {
    expect(String(maskPage(text))).toBe(kept);
    expect(String(maskPage(kept))).toBe(kept);
  });
  test("a command keeps a mail address, and a page covers whatever a command does", () => {
    expect(masked("git commit --author 'Ada <ada@shop.invalid>'")).toBe("git commit --author 'Ada <ada@shop.invalid>'");
    for (const secret of [`deploy --token ${PLAIN}`, `curl -u me:${PLAIN} https://host.invalid`]) expect(String(maskPage(secret))).toBe(masked(secret));
  });
  test("a long word with no address in it is read in time that grows as its length does", () => {
    const long = "z".repeat(200_000);
    expect(String(maskPage(long))).toBe(long);
  }, 2_000);
});

// ---- the digest

describe("DIGEST", () => {
  const EMPTY = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855";

  test("a document's digest is the SHA-256 of its bytes, as text or as bytes", () => {
    expect(String(digestOf(""))).toBe(EMPTY);
    expect(String(digestOf("abc"))).toBe("ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
    expect(digestOf(new TextEncoder().encode("é\n✓ 𝄞"))).toBe(digestOf("é\n✓ 𝄞"));
    expect(digestOf(Uint8Array.of(0xff))).not.toBe(digestOf(Uint8Array.of(0xfe)));
  });

  test("two texts that differ only in half a character have two digests", () => {
    const halves = ["a\ud800b", "a\ud801b", "a\udc00b", "a\ufffdb"];
    expect(new Set(halves.map((one) => digestOf(one))).size).toBe(4);
    expect(digestOf("a\ud801")).toBe(digestOf(Uint8Array.of(0x61, 0xed, 0xa0, 0x81)));
    expect(digestOf("\udfff")).toBe(digestOf(Uint8Array.of(0xed, 0xbf, 0xbf)));
  });

  test("a value's digest does not hang on the order its members were written in, and on all else it does", () => {
    const of = digestOfValue({ branch: "main", paths: ["a", "b"], deep: { b: 1, a: null } });
    expect(digestOfValue({ deep: { a: null, b: 1 }, paths: ["a", "b"], branch: "main" })).toBe(of);
    const others: readonly Json[] = [
      { branch: "main", paths: ["b", "a"], deep: { b: 1, a: null } }, { branch: "main", paths: ["a", "b"], deep: { b: "1", a: null } },
      { branch: "main", paths: ["a,b"], deep: { b: 1, a: null } }, { branch: "main", paths: ["a", "b"], deep: { b: 1 } }, ["a", "b"], { 0: "a", 1: "b" }, ["ab"], "ab", "\ud800", "\ud801", null, "null",
    ];
    expect(new Set([of, ...others.map((one) => digestOfValue(one))]).size).toBe(others.length + 1);
  });

  test("a digest can name a file", () => {
    expectTypeOf<Digest>().toExtend<import("../payload/ts/core/ids.ts").Id<string>>();
    expectTypeOf<string>().not.toExtend<Digest>();
  });
});

// ---- the order

describe("ORDER", () => {
  const bytewise = (a: string, b: string): number => Math.sign(Buffer.compare(Buffer.from(a), Buffer.from(b)));

  test("a list is in the order of its UTF-8 bytes, in each pair of texts", () => {
    const texts = ["", "a", "B", "aa", "ab", "T10", "T9", "é", "e", "z", "\ue000", "\uffee", "𝄞", "𝄟", "a𝄞", "a\ue000", "a𝄞b", "✓", "\u{10ffff}"];
    for (const a of texts) for (const b of texts) expect([a, b, Math.sign(byBytes(a, b))]).toEqual([a, b, bytewise(a, b)]);
  });

  test("it sorts", () => {
    expect(["é", "b", "𝄞", "B", "\uffee", "a"].sort(byBytes)).toEqual(["B", "a", "b", "é", "\uffee", "𝄞"]);
  });
});

// ---- the JSON bionic writes

describe("JSON", () => {
  const entry = { format: "run-events", version: 1, text: "two\nlines \u2028 é \"q\"", none: null, list: [1, true], of: {} };

  test("a record's entry is one line that ends, its members in the order they were written", () => {
    expect(jsonLine(entry)).toBe(`{"format":"run-events","version":1,"text":"two\\nlines \u2028 é \\"q\\"","none":null,"list":[1,true],"of":{}}\n`);
    expect(jsonLine({ text: "\ud800" })).toBe("{\"text\":\"\\ud800\"}\n");
  });

  test("a file of one value is laid out with two spaces and ends its last line", () => {
    expect(jsonFile({ format: "settings", share: 80 })).toBe("{\n  \"format\": \"settings\",\n  \"share\": 80\n}\n");
  });

  test("what is read back is what was written", () => {
    for (const text of [jsonLine(entry), jsonFile(entry)]) expect(JSON.parse(text) as unknown).toEqual(entry);
  });

  test("a number JSON has no form for is a fault, and is not written as null", () => {
    for (const number of [NaN, Infinity, -Infinity]) {
      expect(() => jsonLine({ at: [number] })).toThrow("no form");
      expect(() => jsonFile(number)).toThrow("no form");
      expect(() => digestOfValue({ number })).toThrow("no form");
    }
  });

  test("a value JSON would drop does not compile", () => {
    expectTypeOf<{ readonly a: undefined }>().not.toExtend<Json>();
    expectTypeOf<{ readonly a: () => number }>().not.toExtend<Json>();
    expectTypeOf<{ readonly a?: string; readonly b: readonly string[] }>().toExtend<Json>();
  });
});

// ---- the columns a text takes

describe("COLUMNS", () => {
  const WIDTHS: readonly (readonly [string, number])[] = [
    ["", 0], ["plan", 4], ["é", 1], ["e\u0301", 1], ["a\u20dd", 1], ["✓ ✗ – — …", 9], ["→ • · § × ≥ “ ”", 15], ["✅", 2], ["⬜", 2], ["❔", 2], ["➖", 2], ["✖️", 2], ["✖", 1],
    ["日本", 4], ["한국", 4], ["Ａ", 2], ["👩‍👩‍👧", 2], ["🇫🇷", 2], ["1️⃣", 2], ["a\u200bb", 2], ["𝄞", 1],
  ];
  test.each(WIDTHS)("%p takes %d", (text, columns) => {
    expect(columnsOf(text)).toBe(columns);
  });

  describe("the shell's own marks take what the shell counts for them", () => {
    comparison<string, number>({
      commit: FINAL_BUILD,
      load: ["payload/scripts/lib/width.sh"],
      ask: "bionic_cols \"$1\"",
      inputs: ["", "plan", "✓ ✗ – — …", "→ • · § × ≥ “ ”", "✅ landed", "⬜ ❔ ➖ ✖️ over"],
      given: (text) => ({ args: [text] }),
      read: ({ out }) => Number(out),
      ours: columnsOf,
      fault: (text) => text.length,
    });
  });
});

// ---- a span of time read from its words

describe("SPAN", () => {
  const seconds = (words: string): number | undefined => {
    const span = parseSpan(words);
    return span.ok ? span.value : undefined;
  };
  const SPANS: readonly (readonly [string, number | undefined])[] = [
    ["90s", 90], ["30m", 1800], ["1h", 3600], ["~6m", 360], ["5 min", 300], ["15 MINUTES", 900], ["1h 30m", 5400], ["2 hours 5 minutes", 7500], ["30–40 minutes", 2400], ["30-40 minutes", 2400],
    ["40-30 minutes", 2400], ["90 to 150 minutes", 9000], ["about 20 mins, at most", 1200], ["every 08 min", 480], ["1h30m.", 5400], ["5 min\n", 300],
    ["", undefined], ["soon", undefined], ["5", undefined], ["0m", undefined], ["1.5h", undefined], ["2 - 1h 30m", undefined], ["2-1h 30m", undefined], ["5\nmin", undefined], ["30 — 40 min", 2400], ["5m 6m", undefined], ["5 min of 7", undefined], ["5 metres", undefined], ["-", undefined], ["5m6", undefined],
  ];
  test.each(SPANS)("%p is %p seconds", (words, expected) => {
    expect(seconds(words)).toBe(expected);
  });

  test("a span that is none says so and nothing else", () => {
    expect(parseSpan("soon")).toEqual({ ok: false, error: { why: "not-one-span" } });
    expect(seconds(`${"9".repeat(30)}h`)).toBeUndefined();
  });

  test("in minutes a span is whole ones, and one that has begun counts as one", () => {
    expect(["1s", "60s", "61s", "90s", "2h 5m"].map((words) => valueOf(parseMinutes(words)))).toEqual([1, 1, 2, 2, 125]);
    expect(parseMinutes("soon")).toEqual(parseSpan("soon"));
  });

  describe("the shell reads the same", () => {
    const PARTS = ["0", "1", "5", "08", "30", "90", "150", "h", "hr", "hours", "m", "min", "mins", "minutes", "s", "secs", "second", " ", " ", " ", "-", "–", "—", "to", "~", ",", ".", "M", "H", "a", "x", "\n", "\t", "about", "("];
    const { below: draw } = seeded(11);
    const made = Array.from({ length: 900 }, () => Array.from({ length: 2 + draw(8) }, () => PARTS[draw(PARTS.length)]).join(""));
    const near = Array.from({ length: 600 }, () => {
      const of = (...list: readonly string[]): string => list[draw(list.length)] ?? "";
      return [of("", "", "~", "about ", "2-", "2 - ", "1.", "3 "), of("1", "08", "30"), of("", "", " to 40", "-20", " – 45", "—45", "h 15", " hours 5 "), of("", " "), of("m", "min", "minutes", "h", "s", "Sec", "hrs"), of("", "", ".", ", or so", " 5", "\nmore", "s")].join("");
    });
    comparison<string, number | undefined>({
      commit: FINAL_BUILD,
      load: ["payload/scripts/lib/observe.sh"],
      ask: "parse_seconds \"$1\"",
      inputs: [...SPANS.map(([words]) => words), ...made, ...near],
      given: (words) => ({ args: [words] }),
      read: ({ out, rc }) => (rc === 0 ? Number(out) : undefined),
      ours: seconds,
      fault: (words) => seconds(words.replace("-", " ")),
    });
  });
});

// ---- the blanks

describe("BLANK", () => {
  test.each(["", " ", "\t", "\n", " \r\n ", "\v\f", "\u00a0", "\u3000 "])("%j says nothing", (words) => {
    expect(isBlank(words)).toBe(true);
  });

  test.each(["a", " a ", "-", "\n.\n", "0"])("%j says something", (words) => {
    expect(isBlank(words)).toBe(false);
  });

  test("a line feed, and a blank that does not break, stay in a line that is trimmed and say nothing by themselves", () => {
    expect(["\n", "\u00a0"].map((words) => [trimmed(words), isBlank(words)])).toEqual([["\n", true], ["\u00a0", true]]);
  });
});

// ---- a number with its word

describe("COUNTED", () => {
  test("one thing has its own word, and none and several share the other, which is the first with an s where it is not given", () => {
    expect([0, 1, 2].map((number) => counted(number, "file"))).toEqual(["0 files", "1 file", "2 files"]);
    expect([0, 1, 2].map((number) => counted(number, "sentence is", "sentences are"))).toEqual(["0 sentences are", "1 sentence is", "2 sentences are"]);
  });
});

// ---- the paragraphs

describe("PARAGRAPHS", () => {
  test("each sentence of an answer stands by itself, in the order given, and one alone is as it was", () => {
    expect(paragraphs(["One.", "Two,\non two lines.", "Three."])).toBe("One.\n\nTwo,\non two lines.\n\nThree.");
    expect([paragraphs(["One."]), paragraphs([])]).toEqual(["One.", ""]);
  });
});

// ---- the lists

describe("LISTS", () => {
  test("names in a sentence have a comma between them, and “and” before the last", () => {
    for (const [names, said] of [[[], ""], [["T1"], "T1"], [["T1", "T2"], "T1 and T2"], [["T1", "T2", "T3"], "T1, T2 and T3"]] as const) expect([names, together(names)]).toEqual([names, said]);
  });
});

// ---- the paths

describe("PATHS", () => {
  test("the number a text ends in, by its digits alone", () => {
    for (const [text, number] of [["T12", 12], ["7", 7], ["3-10", 10], ["T-09", 9], ["", 0], ["T", 0], ["12a", 0]] as const) expect([text, endNumber(text)]).toEqual([text, number]);
  });
  test("a path that goes up at any place climbs", () => {
    for (const path of ["..", "../a", "a/..", "a/../b", "/a/../b", "a//../b", "./.."]) expect({ path, climbs: climbs(path) }).toEqual({ path, climbs: true });
  });
  test("two dots within a name do not, and nor does a folder that means itself", () => {
    for (const path of ["", "a", "/a/b", "./a/.", "a..b", "..a/b", "a../b", "a/...", "a/.. /b"]) expect({ path, climbs: climbs(path) }).toEqual({ path, climbs: false });
  });
  test("a path lies under a folder by its whole name, and within it too where it is the folder", () => {
    for (const [folder, path, under, within] of [
      ["/a", "/a/b", true, true], ["/a", "/a", false, true], ["/a", "/ab", false, false], ["/a/b", "/a", false, false], ["/a/", "/a/b", true, true], ["/a/", "/a", false, false], ["/", "/a", true, true], ["/", "/", false, true], ["a", "a/b", true, true], ["a", "b/a/b", false, false],
    ] as const) expect([folder, path, isUnder(folder, path), isWithin(folder, path)]).toEqual([folder, path, under, within]);
  });
  test("the name in a path is its last part, and a path that ends in a slash has none", () => {
    for (const [path, name] of [["a.md", "a.md"], ["/a/b c.md", "b c.md"], ["a//b", "b"], ["a/.b", ".b"], ["a/", ""], ["", ""]] as const) expect({ path, name: nameIn(path) }).toEqual({ path, name });
  });
  test("a path lies in the folder before its last part, and the top in itself", () => {
    for (const [path, folder] of [["/a/b.ts", "/a"], ["/a", "/"], ["/", "/"], ["/a b/..", "/a b"]] as const) expect([path, folderOf(path)]).toEqual([path, folder]);
  });
  test("a file goes by its name alone in one folder, and elsewhere by its path", () => {
    for (const [named, path] of [["a.sh", "t/a.sh"], ["./a.sh", "a.sh"], ["././a.sh", "a.sh"], ["s/b/a.sh", "s/b/a.sh"], ["t/a.sh", "t/a.sh"], [".a/b", ".a/b"]] as const) expect([named, goingBy(named, "t")]).toEqual([named, path]);
  });
  test("a path unfolded by its text goes up no more, and never over the top", () => {
    for (const [path, is] of [["/a/../b", "/b"], ["/a/b/../../c/./d", "/c/d"], ["/../../a", "/a"], ["/a//b/", "/a/b"], ["/a/..", "/"], ["/a/...", "/a/..."]] as const) expect([path, unfolded(path)]).toEqual([path, is]);
  });
});

// ---- a commit

describe("SHORT-COMMIT", () => {
  test("a commit is shown by its first twelve characters, and nothing as nothing", () => {
    expect([short("0123456789abcdef0123456789abcdef01234567"), short("")]).toEqual(["0123456789ab", ""]);
  });
});

// ---- a word of a command

describe("SHELL-WORD", () => {
  test("a text stands in a command as one word, and the shell reads it back as it is", () => {
    for (const text of ["a b", "", "it's", "'", "a;b", "a # b", "#", "a\nb", "$(a) `b` $c", "\\", "a\\'b", "~", "*", "{a,b}", "=ls", "!a", "é", "a\tb", "&", "\"a\""]) {
      const { commands } = commandsOf(readOf(`run ${shellWord(text)} after`));
      expect(commands.map((one) => (one.is === "command" ? one.words.map(({ read, holds }) => [read.text, holds.length]) : one))).toEqual([[["run", 0], [text, 0], ["after", 0]]]);
      expect(shellWord(text)).toStartWith("'");
    }
  });
  test("one that the shell reads as it is stands without quotes", () => {
    for (const text of ["a", "/a/b-c_d.ts", "--name=a", "refs/heads/a:refs/heads/a", "a@b", "50%", "a+b", "1,2"]) expect(shellWord(text)).toBe(text);
  });
  test("a command that is typed has each of its words as one, and begins the next part only where the one before ended well", () => {
    expect(typedIn([["sh", "-c", "run && more"]])).toBe("sh -c 'run && more'");
    expect(typedIn([["bash", "a b.sh"], ["sh", "-c", "it's"], ["run", ";"]])).toBe("bash 'a b.sh' && sh -c 'it'\\''s' && run ';'");
  });
});

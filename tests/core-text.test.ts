// The masking of a command's text, and the helpers for text with their list. What the shell at the final build already does,
// which is to mask a secret and to read a span of time, is held to the shell itself.
import "./preload.ts";
import { describe, expect, expectTypeOf, test } from "bun:test";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import type { RawText } from "../payload/ts/core/calls.ts";
import type { FactValue } from "../payload/ts/core/rule.ts";
import { maskCommand, type MaskedText } from "../payload/ts/core/mask.ts";
import { columnsOf } from "../payload/ts/core/text/columns.ts";
import { type Digest, digestOf, digestOfValue } from "../payload/ts/core/text/digest.ts";
import { type Json, jsonFile, jsonLine } from "../payload/ts/core/text/json.ts";
import { byBytes } from "../payload/ts/core/text/order.ts";
import { parseSpan } from "../payload/ts/core/text/span.ts";
import { FINAL_BUILD } from "../tools/ts/recorded.ts";
import { ROOT } from "../tools/ts/sandbox.ts";
import { comparison } from "./compare/tool.ts";

/** A text by its bytes as a number that is the same on every run: no test draws by chance. */
function drawn(seed: number): (below: number) => number {
  let state = seed;
  return (below) => {
    state = (Math.imul(state, 1_103_515_245) + 12_345) >>> 0;
    return (state >>> 8) % below;
  };
}

// ---- the masking

const masked = (raw: string): string => maskCommand({ raw });
/** A value no pattern knows by its shape: only the place it stands in gives it away. */
const PLAIN = "hunter-two";

describe("MASKED", () => {
  /** The place, a command with a secret there, and what is kept of it. */
  const PLACES: readonly (readonly [string, string, string])[] = [
    ["after an option, with a space", `deploy --token ${PLAIN} --to live`, "deploy --token [masked] --to live"],
    ["after an option, with =", `deploy --token=${PLAIN} --to live`, "deploy --token=[masked] --to live"],
    ["after --password", `login --password ${PLAIN} --user me`, "login --password [masked] --user me"],
    ["after an option of a longer name", `app --client-secret '${PLAIN} x' run`, "app --client-secret [masked] run"],
    ["after an option for a secret key", `app --secret-key ${PLAIN} run`, "app --secret-key [masked] run"],
    ["after an option with capitals", `app --clientSecret ${PLAIN} run`, "app --clientSecret [masked] run"],
    ["after an option for a passphrase", `app --passphrase ${PLAIN} run`, "app --passphrase [masked] run"],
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
    ["a member of a JSON text", `curl -d '{"token":"${PLAIN} x","b":1}' https://host.invalid/a`, "curl -d '{\"token\":[masked],\"b\":1}' https://host.invalid/a"],
    ["a member of a JSON text with its quotes escaped", `curl -d "{\\"password\\": \\"${PLAIN} x\\", \\"b\\": 1}"`, "curl -d \"{\\\"password\\\": [masked], \\\"b\\\": 1}\""],
    ["a member of a JSON text that is a key", `curl -d '{"SIGNING_KEY": "${PLAIN}"}'`, "curl -d '{\"SIGNING_KEY\": [masked]}'"],
    ["a line of a here-document, after an apostrophe", `cat > a.env <<END\n# don't\nAPI_TOKEN=${PLAIN}\nport=1\nEND`, "cat > a.env <<END\n# don't\nAPI_TOKEN=[masked]\nport=1\nEND"],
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
    ["an apostrophe in the lines before and after it", "# don't\n", "\n# don't"], ["an opened group", "( cd a && "], ["a command whose output is taken", "x=$(", ")"], ["a command whose output is taken by old marks", "x=`", "`"], ["a pipe", "echo a | "], ["a line that goes on", "cd a && \\\n "],
  ];
  test.each(ROUND.map(([what, before, after = ""]) => [what, before, after] as const))("in each place, with %s", (_, before, after) => {
    for (const [place, raw] of PLACES) expect([place, masked(before + raw + after).includes(PLAIN)]).toEqual([place, false]);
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
    const parts = ["--token", "TOKEN=", "password", ":", "=", "==", " ", "\n", "\\", "\"", "'", "`", "$(", ")", "&", ";", "a", "curl", "-u", "://", "@", "/", "?", "key=", "Bearer ", "0123456789abcdef".repeat(2), "[masked]", "Authorization:", "-----BEGIN PRIVATE KEY-----", "é"];
    const draw = drawn(7);
    for (let i = 0; i < 20_000; i++) {
      const once = masked(Array.from({ length: 1 + draw(12) }, () => parts[draw(parts.length)]).join(""));
      expect(masked(once)).toBe(once);
    }
  });

  test("a long command costs no more than its length", () => {
    for (const part of ["a", "token", "token ", "TOKEN=", "--token ", "\"", "'\"", "$(", "://", "https://localhost:", "?key", "-----BEGIN PRIVATE KEY-----", "eyJ.", "eyJa.", "sk-", "authorization ", "authorization:", "\\", "curl -u ", "Bearer "]) {
      const before = performance.now();
      masked(part.repeat(Math.ceil(300_000 / part.length)));
      expect(`${part}: ${performance.now() - before < 2000}`).toBe(`${part}: true`);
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

  test("letters, marks and signs of every script take what Bun says a terminal gives them", () => {
    const differ: string[] = [];
    for (let code = 0x20; code < 0x3_0000; code++) {
      const char = String.fromCodePoint(code);
      // Three letters Bun holds for marks.
      if (/[\u0980\u0c80\u0d3a]/u.test(char)) continue;
      if (!/[\p{L}\p{N}\p{P}\p{Sm}\p{Sc}\p{Emoji_Presentation}]/u.test(char)) continue;
      if (columnsOf(char) !== Bun.stringWidth(char)) differ.push(`${code.toString(16)} ${char} ${Bun.stringWidth(char)}`);
    }
    expect(differ).toEqual([]);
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

  describe("the shell reads the same", () => {
    const PARTS = ["0", "1", "5", "08", "30", "90", "150", "h", "hr", "hours", "m", "min", "mins", "minutes", "s", "secs", "second", " ", " ", " ", "-", "–", "—", "to", "~", ",", ".", "M", "H", "a", "x", "\n", "\t", "about", "("];
    const draw = drawn(11);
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

// ---- the list beside the folder

describe("LIST", () => {
  const FOLDER = "payload/ts/core/text";
  const TOOLS = /\b(?:awk|sed|grep|tr|jq|perl|printf|cut|sort|wc|cksum|shasum|bash|shell|tool)\b/i;
  interface Listed {
    readonly helper: string;
    readonly file: string;
    readonly need: string;
  }
  function listed(): readonly Listed[] {
    return readFileSync(join(ROOT, FOLDER, "LIST.tsv"), "utf8").split("\n").filter((line) => line !== "" && !line.startsWith("#")).map((line) => {
      const [helper = "", file = "", need = "", ...more] = line.split("\t");
      if (need === "" || more.length > 0) throw new Error(`a line of the list has not three columns: ${line}`);
      return { helper, file, need };
    });
  }
  /** Every function a file of the folder gives out, with its file. */
  async function standing(): Promise<readonly string[]> {
    const files = readdirSync(join(ROOT, FOLDER)).filter((name) => name.endsWith(".ts"));
    const all = await Promise.all(files.map(async (file) => {
      const given: Readonly<Record<string, unknown>> = await import(join(ROOT, FOLDER, file));
      return Object.keys(given).map((name) => `${name} in ${file}`);
    }));
    return all.flat();
  }
  function faults(list: readonly Listed[], helpers: readonly string[]): readonly string[] {
    const names = list.map(({ helper, file }) => `${helper} in ${file}`);
    return [
      ...helpers.filter((one) => !names.includes(one)).map((one) => `${one}: stands in the folder and not in the list`),
      ...names.filter((one) => !helpers.includes(one)).map((one) => `${one}: stands in the list and not in the folder`),
      ...names.filter((one, i) => names.indexOf(one) !== i).map((one) => `${one}: stands in the list twice`),
      ...list.filter(({ need }) => TOOLS.test(need)).map(({ helper, file }) => `${helper} in ${file}: its need is what a tool does`),
    ];
  }

  test("each helper of the folder is in the list, with a need of bionic's", async () => {
    expect(listed().length).toBeGreaterThan(0);
    expect(faults(listed(), await standing())).toEqual([]);
  });

  test("a helper that is not in the list is found, and so is a line with no helper, a line twice and a tool for a need", async () => {
    const helpers = await standing();
    expect(faults(listed(), [...helpers, "trimmed in trim.ts"])).toEqual(["trimmed in trim.ts: stands in the folder and not in the list"]);
    expect(faults(listed().slice(1), helpers)).toEqual([`${listed()[0]?.helper} in ${listed()[0]?.file}: stands in the folder and not in the list`]);
    expect(faults([...listed(), { helper: "trimmed", file: "trim.ts", need: "a name a person typed" }], helpers)).toEqual(["trimmed in trim.ts: stands in the list and not in the folder"]);
    expect(faults([...listed(), ...listed().slice(0, 1)], helpers)).toHaveLength(1);
    expect(faults(listed().map((one) => ({ ...one, need: "what sed does to a line" })), helpers)).toHaveLength(listed().length);
  });
});

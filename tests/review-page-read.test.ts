// The page a reviewer writes, read into what its lines say: as the shell reads it, and only as it stood when it was recorded.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { failed, succeeded } from "../payload/ts/core/result.ts";
import { digestOf } from "../payload/ts/core/text/digest.ts";
import { criterionResultIn } from "../payload/ts/domain/evidence/criterion.ts";
import { causeFault, type NamesOnAPage, type ReviewAsRead, reviewAsRead } from "../payload/ts/domain/evidence/review-page.ts";
import { readingsIn, readReviewPage } from "../payload/ts/formats/documents/review-page.ts";
import { FINAL_BUILD, fileAt, filesAt } from "../tools/ts/recorded.ts";
import { comparison } from "./compare/tool.ts";
import { bytesOf, idOf } from "./formats/samples.ts";
import { type Draws, some } from "./support/seeded.ts";

const AS_WRITTEN: NamesOnAPage = { commitOf: () => null, fileOf: (written) => written, tests: [] };
const PAGE = `reviewed: aaaa111..BBBB222 the whole
question:  evidence
result: flag
scope: whole
check: names PASS each is one \tword
check: bare
call: D4 FAIL no reason was there
causes: 2
cause: 1 S2 on The judge reads an old page
met-by: 1 whoever edits a page
by-mistake: 1 yes
sentence: 1 A review counts that nobody wrote.
shown: 1 bash tests/a.sh | head
refutes: 1 AC-1.1, AC-1.2
restates: 1 record/wave-09/critic.md#3 once more
finding: 1 src/a.ts:12 it reads the file
finding: 1 - and in no file
cause: 2 S4 off
findings: 3
priority: 1 P2

| AC | verdict | why |
|---|---|---|
| AC-1.1 | REFUTED | \`tests/a.test.ts\` § DIG-MORE |
| AC-1.1 | CONFIRMED | said again |
| AC-1.2 | confirmed, by tests/a.test.ts § DIG | same log |
AC-1.2: REFUTED
AC-1.3: UNVERIFIABLE nobody ran it
`;
const LATER = `reviewed: bbbb222..cccc333
question: evidence
result: pass
scope: piece
causes: 0
`;

describe("READ", () => {
  test("each line by its label, and what is said of a criterion once", () => {
    expect(readingsIn(`# A page\nresult: fail\n${PAGE}`)).toEqual([{
      range: { from: "aaaa111", to: "bbbb222" },
      head: [{ name: "question", says: "evidence" }, { name: "result", says: "flag" }, { name: "scope", says: "whole" }],
      answers: [
        { of: "check", id: "names", answer: "PASS", reason: "each is one \tword" }, { of: "check", id: "bare", answer: "", reason: "" },
        { of: "call", id: "D4", answer: "FAIL", reason: "no reason was there" },
      ],
      criterionResults: [
        { criterion: "AC-1.1", says: "REFUTED", line: "| AC-1.1 | REFUTED | `tests/a.test.ts` § DIG-MORE |" },
        { criterion: "AC-1.2", says: "confirmed, by tests/a.test.ts § DIG", line: "| AC-1.2 | confirmed, by tests/a.test.ts § DIG | same log |" },
        { criterion: "AC-1.3", says: "UNVERIFIABLE nobody ran it", line: "AC-1.3: UNVERIFIABLE nobody ran it" },
      ],
      counts: ["2"],
      causes: [{ cause: "1", severity: "S2", reach: "on", title: "The judge reads an old page" }, { cause: "2", severity: "S4", reach: "off", title: "" }],
      places: [{ cause: "1", place: "src/a.ts:12", seen: "it reads the file" }, { cause: "1", place: "-", seen: "and in no file" }],
      parts: [
        { cause: "1", name: "met-by", says: "whoever edits a page" }, { cause: "1", name: "by-mistake", says: "yes" },
        { cause: "1", name: "sentence", says: "A review counts that nobody wrote." }, { cause: "1", name: "shown", says: "bash tests/a.sh | head" },
        { cause: "1", name: "refutes", says: "AC-1.1" }, { cause: "1", name: "refutes", says: "AC-1.2" },
        { cause: "1", name: "restates", says: "record/wave-09/critic.md#3" },
      ],
      older: ["findings: 3", "priority: 1 P2"],
    }]);
  });

  test("a range is two names with two dots between them, and a line with none names no range", () => {
    const rangeOf = (words: string) => readingsIn(`reviewed: ${words}\n`).map(({ range }) => range);
    expect(["a1..b2", "a1...b2", "a1", "..b2", "a1..", ""].map(rangeOf)).toEqual([[{ from: "a1", to: "b2" }], [{ from: "a1", to: "b2" }], [null], [null], [null], [null]]);
  });
  test("a page that no line opens has no reading", () => {
    expect([readingsIn(""), readingsIn("question: evidence\nreviewed:a1..b2\n")]).toEqual([[], []]);
  });

  test("of two readings the later one's lines count, with both ranges, and what its names stand for is filled in", () => {
    const names: NamesOnAPage = {
      commitOf: (written) => (written === "bbbb222" ? idOf("commit", "b".repeat(40)) : null), fileOf: (written) => `/docs/${written}`,
      tests: [{ file: "tests/a.test.ts", title: "DIG" }, { file: "tests/a.test.ts", title: "DIG-MORE" }],
    };
    const read = reviewAsRead("/docs/record/a.md", readingsIn(PAGE), names);
    expect(read?.criterionResults.map(({ criterion, test }) => [criterion, test?.title ?? null])).toEqual([["AC-1.1", "DIG-MORE"], ["AC-1.2", "DIG"], ["AC-1.3", null]]);
    expect(read?.parts.at(-1)).toEqual({ cause: "1", name: "restates", says: "/docs/record/wave-09/critic.md#3" });
    const both = reviewAsRead("/docs/record/a.md", readingsIn(PAGE + LATER), names);
    expect(both).toMatchObject({
      file: "/docs/record/a.md", head: [{ says: "evidence" }, { says: "pass" }, { says: "piece" }], causes: [], criterionResults: [],
      ranges: [{ from: { written: "aaaa111", commit: null }, to: { written: "bbbb222", commit: "b".repeat(40) } }, { from: { commit: "b".repeat(40) }, to: { written: "cccc333" } }],
    });
    expect(reviewAsRead("/a.md", [], names)).toBeNull();
  });
});

describe("DIGEST", () => {
  const counted = (text: string, digest = digestOf(text)) => {
    const read = readReviewPage(succeeded(bytesOf(text)), digest);
    return read.ok ? (read.value.found ? read.value.value.length : "absent") : read.error.how;
  };
  test("a page is read whole by its own digest, and as it stood before a later reading by the digest it then had", () => {
    expect(counted(PAGE + LATER)).toBe(2);
    for (const between of ["", "\n", "\n \n\n"]) expect([between, counted(PAGE + between + LATER, digestOf(PAGE))]).toEqual([between, 1]);
  });
  test("one that was changed in what it then held, or went on otherwise, is not that page", () => {
    for (const text of [PAGE.replace("S2", "S4") + LATER, `${PAGE}a word more\n${LATER}`, `${PAGE}a word more\n`, PAGE.slice(0, -1), ""]) expect(counted(text, digestOf(PAGE))).toBe("not-its-name");
  });
  test("no page, one that is no text, and one that could not be read are three answers", () => {
    expect(readReviewPage(succeeded(null), digestOf(PAGE))).toEqual(succeeded({ found: false }));
    expect(readReviewPage(succeeded(new Uint8Array([0xff])), digestOf(PAGE))).toMatchObject({ ok: false, error: { why: "damaged", how: "not-text" } });
    expect(readReviewPage(failed("refused"), digestOf(PAGE))).toEqual(failed("refused"));
  });
});

// ---- beside the shell

const LINES = [
  "cause: 1 S1 on The first", "cause: 1 S2 off The first", "cause: 2 S3 on The  second\tone ", "cause: 2 S9 on The second", "cause: 2 S3 in The second", "cause: 02 S3 on x", "cause: 3 S4 off", "cause: x",
  "finding: 1 src/a.ts:12 seen here", "finding: 1 src/b.ts:3 and here", "finding: 1 - nowhere", "finding: 2 - nowhere", "finding: 2 src/c.ts:9", "finding: 2 src/c.ts seen", "finding: 2 S3 off src/c.ts:9 seen", "finding: 4 - of none",
  "met-by: 1 whoever digs", "met-by: 2 whoever digs", "met-by: 2", "by-mistake: 1 yes", "by-mistake: 2 no", "by-mistake: 2 perhaps", "sentence: 1 It falls in.", "sentence: 2 It falls out.", "shown: 1 bash a.sh", "shown: 2 bash b.sh",
  "restates: 1 record/a.md#2 more", "restates: 2 record/a.md#1", "refutes: 1 AC-1.1, AC-1.2", "refutes: 2 AC-1.1", "refutes: 3", "causes: 1", "causes: 2", "causes: two", "findings: 1",
  "```", "", "text", "# A heading", " cause: 1 S1 on moved in",
];
/** Every line a sound page of two causes has, of which a made page may lack some, and have others. */
const SOUND = [
  "causes: 2", "cause: 1 S2 on The first", "cause: 2 S4 off The second", "finding: 1 src/a.ts:12 seen here", "finding: 2 - nowhere", "met-by: 1 whoever digs", "met-by: 2 whoever digs", "by-mistake: 1 yes", "by-mistake: 2 no",
  "sentence: 1 It falls in.", "sentence: 2 It falls out.", "shown: 1 bash a.sh",
];
const VERDICT_LINES = [
  "| AC | verdict | why |", "| Verdict | AC |", "|---|---|---|", "| AC-1.1 | CONFIRMED | log |", "| AC-1.1 | REFUTED | log |", "| AC-1.2 | refuted in part | log |", "| AC-1.3 | perhaps | log |", "| UNVERIFIABLE | AC-1.4 |", "| AC-1.5 | |", "|  | CONFIRMED |",
  "AC-1.1: REFUTED", "AC-1.6: confirmed by hand", "AC-1.6: waived", "AC-1.7: it says more", "AC-1: WAIVED", "", "text", "```", "  | AC-1.8 | WAIVED | |", "| what | of it |", "# A heading",
];
function madeReading(one: Draws["pick"], below: Draws["below"]): string {
  const kept = SOUND.filter(() => below(14) > 0);
  const more = Array.from({ length: below(4) === 0 ? 0 : below(4) }, () => one(LINES));
  const mixed = [...kept, ...more].map((line) => ({ line, at: below(1000) })).toSorted((a, b) => a.at - b.at).map(({ line }) => line);
  const tables = Array.from({ length: below(3) }, () => ["| AC | verdict | why |", ...Array.from({ length: below(8) }, () => one(VERDICT_LINES))]);
  return [`reviewed: ${one(["a1b2c3d..b2c3d4e", "b2c3d4e..c3d4e5f", "A1B2C3D..B2C3D4E"])}`, ...mixed, ...tables.flat()].join("\n");
}
const made = some(73, 400, (one, below) => `${Array.from({ length: below(4) === 0 ? 2 : 1 }, () => madeReading(one, below)).join("\n")}\n`);
const ofThePast = filesAt(FINAL_BUILD).filter((path) => path.startsWith("tests/") && path.includes("/record/") && path.endsWith(".md")).map((path) => fileAt(FINAL_BUILD, path)).filter((text) => /^reviewed:/m.test(text));

const LIBRARIES = ["payload/scripts/lib/run.sh", "payload/scripts/lib/plan-read.sh", "payload/scripts/lib/proof.sh"];
const given = (text: string) => ({ files: { "a.md": text } });
function pageOf(text: string): ReviewAsRead {
  const page = reviewAsRead("a.md", readingsIn(text), AS_WRITTEN);
  if (page === null) throw new Error("the page has no reading");
  return page;
}

describe("CAUSES", () => {
  /** A cause as the shell prints it: what it is, where it is seen first and where else, and what is said of it. */
  const causesOf = (page: ReviewAsRead, last: (says: readonly string[]) => string | undefined): readonly string[] => {
    if (causeFault(page) !== null) return ["a fault"];
    return page.causes.map(({ cause, severity, reach, title }) => {
      const [first, ...more] = page.places.filter((one) => one.cause === cause).map(({ place }) => place);
      const part = (name: string): string | undefined => last(page.parts.filter((one) => one.cause === cause && one.name === name).map(({ says }) => says));
      const [sentence, restates, byMistake, metBy] = [part("sentence"), part("restates"), part("by-mistake"), part("met-by")].map((says) => says ?? "-");
      return [cause, severity, reach, first, part("shown") === undefined ? 0 : 1, title, sentence, restates, more.length === 0 ? "-" : more.join(" "), byMistake, metBy].map((one) => String(one).replaceAll("\t", " ")).join("\t");
    });
  };
  comparison<string, readonly string[]>({
    commit: FINAL_BUILD, load: LIBRARIES, inputs: made, given, ask: "proof_findings a.md",
    read: ({ out, rc }) => (rc === 0 ? out.split("\n").filter((line) => line !== "") : ["a fault"]),
    ours: (text) => causesOf(pageOf(text), (says) => says.at(-1)),
    fault: (text) => causesOf(pageOf(text), (says) => says.slice(0, -1).at(-1)),
  });
  test("the made pages hold sound ones and faulty ones, and so the comparison says something of each", () => {
    const sound = made.filter((text) => causeFault(pageOf(text)) === null).length;
    expect([sound > 40, made.length - sound > 40]).toEqual([true, true]);
  });
});

describe("VERDICTS", () => {
  /** The shell reads the last table of the whole page, so only pages of one reading are compared. */
  const ofOneReading = [...made, ...ofThePast].filter((text) => readingsIn(text).length === 1);
  const resultsOf = (text: string): readonly string[] => pageOf(text).criterionResults.flatMap(({ criterion, says }) => {
    const result = criterionResultIn(says);
    return result === null ? [] : [`${criterion}\t${result.toUpperCase()}`];
  }).toSorted();
  comparison<string, readonly string[]>({
    commit: FINAL_BUILD, load: [...LIBRARIES, "hooks/poker/proof.sh"], inputs: ofOneReading, given, ask: "proof_row_verdicts a.md",
    read: ({ out }) => out.split("\n").filter((line) => line !== "").toSorted(),
    ours: resultsOf,
    fault: (text) => resultsOf(text).slice(1),
  });
  test("the pages reviewers wrote for the released tests are among them", () => {
    expect(ofThePast.length).toBeGreaterThan(20);
  });
});

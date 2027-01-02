// What every folder uses: a result, a rule, the consulting of a list of rules, a call, an id and a timestamp. Each case is
// values in and a value out. What only the compiler can refuse stands in `expectTypeOf`, which does nothing while the test runs
// and fails the type check of the tree where two types are not as it says.
import "./preload.ts";
import { describe, expect, expectTypeOf, test } from "bun:test";
import type { AgentStartCall, Call, FileWriteCall, RawText, ShellCommandCall } from "../payload/ts/core/calls.ts";
import { consult, type NamesIn, type SaidIn } from "../payload/ts/core/consult.ts";
import { type AgentId, fixedName, type FixedName, type Id, type IdRefusal, type OwnedPath, type OwningFolder, parseId, type ProcessIdentity, type SessionId, type TaskId } from "../payload/ts/core/ids.ts";
import { sum, valueAt, withDecimals } from "../payload/ts/core/numbers.ts";
import { failed, type Result, succeeded } from "../payload/ts/core/result.ts";
import { asks, chooses, type ConsultedRule, type FactsShape, type FactValue, type Message, refuses, type Said, stableFacts, tells } from "../payload/ts/core/rule.ts";
import { civil, CYCLE, dayOf, later, parseTimestamp, secondsBetween, secondsOf, type Timestamp, timestampAt, wholeMinutes } from "../payload/ts/core/time.ts";
import { some } from "./support/seeded.ts";
import { valueOf } from "./support/value-of.ts";

describe("RESULT", () => {
  test("a success carries its value and a failure its error", () => {
    expect(succeeded(7)).toEqual({ ok: true, value: 7 });
    expect(failed({ why: "unreadable" })).toEqual({ ok: false, error: { why: "unreadable" } });
  });

  test("no, nothing and an error stay three answers", () => {
    const answers: readonly Result<boolean | null, "unreadable">[] = [succeeded(false), succeeded(null), failed("unreadable")];
    expect(answers.map((one) => (one.ok ? one.value : one.error))).toEqual([false, null, "unreadable"]);
  });

  test("a value is not reached before the result is asked whether it has one", () => {
    const read = (result: Result<number, string>): number => (result.ok ? result.value : -1);
    expect([read(succeeded(7)), read(failed("unreadable"))]).toEqual([7, -1]);
    expectTypeOf<Result<number, string>>().not.toExtend<{ readonly value: number }>();
  });
});

// ---- rules, over one small input

type Push = { readonly branch: string; readonly rewrites: boolean };
type BranchFacts = { readonly branch: string; readonly why: "rewritten" | "main" };

const noRewrite = refuses({
  name: "no-rewrite",
  decides: "A push that rewrites a branch is refused.",
  appliesTo: "shell-command",
  override: "allowed",
  measuredAfresh: ["why"],
  decide: (push: Push): BranchFacts | null => (push.rewrites ? { branch: push.branch, why: "rewritten" } : null),
});
const neverMain = refuses({
  name: "never-main",
  decides: "A push to the main branch is refused.",
  appliesTo: "shell-command",
  override: "never",
  measuredAfresh: [],
  decide: (push: Push): BranchFacts | null => (push.branch === "main" ? { branch: push.branch, why: "main" } : null),
});
const askRelease = asks({
  name: "ask-release",
  decides: "A push to a release branch is asked about.",
  appliesTo: "shell-command",
  decide: (push: Push): { readonly release: string } | null => (push.branch.startsWith("release-") ? { release: push.branch } : null),
});
const tellBranch = tells({
  name: "tell-branch",
  decides: "A push is told the length of its branch's name.",
  appliesTo: "shell-command",
  // It reads less than the others, as most rules of a list do.
  decide: (push: { readonly branch: string }): { readonly length: number } | null => (push.branch === "" ? null : { length: push.branch.length }),
});
const pickRemote = chooses({
  name: "pick-remote",
  decides: "A push goes to the first remote that is given.",
  appliesTo: "shell-command",
  decide: (remotes: readonly string[]): string | null => remotes[0] ?? null,
});

describe("RULES", () => {
  const MAIN: Push = { branch: "main", rewrites: true };
  const SIDE: Push = { branch: "side", rewrites: false };

  test("a maker gives back what it was handed, with what its rule says", () => {
    const { consult: _asked, ...refusing } = noRewrite;
    expect(refusing).toEqual({
      name: "no-rewrite", decides: "A push that rewrites a branch is refused.", appliesTo: "shell-command", says: "refuse",
      override: "allowed", measuredAfresh: ["why"], decide: noRewrite.decide,
    });
    expect([noRewrite, neverMain, askRelease, tellBranch, pickRemote].map(({ name, says }) => [name, says])).toEqual([
      ["no-rewrite", "refuse"], ["never-main", "refuse"], ["ask-release", "ask"], ["tell-branch", "tell"], ["pick-remote", "nothing"],
    ]);
  });

  test("a rule that speaks gives its name, what it says and its facts, and null where it has no objection", () => {
    expect(noRewrite.consult(MAIN)).toEqual({ rule: "no-rewrite", says: "refuse", facts: { branch: "main", why: "rewritten" } });
    expect(noRewrite.consult(SIDE)).toBeNull();
    expect(askRelease.consult({ branch: "release-3", rewrites: false })).toEqual({ rule: "ask-release", says: "ask", facts: { release: "release-3" } });
    expect(askRelease.consult(SIDE)).toBeNull();
    expect(tellBranch.consult(SIDE)).toEqual({ rule: "tell-branch", says: "tell", facts: { length: 4 } });
    expect(tellBranch.consult({ branch: "" })).toBeNull();
  });

  test("a rule that only chooses gives its choice and can be consulted by no list", () => {
    expect([pickRemote.decide(["one", "two"]), pickRemote.decide([])]).toEqual(["one", null]);
    expect("consult" in pickRemote).toBe(false);
    expectTypeOf(noRewrite).toExtend<ConsultedRule<Push>>();
    expectTypeOf(pickRemote).not.toExtend<ConsultedRule<readonly string[]>>();
  });

  test("the compiler keeps a rule's name and the type of each fact, and a mark stands only on a fact the rule has", () => {
    expectTypeOf(noRewrite.name).toEqualTypeOf<"no-rewrite">();
    expectTypeOf(noRewrite.consult(MAIN)).toEqualTypeOf<Said<"no-rewrite", "refuse", BranchFacts> | null>();
    expectTypeOf(noRewrite.measuredAfresh).toEqualTypeOf<readonly ("branch" | "why")[]>();
    // Only a refusal can be overridden, and the text of a prompt or a command is no fact.
    expectTypeOf<Parameters<typeof asks>[0]>().not.toHaveProperty("override");
    expectTypeOf<Parameters<typeof tells>[0]>().not.toHaveProperty("override");
    expectTypeOf<RawText>().not.toExtend<FactValue>();
  });

  test("the stable facts of what was said are those its rule does not measure afresh", () => {
    expect(stableFacts(noRewrite, { branch: "main", why: "rewritten" })).toEqual({ branch: "main" });
    expect(stableFacts(neverMain, { branch: "main", why: "main" })).toEqual({ branch: "main", why: "main" });
    expect(stableFacts(askRelease, { release: "3" })).toEqual({ release: "3" });
  });

  test("a message is a name and its facts", () => {
    const message: Message<"run-begun", { readonly tasks: number }> = { message: "run-begun", facts: { tasks: 3 } };
    expectTypeOf(message).toExtend<Message<string, FactsShape>>();
    expect(Object.keys(message)).toEqual(["message", "facts"]);
  });
});

describe("CONSULT", () => {
  const LIST = [tellBranch, askRelease, noRewrite, neverMain] as const;
  const names = (said: readonly { readonly rule: string }[]): readonly string[] => said.map((one) => one.rule);
  type Opened = readonly SaidIn<typeof LIST>[];
  const rewriteOf = (branch: string, why: BranchFacts["why"] = "rewritten"): SaidIn<typeof LIST> => ({ rule: "no-rewrite", says: "refuse", facts: { branch, why } });

  const cases: readonly (readonly [string, Push, Opened, readonly string[], readonly string[]])[] = [
    ["nothing to say", { branch: "", rewrites: false }, [], [], []],
    ["one telling", { branch: "side", rewrites: false }, [], ["tell-branch"], ["tell-branch"]],
    ["a question does not end the list", { branch: "release-3", rewrites: true }, [], ["tell-branch", "ask-release", "no-rewrite"], ["tell-branch", "ask-release", "no-rewrite"]],
    ["two refusals", { branch: "main", rewrites: true }, [], ["tell-branch", "no-rewrite", "never-main"], ["tell-branch", "no-rewrite"]],
    ["the first refusal opened", { branch: "main", rewrites: true }, [rewriteOf("main")], ["tell-branch", "never-main"], ["tell-branch", "never-main"]],
    ["a refusal opened, whose fact that is measured afresh has changed", { branch: "main", rewrites: true }, [rewriteOf("main", "main")], ["tell-branch", "never-main"], ["tell-branch", "never-main"]],
    ["the same rule's refusal of another branch opened", { branch: "main", rewrites: true }, [rewriteOf("side")], ["tell-branch", "no-rewrite", "never-main"], ["tell-branch", "no-rewrite"]],
    ["the refusals of two branches opened", { branch: "main", rewrites: true }, [rewriteOf("side"), rewriteOf("main")], ["tell-branch", "never-main"], ["tell-branch", "never-main"]],
    ["a refusal that allows no override, opened", { branch: "main", rewrites: false }, [{ rule: "never-main", says: "refuse", facts: { branch: "main", why: "main" } }], ["tell-branch", "never-main"], ["tell-branch", "never-main"]],
    ["a question and a telling, opened", { branch: "release-3", rewrites: false }, [{ rule: "ask-release", says: "ask", facts: { release: "release-3" } }, { rule: "tell-branch", says: "tell", facts: { length: 9 } }], ["tell-branch", "ask-release"], ["tell-branch", "ask-release"]],
  ];
  for (const [name, push, opened, whole, short] of cases) {
    test(`${name}: what was said, in the list's order`, () => {
      expect(names(consult(LIST, push, opened, "never"))).toEqual(whole);
      expect(names(consult(LIST, push, opened, "at-first-refusal"))).toEqual(short);
    });
  }

  test("the order is the list's, and a rule left out of it says nothing", () => {
    const push: Push = { branch: "main", rewrites: true };
    expect(names(consult([neverMain, noRewrite, tellBranch], push, [], "never"))).toEqual(["never-main", "no-rewrite", "tell-branch"]);
    expect(names(consult([neverMain, noRewrite, tellBranch], push, [], "at-first-refusal"))).toEqual(["never-main"]);
    expect(names(consult([tellBranch, neverMain], push, [], "never"))).toEqual(["tell-branch", "never-main"]);
    expect(consult([], push, [], "never")).toEqual([]);
  });

  test("no rule after the first refusal is asked, and an opened refusal is no refusal", () => {
    const asked: string[] = [];
    const watched = (name: string, objects: boolean) => refuses({
      name, decides: "A case.", appliesTo: "tool", override: "allowed", measuredAfresh: [],
      decide: (_: null): { readonly name: string } | null => {
        asked.push(name);
        return objects ? { name } : null;
      },
    });
    consult([watched("a", true), watched("b", false), watched("c", true), watched("d", true)], null, [{ rule: "a", says: "refuse", facts: { name: "a" } }], "at-first-refusal");
    expect(asked).toEqual(["a", "b", "c"]);
  });

  test("the compiler knows which rule said what, what can be opened and which input a list takes", () => {
    const said = consult(LIST, { branch: "release-3", rewrites: false }, [], "never");
    const release = said.flatMap((one) => {
      if (one.rule !== "ask-release") return [];
      expectTypeOf(one).toEqualTypeOf<Said<"ask-release", "ask", { readonly release: string }>>();
      return [one.facts.release];
    });
    expect(release).toEqual(["release-3"]);
    expectTypeOf<NamesIn<typeof LIST>>().toEqualTypeOf<"tell-branch" | "ask-release" | "no-rewrite" | "never-main">();
    const overPushes = consult<Push, typeof LIST>;
    expectTypeOf<Parameters<typeof overPushes>[2]>().toEqualTypeOf<readonly SaidIn<typeof LIST>[]>();
    // A list takes an input that holds all its rules read, and none that lacks a part.
    expectTypeOf(LIST).toExtend<readonly ConsultedRule<Push & { readonly more: string }>[]>();
    expectTypeOf(LIST).not.toExtend<readonly ConsultedRule<{ readonly branch: string }>[]>();
  });
});

describe("CALLS", () => {
  const raw = (text: string): RawText => ({ raw: text });
  const calls: readonly Call[] = [
    { kind: "shell-command", command: raw("ls"), background: false, timeLimitMs: null },
    { kind: "file-write", path: "/a/plan.md", change: { how: "whole", content: raw("# A") } },
    { kind: "file-write", path: "/a/plan.md", change: { how: "replace", from: raw("A"), to: raw("B"), every: true } },
    { kind: "file-write", path: "/a/notes.ipynb", change: { how: "notebook-cell" } },
    { kind: "agent-start", how: "new", agentType: "researcher", name: null, model: null, brief: raw("Look."), background: true },
    { kind: "agent-start", how: "message", recipient: "a0db5c29", message: raw("Go on.") },
    { kind: "task-stop", target: "a0db5c29" },
    { kind: "skill-start", skill: "decision", arguments: null },
  ];

  test("a call is told by its kind, each of the five", () => {
    /** With no last case, so a sixth kind fails the compiler here. */
    const subject = (call: Call): string | null => {
      switch (call.kind) {
        case "shell-command": return call.command.raw;
        case "file-write": return call.path;
        case "agent-start": return call.how === "new" ? call.agentType : call.recipient;
        case "task-stop": return call.target;
        case "skill-start": return call.skill;
      }
    };
    expect(calls.map(subject)).toEqual(["ls", "/a/plan.md", "/a/plan.md", "/a/notes.ipynb", "researcher", "a0db5c29", "a0db5c29", "decision"]);
  });

  test("the text of a command, a file or a brief is no plain string, so none reaches a fact or a wording unseen", () => {
    expectTypeOf<ShellCommandCall["command"]>().not.toExtend<string>();
    expectTypeOf<Extract<AgentStartCall, { readonly how: "new" }>["brief"]>().not.toExtend<string>();
    expectTypeOf<Extract<FileWriteCall["change"], { readonly how: "whole" }>["content"]>().not.toExtend<string>();
    expectTypeOf<string>().not.toExtend<ShellCommandCall["command"]>();
  });
});

describe("IDS", () => {
  test("an id is letters, digits, - and _, from 1 to 128 of them", () => {
    for (const text of ["a", "T4", "wave-03-typescript-program", "toolu_01Pk7LAz", "72a05ccc-9d1e-4c0e-8f3a-2b1f00c0ffee", "-", "_", "0", "x".repeat(128)]) {
      expect<Result<string, unknown>>(parseId("task", text)).toEqual(succeeded(text));
    }
  });

  const refused: readonly (readonly [string, string, IdRefusal["why"]])[] = [
    ["nothing", "", "empty"],
    ["one character too many", "x".repeat(129), "too-long"],
    ["the folder itself", ".", "character"],
    ["the folder above", "..", "character"],
    ["a separator", "a/b", "character"],
    ["a way out", "../a", "character"],
    ["a dot", "a.b", "character"],
    ["an at sign", "a@b", "character"],
    ["a space", "a b", "character"],
    ["a line feed at its end", "a\n", "character"],
    ["a zero byte", "a\0", "character"],
    ["a letter with an accent", "é", "character"],
    ["a digit of another script", "٣", "character"],
    ["a backslash", "a\\b", "character"],
  ];
  for (const [name, text, why] of refused) {
    test(`it refuses ${name}, by the kind of id and a reason and not by the text`, () => {
      expect(parseId("session", text)).toEqual({ ok: false, error: { of: "session", why } });
    });
  }

  const HEX = "0123456789abcdef";
  const formed: readonly (readonly ["commit" | "digest", string])[] = [
    ["commit", HEX.repeat(3).slice(0, 40)], ["commit", HEX.repeat(4)], ["digest", HEX.repeat(4)], ["commit", "0".repeat(40)],
  ];
  const unformed: readonly (readonly [string, "commit" | "digest", string])[] = [
    ["a branch's name for a commit", "commit", "main"],
    ["a word that git resolves for a commit", "commit", "HEAD"],
    ["a shortened commit", "commit", HEX.slice(0, 7)],
    ["a commit one character short", "commit", "a".repeat(39)],
    ["a commit one character long", "commit", "a".repeat(41)],
    ["a commit between the two lengths", "commit", "a".repeat(63)],
    ["a commit in capital letters", "commit", "A".repeat(40)],
    ["a commit with a letter that is no hexadecimal", "commit", `${"a".repeat(39)}g`],
    ["a commit's form for a digest", "digest", "a".repeat(40)],
    ["a digest one character short", "digest", "a".repeat(63)],
    ["a digest one character long", "digest", "a".repeat(65)],
    ["a digest in capital letters", "digest", "A".repeat(64)],
    ["a word for a digest", "digest", "main"],
  ];
  test("a commit is the whole name git gives it and a digest is a SHA-256, both in small hexadecimal letters", () => {
    for (const [kind, text] of formed) expect<Result<string, unknown>>(parseId(kind, text)).toEqual(succeeded(text));
  });
  for (const [name, kind, text] of unformed) {
    test(`it refuses ${name}, by its form, and takes the same text as the name of another thing`, () => {
      expect(parseId(kind, text)).toEqual({ ok: false, error: { of: kind, why: "form" } });
      expect<Result<string, unknown>>(parseId("run", text)).toEqual(succeeded(text));
    });
  }
  test("what no id may be keeps its own reason for a commit too", () => {
    for (const [text, why] of [["", "empty"], ["a".repeat(129), "too-long"], ["origin/main", "character"], [`${"a".repeat(40)}\n`, "character"]] as const) {
      expect(parseId("commit", text)).toEqual({ ok: false, error: { of: "commit", why } });
    }
  });

  test("an id of one thing cannot be handed where another's is asked, and no plain text is an id", () => {
    const task: TaskId = valueOf(parseId("task", "T4"));
    const session: SessionId = valueOf(parseId("session", "T4"));
    const forSession = (id: SessionId): string => id;
    expect(forSession(session)).toBe("T4");
    expectTypeOf(task).toExtend<string>();
    expectTypeOf(task).not.toExtend<SessionId>();
    expectTypeOf(task).not.toExtend<AgentId>();
    expectTypeOf<string>().not.toExtend<SessionId>();
    // A kind that one module alone names needs no line in the core.
    const finding: Id<"finding"> = valueOf(parseId("finding", "F16"));
    expect(String(finding)).toBe("F16");
    expectTypeOf(finding).not.toExtend<TaskId>();
  });

  test("a fixed name is a literal of the source and may hold a dot", () => {
    expect(["record.jsonl", "a", ".bionic-run", "v3_A-1"]).toEqual([fixedName("record.jsonl"), fixedName("a"), fixedName(".bionic-run"), fixedName("v3_A-1")]);
    // A name worked out while running is no literal: the maker then takes nothing at all.
    const ofText = fixedName<string>;
    expectTypeOf<Parameters<typeof ofText>[0]>().toEqualTypeOf<never>();
    const ofPart = fixedName<`a-${string}`>;
    expectTypeOf<Parameters<typeof ofPart>[0]>().toEqualTypeOf<never>();
    const ofLiteral = fixedName<"a">;
    expectTypeOf<Parameters<typeof ofLiteral>[0]>().toEqualTypeOf<"a">();
    expectTypeOf<Id<"run">>().not.toExtend<FixedName>();
  });

  test("a literal that is no file's name is a fault of the program", () => {
    for (const make of [() => fixedName(""), () => fixedName("."), () => fixedName(".."), () => fixedName("a/b"), () => fixedName("a b"), () => fixedName("a\n")]) expect(make).toThrow("fixed name");
  });

  test("an owned path is a proved folder and checked names, and neither can be written from plain text", () => {
    const under = (owner: OwningFolder): OwnedPath => ({ owner, names: [valueOf(parseId("run", "wave-03")), fixedName("record.jsonl")] });
    expectTypeOf(under).returns.toEqualTypeOf<OwnedPath>();
    expectTypeOf<{ readonly kind: "state"; readonly path: string }>().not.toExtend<OwningFolder<"state">>();
    expectTypeOf<OwningFolder<"state">>().not.toExtend<OwningFolder<"worktree">>();
    expectTypeOf<{ readonly owner: OwningFolder; readonly names: readonly string[] }>().not.toExtend<OwnedPath>();
  });
});

test("numbers are added up, and none of them come to nought", () => expect([[2, 3, -1], [7], []].map(sum)).toEqual([4, 7, 0]));
// Each is what `awk 'BEGIN { printf "%.1f", 2.25 }'` prints, with the value and the decimals of its line.
test("a number is written with so many decimals as awk writes it: one that is exactly halfway ends on an even figure", () => {
  const PRINTED = [
    [1, 2.25, "2.2"], [1, 2.75, "2.8"], [1, 2.35, "2.4"], [1, 0.05, "0.1"], [1, 0.15, "0.1"], [1, 1.45, "1.4"], [1, 0.25, "0.2"], [1, 3, "3.0"], [1, 0, "0.0"], [1, 1000000.25, "1000000.2"],
    [1, -2.25, "-2.2"], [1, -2.75, "-2.8"], [1, -0.04, "-0.0"], [2, 0.125, "0.12"], [2, 0.375, "0.38"], [2, 0.515, "0.52"], [0, 0.5, "0"], [0, 1.5, "2"], [0, 2.5, "2"],
  ] as const;
  expect(PRINTED.map(([decimals, value]) => [decimals, value, withDecimals(decimals, value)])).toEqual(PRINTED.map((one) => [...one]));
});
describe("the value that a share of some numbers is not above", () => {
  for (const [what, share, values, expected] of [
    ["the one in the middle, whatever their order", 0.5, [10, 9, 2], 9],
    ["halfway between the two in the middle", 0.5, [4, 1, 3, 2], 2.5],
    ["three parts of the way between two", 0.75, [1, 2, 3, 5], 3.5],
    ["the least", 0, [3, 2], 2], ["the most", 1, [3, 2, 7], 7],
    ["the only one", 0.75, [1.61], 1.61], ["none of none", 0.5, [], null],
    // Halfway from one to the other, counted from the first, is 0.28500000000000003, which a promise in hundredths rounds to 0.29.
    ["half the sum of two, to the last digit", 0.5, [0.47, 0.1], (0.1 + 0.47) / 2],
  ] as const) test(what, () => expect(valueAt(share, values)).toBe(expected));
  test("halfway between two measurements in hundredths is half their sum, on every pair", () => {
    const pairs = some(40, 3000, (_, below) => [(10 + below(890)) / 100, (10 + below(890)) / 100] as const);
    expect(pairs.filter(([a, b]) => valueAt(0.5, [a, b]) !== (a + b) / 2)).toEqual([]);
    expect(pairs.filter(([a, b]) => Math.min(a, b) + Math.abs(a - b) * 0.5 !== (a + b) / 2).length).toBeGreaterThan(100);
  });
});

describe("TIMESTAMPS", () => {
  const written: readonly (readonly [string, number])[] = [
    ["1970-01-01T00:00:00Z", 0],
    ["1969-12-31T23:59:59Z", -1],
    ["2024-02-29T12:00:00Z", 1_709_208_000],
    ["2026-12-31T23:59:59Z", 1_798_761_599],
    ["9999-12-31T23:59:59Z", 253_402_300_799],
  ];
  for (const [text, seconds] of written) {
    test(`${text} is ${seconds} seconds, read and written`, () => {
      const timestamp = valueOf(parseTimestamp(text));
      expect<string>(timestamp).toBe(text);
      expect(secondsOf(timestamp)).toBe(seconds);
      expect(timestampAt(seconds)).toEqual(succeeded(timestamp));
    });
  }

  test("every day of the years 1900 to 2400, and a moment of each third year or so from 0 to 9999, is the calendar's", () => {
    const day = 86_400;
    const seconds = [
      ...Array.from({ length: 182_987 }, (_, i) => -2_208_988_800 + i * day),
      ...Array.from({ length: 3_660 }, (_, i) => -62_167_219_200 + i * (997 * day + 12_345)),
    ];
    const wrong = seconds.filter((one) => {
      const text = new Date(one * 1000).toISOString().replace(".000Z", "Z");
      const made = timestampAt(one);
      return !made.ok || String(made.value) !== text || secondsOf(made.value) !== one;
    });
    expect(wrong.slice(0, 3)).toEqual([]);
  });

  test("a day has its date in the years no timestamp can hold too, before the year 0 and after 9999", () => {
    const days = Array.from({ length: 7_400 }, (_, i) => -2_600_000 + i * 997);
    const dates = days.map((day) => civil(day));
    expect([dates[0]?.[0], dates.at(-1)?.[0]]).toEqual([-5149, 15048]);
    const wrong = days.filter((day, i) => {
      const date = new Date(day * 86_400_000);
      return String(dates[i]) !== String([date.getUTCFullYear(), date.getUTCMonth() + 1, date.getUTCDate()]);
    });
    expect(wrong.slice(0, 3)).toEqual([]);
    expect(days.filter((day, i) => dayOf(...(dates[i] ?? [0, 0, 0])) !== day).slice(0, 3)).toEqual([]);
  });

  test("each month of 400 years begins on its day, and every later one 400 years on", () => {
    const months = Array.from({ length: 4_800 }, (_, i) => [1900 + Math.floor(i / 12), (i % 12) + 1] as const);
    const wrong = months.filter(([year, month]) => dayOf(year, month, 1) !== Date.UTC(year, month - 1, 1) / 86_400_000 || dayOf(year + 400, month, 1) !== dayOf(year, month, 1) + CYCLE);
    expect(wrong.slice(0, 3)).toEqual([]);
    // A rule of a time zone counts a day past the end of January, which is one of February.
    expect([dayOf(1970, 1, 1), dayOf(1970, 1, 59), dayOf(2024, 2, 30)]).toEqual([0, 58, dayOf(2024, 3, 1)]);
  });

  test("a part of a second belongs to the second it falls in, before 1970 too", () => {
    expect([0.999, 1, -0.001].map((seconds) => String(valueOf(timestampAt(seconds))))).toEqual(["1970-01-01T00:00:00Z", "1970-01-01T00:00:01Z", "1969-12-31T23:59:59Z"]);
  });

  const refused: readonly (readonly [string, "form" | "no-such-moment"])[] = [
    ["", "form"],
    ["2026-12-31", "form"],
    ["2026-12-31T23:59Z", "form"],
    ["2026-12-31T23:59:59", "form"],
    ["2026-12-31T23:59:59.000Z", "form"],
    ["2026-12-31T23:59:59+00:00", "form"],
    ["2026-12-31t23:59:59z", "form"],
    ["2026-12-31T23:59:59Z\n", "form"],
    ["+002026-12-31T23:59:59Z", "form"],
    ["2026-02-29T00:00:00Z", "no-such-moment"],
    ["2026-13-01T00:00:00Z", "no-such-moment"],
    ["2026-00-10T00:00:00Z", "no-such-moment"],
    ["2026-12-31T24:00:00Z", "no-such-moment"],
    ["2026-12-31T23:60:00Z", "no-such-moment"],
    ["2026-12-31T23:59:60Z", "no-such-moment"],
  ];
  for (const [text, why] of refused) {
    test(`${JSON.stringify(text)} is refused: ${why}`, () => {
      expect(parseTimestamp(text)).toEqual({ ok: false, error: { why } });
    });
  }

  test("a count of seconds with no year of four digits, or that is no number, gives no timestamp", () => {
    for (const seconds of [253_402_300_800, -62_167_219_201, 1e300, Infinity, -Infinity, NaN]) expect(timestampAt(seconds)).toEqual({ ok: false, error: { why: "out-of-range" } });
    expect(String(valueOf(timestampAt(-62_167_219_200)))).toBe("0000-01-01T00:00:00Z");
  });

  test("a later moment is so many seconds on, and stays where it was past the last year there is", () => {
    const [moment, last] = [valueOf(parseTimestamp("2026-12-31T23:59:59Z")), valueOf(parseTimestamp("9999-12-31T23:59:59Z"))];
    expect([1, 0, -59].map((seconds) => String(later(moment, seconds)))).toEqual(["2027-01-01T00:00:00Z", "2026-12-31T23:59:59Z", "2026-12-31T23:59:00Z"]);
    expect([later(last, 1), later(moment, Infinity), later(moment, NaN)]).toEqual([last, moment, moment]);
  });

  test("the time from one moment to another is below nought where the other is the earlier one", () => {
    const [before, after] = [valueOf(parseTimestamp("2026-12-31T23:59:50Z")), valueOf(parseTimestamp("2027-01-01T00:01:00Z"))];
    expect([secondsBetween(before, after), secondsBetween(after, before), secondsBetween(after, after)]).toEqual([70, -70, 0]);
  });

  test("a time is told in the nearest whole minute, and in the later one of two as near", () => expect([0, 29, 30, 89, 90, 3600].map(wholeMinutes)).toEqual([0, 0, 1, 1, 2, 60]));

  test("timestamps sort by time as text, and plain text is none", () => {
    const sorted = [...written].sort((a, b) => a[1] - b[1]).map(([text]) => text);
    expect([...sorted].reverse().map((text) => valueOf(parseTimestamp(text))).sort().map(String)).toEqual(sorted);
    expectTypeOf<string>().not.toExtend<Timestamp>();
    expectTypeOf<{ readonly pid: number; readonly startedAt: string }>().not.toExtend<ProcessIdentity>();
  });
});

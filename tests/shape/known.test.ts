// The faults that are known and still to be mended hide no other one.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { beyondKnown, type Known } from "./known.ts";

describe("KNOWN", () => {
  const known: readonly Known[] = [
    { section: "GLOSSARY", path: "a.ts", name: "verdict", times: 2, why: "planted" },
    { section: "SHELL-STRINGS", path: "b.ts", name: "parts.join(\" && \")", times: 1, why: "planted" },
  ];
  const fault = (path: string, line: number, name: string): string => `${path}:${line}: why: ${name}`;
  const both = [fault("a.ts", 3, "verdict"), fault("a.ts", 9, "verdict")];
  const cases: readonly (readonly [name: string, section: Known["section"], found: readonly string[], beyond: readonly string[]])[] = [
    ["each fault as often as its line says", "GLOSSARY", both, []],
    ["one more of the same name in the same file", "GLOSSARY", [...both, fault("a.ts", 12, "verdict")], ["tests/shape/known.ts: stands 3 times and not 2: a.ts: verdict", ...both, fault("a.ts", 12, "verdict")]],
    ["one of them mended", "GLOSSARY", both.slice(1), ["tests/shape/known.ts: stands 1 times and not 2: a.ts: verdict"]],
    ["all of them mended", "GLOSSARY", [], ["tests/shape/known.ts: stands no more, so its line goes: a.ts: verdict"]],
    ["the same name in another file", "GLOSSARY", [...both, fault("b.ts", 1, "verdict")], [fault("b.ts", 1, "verdict")]],
    ["another name in the same file", "GLOSSARY", [...both, fault("a.ts", 1, "verdicts")], [fault("a.ts", 1, "verdicts")]],
    ["a second command put together in the same file", "SHELL-STRINGS", [1, 2].map((line) => fault("b.ts", line, "parts.join(\" && \")")),
      ["tests/shape/known.ts: stands 2 times and not 1: b.ts: parts.join(\" && \")", fault("b.ts", 1, "parts.join(\" && \")"), fault("b.ts", 2, "parts.join(\" && \")")]],
    ["a fault of a section that has no line", "HARNESS-NAMES", [fault("a.ts", 3, "verdict")], [fault("a.ts", 3, "verdict")]],
  ];
  for (const [name, section, found, beyond] of cases) test(name, () => { expect(beyondKnown(section, found, known)).toEqual(beyond); });
});

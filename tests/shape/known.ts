// The faults the tests of the source find and let stand, each by its file and its name. A line leaves with its fault: one that stands for
// nothing is a fault itself. What may stay for good is no line here but an exception of the rule's own, with its reason there.

interface Known {
  readonly section: "GLOSSARY" | "HARNESS-NAMES";
  readonly path: string;
  /** What the section shows at the end of the fault. */
  readonly name: string;
  readonly why: string;
}
const KNOWN: readonly Known[] = [
  { section: "HARNESS-NAMES", path: "payload/ts/operations/events/before-task-stop.ts", name: "backgroundTaskId", why: "it searches Claude Code's own conversation for the member; the adapter is to hand over the text to look for" },
];

/** What a section found beyond what is known, and each known one it did not find. */
export function beyondKnown(section: Known["section"], found: readonly string[]): readonly string[] {
  const isOf = ({ path, name }: Known, fault: string): boolean => fault.startsWith(`${path}:`) && fault.endsWith(`: ${name}`);
  const known = KNOWN.filter((one) => one.section === section);
  return [
    ...found.filter((fault) => !known.some((one) => isOf(one, fault))),
    ...known.filter((one) => !found.some((fault) => isOf(one, fault))).map(({ path, name }) => `tests/shape/known.ts: stands no more, so its line goes: ${path}: ${name}`),
  ];
}

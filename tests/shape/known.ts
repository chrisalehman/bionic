// The faults the tests of the source find and let stand, each by its file and its name. A line leaves with its fault: one that stands for
// nothing is a fault itself. What may stay for good is no line here but an exception of the rule's own, with its reason there.

interface Known {
  readonly section: "GLOSSARY" | "HARNESS-NAMES" | "SHELL-STRINGS";
  readonly path: string;
  /** What the section shows at the end of the fault. */
  readonly name: string;
  readonly why: string;
}
const KNOWN: readonly Known[] = [
  { section: "GLOSSARY", path: "payload/ts/claude-code/events-in.ts", name: "Read", why: "the type is the event as it was read, to be named by that" },
  { section: "GLOSSARY", path: "payload/ts/core/command-words.ts", name: "Read", why: "the type is a command's words as they were taken apart, to be named by that" },
  { section: "GLOSSARY", path: "payload/ts/domain/admission/start-rules.ts", name: "no-more-writers-than-allowed", why: "to say the writing agents" },
  { section: "GLOSSARY", path: "payload/ts/domain/admission/start-rules.ts", name: "writers-allowed", why: "to say the writing agents" },
  { section: "GLOSSARY", path: "payload/ts/domain/admission/who-starts.ts", name: "Writers", why: "to say the writing agents" },
  { section: "GLOSSARY", path: "payload/ts/domain/admission/who-starts.ts", name: "WritersAllowed", why: "to say the writing agents" },
  { section: "GLOSSARY", path: "payload/ts/domain/agents/rules.ts", name: "no-writer-started-by-agent", why: "to say the writing agent" },
  { section: "GLOSSARY", path: "payload/ts/domain/agents/rules.ts", name: "WriterOfTask", why: "to say the writing agent" },
  { section: "GLOSSARY", path: "payload/ts/domain/agents/rules.ts", name: "one-writer-for-task", why: "to say the writing agent" },
  { section: "GLOSSARY", path: "payload/ts/domain/close-out/continuation.ts", name: "WriterOfAPage", why: "what writes a page, which is no agent, to be named by that" },
  { section: "GLOSSARY", path: "payload/ts/domain/close-out/pull-request.ts", name: "FENCE", why: "the three marks around code, to be CODE_MARK" },
  { section: "GLOSSARY", path: "payload/ts/domain/evidence/review-page.ts", name: "Verdict", why: "what a review says of one criterion, to be CriterionResult and criterionResults" },
  { section: "GLOSSARY", path: "payload/ts/domain/evidence/review-page.ts", name: "verdicts", why: "what a review says of one criterion, to be CriterionResult and criterionResults" },
  { section: "GLOSSARY", path: "payload/ts/domain/evidence/reviews.ts", name: "verdict", why: "what a review says of one criterion, to be criterionResult and criterionResults" },
  { section: "GLOSSARY", path: "payload/ts/domain/evidence/reviews.ts", name: "verdicts", why: "what a review says of one criterion, to be criterionResult and criterionResults" },
  { section: "GLOSSARY", path: "payload/ts/domain/evidence/rules.ts", name: "the principal's word", why: "to say the principal's direction" },
  { section: "GLOSSARY", path: "payload/ts/domain/evidence/test-runs.ts", name: "the principal's word", why: "to say the principal's direction" },
  { section: "GLOSSARY", path: "payload/ts/domain/landing/timed-tests.ts", name: "The principal's word", why: "to say the principal's direction" },
  { section: "GLOSSARY", path: "payload/ts/domain/permissions/places.ts", name: "Unplaced", why: "a push that stands in no folder or branch it may run on, to be named by that" },
  { section: "GLOSSARY", path: "payload/ts/domain/shell-command/command-text.ts", name: "verbs", why: "the second words of a program's commands, to be subcommands" },
  { section: "GLOSSARY", path: "payload/ts/domain/shell-command/programs.ts", name: "verbs", why: "the second words of a program's commands, to be subcommands" },
  { section: "GLOSSARY", path: "payload/ts/domain/steps/condition-rules.ts", name: "StartedWriter", why: "to say the writing agent" },
  { section: "GLOSSARY", path: "payload/ts/domain/steps/condition-rules.ts", name: "writer-starts-on-an-approved-plan", why: "to say the writing agent" },
  { section: "GLOSSARY", path: "payload/ts/domain/steps/condition-rules.ts", name: "the principal's word", why: "to say the principal's direction" },
  { section: "GLOSSARY", path: "payload/ts/events/outcome.ts", name: "Outcome", why: "what a handler gives back, to be a result by its name" },
  { section: "GLOSSARY", path: "payload/ts/events/outcome.ts", name: "outcome", why: "what a handler gives back, to be a result by its name" },
  { section: "GLOSSARY", path: "payload/ts/messages/rules/admission.ts", name: "no-more-writers-than-allowed", why: "goes with the rule's name" },
  { section: "GLOSSARY", path: "payload/ts/messages/rules/agents.ts", name: "no-writer-started-by-agent", why: "goes with the rule's name" },
  { section: "GLOSSARY", path: "payload/ts/messages/rules/agents.ts", name: "one-writer-for-task", why: "goes with the rule's name" },
  { section: "GLOSSARY", path: "payload/ts/messages/rules/close-out.ts", name: "spec", why: "the heading of a column in the table of an epic's ended waves, to be design, or a lasting exception where tables that stand are read by it" },
  { section: "GLOSSARY", path: "payload/ts/messages/rules/evidence.ts", name: "the principal's word", why: "to say the principal's direction" },
  { section: "GLOSSARY", path: "payload/ts/messages/rules/landing.ts", name: "the principal's word", why: "to say the principal's direction" },
  { section: "GLOSSARY", path: "payload/ts/messages/rules/steps.ts", name: "writer-starts-on-an-approved-plan", why: "goes with the rule's name" },
  { section: "GLOSSARY", path: "payload/ts/messages/tell/agent-start.ts", name: "checks-adversarial", why: "a page of an agent's role, to be named as that page is" },
  { section: "GLOSSARY", path: "payload/ts/messages/tell/agent-start.ts", name: "checks-build", why: "a page of an agent's role, to be named as that page is" },
  { section: "GLOSSARY", path: "payload/ts/messages/tell/agent-start.ts", name: "checks-evidence", why: "a page of an agent's role, to be named as that page is" },
  { section: "GLOSSARY", path: "payload/ts/messages/tell/agent-start.ts", name: "checks-structure", why: "a page of an agent's role, to be named as that page is" },
  { section: "GLOSSARY", path: "payload/ts/messages/tell/agent-start.ts", name: "lifted", why: "an instruction binds until it is withdrawn" },
  { section: "HARNESS-NAMES", path: "payload/ts/operations/events/before-task-stop.ts", name: "backgroundTaskId", why: "it searches Claude Code's own conversation for the member; the adapter is to hand over the text to look for" },
  { section: "SHELL-STRINGS", path: "payload/ts/domain/landing/check.ts", name: "parts.join(\" && \")", why: "it joins two free-text settings into one line; to be mended by quoting each whole as the argument of its own shell" },
  { section: "SHELL-STRINGS", path: "payload/ts/domain/permissions/actions.ts", name: "`gh pr merge ${number ?? \"<number>\"} --merge`", why: "it shows a reader what was typed, and nothing starts it; to go through the one function that writes such a text" },
  { section: "SHELL-STRINGS", path: "payload/ts/domain/permissions/places.ts", name: "`git reflog ${first}`", why: "it shows a reader what was typed, and nothing starts it; to go through the one function that writes such a text" },
  { section: "SHELL-STRINGS", path: "payload/ts/domain/permissions/places.ts", name: "`git stash ${first}`", why: "it shows a reader what was typed, and nothing starts it; to go through the one function that writes such a text" },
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

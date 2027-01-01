// The faults of the source that are still to be mended. Every line here is a fault that stands in landed code, and a line goes out with
// its fault. The number in it is how often the fault stands, so that a new one of the same name in the same file fails, and so does a
// line that says more than there is. What may stay for good is no line here but an exception of the rule's own, with its reason there.

export interface Known {
  readonly section: "GLOSSARY" | "HARNESS-NAMES" | "SHELL-STRINGS";
  readonly path: string;
  /** What the section shows at the end of the fault. */
  readonly name: string;
  readonly times: number;
  readonly why: string;
}
const KNOWN: readonly Known[] = [
  { section: "GLOSSARY", path: "payload/ts/claude-code/events-in.ts", name: "Read", times: 1, why: "the type is the event as it was read, to be named by that" },
  { section: "GLOSSARY", path: "payload/ts/core/command-words.ts", name: "Read", times: 1, why: "the type is a command's words as they were taken apart, to be named by that" },
  { section: "GLOSSARY", path: "payload/ts/domain/admission/start-rules.ts", name: "no-more-writers-than-allowed", times: 1, why: "to say the writing agents" },
  { section: "GLOSSARY", path: "payload/ts/domain/admission/start-rules.ts", name: "writers-allowed", times: 1, why: "to say the writing agents" },
  { section: "GLOSSARY", path: "payload/ts/domain/admission/who-starts.ts", name: "Writers", times: 1, why: "to say the writing agents" },
  { section: "GLOSSARY", path: "payload/ts/domain/admission/who-starts.ts", name: "WritersAllowed", times: 1, why: "to say the writing agents" },
  { section: "GLOSSARY", path: "payload/ts/domain/agents/rules.ts", name: "no-writer-started-by-agent", times: 1, why: "to say the writing agent" },
  { section: "GLOSSARY", path: "payload/ts/domain/agents/rules.ts", name: "WriterOfTask", times: 1, why: "to say the writing agent" },
  { section: "GLOSSARY", path: "payload/ts/domain/agents/rules.ts", name: "one-writer-for-task", times: 1, why: "to say the writing agent" },
  { section: "GLOSSARY", path: "payload/ts/domain/close-out/continuation.ts", name: "WriterOfAPage", times: 1, why: "what writes a page, which is no agent, to be named by that" },
  { section: "GLOSSARY", path: "payload/ts/domain/close-out/pull-request.ts", name: "FENCE", times: 2, why: "the three marks around code, to be CODE_MARK" },
  { section: "GLOSSARY", path: "payload/ts/domain/evidence/review-page.ts", name: "Verdict", times: 3, why: "what a review says of one criterion, to be CriterionResult and criterionResults" },
  { section: "GLOSSARY", path: "payload/ts/domain/evidence/review-page.ts", name: "verdicts", times: 7, why: "what a review says of one criterion, to be CriterionResult and criterionResults" },
  { section: "GLOSSARY", path: "payload/ts/domain/evidence/reviews.ts", name: "verdict", times: 15, why: "what a review says of one criterion, to be criterionResult and criterionResults" },
  { section: "GLOSSARY", path: "payload/ts/domain/evidence/reviews.ts", name: "verdicts", times: 11, why: "what a review says of one criterion, to be criterionResult and criterionResults" },
  { section: "GLOSSARY", path: "payload/ts/domain/evidence/rules.ts", name: "the principal's word", times: 2, why: "to say the principal's direction" },
  { section: "GLOSSARY", path: "payload/ts/domain/evidence/test-runs.ts", name: "the principal's word", times: 1, why: "to say the principal's direction" },
  { section: "GLOSSARY", path: "payload/ts/domain/landing/check.ts", name: "NamedForTheChecks", times: 1, why: "to say the release check" },
  { section: "GLOSSARY", path: "payload/ts/domain/landing/check.ts", name: "checks-are-taken-from-the-working-branch", times: 1, why: "to say the release check" },
  { section: "GLOSSARY", path: "payload/ts/domain/landing/timed-tests.ts", name: "The principal's word", times: 1, why: "to say the principal's direction" },
  { section: "GLOSSARY", path: "payload/ts/domain/permissions/places.ts", name: "Unplaced", times: 2, why: "a push that stands in no folder or branch it may run on, to be named by that" },
  { section: "GLOSSARY", path: "payload/ts/domain/shell-command/command-text.ts", name: "verbs", times: 6, why: "the second words of a program's commands, to be subcommands" },
  { section: "GLOSSARY", path: "payload/ts/domain/shell-command/programs.ts", name: "verbs", times: 9, why: "the second words of a program's commands, to be subcommands" },
  { section: "GLOSSARY", path: "payload/ts/domain/steps/condition-rules.ts", name: "StartedWriter", times: 1, why: "to say the writing agent" },
  { section: "GLOSSARY", path: "payload/ts/domain/steps/condition-rules.ts", name: "writer-starts-on-an-approved-plan", times: 1, why: "to say the writing agent" },
  { section: "GLOSSARY", path: "payload/ts/domain/steps/condition-rules.ts", name: "the principal's word", times: 1, why: "to say the principal's direction" },
  { section: "GLOSSARY", path: "payload/ts/domain/steps/decisions.ts", name: "the principal's word", times: 1, why: "to say the principal's direction" },
  { section: "GLOSSARY", path: "payload/ts/domain/steps/opinions.ts", name: "lifts", times: 2, why: "to say what ends an objection, which is no override" },
  { section: "GLOSSARY", path: "payload/ts/domain/steps/replies.ts", name: "replies", times: 1, why: "the file's own name, to say the principal's directions" },
  { section: "GLOSSARY", path: "payload/ts/events/outcome.ts", name: "Outcome", times: 1, why: "what a handler gives back, to be a result by its name" },
  { section: "GLOSSARY", path: "payload/ts/events/outcome.ts", name: "outcome", times: 1, why: "what a handler gives back, to be a result by its name" },
  { section: "GLOSSARY", path: "payload/ts/messages/rules/admission.ts", name: "no-more-writers-than-allowed", times: 1, why: "goes with the rule's name" },
  { section: "GLOSSARY", path: "payload/ts/messages/rules/agents.ts", name: "no-writer-started-by-agent", times: 1, why: "goes with the rule's name" },
  { section: "GLOSSARY", path: "payload/ts/messages/rules/agents.ts", name: "one-writer-for-task", times: 1, why: "goes with the rule's name" },
  { section: "GLOSSARY", path: "payload/ts/messages/rules/close-out.ts", name: "spec", times: 1, why: "the heading of a column in the table of an epic's ended waves, to be design, or a lasting exception where tables that stand are read by it" },
  { section: "GLOSSARY", path: "payload/ts/messages/rules/evidence.ts", name: "the principal's word", times: 1, why: "to say the principal's direction" },
  { section: "GLOSSARY", path: "payload/ts/messages/rules/landing.ts", name: "checks-are-taken-from-the-working-branch", times: 1, why: "goes with the rule's name" },
  { section: "GLOSSARY", path: "payload/ts/messages/rules/landing.ts", name: "the principal's word", times: 1, why: "to say the principal's direction" },
  { section: "GLOSSARY", path: "payload/ts/messages/rules/steps.ts", name: "writer-starts-on-an-approved-plan", times: 1, why: "goes with the rule's name" },
  { section: "GLOSSARY", path: "payload/ts/messages/tell/agent-start.ts", name: "checks-adversarial", times: 1, why: "a page of an agent's role, to be named as that page is" },
  { section: "GLOSSARY", path: "payload/ts/messages/tell/agent-start.ts", name: "checks-build", times: 1, why: "a page of an agent's role, to be named as that page is" },
  { section: "GLOSSARY", path: "payload/ts/messages/tell/agent-start.ts", name: "checks-evidence", times: 1, why: "a page of an agent's role, to be named as that page is" },
  { section: "GLOSSARY", path: "payload/ts/messages/tell/agent-start.ts", name: "checks-structure", times: 1, why: "a page of an agent's role, to be named as that page is" },
  { section: "GLOSSARY", path: "payload/ts/messages/tell/agent-start.ts", name: "lifted", times: 1, why: "an instruction binds until it is withdrawn" },
  { section: "HARNESS-NAMES", path: "payload/ts/operations/events/before-task-stop.ts", name: "backgroundTaskId", times: 1, why: "it searches Claude Code's own conversation for the member; the adapter is to hand over the text to look for" },
  { section: "SHELL-STRINGS", path: "payload/ts/domain/landing/check.ts", name: "parts.join(\" && \")", times: 1, why: "each setting is a quoted word of its own shell, and the whole is for somebody to type; to go through the one function that writes such a text" },
  { section: "SHELL-STRINGS", path: "payload/ts/domain/landing/code-host.ts", name: "`git push ${shellWord(remote)} ${shellWord(`${ref}:${ref}`)}`", times: 1, why: "each value is a quoted word, and the whole is for somebody to type; to go through the one function that writes such a text" },
  { section: "SHELL-STRINGS", path: "payload/ts/domain/landing/full-test-runs.ts", name: "`sh -c ${shellWord(`${testCommand} ${file}`)}`", times: 1, why: "each file's tests are a quoted word of their own shell, and the whole is for somebody to type; to go through the one function that writes such a text" },
  { section: "SHELL-STRINGS", path: "payload/ts/domain/landing/full-test-runs.ts", name: "files.map((file) => `sh -c ${shellWord(`${testCommand} ${file}`)}`).join(\" && \")", times: 1, why: "it joins those texts, and goes with them" },
  { section: "SHELL-STRINGS", path: "payload/ts/domain/permissions/actions.ts", name: "`gh pr merge ${number ?? \"<number>\"} --merge`", times: 1, why: "it shows a reader what was typed, and nothing starts it; to go through the one function that writes such a text" },
  { section: "SHELL-STRINGS", path: "payload/ts/domain/permissions/places.ts", name: "`git reflog ${first}`", times: 1, why: "it shows a reader what was typed, and nothing starts it; to go through the one function that writes such a text" },
  { section: "SHELL-STRINGS", path: "payload/ts/domain/permissions/places.ts", name: "`git stash ${first}`", times: 1, why: "it shows a reader what was typed, and nothing starts it; to go through the one function that writes such a text" },
];

/** What a section found beyond what is known, and each known fault that does not stand as often as its line says. */
export function beyondKnown(section: Known["section"], found: readonly string[], all: readonly Known[] = KNOWN): readonly string[] {
  const known = all.filter((one) => one.section === section);
  const isOf = ({ path, name }: Known, fault: string): boolean => fault.startsWith(`${path}:`) && fault.endsWith(`: ${name}`);
  return [
    ...found.filter((fault) => !known.some((one) => isOf(one, fault))),
    ...known.flatMap((one) => {
      const stands = found.filter((fault) => isOf(one, fault));
      const line = `${one.path}: ${one.name}`;
      if (stands.length === one.times) return [];
      if (stands.length === 0) return [`tests/shape/known.ts: stands no more, so its line goes: ${line}`];
      // Which of them is the new one no count can say, so all are shown.
      return [`tests/shape/known.ts: stands ${stands.length} times and not ${one.times}: ${line}`, ...(stands.length > one.times ? stands : [])];
    }),
  ];
}

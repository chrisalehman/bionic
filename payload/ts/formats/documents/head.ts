// The head of a document a person writes: the lines between its first, `---`, and the next such line, each a setting of the run. A key
// is one word. Keys bionic does not read may stand there too.
import { trimmed } from "../../core/text/blanks.ts";
import { anyWords, digits, type Kind, listBetween, oneWordOf, regression, RIGORS, settled, type SettingFault, type Stated, trueOrFalse, type ValuesOf, wholeNumber } from "./settings.ts";

export const INTENTS = ["build", "bugfix", "refactor", "tune", "spike", "incident-response"] as const;
export const SCALES = ["task", "wave", "epic"] as const;
export const CADENCES = ["once"] as const;
/** What a run is held to do, or is let off. */
export const OWED = ["required", "exempt"] as const;

/** One mark on each side of a value is no part of it. */
const QUOTATION_MARKS = /^["']|["']$/g;
/** A branch is named by the first word. The marks about that word are still there where others stood about the whole value. */
const branch: Kind<string> = (words) => {
  const name = words.replace(/[ \t\v\f\r].*$/s, "").replace(QUOTATION_MARKS, "");
  return { value: name === "" ? null : name, wrong: [] };
};

/** Every setting of a head that bionic reads. */
export const headSettings = {
  "governing-skill": anyWords,
  "sdlc-step": digits(/^[0-9]{1,9}$/),
  canonical_sdlc_version: anyWords,
  // No head may have it, whatever it says.
  mode: anyWords,

  epic: anyWords,
  wave: anyWords,
  seed: anyWords,
  spec: anyWords,
  requirements: anyWords,
  adrs: listBetween("·"),
  "design-ledger": anyWords,
  release: anyWords,

  intent: oneWordOf(INTENTS),
  rigor: oneWordOf(RIGORS),
  "rigor-override": anyWords,
  "rigor-minimum": anyWords,
  scale: oneWordOf(SCALES),
  "scale-recommendation": anyWords,
  regression,
  "regression-override": anyWords,
  "review-cadence": oneWordOf(CADENCES),
  walk: oneWordOf(OWED),
  architecture: oneWordOf(OWED),
  "architecture-reason": anyWords,
  // Where the principal chose it, who did and when stand behind the word.
  "design-interview": (words: string) => trueOrFalse(words.replace(/[ \t].*$/, "")),
  design: anyWords,
  "design-waived": anyWords,

  goals: { each: listBetween(";") },
  "starts-raise": { each: anyWords },
  forecast: anyWords,
  "fix-forecast": anyWords,
  passes: wholeNumber,
  "live-spend": wholeNumber,
  "size-room": anyWords,
  "overrun-code": wholeNumber,
  "overrun-comment": wholeNumber,
  "overrun-tests": wholeNumber,
  "overrun-tools": wholeNumber,
  "tests-growth-reason": anyWords,

  "working-branch": branch,
  "base-sha": anyWords,
  "integration-branch": branch,
  "archive-root": anyWords,
  surface_type: anyWords,
  language: anyWords,
  has_ui: trueOrFalse,
  multi_agent: trueOrFalse,
  deploy_target: anyWords,
  environments: anyWords,
  "parallel-budget": anyWords,
  model_plan: anyWords,
} as const;
export type HeadValues = ValuesOf<typeof headSettings>;

/** A run's steps by number. */
export const STEPS = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9] as const;

type LimitOf<Setting> = Setting extends `overrun-${infer Limit}` ? Limit : never;
const isLimit = (word: string): word is LimitOf<keyof typeof headSettings> => Object.hasOwn(headSettings, `overrun-${word}`);
/** What of the repository a plan limits the growth of: each has a setting of its own. */
export const GROWTH_LIMITS = Object.keys(headSettings).map((setting) => setting.replace(/^overrun-/, "")).filter(isLimit);
/** What only the principal's direction raises. */
export const ALLOWANCES = [...GROWTH_LIMITS, "landing-size", "review-passes", "live-spend"] as const;
/** The one they raise only at the permission prompt, which shows the figure: it is their money, and a program that submits text into the session could type a reply. */
export const RAISED_AT_THE_PROMPT: (typeof ALLOWANCES)[number] = "live-spend";

export interface Head {
  /** Every setting in the order of its lines, those bionic does not read and those stated again among them. */
  readonly stated: readonly Stated[];
  readonly values: HeadValues;
}
/** `no-setting`: a line that is not empty and no remark, and states nothing. */
export type HeadFault = SettingFault | { readonly line: number; readonly how: "no-head" | "head-not-closed" | "no-setting" };

const EDGE = "---";
const EMPTY_OR_REMARK = /^[ \t]*(#|$)/;

/** What a line states. */
function statedBy(text: string, line: number): Stated | null {
  const colon = text.indexOf(":");
  const key = trimmed(text.slice(0, Math.max(colon, 0)));
  if (colon < 1 || /[ \t]/.test(key)) return null;
  return { line, key, words: trimmed(text.slice(colon + 1)).replace(QUOTATION_MARKS, "") };
}

/** The head of a document from all its lines. One that is not closed goes on to the last of them. */
export function readHead(lines: readonly string[]): { readonly head: Head; readonly faults: readonly HeadFault[] } {
  const faults: HeadFault[] = [];
  const stated: Stated[] = [];
  if (lines[0] !== EDGE) faults.push({ line: 1, how: "no-head" });
  else {
    const end = lines.indexOf(EDGE, 1);
    if (end === -1) faults.push({ line: 1, how: "head-not-closed" });
    for (const [at, text] of lines.slice(1, end === -1 ? undefined : end).entries()) {
      const line = at + 2;
      const one = statedBy(text, line);
      if (one !== null) stated.push(one);
      else if (!EMPTY_OR_REMARK.test(text)) faults.push({ line, how: "no-setting" });
    }
  }
  const { values, faults: ofSettings } = settled(headSettings, stated);
  return { head: { stated, values }, faults: [...faults, ...ofSettings] };
}

// The working branch here and its copy at the code host. bionic pushes nothing: it says which push is to be typed, and holds the next
// landing until the copy is level.
import type { TaskId } from "../../core/ids.ts";
import { refuses, tells } from "../../core/rule.ts";
import { shellWord } from "../../core/text/shell-word.ts";
import type { CodeHostCopy } from "./types.ts";

type ToPush = { readonly branch: string; readonly here: string; /** Empty where the code host has no such branch. */ readonly there: string; readonly command: string };
/** The branch is named in full on both sides, so what is pushed follows neither the folder it is typed in nor a setting of git. */
export const copyAtTheCodeHostIsTold = tells({
  name: "copy-at-the-code-host-is-told",
  decides: "After a landing the orchestrator is told where the working branch stands at the code host and, unless that is level, the push that brings it there, to the letter. The push is never a forced one.",
  appliesTo: "tool",
  decide: ({ copy, remote }: { /** Null where the project has no code host. */ readonly copy: CodeHostCopy | null; /** The code host as git names it. */ readonly remote: string }): ToPush | null => {
    if (copy === null || copy.here === copy.there) return null;
    const ref = `refs/heads/${copy.branch}`;
    return { branch: copy.branch, here: copy.here, there: copy.there ?? "", command: `git push ${shellWord(remote)} ${shellWord(`${ref}:${ref}`)}` };
  },
});

interface NextLanding {
  readonly task: TaskId;
  readonly branch: string;
  readonly copy: CodeHostCopy | "not-read" | null;
}
type Behind = { readonly task: string; readonly branch: string; readonly here: string; readonly there: string; readonly isRead: boolean };
/** A branch the code host never had is the project's own choice to keep here, so it holds nothing. */
export const noLandingWhileTheCodeHostIsBehind = refuses({
  name: "no-landing-while-the-code-host-is-behind",
  decides: "Where the code host has the working branch, the next task lands only once that copy stands at the branch's head. Where it could not be read, the landing waits too.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ task, branch, copy }: NextLanding): Behind | null => {
    if (copy === "not-read") return { task, branch, here: "", there: "", isRead: false };
    return copy === null || copy.there === null || copy.here === copy.there ? null : { task, branch, here: copy.here, there: copy.there, isRead: true };
  },
});

export const codeHostRules = [copyAtTheCodeHostIsTold, noLandingWhileTheCodeHostIsBehind] as const;

// A machine that had both versions: 2.x's text, as its own shell puts it into the two files of the principal's, and 2.x's folders do not
// stand in the way of this version's setup nor of its guardrails, and the removal takes the text of either out and leaves everything else.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { existsSync } from "node:fs";
import { join } from "node:path";
import { MARKS } from "../../payload/ts/system/earlier-version.ts";
import { textByShell } from "../support/earlier-run.ts";
import { type HomeToSetUp, homeToSetUp, INSTALLED, put, putPlugins, sessionIn, textAt } from "../support/home-to-set-up.ts";
import { call, message } from "../support/tool-answers.ts";

const ABOVE = { shell: "export A=1\n\n", instructions: "# Mine\n\nA rule of mine.\n" } as const;
const filesOf = ({ home, claudeHome }: HomeToSetUp): readonly [string, string] => [join(home, ".zshrc"), join(claudeHome, "CLAUDE.md")];
const textOf = (one: HomeToSetUp): readonly (string | null)[] => filesOf(one).map((path) => textAt(path));
const earlierFolders = ({ claudeHome, project, git, temp }: HomeToSetUp): readonly string[] =>
  [join(claudeHome, "bionic"), join(claudeHome, "logs"), join(project, ".bionic/tmp"), join(temp, "bionic-scratch-1"), join(git, "bionic-seal")];

/** A home with lines of the principal's, in which 2.x then was set up and left its folders. */
function withEarlier(): HomeToSetUp {
  const one = homeToSetUp();
  const [shell, instructions] = filesOf(one);
  put(shell, ABOVE.shell);
  put(instructions, ABOVE.instructions);
  textByShell(one);
  putPlugins(one, INSTALLED);
  for (const folder of earlierFolders(one)) put(join(folder, "a"), "a\n");
  const [inShell, inInstructions] = textOf(one);
  // Were the shell to write nothing here, there would be nothing to take out either.
  expect([inShell?.startsWith(`${ABOVE.shell}${MARKS.shellStart.start}\n`), inInstructions?.startsWith(`${ABOVE.instructions}${MARKS.instructions.start}\n`)]).toEqual([true, true]);
  return one;
}

describe("INSTALL", () => {
  test("the removal takes 2.x's text out of both files, and each is what it was before 2.x wrote there", async () => {
    const one = withEarlier();
    await using claude = sessionIn(one);
    for (const item of ["claude-proxy", "working-principles"]) expect((await call(claude, "setup_remove", { item })).result.failed).toBe(false);
    expect(textOf(one)).toEqual([ABOVE.shell, ABOVE.instructions]);
  });

  test("the export an earlier 2.x put beside its function goes too, and lines added since stay where they are", async () => {
    const one = withEarlier();
    const [shell, instructions] = filesOf(one);
    const { start, end } = MARKS.exports;
    put(shell, `${textAt(shell) ?? ""}alias b=c\n\n${start}\nexport CLAUDE_CODE_ENABLE_TODO_TOOLS=1\n${end}\nalias d=e\n`);
    put(instructions, `${textAt(instructions) ?? ""}Another rule of mine.\n`);
    await using claude = sessionIn(one);
    expect((await call(claude, "setup_remove", { all: true })).result.failed).toBe(false);
    expect(textOf(one)).toEqual([`${ABOVE.shell}alias b=c\nalias d=e\n`, `${ABOVE.instructions}Another rule of mine.\n`]);
  });

  test("setup and a guardrail work with 2.x's files in place, and the removal takes off what this version made and names what 2.x kept", async () => {
    const one = withEarlier();
    const own = [join(one.git, "bionic-3"), join(one.project, ".bionic/state"), join(one.claudeHome, "bionic-3")];
    {
      await using claude = sessionIn(one);
      expect((await call(claude, "setup_run", { item: "working-principles" })).result.failed).toBe(false);
      expect((await call(claude, "setup_run", { item: "claude-proxy" })).result.failed).toBe(false);
      // Of the files in which two versions wrote, each has one pair of marks.
      expect(textOf(one).map((text, at) => (text ?? "").split([MARKS.shellStart, MARKS.instructions][at]?.start ?? "").length)).toEqual([2, 2]);
      expect((await claude.call("Bash", { command: `echo a > ${join(one.git, "bionic-3/a")}` })).before.decision).toBe("refused");
      expect(own.map((path) => existsSync(path))).toEqual([true, true, true]);
      const { result: { text, failed } } = await call(claude, "setup_remove", { all: true });
      expect([failed, text.includes(message("setup-earlier-folders", { folders: earlierFolders(one) }))]).toEqual([false, true]);
    }
    expect(own.map((path) => existsSync(path))).toEqual([false, false, false]);
    expect(textOf(one)).toEqual([ABOVE.shell, ABOVE.instructions]);
    expect(earlierFolders(one).map((folder) => textAt(join(folder, "a")))).toEqual(earlierFolders(one).map(() => "a\n"));
  });
});

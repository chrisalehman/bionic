// Every listed event has one time limit, the one the plugin's list gives Claude Code, and the core answers three seconds before it.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { readEvent } from "../../payload/ts/claude-code/events-in.ts";
import { pluginList } from "../../payload/ts/claude-code/list-source.ts";
import { answerEvent } from "../../payload/ts/events/answering.ts";
import { deadlineOf, EVENT_NAMES, type EventName, TABLE } from "../../payload/ts/events/table.ts";
import { type Clock, clock } from "../../payload/ts/system/clock.ts";
import { fileAt, FINAL_BUILD } from "../../tools/ts/recorded.ts";
import { storeOf, world } from "../start/planted.ts";
import { handedOver, SAMPLES } from "../support/listed-event.ts";

const store = await storeOf(world());

/** The seconds after which a handler that never ends is given up, and the seconds its course told it. */
async function givenUpAfter<Name extends EventName>(name: Name): Promise<readonly [number, number]> {
  const waits: number[] = [];
  const still: Clock = {
    ...clock,
    passed: () => 100,
    after: (seconds, work) => {
      waits.push(seconds);
      queueMicrotask(work);
      return () => {};
    },
  };
  const input = readEvent(name, handedOver(name, SAMPLES[name]));
  if (!input.ok) throw new Error(`the sample of ${name} has no ${input.error.field}`);
  let told = 0;
  const endless = (_: unknown, course: { readonly deadline: number }): Promise<never> => {
    told = course.deadline - 100;
    return new Promise(() => {});
  };
  await answerEvent(name, endless, input.value, { clock: still, store }, new AbortController().signal);
  const [wait = -1, ...more] = waits;
  expect(more).toEqual([]);
  return [wait, told];
}

interface Shell {
  readonly hooks: Readonly<Record<string, readonly { readonly matcher?: string; readonly hooks: readonly { readonly command: string; readonly timeout: number }[] }[]>>;
}

describe("LIMITS", () => {
  test("the core answers each event three seconds before its limit, and tells the handler that moment", async () => {
    const told: (readonly [string, number, number])[] = [];
    for (const name of EVENT_NAMES) told.push([name, ...(await givenUpAfter(name))]);
    expect(told).toEqual(EVENT_NAMES.map((name) => [name, TABLE[name].limitSeconds - 3, TABLE[name].limitSeconds - 3]));
    expect([deadlineOf("before-shell-command"), deadlineOf("before-agent-start"), deadlineOf("turn-end")]).toEqual([57, 22, 7]);
  });

  test("the limits are the released shell's, for each of its scripts whose event is still listed", () => {
    const shell = JSON.parse(fileAt(FINAL_BUILD, "hooks/hooks.json")) as Shell;
    const limitOf = (script: string, event: string, matcher?: string): number | undefined =>
      shell.hooks[event]?.filter((group) => group.matcher === matcher).flatMap(({ hooks }) => hooks).find(({ command }) => command.endsWith(`/${script}`))?.timeout;
    const shells: readonly (readonly [EventName, number | undefined])[] = [
      ["before-shell-command", limitOf("bash-walls.sh", "PreToolUse", "Bash")],
      ["before-task-stop", limitOf("stop.sh", "PreToolUse", "TaskStop")],
      ["before-agent-start", limitOf("dispatch-preflight.sh", "PreToolUse", "Agent|SendMessage")],
      ["before-file-write", limitOf("canonical-sdlc-governing-skill.sh", "PreToolUse", "Write|Edit")],
      ["turn-end", limitOf("stop.sh", "Stop")],
      ["agent-turn-end", limitOf("stop.sh", "SubagentStop")],
      ["command-page-expanded", limitOf("engage.sh", "UserPromptExpansion")],
      ["permission-request", limitOf("permission-answer.sh", "PermissionRequest")],
    ];
    expect(shells.map(([name, limit]) => [name, limit ?? null])).toEqual(shells.map(([name]) => [name, TABLE[name].limitSeconds]));
  });

  test("the plugin's list gives Claude Code each event's own limit", () => {
    const limits = [...JSON.stringify(pluginList()).matchAll(/"tool":"([^"]+)".*?"timeout":(\d+)/g)].map(([, tool = "", seconds]): readonly [string, number] => [tool, Number(seconds)]);
    expect(new Map(limits)).toEqual(new Map(EVENT_NAMES.map((name) => [name, TABLE[name].limitSeconds])));
  });
});

// The holding of a heavy command, as the last part of the answer to a shell command: once every other rule has let the command go on, it
// asks admission control for room and waits for it inside the answer. What lets it in is a reservation that lapses, so nothing of
// bionic's runs inside the command, and no end of it has to be reported.
import { consult } from "../../core/consult.ts";
import type { SessionId, ToolCallId } from "../../core/ids.ts";
import { heavyCommandsIn, sentToTheBackgroundBy, type TypedCommand } from "../../domain/admission/heavy-commands.ts";
import { coresForACommand, HOLD_SECONDS, heavyCommandIsHeld, noHeavyCommandWithoutRoom, roomOfTheMachine, roomRefusedUntil } from "../../domain/admission/load-rules.ts";
import { isShortFor, promisedBeside } from "../../domain/admission/slots.ts";
import type { MachineNow } from "../../domain/admission/capacity.ts";
import type { Refusal } from "../../domain/declared.ts";
import { sessionRecord } from "../../formats/records/session-record.ts";
import type { Clock } from "../../system/clock.ts";
import { type Project, projectKey } from "../../system/store.ts";
import type { Working } from "../apply.ts";
import { addRoomSeen, costsMeasured, endSlots, isLetIn, machineAsKept, machineNow, requestSlot, settledEntries } from "../admission.ts";
import type { InputOf } from "../asked.ts";
import { known } from "../checkout.ts";
import { failsOnUnread, recordAt } from "../kept.ts";
import { addToSession } from "../sessions.ts";

export interface CommandToHold {
  readonly session: SessionId;
  readonly toolCall: ToolCallId;
  readonly project: Project;
  readonly typed: TypedCommand;
}
const RULES = [noHeavyCommandWithoutRoom] as const;
type Held = InputOf<typeof heavyCommandIsHeld>;

/** Gives nothing where the command may go on, at once or after a wait, and else the refusal. `holdSeconds` is the one setting of how long a command is held. */
export async function heldForRoom({ session, toolCall, project, typed }: CommandToHold, working: Working, holdSeconds: number = HOLD_SECONDS): Promise<readonly Refusal[]> {
  const commands = heavyCommandsIn(typed);
  if (commands.length === 0) return [];
  const key = known(projectKey(project.folder));
  const { clock, store } = working;
  const [began, askedAt] = [clock.passed(), clock.now()];
  const of = { sentBy: sentToTheBackgroundBy(typed), refusedUntil: roomRefusedUntil(await recordAt(sessionRecord, { session }, store, failsOnUnread)), holdSeconds };
  const now = (letIn: boolean | null): Held => ({ ...of, letIn, heldSeconds: clock.passed() - began, now: clock.now() });

  const first = now(null);
  const { answer } = heavyCommandIsHeld.decide(first);
  if (answer === "no-room") return consult(RULES, first, [], "never");

  const [entries, costs] = await Promise.all([settledEntries(clock.now(), store), costsMeasured(store)]);
  // They run one after another, so together they take what the most costly of them takes.
  const coresOn = (machine: MachineNow): number => Math.max(...commands.map((command) => coresForACommand.decide({ costs, project: key, command, machine })));
  const machine = answer === "goes-on" ? await machineAsKept({ entries, costs }, store) : await machineNow({ entries, costs, askedAt, isShortOfCores: (one) => isShortFor(coresOn(one), one) }, working);
  const request = await requestSlot({ work: { kind: "heavy-command", session, call: toolCall }, cores: coresOn(machine), room: roomOfTheMachine.decide(machine) }, working);
  if (answer === "goes-on") return [];

  let held = now(await isLetIn(request, working));
  const hasWaited = heavyCommandIsHeld.decide(held).answer === "wait";
  while (heavyCommandIsHeld.decide(held).answer === "wait") {
    // The cores are measured anew for each look, which takes two seconds and so paces them.
    const seen = await within(holdSeconds - held.heldSeconds, machineNow({ entries, costs, askedAt: clock.now(), isShortOfCores: () => true }, working), clock);
    if (seen !== null) {
      const machine = { ...seen, promised: promisedBeside(await settledEntries(clock.now(), store), request) };
      await addRoomSeen({ request, cores: coresOn(machine), room: roomOfTheMachine.decide(machine) }, working);
    }
    held = now(await isLetIn(request, working));
  }
  const refusals = consult(RULES, held, [], "never");
  // A later command of the session rests on how this one's wait ended. Where that cannot be kept, it is held anew.
  for (const { facts } of refusals) await addToSession(session, { kind: "told", what: noHeavyCommandWithoutRoom.name, about: facts.tryAgainAt }, working, toolCall);
  if (refusals.length > 0) await endSlots([{ kind: "slot-given-back", request }], working);
  else if (hasWaited) await addToSession(session, { kind: "told", what: heavyCommandIsHeld.name, about: toolCall }, working, toolCall);
  return refusals;
}

/** What the work gives, or null where so many seconds have passed before it. */
async function within<T>(seconds: number, work: Promise<T>, clock: Clock): Promise<T | null> {
  let callOff = (): void => {};
  const over = new Promise<null>((giveUp) => { callOff = clock.after(seconds, () => giveUp(null)); });
  try {
    return await Promise.race([work, over]);
  } finally {
    callOff();
  }
}

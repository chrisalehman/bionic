// What the rules of `domain/admission/` say.
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/admission/rules.ts";
import type { Wordings } from "../wording.ts";

type Facts = FactsIn<typeof rules>;

/** Cores are measured to a hundredth at best. */
const inCores = (cores: number): string => String(Number(cores.toFixed(2)));
const NO_ROOM: { readonly [Why in Facts["no-agent-work-without-room"]["why"]]: (facts: Facts["no-agent-work-without-room"]) => string } = {
  "no-room": ({ cores, free, inUse, capacity, promised }) =>
    `there is no room for it on this machine now. It needs ${inCores(cores)} core${cores === 1 ? "" : "s"}, and ${inCores(free)} free: of ${inCores(capacity)} for work, ${inCores(inUse)} in use and ${inCores(promised)} promised to work that was let in before. Try again once some of the work on this machine is done`,
  "not-measured": () => "the cores in use could not be read, and then an agent is set to work only where nothing else is at work on this machine. Try again once some of it is done, or once the machine can be measured",
  "over": () => "its request for room was over before it was answered. Try again",
};

export const wordings: Wordings<Facts> = {
  "no-agent-work-without-room": (facts) => `bionic: no agent was set to work, because ${NO_ROOM[facts.why](facts)}.`,
};

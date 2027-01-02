// The cores a piece of work is promised before it starts: what such work took before, raised by what earlier promises turned out to be.
import type { Id } from "../../core/ids.ts";
import { valueAt } from "../../core/numbers.ts";
import type { MeasuredCost } from "../../formats/home-store/measured-costs.ts";
import { entriesOfKind } from "../run/entries.ts";
import { coresForWork, freeCores, type MachineNow } from "./capacity.ts";
import type { AskedCommand } from "./heavy-commands.ts";

/** What one run of tests took where nobody measured one yet. */
const TEST_RUN_CORES = 1.61;
/** How many of the newest measurements count: of one command, of the promises, and of the agents. */
const [RUNS, PROMISES, AGENTS] = [3, 60, 100] as const;
/** A promise is raised no further than this. */
const RAISED_AT_MOST = 3;

const median = (values: readonly number[]): number | null => valueAt(0.5, values);
/** The most of them. Of three or more, one over twice the median was measured beside something else and is left out. */
function most(values: readonly number[]): number | null {
  const middle = median(values);
  if (middle === null) return null;
  return Math.max(...(values.length < RUNS ? values : values.filter((value) => value <= 2 * middle)));
}

const coresIn = (runs: readonly { readonly cores: number | null }[]): readonly number[] => runs.flatMap(({ cores }) => (cores === null ? [] : [cores]));

/** What every promise is raised by: what the machine showed of the earlier ones, divided by what they were. */
export function raisedBy(costs: readonly MeasuredCost[]): number {
  const ratios = entriesOfKind(costs, "promises-measured").flatMap(({ promised, inUse, withoutBionic, factor }) => (promised > 0 ? [Number((((inUse - withoutBionic) * factor) / promised).toPrecision(3))] : []));
  return Math.min(RAISED_AT_MOST, Math.max(1, median(ratios.slice(-PROMISES)) ?? 1));
}
const raised = (cores: number, by: number): number => Math.round(cores * by * 100) / 100;

/** What stands for work of which nobody knows the cost: the median of what each command takes. */
function ofAnyCommand(costs: readonly MeasuredCost[]): number {
  const commands = Map.groupBy(entriesOfKind(costs, "command-measured").filter(({ cores }) => cores !== null), ({ project, key }) => `${project} ${key}`);
  const each = [...commands.values()].flatMap((runs) => most(coresIn(runs).slice(-RUNS)) ?? []);
  return raised(median(each) ?? TEST_RUN_CORES, raisedBy(costs));
}

export interface CommandToPromise {
  readonly costs: readonly MeasuredCost[];
  readonly project: Id<"project">;
  readonly command: AskedCommand;
  readonly machine: MachineNow;
}
/**
 * What the command took the last times in its project, or else in the one that ran it last. Where nobody measured it, a check and a run of
 * tests count as one run of tests, and other heavy work as all the whole cores that are free, for it takes what it finds. A run of every
 * test takes all there is for work, so that nothing stands beside it.
 */
export function coresOfCommand({ costs, project, command: { key, kind, whole }, machine }: CommandToPromise): number {
  if (whole) return coresForWork(machine);
  const runs = entriesOfKind(costs, "command-measured").filter((run) => run.key === key);
  const from = runs.some((run) => run.project === project) ? project : runs.at(-1)?.project;
  const took = most(coresIn(runs.filter((run) => run.project === from).slice(-RUNS)));
  if (took === null && (kind === "browser" || kind === "compile")) return Math.max(1, Math.floor(freeCores(machine) ?? 0));
  return raised(took ?? TEST_RUN_CORES, raisedBy(costs));
}

/** The folder that holds the plans this one stands among. A plan in no such folder stands alone. */
const documentsOf = (plan: string): string => /^.*\/plans\//s.exec(plan)?.[0] ?? plan;
/** What the agents of this plan took, or else those of the plans beside it. Its tests come late, so an agent is promised their cores from its start. */
export function coresOfWritingAgent({ costs, plan }: { readonly costs: readonly MeasuredCost[]; readonly plan: string }): number {
  const agents = entriesOfKind(costs, "agent-measured").slice(-AGENTS).filter(({ cores }) => cores > 0);
  const own = median(coresIn(agents.filter((agent) => agent.plan === plan)));
  return own ?? median(coresIn(agents.filter((agent) => documentsOf(agent.plan) === documentsOf(plan)))) ?? ofAnyCommand(costs);
}

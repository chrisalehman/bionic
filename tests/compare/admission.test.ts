// Admission control decides as the shell does: each of its rules is one comparison here, over machines and measurements that are drawn
// together. The shell is handed them as the files of its store and as what its readers of the machine would say.
//
// What bionic let in is always newer than the figure of the cores in use. Of older work the shell takes it that the figure shows it, and
// the new code counts every slot and reservation in full until its end.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { maskCommand } from "../../payload/ts/core/mask.ts";
import { coresForWork, freeCores, type MachineNow, type WritersAsked, writersThatFit } from "../../payload/ts/domain/admission/capacity.ts";
import { coresOfCommand, coresOfWritingAgent } from "../../payload/ts/domain/admission/promised-cores.ts";
import type { MeasuredCost } from "../../payload/ts/formats/home-store/measured-costs.ts";
import { FINAL_BUILD } from "../../tools/ts/recorded.ts";
import { idOf } from "../formats/samples.ts";
import { at } from "../support/rule-cases.ts";
import { type Draws, some } from "../support/seeded.ts";
import { comparison } from "./tool.ts";

const LIBRARIES = ["gate.sh", "cmd-class.sh"].map((name) => `payload/scripts/lib/${name}`);

// ---- a machine, what was measured on it, and what is at work

/** The shell names a project by eight letters. */
const PROJECTS = ["aaaaaaaa", "bbbbbbbb", "cccccccc"] as const;
const KEYS = ["a.test.sh", "b.test.sh", "tsc_-p_."] as const;
const PLANS = ["/w/docs/plans/e/one.plan.md", "/w/docs/plans/two.plan.md", "/v/docs/plans/one.plan.md", "/v/loose.plan.md"] as const;
const KINDS = ["test-run", "check", "browser", "compile"] as const;

interface Drawn {
  readonly cores: number;
  readonly share: number | null;
  readonly keptBack: number | null;
  readonly inUse: number | null;
  readonly memory: number | null;
  /** The memory as it was while nothing was let in. */
  readonly before: number;
  /** The cores promised to each command that was let in, and to each agent that has run none yet. */
  readonly commands: readonly number[];
  readonly agents: readonly number[];
  readonly waited: number;
  readonly ran: number;
  readonly costs: readonly MeasuredCost[];
  readonly plan: string;
  readonly project: string;
  readonly key: string;
  readonly kind: (typeof KINDS)[number];
}
const hundredths = (below: Draws["below"], limit: number): number => (10 + below(limit * 100)) / 100;
function costOf(pick: Draws["pick"], below: Draws["below"]): MeasuredCost {
  const what = below(6);
  const entry: MeasuredCost["entry"] = what === 0
    ? { kind: "promises-measured", promised: hundredths(below, 8), inUse: hundredths(below, 16), withoutBionic: hundredths(below, 3), factor: pick([1, 1, 1.5, 2.25]) }
    : what <= 2
      ? { kind: "agent-measured", agent: idOf("agent", "a1"), plan: pick(PLANS), cores: hundredths(below, 6), seconds: 60 }
      : { kind: "command-measured", project: idOf("project", pick(PROJECTS)), key: maskCommand({ raw: pick(KEYS) }), fileVersion: null, seconds: 9, passed: true, inUse: null, cores: below(7) === 0 ? null : hundredths(below, 8) };
  return { at: at(0), entry };
}
function draw(pick: Draws["pick"], below: Draws["below"]): Drawn {
  const many = (most: number, limit: number): readonly number[] => Array.from({ length: below(most) }, () => hundredths(below, limit));
  const cores = pick([1, 2, 4, 8, 10, 16, 16, 32, 32]);
  const commands = pick([[], [], many(4, 4)]);
  const memory = pick([null, 10, 40, 40, 60, 60, 91, 92, 93, 97]);
  return {
    cores, commands, memory, share: pick([null, null, null, 50, 75, 100, 1, 0, 101]), keptBack: pick([null, null, 0, 0.5, 2, 4.25, cores, cores + 1]), inUse: below(8) === 0 ? null : below(cores * pick([20, 50, 100])) / 100,
    // With nothing let in the shell has just kept the memory it read.
    before: commands.length === 0 && memory !== null ? memory : pick([10, 50, 95]), agents: pick([[], many(4, 4)]),
    waited: pick([0, 0, 0, 0, 10, 50]), ran: pick([0, 20, 50]), costs: Array.from({ length: pick([0, 1, 3, 12, 24]) }, () => costOf(pick, below)),
    plan: pick(PLANS), project: pick(PROJECTS), key: pick(KEYS), kind: pick(KINDS),
  };
}
const drawn = some(153, 480, draw);

// ---- what the shell is handed

const linesOf = (lines: readonly string[]): string => lines.map((line) => `${line}\n`).join("");
/** The files of the shell's store for what was measured, and the calls that have it work out what its promises turned out to be. */
function storeOf({ costs }: Drawn): { readonly files: Readonly<Record<string, string>>; readonly calls: readonly string[] } {
  const files = new Map<string, readonly string[]>();
  const add = (file: string, line: string): void => void files.set(file, [...(files.get(file) ?? []), line]);
  const calls: string[] = [];
  const order: string[] = [];
  for (const { entry } of costs) {
    if (entry.kind === "agent-measured") add("gate/cost/agents", `${entry.cores} ${entry.seconds} 1 a1 ${entry.plan}`);
    if (entry.kind === "promises-measured") calls.push(`ratio ${entry.promised} ${entry.inUse} ${entry.withoutBionic} ${entry.factor}`);
    if (entry.kind !== "command-measured") continue;
    const file = `gate/cost/${entry.project}%${entry.key}`;
    add(file, `${entry.seconds}:1::${entry.cores ?? ""}`);
    order.push(file);
  }
  // Of two projects the shell takes the one whose file was written last.
  const last = [...new Set(order.toReversed())].toReversed();
  return { files: Object.fromEntries([...files].map(([file, lines]) => [file, linesOf(lines)])), calls: [...calls, ...last.map((file, place) => `touch -t 2026110100${String(place).padStart(2, "0")} '${file}'`)] };
}
function givenOf(one: Drawn): { readonly files: Readonly<Record<string, string>> } {
  const { files, calls } = storeOf(one);
  const state = [
    `CORES=${one.cores}`, `READING=${one.memory ?? -1}`, `PLAN='${one.plan}'`, `PROJECT=${one.project}`, `KEY='${one.key}'`, `CLASS=${one.kind === "test-run" ? "suite" : one.kind}`,
    `_G_BUSY=${one.inUse ?? ""}`, "_G_FROM=1000", `_G_UNF=${one.commands.length}`, "_G_WHOLE=0", "_G_WAIT=0", `_G_IDLE=${one.before}`, `_G_WAITED=${one.waited}`, `_G_RAN=${one.ran}`,
    `_G_PROM='${linesOf(one.commands.map((cores) => `0:${cores}:9:1000`))}'`, `PLACES='${linesOf(one.agents.map((cores) => `s:a\tT1\t1\t${cores}`))}'`,
  ];
  return {
    files: {
      ...files, "gate/cost/.none": "", "state": linesOf(state), "calls": linesOf(calls),
      ...(one.share === null ? {} : { "claude/bionic/share": `${one.share}\n` }), ...(one.keptBack === null ? {} : { "claude/bionic/reserve": `${one.keptBack}\n` }),
    },
  };
}
/** Loads one machine: what the shell would measure is said, and the rest it reads from its store. */
const MACHINE = `
  export CLAUDE_CONFIG_DIR="$PWD/claude"; _GD="$PWD/gate"
  . ./state || exit 9
  _gate_cores() { echo "$CORES"; }
  gate_places() { GATE_PLACES="$PLACES"; }
  _gate_plan_key() { printf '%s' "$1"; }
  ratio() {
    (
      eval "_gate_busy() { _G_BUSY=$2 _G_FROM=1000; }; _gate_hold() { _G_REST=$3; }"
      echo "$4 1 1" > "$_GD/factor"; _G_PROM=''; _gate_ratio "0:$1:9:1"
    )
  }
  . ./calls
  _gate_factor_put`;

// ---- the same machine for the new code

const sumOf = (cores: readonly number[]): number => cores.reduce((sum, one) => sum + one, 0);
const machineOf = ({ cores, share, keptBack, inUse, memory, before }: Drawn, promised: number): MachineNow => ({
  cores, settings: share === null && keptBack === null ? null : { sharePercent: share ?? 92, coresKeptBack: keptBack ?? 1 },
  load: { cores: inUse === null ? null : { at: at(0), cores: inUse, overSeconds: 2 }, memoryUsedPercent: memory }, memoryWithoutBionic: before, promised,
});
/** As the shell prints a number. */
const printed = (value: number): number => Number(value.toPrecision(6));

describe("ADMISSION", () => {
  interface Room {
    /** The cores there are for work. */
    readonly work: number;
    /** What one more agent is promised, and the cores that are free for it: null where nobody could say. */
    readonly needs: number;
    readonly free: number | null;
    /** How many more fit, of no more than the shell was asked for. */
    readonly fit: number;
    /** What the command is promised. */
    readonly command: number;
  }
  const ASKED = 4;
  const askedOf = (one: Drawn, promised = sumOf([...one.commands, ...one.agents])): WritersAsked =>
    ({ machine: machineOf(one, promised), needs: coresOfWritingAgent(one), testsWaited: one.waited, testsRan: one.ran });
  const roomOf = (one: Drawn, asked = askedOf(one)): Room => {
    const free = freeCores(asked.machine);
    const command = { key: maskCommand({ raw: one.key }), kind: one.kind, whole: false };
    return {
      work: printed(coresForWork(asked.machine)), needs: printed(asked.needs), free: free === null ? null : printed(free), fit: Math.min(ASKED, writersThatFit(asked).count),
      command: printed(coresOfCommand({ costs: one.costs, project: idOf("project", one.project), command, machine: machineOf(one, sumOf(one.commands)) })),
    };
  };

  test("the machines hold each answer and each reason for it", () => {
    const answers = drawn.map((one) => writersThatFit(askedOf(one)));
    for (const why of ["cores", "memory", "tests-wait", "not-measured", null] as const) expect(answers.filter((one) => one.why === why).length).toBeGreaterThan(15);
    for (const count of [1, 2, 3]) expect(answers.filter((one) => one.count === count).length).toBeGreaterThan(5);
    expect(new Set(drawn.map((one) => roomOf(one).needs)).size).toBeGreaterThan(50);
    expect(drawn.filter((one) => one.keptBack === one.cores).length).toBeGreaterThan(15);
  });

  describe("whether one more writing agent fits, and what it and a command are promised", () => comparison<Drawn, Room>({
    commit: FINAL_BUILD, load: LIBRARIES, inputs: drawn, limit: 900, parts: 4, given: givenOf,
    ask: `${MACHINE}
      echo "work=$(_gate_share_cores)"
      k=0; first=''
      while [ "$k" -lt ${ASKED} ]; do
        line="$(_gate_room_line "$READING" "$k" "$PLAN")"; rc=$?
        [ -n "$first" ] || { first="$line"; echo "$line" | tr ' ' '\\n'; }
        [ "$rc" = 0 ] || break
        k=$((k + 1))
      done
      echo "fit=$k"
      _gate_free
      c="$(_gate_cores_for work "$CLASS" "$KEY" "$(_gate_cost_home "$KEY" "$PROJECT")")"
      [ "$c" != - ] || { c="\${_G_FREE%%.*}"; [ "\${c:-0}" -ge 1 ] || c=1; }
      echo "command=$c"`,
    read: ({ out, err, rc }) => {
      if (err !== "" || rc !== 0) throw new Error(`the shell did not answer, status ${rc}: ${err}`);
      const said = new Map(out.split("\n").map((line) => [line.slice(0, line.indexOf("=")), line.slice(line.indexOf("=") + 1)]));
      const of = (name: string): number => {
        const value = said.get(name);
        if (value === undefined || !/^[0-9.]+$/.test(value)) throw new Error(`the shell says no ${name}: ${out}`);
        return printed(Number(value));
      };
      return { work: of("work"), needs: of("needs"), free: said.get("free") === "-" ? null : of("free"), fit: of("fit"), command: of("command") };
    },
    ours: (one) => roomOf(one),
    // What bionic let in is left out of the count until the machine shows it.
    fault: (one) => roomOf(one, askedOf(one, 0)),
  }));
});

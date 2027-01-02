// Admission control decides as the shell does: each of its rules is one comparison here, over machines and measurements that are drawn
// together. The shell is handed them as the files of its store and as what its readers of the machine would say.
//
// What bionic let in is always newer than the figure of the cores in use. Of older work the shell takes it that the figure shows it, and
// the new code counts every slot and reservation in full until its end.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { maskCommand } from "../../payload/ts/core/mask.ts";
import { valueAt } from "../../payload/ts/core/numbers.ts";
import { coresForWork, freeCores, type MachineNow, roomNow, type WritingAgentsAsked, writingAgentsWithRoom } from "../../payload/ts/domain/admission/capacity.ts";
import { coresOfCommand, coresOfWritingAgent } from "../../payload/ts/domain/admission/promised-cores.ts";
import { requestAtItsPlace } from "../../payload/ts/domain/admission/slot-rules.ts";
import { slotsOf } from "../../payload/ts/domain/admission/slots.ts";
import type { AdmissionEntry } from "../../payload/ts/formats/home-store/admission-record.ts";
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
  const askedOf = (one: Drawn, promised = sumOf([...one.commands, ...one.agents])): WritingAgentsAsked =>
    ({ machine: machineOf(one, promised), needs: coresOfWritingAgent(one), testsWaited: one.waited, testsRan: one.ran });
  const roomOf = (one: Drawn, asked = askedOf(one)): Room => {
    const free = freeCores(asked.machine);
    const command = { key: maskCommand({ raw: one.key }), kind: one.kind, whole: false };
    return {
      work: printed(coresForWork(asked.machine)), needs: printed(asked.needs), free: free === null ? null : printed(free), fit: Math.min(ASKED, writingAgentsWithRoom(asked).count),
      command: printed(coresOfCommand({ costs: one.costs, project: idOf("project", one.project), command, machine: machineOf(one, sumOf(one.commands)) })),
    };
  };

  test("the machines hold each answer and each reason for it", () => {
    const answers = drawn.map((one) => writingAgentsWithRoom(askedOf(one)));
    for (const why of ["cores", "memory", "tests-wait", "not-measured", null] as const) expect(answers.filter((one) => one.why === why).length).toBeGreaterThan(15);
    for (const count of [1, 2, 3]) expect(answers.filter((one) => one.count === count).length).toBeGreaterThan(5);
    expect(new Set(drawn.map((one) => roomOf(one).needs)).size).toBeGreaterThan(50);
    expect(drawn.filter((one) => one.keptBack === one.cores).length).toBeGreaterThan(15);
  });

  test("the middle of what was measured on each machine is the shell's to the last digit", () => {
    const measured = drawn.map(({ costs }) => costs.flatMap(({ entry }) => ("cores" in entry && entry.cores !== null ? [entry.cores] : []))).filter((cores) => cores.length > 0);
    /** As `median` of `lib/gate.sh` has it. */
    const shells = (cores: readonly number[]): number => {
      const [inOrder, half] = [cores.toSorted((a, b) => a - b), Math.floor(cores.length / 2)];
      const [low = NaN, high = NaN] = inOrder.slice(cores.length % 2 === 0 ? half - 1 : half, half + 1);
      return cores.length % 2 === 0 ? (low + high) / 2 : low;
    };
    expect(measured.filter((cores) => cores.length % 2 === 0).length).toBeGreaterThan(100);
    expect(measured.map((cores) => valueAt(0.5, cores))).toEqual(measured.map(shells));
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

  // ---- a request at its place

  type Step = readonly ["ask" | "end" | "dead", number];
  /** One machine, and what becomes of it step by step: a request for so many cores, the end of a request, the death of its holder. */
  interface Line {
    readonly cores: number;
    readonly share: number;
    readonly keptBack: number;
    readonly inUse: number | null;
    readonly memory: number | null;
    readonly steps: readonly Step[];
  }
  function drawLine(pick: Draws["pick"], below: Draws["below"]): Line {
    const cores = 4 + below(9);
    // Whole and half cores meet the edge of the room often, and hundredths are what is measured.
    const unit = pick([0.5, 0.01]);
    const steps: Step[] = [];
    let asked = 0;
    for (let step = 0; step < 9; step += 1) {
      const what = asked === 0 ? 0 : below(5);
      if (what < 3) asked += 1;
      steps.push(what < 3 ? ["ask", Number(((1 + below(3 / unit)) * unit).toFixed(2))] : [what === 3 ? "end" : "dead", 1 + below(asked)]);
    }
    return {
      cores, steps, share: pick([100, 100, 100, 92, 75]), keptBack: below(3), inUse: below(6) === 0 ? null : Number((below(Math.round((cores + 1) / unit)) * unit).toFixed(2)),
      memory: pick([10, 10, 10, 10, 10, 10, 75, 76, 99, null]),
    };
  }
  const plain = { share: 100, keptBack: 0, memory: 10 };
  const lines: readonly Line[] = [
    { ...plain, cores: 2, keptBack: 0.3, inUse: 1.4, steps: [["ask", 0.1], ["ask", 0.2]] },
    { ...plain, cores: 8, inUse: 8, steps: [["ask", 1]] },
    { ...plain, cores: 8, inUse: 7.5, steps: [["ask", 9], ["ask", 0.01], ["end", 1]] },
    { ...plain, cores: 8, keptBack: 1, inUse: null, steps: [["ask", 1], ["ask", 1], ["end", 1], ["ask", 1], ["dead", 2]] },
    { ...plain, cores: 8, inUse: 8, memory: null, steps: [["ask", 1]] },
    ...some(42, 300, drawLine),
  ];

  /** The numbers of the requests that are in, after each step. */
  type In = readonly (readonly number[])[];
  const isLetIn = (entries: readonly AdmissionEntry[], request: number): boolean => requestAtItsPlace.decide({ entries, request: idOf("slot-request", String(request)) }).answer === "let-in";
  function inOf({ cores, share, keptBack, inUse, memory, steps }: Line, isIn = isLetIn): In {
    const room = roomNow({
      cores, settings: { sharePercent: share, coresKeptBack: keptBack }, load: { cores: inUse === null ? null : { at: at(0), cores: inUse, overSeconds: 2 }, memoryUsedPercent: memory },
      memoryWithoutBionic: memory, promised: 0,
    });
    const record: AdmissionEntry[] = [];
    let asked = 0;
    return steps.map(([what, number]) => {
      if (what === "ask") {
        asked += 1;
        const work = { kind: "heavy-command", session: idOf("session", "s"), call: idOf("tool-call", `c${asked}`) } as const;
        record.push({ at: at(asked), entry: { kind: "slot-requested", request: idOf("slot-request", String(asked)), work, harness: { pid: 1, startedAt: at(0) }, cores: number, room } });
      } else record.push({ at: at(50), entry: { kind: what === "end" ? "slot-given-back" : "holder-dead", request: idOf("slot-request", String(number)) } });
      return slotsOf(record).map(({ request }) => Number(request.request)).filter((request) => isIn(record, request));
    });
  }

  test("the steps let in several at once, hold some back, and let in later what was held back", () => {
    const answers = lines.map((one) => ({ steps: one.steps, now: inOf(one) }));
    const having = (is: (now: readonly number[], what: Step[0], before: readonly number[]) => boolean): number =>
      answers.filter(({ steps, now }) => steps.some(([what], step) => is(now[step] ?? [], what, now[step - 1] ?? []))).length;
    expect(having((now) => now.length > 1)).toBeGreaterThan(50);
    expect(having((now, what, before) => what === "ask" && now.length === before.length)).toBeGreaterThan(50);
    expect(having((now, what, before) => what !== "ask" && now.some((one) => !before.includes(one)))).toBeGreaterThan(50);
  });

  describe("whether a request is let in at its place", () => comparison<Line, In>({
    commit: FINAL_BUILD, load: ["payload/scripts/lib/gate.sh"], inputs: lines, limit: 900, parts: 4,
    given: ({ cores, share, keptBack, inUse, memory, steps }) => ({
      args: [inUse === null ? "" : String(inUse), String(cores), memory === null ? "-" : String(memory), ...steps.map(([what, number]) => `${what}:${number}`)],
      files: { "claude/bionic/share": `${share}\n`, "claude/bionic/reserve": `${keptBack}\n`, "gate/requests/.none": "", "gate/cost/.none": "" },
    }),
    // The clock stands still. The shell takes it that a figure begun three seconds after a request shows its work, and counts that no more.
    ask: `
      export CLAUDE_CONFIG_DIR="$PWD/claude" BIONIC_GATE_DIR="$PWD/gate" BIONIC_PROBE_CORES="$2" BIONIC_PROBE_USED_PCT="$3"; IN_USE="$1"; shift 3
      _res_now() { echo 5000; }
      _gate_busy() { _G_BUSY="$IN_USE" _G_FROM=5000; }
      _GD="$PWD/gate"; me="$$:$(_slots_since "$$")"; n=0
      for step in "$@"; do
        case "$step" in
          ask:*) n=$((n + 1)); printf 'key=k%s\\nkind=work\\nwho=s:a%s\\ntree=/\\nasked=%s\\nholder=%s\\nwant=%s:0:0\\n' "$n" "$n" "$((1000 + n))" "$me" "\${step#*:}" > "gate/requests/$n" ;;
          end:*) grep -q '^ended=' "gate/requests/\${step#*:}" || printf 'ended=%s\\nrc=0\\n' "$(_res_now)" >> "gate/requests/\${step#*:}" ;;
          dead:*) printf 'holder=99999999:1\\n' >> "gate/requests/\${step#*:}" ;;
        esac
        for i in $(seq 1 "$n"); do
          _gate_read "gate/requests/$i"
          if [ -z "$_R_ended$_R_admitted" ] && _gate_alive; then rm -f gate/reach; _gate_busy; _gate_decide "$i" || :; fi
        done
        in=''
        for i in $(seq 1 "$n"); do _gate_read "gate/requests/$i"; [ -n "$_R_admitted" ] && [ -z "$_R_ended" ] && _gate_alive && in="$in $i"; done
        echo "in$in"
      done`,
    read: ({ out }) => out.trimEnd().split("\n").map((line) => {
      const [first, ...numbers] = line.split(" ");
      if (first !== "in") throw new Error(`the shell did not say who is in: ${out}`);
      return numbers.map(Number);
    }),
    ours: (one) => inOf(one),
    // What was given back still holds its cores.
    fault: (one) => inOf(one, (entries, request) => isLetIn(entries.filter(({ entry }) => entry.kind !== "slot-given-back"), request)),
  }));
});

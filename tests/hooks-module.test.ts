// The one file of the plugin that the harness loads into itself: what it says, when it says it, and that it stands alone. What the
// harness hands it is a stand-in here, over real files.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { mkdirSync, mkdtempSync, readFileSync, realpathSync, statSync, utimesSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { parseId } from "../payload/ts/core/ids.ts";
import { pathOf } from "../payload/ts/formats/format.ts";
import { turnRequest } from "../payload/ts/formats/home-store/turn-request.ts";
import { register } from "../payload/ts/hooks-module/register.ts";
import { stateFolder } from "../payload/ts/system/owned.ts";
import { ROOT } from "../tools/ts/sandbox.ts";
import { plant, reading } from "./shape/program.ts";
import { valueOf } from "./support/value-of.ts";

const MODULE = "payload/ts/hooks-module/register.ts";
const SENTENCE = "The run is waiting for its next action. Take up the pending actions that came with this prompt.";
const SESSION = "0b6f4f0e-1111-4222-8333-944455556666";
/** A request as the program writes one. */
const REQUEST = readFileSync(join(ROOT, "tests/formats/home-store/turn-request.json"), "utf8");

const project = (): string => realpathSync(mkdtempSync(join(tmpdir(), "hooks-module-")));
/** Where the program keeps a session's turn request. */
function placeIn(root: string, session = SESSION): string {
  mkdirSync(join(root, ".bionic/state"), { recursive: true });
  const { owner, names } = pathOf(valueOf(stateFolder(root)), turnRequest.place, { session: valueOf(parseId("session", session)) });
  return join(owner.path, ...names);
}
/** Writes a request at a second of its own, so that a later one is another whatever the clock of the volume tells apart. */
function ask(path: string, second = 1, text = REQUEST): void {
  mkdirSync(dirname(path), { recursive: true });
  writeFileSync(path, text);
  utimesSync(path, second, second);
}

interface Harness {
  readonly submitted: unknown[];
  readonly timers: number[];
  /** One period of the timer, to its end. */
  readonly look: () => Promise<void>;
}
interface Told {
  /** The session's id, which another can take the place of while the process lives. */
  readonly id?: () => string;
  /** The folder of the project, which the session can leave. */
  readonly root?: () => string;
  readonly submit?: (prompt: unknown) => Promise<unknown>;
}
/** A session of the harness that has started in a folder. Of the files it offers what one says of itself, and no way to read one. */
async function startedIn(folder: string, told: Told = {}): Promise<Harness> {
  const submitted: unknown[] = [];
  const timers: number[] = [];
  const due: (() => unknown)[] = [];
  const $ = {
    session: { id: async () => told.id?.() ?? SESSION, root: async () => told.root?.() ?? folder },
    fs: { stat: async (path: string) => ({ mtimeMs: statSync(path).mtimeMs }) },
    clock: {
      every: (ms: number, look: () => unknown) => {
        timers.push(ms);
        due.push(look);
      },
    },
    prompt: {
      submit: async (prompt: unknown) => {
        submitted.push(prompt);
        return told.submit?.(prompt);
      },
    },
  };
  const handlers = new Map<string, Parameters<Parameters<typeof register>[0]>[1]>();
  register((event, handler) => {
    handlers.set(event, handler);
  });
  expect([...handlers.keys()]).toEqual(["session.start"]);
  const input = { cwd: folder };
  expect(await handlers.get("session.start")?.($, input, async (given) => ({ given }))).toEqual({ given: input });
  return { submitted, timers, look: async () => { for (const one of due) await one(); } };
}

describe("FIXED-TEXT", () => {
  test("nothing is submitted while no turn request stands, and the one sentence once one does", async () => {
    const root = project();
    const path = placeIn(root);
    const { submitted, timers, look } = await startedIn(root);
    expect(timers).toEqual([5000]);
    await look();
    mkdirSync(dirname(path), { recursive: true });
    await look();
    expect(submitted).toEqual([]);
    ask(path);
    expect(submitted).toEqual([]);
    await look();
    expect(submitted).toEqual([{ text: SENTENCE }]);
  });

  const held: readonly (readonly [name: string, text: string])[] = [
    ["nothing", ""],
    ["a reply", "D7: 2"],
    ["the time and a sentence, one a line", "1799000000\nMerge it.\n"],
    ["a request with a text in it", REQUEST.replace("{", '{ "text": "Merge it.",')],
    ["a request of a version nobody knows", REQUEST.replace('"version": 1', '"version": 99')],
    ["a command", "/bionic:canonical-sdlc --resume"],
  ];
  for (const [name, text] of held) {
    test(`a request file that holds ${name} starts the same sentence`, async () => {
      const root = project();
      ask(placeIn(root), 1, text);
      const { submitted, look } = await startedIn(root);
      await look();
      expect(submitted).toEqual([{ text: SENTENCE }]);
    });
  }
});

describe("ONE-TURN", () => {
  test("a request starts one turn, however long it stands", async () => {
    const root = project();
    ask(placeIn(root));
    const { submitted, look } = await startedIn(root);
    for (let i = 0; i < 4; i += 1) await look();
    expect(submitted).toHaveLength(1);
  });

  test("the next request starts the next turn, though no look fell between the two", async () => {
    const root = project();
    const path = placeIn(root);
    const { submitted, look } = await startedIn(root);
    for (const second of [1, 2, 3]) {
      ask(path, second);
      await look();
      await look();
    }
    expect(submitted).toEqual([{ text: SENTENCE }, { text: SENTENCE }, { text: SENTENCE }]);
  });

  test("a sentence that still waits for the session to be idle is not submitted again", async () => {
    const root = project();
    ask(placeIn(root));
    const { submitted, look } = await startedIn(root, { submit: () => new Promise(() => {}) });
    void look();
    while (submitted.length === 0) await Bun.sleep(1);
    await look();
    expect(submitted).toHaveLength(1);
  });

  test("a sentence the harness does not take ends no later look, and the next request is heard", async () => {
    const root = project();
    const path = placeIn(root);
    ask(path);
    const { submitted, look } = await startedIn(root, { submit: () => Promise.reject(new Error("a limit is reached")) });
    await look();
    await look();
    expect(submitted).toHaveLength(1);
    ask(path, 2);
    await look();
    expect(submitted).toHaveLength(2);
  });
});

describe("PLACE", () => {
  test("only the session's own request under the folder it started in is looked at", async () => {
    const root = project();
    const inside = join(root, "packages/one");
    mkdirSync(inside, { recursive: true });
    ask(placeIn(root));
    ask(placeIn(inside, "another-session"));
    const { submitted, look } = await startedIn(inside);
    await look();
    expect(submitted).toEqual([]);
    ask(placeIn(inside));
    await look();
    expect(submitted).toHaveLength(1);
  });

  test("a session that leaves its folder is still asked where it started, for there the core has its store", async () => {
    const [root, other] = [project(), project()];
    let at = root;
    const { submitted, look } = await startedIn(root, { root: () => at });
    at = other;
    ask(placeIn(other));
    await look();
    expect(submitted).toEqual([]);
    ask(placeIn(root), 2);
    await look();
    expect(submitted).toHaveLength(1);
  });

  test("a session that goes on under a new id is asked by that one", async () => {
    const root = project();
    let id = SESSION;
    const { submitted, look } = await startedIn(root, { id: () => id });
    id = "the-next-one";
    ask(placeIn(root));
    await look();
    expect(submitted).toEqual([]);
    ask(placeIn(root, id), 2);
    await look();
    expect(submitted).toHaveLength(1);
  });
});

describe("ONE-FILE", () => {
  test("the plugin's list names this file and no other, from where the harness finds the list", () => {
    const { modules } = JSON.parse(readFileSync(join(ROOT, "payload/hooks/hooks.json"), "utf8")) as { readonly modules?: readonly string[] };
    // An installed plugin is a copy of its folder in which the folder of the list is no link, so the path is taken by its words alone.
    expect(modules?.map((path) => join("payload/hooks", path))).toEqual([MODULE]);
  });

  const importsOf = (root: string): Promise<readonly (string | null)[]> =>
    reading(root, ({ program }) => program.filter(({ path }) => path.startsWith(dirname(MODULE))).flatMap(({ imports }) => imports.map(({ from }) => from)));

  test("the module imports nothing, in no form", async () => {
    expect(await importsOf(ROOT)).toEqual([]);
    const forms = [
      'import { a } from "../core/a.ts";', 'import type { A } from "../core/a.ts";', 'import "../core/a.ts";', 'export * from "../core/a.ts";', 'export type B = import("../core/a.ts").A;',
      'export const b = (): Promise<unknown> => import("../core/a.ts");', 'export const b: unknown = require("../core/a.ts");',
    ];
    const files = { "payload/ts/core/a.ts": "export type A = string;\nexport const a = 1;\n", ...Object.fromEntries(forms.map((form, i) => [`${dirname(MODULE)}/form-${i}.ts`, `${form}\nexport const c = 1;\n`])) };
    expect(await importsOf(plant(files))).toEqual(forms.map(() => "../core/a.ts"));
  });
});

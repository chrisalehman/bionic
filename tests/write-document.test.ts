// A document bionic renders, as it is carried out to the disk and read back by its format: whole, in the place of one that stood there, and
// not at all where that cannot be done.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { existsSync, mkdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { writeDocument } from "../payload/ts/formats/change.ts";
import { type DocumentHead, renderedDocument } from "../payload/ts/formats/documents/rendered-document.ts";
import { read } from "../payload/ts/formats/format.ts";
import { apply } from "../payload/ts/operations/apply.ts";
import { clock } from "../payload/ts/system/clock.ts";
import { idOf } from "./formats/samples.ts";
import { storeOf, type World, world } from "./start/planted.ts";

const IDS = { run: idOf("run", "wave-1"), document: idOf("document", "brief-T4") };
const fileOf = ({ project }: World): string => join(project, ".bionic/state/runs/wave-1/brief-T4/document.md");
const written = async (one: World, body: string, over = new AbortController().signal) =>
  apply(writeDocument(renderedDocument, IDS, { head: { document: "brief" } satisfies DocumentHead, body }), { clock, store: await storeOf(one), over });
const readBack = (one: World) => read(renderedDocument, { ok: true, value: new Uint8Array(readFileSync(fileOf(one))) });

describe("write-document", () => {
  test("stands at its place in the state folder, with its head and its body", async () => {
    const one = world();
    expect(await written(one, "# A brief\n\nDig the pond.\n")).toEqual({ gave: "done" });
    expect(readBack(one)).toEqual({ ok: true, value: { found: true, value: { head: { document: "brief" }, body: "# A brief\n\nDig the pond.\n" } } });
  });
  test("takes the place of the one that stood there, whole", async () => {
    const one = world();
    await written(one, "The first, which is the longer of the two.\n");
    expect(await written(one, "The second.\n")).toEqual({ gave: "done" });
    expect(readBack(one)).toMatchObject({ value: { value: { body: "The second.\n" } } });
  });
  test("says why it was not written, and leaves what stands there", async () => {
    const one = world();
    mkdirSync(fileOf(one), { recursive: true });
    expect(await written(one, "Dig.\n")).toEqual({ gave: "failed", why: `not-a-file, at ${fileOf(one)}` });
    expect(existsSync(fileOf(one))).toBe(true);
  });
  test("is not written once nobody waits for the answer", async () => {
    const one = world();
    const over = AbortSignal.abort();
    expect(await written(one, "Dig.\n", over)).toEqual({ gave: "failed", why: "no longer wanted" });
    expect(existsSync(dirname(fileOf(one)))).toBe(false);
  });
});

// Where a plan's own pointers lead, in the one place every reader of a plan asks.
import "./preload.ts";
import { expect, test } from "bun:test";
import { documentsOf, pointedFrom } from "../payload/ts/operations/plan-written.ts";

const PROJECT = { main: "/home/project" };

test("a pointer leads into the folder of documents by the name of one of its folders", () => {
  expect(documentsOf(PROJECT)).toBe("/home/project/.bionic/docs");
  for (const pointer of ["specs/wave/a.spec.md", "plans/wave/a.plan.md", "adrs/adr-001.md", "incidents/a.plan.md", "record/wave/a.md"]) {
    expect(pointedFrom(pointer, PROJECT)).toBe(`/home/project/.bionic/docs/${pointer}`);
  }
});

test("any other pointer leads into the project, and a whole path to itself", () => {
  const leads = ["docs/a.md", "specs.md", "records/a.md", ".bionic/docs/specs/a.spec.md", "/elsewhere/specs/a.spec.md"].map((pointer) => pointedFrom(pointer, PROJECT));
  expect(leads).toEqual(["/home/project/docs/a.md", "/home/project/specs.md", "/home/project/records/a.md", "/home/project/.bionic/docs/specs/a.spec.md", "/elsewhere/specs/a.spec.md"]);
});

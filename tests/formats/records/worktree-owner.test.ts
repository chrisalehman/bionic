// Whose a worktree is, held to what may change of it: the agent it is for, and everything where it is made again under its old name.
// What holds for every format is in formats.test.ts and unread.test.ts.
import "../../preload.ts";
import { expect, test } from "bun:test";
import { bytesOf, joined, writeAny } from "../samples.ts";
import { worktreeOwner } from "../../../payload/ts/formats/records/worktree-owner.ts";
import { held, lineOf, lostAt, sampleOf, withHead } from "./changed.ts";

const { bytes, entries, without } = sampleOf(worktreeOwner);

test("each entry says the whole of whose it is, so the last one alone answers, and giving it to another agent changes nothing but that", () => {
  const [tried, made, given] = entries;
  if (tried === undefined || made === undefined || given === undefined) throw new Error("the sample holds fewer than three entries");
  expect([tried, made, given].map(({ task, agentName }) => [task, agentName] as const)).toMatchObject([[null, null], ["T4", "T4-writer"], ["T4", "T4-writer-2"]]);
  const standing = ({ run, task, path, branch, base }: typeof made): unknown => ({ run, task, path, branch, base });
  expect(standing(given)).toEqual(standing(made));
  // It was made a first time for no task, under the same name and in the same folder.
  expect([tried.path === made.path, tried.branch === made.branch]).toEqual([true, false]);
});

test("one that lacks any part of that is damaged, and the worktree is not taken for nobody's", () => {
  for (const [index, whole] of entries.entries()) {
    for (const member of ["run", "task", "agentName", "path", "branch", "base"]) expect(without(index, withHead(member, undefined))).toEqual(lostAt(index, whole, member));
    expect(without(index, withHead("agentName", "T5-writer")).damaged).toEqual([]);
  }
});

test("another owner is added after the one that stands, and a line cut short after it is named and hides neither", () => {
  const [, made, given] = entries;
  if (made === undefined || given === undefined) throw new Error("the sample holds fewer than three entries");
  const cut = bytesOf("\n{\"format\":\"worktree-owner\",\"version\":1,\"at\":\"2027-");
  expect(held(worktreeOwner, joined([bytes, writeAny(worktreeOwner, [made]), cut]))).toEqual({ found: true, entries: [...entries, made], damaged: [{ line: lineOf(entries.length + 1), how: "no-line-end" }] });
});

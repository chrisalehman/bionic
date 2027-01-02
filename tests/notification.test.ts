// What goes to the principal's phone, against a stand-in of the service on this machine: what one message carries, where its topic is read,
// and what is said of one that did not go. The topic is a secret, so no failure may hold it.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { mkdtempSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { maskPage } from "../payload/ts/core/mask.ts";
import { failed, succeeded } from "../payload/ts/core/result.ts";
import { finishedRunNotification, permissionPromptNotification } from "../payload/ts/domain/monitor/turn-and-notice.ts";
import { type Notice, notify } from "../payload/ts/operations/notifications.ts";
import { type PhoneMessage, sendToPhone, topicAt } from "../payload/ts/system/notification.ts";
import { idOf } from "./formats/samples.ts";
import { digestOf } from "../payload/ts/core/text/digest.ts";

const TOPIC = "a-planted-topic_7";
const never = (): AbortSignal => new AbortController().signal;

/** A file of environment settings, as the topic is kept in one. */
function fileOf(text: string): string {
  const file = join(realpathSync(mkdtempSync(join(tmpdir(), "topic-"))), "cron.env");
  writeFileSync(file, text);
  return file;
}
const placeOf = (text: string) => ({ topicFile: fileOf(text), topicName: "TOPIC" });

interface Got {
  readonly path: string;
  readonly method: string;
  readonly title: string | null;
  readonly priority: string | null;
  readonly text: string;
}
/** The service's stand-in: what it got, and where it is. It answers what it is told to, and where that is null it never does. */
async function withService<T>(answer: number | null, work: (host: string, got: readonly Got[]) => Promise<T>): Promise<T> {
  const got: Got[] = [];
  const service = Bun.serve({
    port: 0, hostname: "127.0.0.1", idleTimeout: 60,
    fetch: async (request) => {
      got.push({ path: new URL(request.url).pathname, method: request.method, title: request.headers.get("title"), priority: request.headers.get("priority"), text: await request.text() });
      return answer === null ? new Promise<Response>(() => {}) : new Response("{}", { status: answer, headers: answer === 302 ? { location: "/elsewhere" } : {} });
    },
  });
  try {
    return await work(`http://127.0.0.1:${service.port}`, got);
  } finally {
    await service.stop(true);
  }
}
const MESSAGE: PhoneMessage = { title: "bionic wave-1", text: "May it?\nSay so.", priority: "normal" };

describe("TOPIC", () => {
  test.each<readonly [string, string]>([
    ["its line", `OTHER=x\nTOPIC=${TOPIC}\n`], ["the last of two", `TOPIC=first\nTOPIC=${TOPIC}`], ["an exported one", `export   TOPIC=${TOPIC}\n`],
    ["one in quotes", `TOPIC="${TOPIC}"\n`], ["one in the other quotes", `TOPIC='${TOPIC}'\n`], ["a file of Windows", `A=1\r\nTOPIC=${TOPIC}\r\n`], ["blanks around it", `  \tTOPIC=${TOPIC}  \n`],
  ])("is read from %s", async (_, text) => expect(await topicAt(placeOf(text))).toEqual(succeeded(TOPIC)));
  test.each<readonly [string, string, string]>([
    ["no line names it", "MY_TOPIC=abc\n# TOPIC=abc\n", "no-topic"], ["the last names none", "TOPIC=abc\nTOPIC=\n", "no-topic"],
    ["it holds another letter", "TOPIC=abc/def\n", "not-a-topic"], ["it would be cut", "TOPIC=abc|def\n", "not-a-topic"], ["a remark stands behind it", "TOPIC=abc # mine\n", "not-a-topic"],
  ])("is none where %s", async (_, text, why) => expect(await topicAt(placeOf(text))).toMatchObject(failed({ why })));
  test("is none where its file is not there or cannot be read", async () => {
    expect(await topicAt({ topicFile: "/none/cron.env", topicName: "TOPIC" })).toMatchObject(failed({ why: "no-file" }));
    expect(await topicAt({ topicFile: realpathSync(tmpdir()), topicName: "TOPIC" })).toMatchObject(failed({ why: "no-file" }));
  });
});

describe("SEND", () => {
  test("one message goes to its topic with its title and its words as they stand", () => withService(200, async (host, got) => {
    expect(await sendToPhone(placeOf(`TOPIC=${TOPIC}`), MESSAGE, never(), host)).toEqual(succeeded("sent"));
    expect(got).toEqual([{ path: `/${TOPIC}`, method: "POST", title: "bionic wave-1", priority: null, text: "May it?\nSay so." }]);
  }));
  test("its priority is named where it is above the usual", () => withService(200, async (host, got) => {
    for (const priority of ["normal", "high", "urgent"] as const) await sendToPhone(placeOf(`TOPIC=${TOPIC}`), { ...MESSAGE, priority }, never(), host);
    expect(got.map(({ priority }) => priority)).toEqual([null, "high", "urgent"]);
  }));
  test("a title is one line, and letters a header cannot hold are written so that the service reads them", () => withService(200, async (host, got) => {
    for (const title of ["one\r\ntwo\nX-Other: 1", "Größe"]) await sendToPhone(placeOf(`TOPIC=${TOPIC}`), { ...MESSAGE, title }, never(), host);
    expect(got.map(({ title }) => title)).toEqual(["one two X-Other: 1", `=?UTF-8?B?${Buffer.from("Größe").toString("base64")}?=`]);
  }));
  test("the topic is read at each send", () => withService(200, async (host, got) => {
    const place = placeOf("TOPIC=first\n");
    await sendToPhone(place, MESSAGE, never(), host);
    writeFileSync(place.topicFile, "TOPIC=second\n");
    await sendToPhone(place, MESSAGE, never(), host);
    expect(got.map(({ path }) => path)).toEqual(["/first", "/second"]);
  }));
  test.each([302, 403, 429, 500])("an answer of %i is no message that went", (status) => withService(status, async (host, got) => {
    expect(await sendToPhone(placeOf(`TOPIC=${TOPIC}`), MESSAGE, never(), host)).toEqual(failed({ why: "refused", status }));
    expect(got.length).toBe(1);
  }));
  test("where nobody answers at the address it did not go, and what is said holds no word of where it was sent", async () => {
    const closed = await withService(200, async (host) => host);
    const sent = await sendToPhone(placeOf(`TOPIC=${TOPIC}`), MESSAGE, never(), closed);
    expect(sent).toMatchObject(failed({ why: "no-connection" }));
    expect(JSON.stringify(sent)).not.toContain(TOPIC);
  });
  test("a service that does not answer is waited for five seconds and no longer, and not at all once the core ends", () => withService(null, async (host) => {
    const began = performance.now();
    expect(await sendToPhone(placeOf(`TOPIC=${TOPIC}`), MESSAGE, never(), host)).toEqual(failed({ why: "late" }));
    expect(performance.now() - began).toBeGreaterThan(4900);
    const core = new AbortController();
    const sent = sendToPhone(placeOf(`TOPIC=${TOPIC}`), MESSAGE, core.signal, host);
    core.abort();
    expect(await sent).toEqual(failed({ why: "no-longer-wanted" }));
  }), 30_000);
});

describe("NOTIFY", () => {
  const to = (place: { readonly topicFile: string; readonly topicName: string }, titlePrefix = "bionic") => ({ ...place, titlePrefix, reader: { is: "confirmed", topic: digestOf("x") } } as const);
  const question = (place: Parameters<typeof to>[0], prefix?: string): Notice => ({
    message: { message: "waiting-question-is-notified", facts: { run: idOf("run", "wave-1"), question: maskPage("May it?"), sent: 0, minutes: 0, holds: [] } }, about: ["question q1"], to: to(place, prefix), priority: "high",
  });
  test("each notice goes with a title and the words of its rule", () => withService(200, async (host, got) => {
    const place = placeOf(`TOPIC=${TOPIC}`);
    const prompt = permissionPromptNotification({ questions: ["Run it?"] }, to(place));
    const finished = finishedRunNotification({ run: idOf("run", "wave-1"), notifications: [], version: "3.0.0" }, to(place, ""));
    if (prompt === null || finished === null) throw new Error("no notice");
    for (const notice of [question(place), prompt, finished]) expect(await notify(notice, never(), host)).toBeNull();
    expect(got.map(({ title, text, priority }) => [title, text, priority])).toEqual([
      ["bionic wave-1: waiting on you", "wave-1 waits for your answer: May it?", "high"],
      ["bionic waiting on you", "bionic waits for you at Claude Code's prompt, which asks before it goes on: Run it?", null],
      ["wave-1 is finished", "wave-1 is finished: version 3.0.0 is delivered.", null],
    ]);
  }));
  test("one that did not go says why in words, which never hold the topic", async () => {
    const good = placeOf(`TOPIC=${TOPIC}`);
    const why = (notice: Notice, status: number) => withService(status, (host) => notify(notice, never(), host));
    expect<string | null>(await why(question(good), 429)).toBe("the notification service answered 429");
    const lacking = placeOf("");
    expect<string | null>(await why(question(lacking), 200)).toBe(`${lacking.topicFile} names no TOPIC`);
    const wrong = placeOf("TOPIC=a/b");
    const said = await why(question(wrong), 200);
    expect(said).toContain("TOPIC");
    expect(said).not.toContain("a/b");
    const closed = await withService(200, async (host) => host);
    expect(await notify(question(good), never(), closed)).toStartWith("the notification service could not be reached");
  });
});

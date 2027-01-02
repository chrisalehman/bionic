// What setup's tools do: what is found on the machine is put to the rules, what they offer is shown, and what the principal said yes to is
// written. A program is never installed here: its command is given, and whoever types it is judged as for any other.
import { consult } from "../../core/consult.ts";
import { failed, type Result, succeeded } from "../../core/result.ts";
import { digestOf, digestOfValue } from "../../core/text/digest.ts";
import { typedIn } from "../../core/text/typed-command.ts";
import { BIONIC_VERSION } from "../../core/version.ts";
import type { Question, Refusal } from "../../domain/declared.ts";
import { dependencyNames } from "../../domain/install/dependencies.ts";
import { doctorReport, factIsKnown, type Health, programIsNewEnough } from "../../domain/install/health-rules.ts";
import { digestOfTopicAndWord, TOPIC_NAME } from "../../domain/install/offers.ts";
import {
  changedFileIsText, changedFunctionStays, claudeSettingsCanBeRead, copiesOfOthersAreNotChosenBetween, fileIsAsItWasShown, marksPairUp, missingPluginComesBackWithBionic,
  notificationsHaveATopic, pluginListCanBeRead, readOnlyFileStays, setupItemIsKnown, setupOffers, shellStartFileIsKnown, typedWordIsTheOneSent,
} from "../../domain/install/rules.ts";
import { type ChangedPlaces, comesNow, machineChangeIsAsked, placeOf, shownChanges } from "../../domain/install/shown.ts";
import type { Hindrance, SetupChange, SetupOffer } from "../../domain/install/types.ts";
import { neededVersions } from "../../domain/install/versions.ts";
import { notKept } from "../../formats/change.ts";
import type { MachineSettings } from "../../formats/home-store/machine-settings.ts";
import { wordingOfMessage } from "../../messages/message.ts";
import { isAskedIn } from "../../messages/rule.ts";
import { checkBun } from "../../system/bun.ts";
import type { Environment, NoFolder } from "../../system/environment.ts";
import { COMMANDS } from "../../system/git.ts";
import { sendToPhone, type TopicPlace, topicAt, wordToTypeBack } from "../../system/notification.ts";
import type { Store } from "../../system/store.ts";
import type { Working } from "../apply.ts";
import { type BeforeAsking, type Called, did, not, type Said, type ToolAnswer } from "../caller.ts";
import { ask } from "../git-answers.ts";
import { tried } from "../kept.ts";
import { changeFiles, isFileChange } from "../machine-changed.ts";
import { changedPlaces, earlierFolders, type Harness, healthFound, machineFound, type Places, placesOf } from "../machine-found.ts";
import { notGone } from "../notifications.ts";
import { keepSettings, settingsKept } from "./machine.ts";

export interface RunningVersion {
  readonly version: string;
  readonly folder: string;
}
/** Which bionic runs in this session. The folder is the one the core was started from, so no registry of plugins is asked. */
export function runningVersion({ plugin }: Pick<Environment, "plugin">): Result<RunningVersion, NoFolder> {
  return plugin.ok ? succeeded({ version: BIONIC_VERSION, folder: plugin.value }) : failed(plugin.error);
}

// ---- what is found

type Machine = Health["machine"];
interface Found {
  readonly places: Places & ChangedPlaces;
  readonly machine: Machine;
  readonly offers: readonly SetupOffer[];
}
type Where = Result<{ readonly places: Places; readonly kept: MachineSettings["notifications"] }, Said>;
/** bionic's own settings are asked first: with them unread nobody can say whether notifications are set up, and nothing could be kept of them. */
async function whereItStands(environment: Environment, store: Store): Promise<Where> {
  const places = placesOf(environment);
  if (!places.ok) return failed({ message: "setup-no-folder", facts: { name: places.error.name } });
  const settings = await tried(settingsKept(store));
  return settings.ok ? succeeded({ places: places.value, kept: settings.value?.notifications ?? null }) : failed({ message: "setup-settings-unread", facts: { fault: settings.error } });
}
async function found(environment: Environment, store: Store): Promise<Result<Found, Said>> {
  const where = await whereItStands(environment, store);
  if (!where.ok) return where;
  const { places, kept } = where.value;
  const machine = await machineFound(places, kept);
  return succeeded({ places: { ...places, ...changedPlaces(places) }, machine, offers: setupOffers.decide(machine) });
}

/** What keeps an item from being done, with its particulars. */
function hindered(item: string, by: Hindrance, { places, machine }: Found): readonly Refusal[] {
  const name = item.slice(item.indexOf(":") + 1);
  const { notifications: { kept: _, ...topic } } = machine;
  const file = item === "working-principles" ? machine.instructions : machine.shellStart;
  const ofFile = [changedFileIsText, marksPairUp, readOnlyFileStays] as const;
  switch (by) {
    case "changed-file-is-text": case "marks-pair-up": case "read-only-file-stays": return file === null ? [] : consult(ofFile, file, [], "at-first-refusal");
    case "changed-function-stays": return file === null ? [] : consult([changedFunctionStays] as const, { ...file, to: "write" }, [], "never");
    case "shell-start-file-is-known": return consult([shellStartFileIsKnown] as const, places, [], "never");
    case "claude-settings-can-be-read": return consult([claudeSettingsCanBeRead] as const, { path: places.settings, read: machine.settings !== null }, [], "never");
    case "plugin-list-can-be-read": return consult([pluginListCanBeRead] as const, { item, plugins: machine.plugins }, [], "never");
    case "missing-plugin-comes-back-with-bionic": return consult([missingPluginComesBackWithBionic] as const, { plugin: name, plugins: machine.plugins ?? [] }, [], "never");
    case "copies-of-others-are-not-chosen-between":
      return consult([copiesOfOthersAreNotChosenBetween] as const, { plugin: name, ids: (machine.plugins ?? []).map(({ id }) => id).filter((id) => id.startsWith(`${name}@`)) }, [], "never");
    case "notifications-have-a-topic": return consult([notificationsHaveATopic] as const, { ...topic, topicName: machine.notifications.kept?.topicName ?? TOPIC_NAME }, [], "never");
  }
}

// ---- what is listed

export async function listItems(environment: Environment, { store }: Called): Promise<ToolAnswer> {
  const now = await found(environment, store);
  return now.ok ? did({ message: "setup-items", facts: { items: now.value.offers.map(({ item }) => item), states: now.value.offers.map(({ state }) => state) } }) : not(now.error);
}

/** What setup would do on this machine, and what is the principal's to settle. Nothing is changed. */
async function listWhatItWouldDo(environment: Environment, { version }: Harness, { store }: Called): Promise<ToolAnswer> {
  const now = await found(environment, store);
  if (!now.ok) return not(now.error);
  const { places, offers, machine } = now.value;
  const [git, { folders, unread }] = [await ask(COMMANDS.version("/")), await earlierFolders(places)];
  const bun = checkBun();
  // That git is not there at all is an item of its own.
  const versions = neededVersions({ bun: bun.ok ? bun.value : bun.error.found, claudeCode: version, git }).filter(({ program }) => program !== "git" || machine.programs.git !== false)
    .map((one) => programIsNewEnough.consult(one) ?? factIsKnown.consult({ about: one.program, what: "version", known: one.enough !== "not-known" })).filter((one) => one !== null);
  const toDo = offers.flatMap((one): readonly Said[] => (one.state === "to-do" || one.state === "not-known" ? [{ message: "setup-item-to-do", facts: { item: one.item, state: one.state, ...shownChanges(one.changes, places) } }] : []));
  const stopped = offers.flatMap((one) => (one.state === "stopped" ? hindered(one.item, one.by, now.value) : []));
  return did(
    ...versions, ...toDo, ...stopped, ...(folders.length === 0 ? [] : [{ message: "setup-earlier-folders", facts: { folders } } as const]),
    ...(unread.length === 0 ? [] : [{ message: "setup-earlier-not-known", facts: { folders: unread } } as const]),
    { message: "setup-listed", facts: { toDo: toDo.length, isReady: versions.length + toDo.length + stopped.length === 0 } },
  );
}

// ---- what is done

export interface Wanted {
  /** Null for every one. */
  readonly item: string | null;
  /** The word of the test notification, as the principal typed it. */
  readonly word: string | null;
}
type ToDo = Extract<SetupOffer, { readonly changes: readonly SetupChange[] }>;
interface Judged {
  /** Why what was asked for is not done at all. */
  readonly refusals: readonly Refusal[];
  readonly toDo: readonly ToDo[];
  /** Of every item that was asked for, what the principal must settle first. The others are done all the same. */
  readonly waits: readonly Refusal[];
}
/** What becomes of a call, judged before the principal is asked and once more when they have answered. */
function judged({ item }: Wanted, now: Found): Judged {
  const { offers } = now;
  const refusals = item === null ? [] : consult([setupItemIsKnown] as const, { for: "setup", item, items: offers.map((one) => one.item) }, [], "never");
  const chosen = offers.filter((one) => item === null || one.item === item);
  const waits = chosen.flatMap((one) => (one.state === "stopped" ? hindered(one.item, one.by, now) : []));
  const toDo = chosen.flatMap((one) => (one.state === "to-do" || one.state === "not-known" ? [one] : []));
  return item === null ? { refusals, toDo, waits } : { refusals: [...refusals, ...waits], toDo, waits: [] };
}
const questionOn = ({ item, changes }: ToDo, { places }: Found): readonly Question[] => consult([machineChangeIsAsked] as const, { item, changes, places }, [], "never");

const NOTIFY = "notify";
/** What a call says before the principal is asked: why it would do nothing, and each change whole. */
export async function beforeSetup(wanted: Wanted | null, environment: Environment, { store }: Pick<Called, "store">): Promise<BeforeAsking> {
  if (wanted === null) return { refusals: [], shows: [] };
  const now = await found(environment, store);
  if (!now.ok) return { refusals: [], shows: [] };
  const { refusals, toDo } = judged(wanted, now.value);
  if (refusals.length > 0) return { refusals, shows: [] };
  if (wanted.word === null) return { refusals, shows: toDo.flatMap((one) => questionOn(one, now.value)) };
  const word = await wordJudged(wanted.word, now.value.machine.notifications.kept);
  return { refusals: word.ok ? [] : word.error.filter((one): one is Refusal => "rule" in one && one.says === "refuse"), shows: [] };
}

export interface SetupCalled extends Called {
  readonly harness: Harness;
  readonly environment: Environment;
  /** Where the test notification is sent. Left out, it is the service itself. */
  readonly service?: string;
}
/** With no item and no word for all of them it only lists. */
export async function runSetup(wanted: Wanted | null, { harness, environment, ...called }: SetupCalled): Promise<ToolAnswer> {
  if (wanted === null) return listWhatItWouldDo(environment, harness, called);
  const now = await found(environment, called.store);
  if (!now.ok) return not(now.error);
  const { refusals, toDo, waits } = judged(wanted, now.value);
  if (refusals.length > 0) return not(...refusals);
  const { item, word } = wanted;
  if (word !== null && item !== NOTIFY) return not({ message: "setup-word-is-for-notify", facts: { item: item ?? "" } });
  if (toDo.length === 0 && item !== null) return did({ message: "setup-item-done-before", facts: { item } });
  if (word !== null) return confirmed(word, now.value.machine.notifications.kept, called);
  const answers: ToolAnswer[] = [];
  for (const one of toDo) answers.push(await done(one, now.value, called));
  const says = [...answers.flatMap((one) => one.says), ...waits];
  if (says.length === 0) return did({ message: "setup-listed", facts: { toDo: 0, isReady: true } });
  return answers.every((one) => one.did) ? did(...says) : not(...says);
}

/** One item. A command it rests on is given first, and what is written comes when it is asked for again. */
async function done(one: ToDo, now: Found, called: Omit<SetupCalled, "harness" | "environment">): Promise<ToolAnswer> {
  const { item, changes } = one;
  const { typed, written, more } = comesNow(changes);
  if (typed.length > 0) return did({ message: "setup-command-to-type", facts: { item, command: typedIn(typed), more } });
  const [first] = written;
  if (first === undefined) return did({ message: "setup-item-done-before", facts: { item } });
  const [shown, questions] = [called.asked?.question ?? "", questionOn(one, now)];
  if (!questions.every((question) => isAskedIn(shown, question))) {
    // The words that were shown do not hold this change, so the digest of the change is another one.
    return not(...consult([fileIsAsItWasShown] as const, { path: placeOf(first, now.places), shown: digestOf(shown), now: digestOfValue(questions.map(({ facts }) => facts)) }, [], "never"));
  }
  if (first.changes === "notifications") return testSent(first, called);
  const files = await changeFiles(written.filter(isFileChange), now.places, called.clock);
  return files.ok ? did({ message: "setup-item-written", facts: { item, files: files.value } }) : not({ message: "setup-item-not-written", facts: { item, ...files.error } });
}

// ---- the notifications

type Notifications = NonNullable<MachineSettings["notifications"]>;
const keepNotifications = async (notifications: Notifications, working: Working): Promise<string | null> => {
  const kept = await tried(keepSettings({ notifications }, working));
  return kept.ok ? notKept(kept.value) : kept.error;
};
const noTopic = ({ topicFile, topicName }: TopicPlace): readonly Refusal[] => consult([notificationsHaveATopic] as const, { topicFile, topicName, topic: null }, [], "never");

/** The digest of the word is kept before the message goes, so that a word that arrives can always be judged. Neither the word nor the topic is in any answer: whoever reads that is not shown to read the topic. */
async function testSent({ topicFile, topicName, titlePrefix }: Extract<SetupChange, { readonly changes: "notifications" }>, { service, ...called }: Omit<SetupCalled, "harness" | "environment">): Promise<ToolAnswer> {
  const place = { topicFile, topicName };
  const topic = await topicAt(place);
  if (!topic.ok) return not(...noTopic(place));
  const word = wordToTypeBack();
  const fault = await keepNotifications({ ...place, titlePrefix, reader: { is: "asked", topicAndWord: digestOfTopicAndWord(topic.value, word) } }, called);
  if (fault !== null) return not({ message: "setup-notify-not-kept", facts: { fault } });
  const title = wordingOfMessage({ message: "notification-is-titled", facts: { prefix: titlePrefix.trimEnd(), run: "", of: "a-test" } });
  const sent = await sendToPhone(place, { title, text: wordingOfMessage({ message: "setup-test-text", facts: { word } }), priority: "normal" }, called.over, service);
  return sent.ok ? did({ message: "setup-test-sent", facts: place }) : not({ message: "setup-test-not-sent", facts: notGone(place, sent.error) });
}

interface WordOfThePrincipal {
  readonly kept: Notifications;
  readonly topic: string;
}
async function wordJudged(typed: string, kept: Notifications | null): Promise<Result<WordOfThePrincipal, readonly Said[]>> {
  if (kept?.reader.is !== "asked") return failed([{ message: "setup-no-word-was-sent", facts: {} }]);
  const topic = await topicAt(kept);
  if (!topic.ok) return failed(noTopic(kept));
  const refusals = consult([typedWordIsTheOneSent] as const, { topicName: kept.topicName, topic: topic.value, asked: kept.reader.topicAndWord, typed }, [], "never");
  return refusals.length > 0 ? failed(refusals) : succeeded({ kept, topic: topic.value });
}
async function confirmed(typed: string, before: Notifications | null, called: Working): Promise<ToolAnswer> {
  const word = await wordJudged(typed, before);
  if (!word.ok) return not(...word.error);
  const { kept, topic } = word.value;
  const fault = await keepNotifications({ ...kept, reader: { is: "confirmed", topic: digestOf(topic) } }, called);
  return fault === null ? did({ message: "setup-notify-confirmed", facts: { topicFile: kept.topicFile, topicName: kept.topicName } }) : not({ message: "setup-notify-not-kept", facts: { fault } });
}

// ---- one program

interface WantedProgram {
  readonly name: string;
  readonly install: boolean;
}
const isItemOf = (name: string) => ({ item }: SetupOffer): boolean => item === `dependency:${name}` || item === `tool:${name}`;
const notKnownProgram = (name: string): readonly Refusal[] => consult([setupItemIsKnown] as const, { for: "setup", item: name, items: dependencyNames }, [], "never");

export async function dependency({ name, install }: WantedProgram, called: SetupCalled): Promise<ToolAnswer> {
  const refusals = notKnownProgram(name);
  if (refusals.length > 0) return not(...refusals);
  const now = await found(called.environment, called.store);
  if (!now.ok) return not(now.error);
  const offer = now.value.offers.find(isItemOf(name));
  if (offer === undefined) throw new Error(`setup has no item for ${name}`);
  if (install) return runSetup({ item: offer.item, word: null }, called);
  if (offer.state === "stopped") return did({ message: "setup-dependency", facts: { name, is: "waits" } }, ...hindered(offer.item, offer.by, now.value));
  return did({ message: "setup-dependency", facts: { name, is: offer.state === "done" ? "there" : offer.state === "to-do" ? "not-there" : "not-known" } });
}
/** As the whole of setup says it of that one item. */
export async function beforeDependency(name: string, environment: Environment, called: Pick<Called, "store">): Promise<BeforeAsking> {
  const refusals = notKnownProgram(name);
  const now = refusals.length > 0 ? null : await found(environment, called.store);
  const offer = now?.ok === true ? now.value.offers.find(isItemOf(name)) : undefined;
  return offer === undefined ? { refusals, shows: [] } : beforeSetup({ item: offer.item, word: null }, environment, called);
}

// ---- the health of the install

/** What the two managers are asked with that know of later versions. Neither changes anything. */
const NEWER = [typedIn([["env", "HOMEBREW_NO_AUTO_UPDATE=1", "brew", "outdated", "--verbose"]]), typedIn([["npm", "outdated", "-g", "--json"]])] as const;

export async function doctor(updates: boolean, { environment, harness, ...called }: SetupCalled): Promise<ToolAnswer> {
  const where = await whereItStands(environment, called.store);
  if (!where.ok) return not(where.error);
  const lines = doctorReport.decide(await healthFound({ ...where.value, harness, environment: environment.setForSessions, clock: called.clock, store: called.store }));
  const saidOf = (state: "broken" | "not-known" | "noted"): readonly Said[] => lines.flatMap((one) => (one.state === state ? [one.said] : []));
  const [broken, notKnown, noted] = [saidOf("broken"), saidOf("not-known"), saidOf("noted")];
  const good = lines.filter(({ state }) => state === "good").map(({ about }) => about);
  return did(
    { message: "doctor-found", facts: { good, broken: broken.length, notKnown: notKnown.length, noted: noted.length } }, ...broken, ...notKnown, ...noted,
    ...(updates ? [{ message: "doctor-newer", facts: { commands: NEWER } } as const] : []),
  );
}

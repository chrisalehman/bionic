// The program never puts a shell's command together, and the git commands it starts are those of one closed list, none of them forced, and
// one that may remove a thing or throw work away only at a path that is proved to be bionic's. A value in a command's text may be read by a
// shell as more of the command. That one function starts a process, of which programs, and that each call names one of them, is held by
// § TOOLS and § NO-PROJECT-CODE of tests/starts/.
import type { Node } from "typescript/ast";
import * as is from "typescript/ast/is";
import { TypeFlags } from "typescript/async";
import { FRONTS, SHELLS } from "../../payload/ts/domain/shell-command/programs.ts";
import { Flow } from "./flow.ts";
import { calledName, isFunction, isPlainText, keyOf, nodesOf, over, partsOf, PROGRAM, reading, shown, type Source, standsIn, type Tree, wordOf } from "./program.ts";
import { isPlus, JOINS, textsOf } from "./texts.ts";

// ---- the text of a command

/** Where a whole command is put together all the same, by its file and the name it is made under. bionic does not start it: Claude types it, and the event before a tool call judges it as it does any other. */
const HANDS_ON: readonly (readonly [place: string, name: string, why: string])[] = [
  ["domain/close-out/release-check.ts", "typedIn", "the project's own release check with the names it reads before it, each value written as one word of the shell"],
  ["domain/landing/timed-tests.ts", "typedIn", "the timed tests of the project's own runner with the file they write to, which is one word behind the sign that sends the output there"],
];

/**
 * The programs a shell's command is likely to begin with: every shell and every program that starts another one, by the program's own lists,
 * and the others here. One that only prints does no harm by itself, and its name stands first in the lists of the shell's own commands the
 * program reads.
 */
const NAMES = [
  ...[...SHELLS, ...FRONTS.keys()].map((name) => RegExp.escape(name)),
  "git|gh|eval|cd|node|deno|python3|pip3?|perl|awk|sed|grep|rg|jq|ls|cat|cp|mv|rm|mkdir|rmdir|ln|chmod|chown|tee|tar|curl|wget|ssh|scp|rsync|p?kill|ps",
  "launchctl|osascript|defaults|brew|docker|kubectl|aws|claude|cargo|export|unset|unalias",
].join("|");
/** A name given to a command's environment, which the command stands behind. */
const GIVEN = String.raw`[A-Z_][A-Z0-9_]*=(?:'[^']*'|"[^"]*"|\S*)[ \t]+`;
/** A command at the start of a text, or behind a sign that ends the one before it. */
const BEGINS = new RegExp(String.raw`(?:^|[\n;&|({]|\$\()\s*(?:(?:${GIVEN})+\S|(?:\S*\/)?(?:${NAMES})\s+\S)`);
/** A sign of a shell between two words, or of where a command's output goes. */
const SIGNS = /\S\s*(?:&&|\|\|)\s*\S|\$\(\w|\s[12]?>>?\s?(?:\/|&[12])/;
const isCommand = (text: string): boolean => BEGINS.test(text) || SIGNS.test(text);
/** The code in a wording: what stands round it is a sentence, which may begin with a program's name or hold one of the signs. */
const spansOf = (text: string): readonly string[] => [...text.matchAll(/`([^`]+)`/g)].map(([, span = ""]) => span);

/** The pieces an expression puts together, and null where it puts none. */
function piecesIn(node: Node): readonly Node[] | null {
  if (is.isTemplateExpression(node)) return [...node.templateSpans].map((one) => one.expression);
  if (isPlus(node) && is.isBinaryExpression(node)) return [node.left, node.right];
  if (!is.isCallExpression(node) || !is.isPropertyAccessExpression(node.expression) || !JOINS.test(calledName(node) ?? "")) return null;
  const object = node.expression.expression;
  return [...(is.isArrayLiteralExpression(object) ? object.elements : [object]), ...node.arguments];
}
/** Whether a text has a value in it: a piece whose words are not all written in the program. */
async function holdsValue({ project }: Tree, text: string, node: Node): Promise<boolean> {
  if (/\bvalue\b/.test(text)) return true;
  const asks = async (one: Node): Promise<boolean> => {
    const pieces = piecesIn(one);
    if (pieces !== null) return (await Promise.all(pieces.map(asks))).includes(true);
    // A list is read by what is put into it, which textsOf has done.
    return (await partsOf(await project.checker.getTypeAtLocation(one))).some(({ flags }) => (flags & (TypeFlags.Literal | TypeFlags.Object)) === 0);
  };
  return asks(node);
}
/** A sum of numbers is put together by the same sign. */
const isText = async ({ project }: Tree, node: Node): Promise<boolean> => ((await project.checker.getTypeAtLocation(node)).flags & TypeFlags.NumberLike) === 0;

/** A word put into a text in the place of another: `"git push X".replace("X", branch)`. */
async function filledIn(flow: Flow, node: Node): Promise<string | null> {
  if (!is.isCallExpression(node) || !is.isPropertyAccessExpression(node.expression) || !/^replace(?:All)?$/.test(calledName(node) ?? "")) return null;
  const [, by] = node.arguments;
  if (by === undefined || isPlainText(by)) return null;
  return (await flow.of(node.expression.expression)).map((one) => one.node).find(isPlainText)?.text ?? null;
}

/** Whether a list has a sign of the shell put between its texts, which ends one command and begins another. */
async function isJoinedAsCommands(flow: Flow, node: Node): Promise<boolean> {
  const [between] = is.isCallExpression(node) && calledName(node) === "join" ? [...node.arguments] : [];
  return between !== undefined && (await flow.of(between)).some((one) => isPlainText(one.node) && /^\s*(?:&&|\|\|)\s*$/.test(one.node.text));
}

/** A text is made under a name where all it puts together is what was made there. What a function gives back is shown where it is asked for. */
const handsOn = (source: Source, node: Node): (typeof HANDS_ON)[number] | undefined => HANDS_ON.find(([place, name]) => standsIn(source, [place]) && (piecesIn(node)?.every((one) => calledName(one) === name) === true));

async function commandsIn(tree: Tree): Promise<readonly string[]> {
  const found: string[] = [];
  const flow = Flow.over(tree);
  const met = new Set<(typeof HANDS_ON)[number]>();
  for (const source of tree.program) {
    const reads = (text: string): boolean => (standsIn(source, ["messages/"]) ? spansOf(text).some(isCommand) : isCommand(text));
    const say = (node: Node): void => {
      const may = handsOn(source, node);
      if (may === undefined) found.push(shown(source, node, "a command is put together from values"));
      else met.add(may);
    };
    const texts = await textsOf(flow, source);
    const written = new Set(texts.map(({ node }) => node));
    for (const { node, text } of texts) {
      if (!isPlainText(node) && reads(text) && (await isText(tree, node)) && (await holdsValue(tree, text, node))) say(node);
    }
    for (const node of nodesOf(source)) {
      // Of a list that is not written here no text is known, and its sign is all there is to see.
      if (!written.has(node) && (await isJoinedAsCommands(flow, node))) say(node);
      const text = await filledIn(flow, node);
      if (text !== null && reads(text)) say(node);
    }
  }
  const spare = HANDS_ON.filter((one) => !met.has(one) && tree.program.some((source) => standsIn(source, [one[0]])));
  return [...found, ...spare.map(([place, name]) => `${PROGRAM}${place}: may put a command together, and does not: ${name}`)];
}

// ---- the commands of git

const GIT = `${PROGRAM}system/git.ts`;
const START = `${PROGRAM}system/start.ts`;
/** What a git command may begin with that needs no path of bionic's own, and why. Every other one needs it. */
const HARMLESS: Readonly<Record<string, string>> = {
  "version": "it reads", "rev-parse": "it reads", "config --list": "it reads", "ls-files": "it reads", "status": "it reads", "rev-list": "it reads", "remote get-url": "it reads", "worktree list": "it reads",
  "symbolic-ref --quiet": "it reads the one name it is given", "for-each-ref": "it reads", "config --includes": "it reads",
  "diff --name-only": "it reads", "log --first-parent": "it reads", "log --walk-reflogs": "it reads", "check-ref-format --branch": "it judges the one name it is given, and has no option that writes", "ls-tree -r": "it reads", "cat-file blob": "it reads", "merge-base --is-ancestor": "it reads", "grep -q": "it reads", "merge-tree --write-tree": "it adds what a merge would hold and moves no branch to it",
  "ls-tree -z": "it reads", "log --no-merges": "it reads", "diff --no-color": "it reads", "mktree": "it adds a tree that nothing points to", "commit-tree": "it adds a commit that no branch holds",
  "worktree add": "it makes a folder where there is none",
  "merge --no-ff": "git refuses it where it would write over work no commit holds",
  "merge --ff-only": "git refuses it where it would write over work no commit holds, or leave a commit behind",
  "commit": "it adds a commit",
  "update-ref": "it names the commit the branch must stand at, which the next clause holds",
};
/** A word that has git do what it would refuse, take away a name, or write over one. */
const FORCED = /^(?:--(?:force|hard|delete|amend|mirror|prune|discard-changes)\b.*|-[A-Za-z]*[fdDBM][A-Za-z]*|\+.*)$/;

interface Word {
  readonly node: Node;
  /** Null where it is a value. */
  readonly text: string | null;
  /** Any number of values. */
  readonly open: boolean;
}
/** The words of a list as it is written, each branch of a choice after the other. Null where it is not written here. */
function wordsIn(node: Node): readonly Word[] | null {
  if (is.isParenthesizedExpression(node)) return wordsIn(node.expression);
  if (is.isConditionalExpression(node)) {
    const both = [wordsIn(node.whenTrue), wordsIn(node.whenFalse)];
    return both.includes(null) ? null : both.flatMap((one) => one ?? []);
  }
  if (!is.isArrayLiteralExpression(node)) return null;
  return [...node.elements].flatMap((one): readonly Word[] => {
    if (is.isSpreadElement(one)) return wordsIn(one.expression) ?? [{ node: one, text: null, open: true }];
    return [{ node: one, text: isPlainText(one) ? one.text : is.isTemplateExpression(one) ? one.head.text : null, open: false }];
  });
}

/** What is wrong with one command, by the node to show it at. */
function commandFaults(call: Node): readonly (readonly [Node, string])[] {
  if (!is.isCallExpression(call)) return [];
  const [, given, , particular] = call.arguments;
  const place = given !== undefined && is.isArrowFunction(given) ? given.parameters[0]?.name : undefined;
  const body = given !== undefined && is.isArrowFunction(given) ? given.body : given;
  const words = body === undefined ? null : wordsIn(body);
  if (words === null || words.some(({ open }, i) => open && !words.slice(0, i).some(({ text }) => text === "--"))) return [[call, "the words of a git command are not written out"]];
  const found: (readonly [Node, string])[] = words.filter(({ text }) => FORCED.test(text ?? "")).map(({ node }) => [node, "a git command is forced"]);
  // What stands before its name is the folder it works in and how it reads its words.
  const named = words.filter(({ text }, i) => text !== "-C" && words[i - 1]?.text !== "-C").filter(({ text }, i, all) => !(text?.startsWith("--") === true && all.slice(0, i).every((one) => one.text?.startsWith("--") === true)));
  const [first, second] = named.map(({ text }) => text);
  if (typeof first !== "string") return [...found, [call, "the words of a git command are not written out"]];
  const isHarmless = Object.hasOwn(HARMLESS, first) || Object.hasOwn(HARMLESS, `${first} ${second ?? ""}`);
  // With no commit to move it from, a branch is moved off whatever it stood at.
  if (first === "update-ref" && named.length < 4) found.push([call, "a branch is moved from wherever it stands"]);
  const isOwned = place !== undefined && is.isIdentifier(place) && words.some(({ node }) => is.isIdentifier(node) && node.text === place.text)
    && particular !== undefined && is.isObjectLiteralExpression(particular) && [...particular.properties].some((one) => (is.isPropertyAssignment(one) || is.isShorthandPropertyAssignment(one)) && wordOf(one.name) === "at");
  if (!isHarmless && !isOwned) found.push([call, "a git command that may remove or throw away takes no path that is proved to be bionic's"]);
  return found;
}

async function gitIn(tree: Tree): Promise<readonly string[]> {
  const found: string[] = [];
  const { checker } = tree.project;
  let starts = 0;
  for (const source of tree.program) {
    for (const call of nodesOf(source).filter(is.isCallExpression)) {
      if (!call.arguments.some((one) => isPlainText(one) && one.text === "git") || (await checker.getResolvedSignature(call)).declaration?.path !== keyOf(tree, START)) continue;
      if (source.path !== GIT || (starts += 1) > 1) found.push(shown(source, call, "git is started outside the one place that starts its listed commands"));
    }
  }
  const git = tree.program.find(({ path }) => path === GIT);
  if (git === undefined) return found;
  if (starts === 0) found.push(`${GIT}: starts git by no function of system/start.ts, so no start of git is seen`);
  if (!nodesOf(git).some((node) => calledName(node) === "command")) found.push(`${GIT}: has no command in a list this rule reads`);
  const inList = (node: Node): boolean => over(node).some((one) => is.isVariableDeclaration(one) && is.isIdentifier(one.name) && one.name.text === "COMMANDS" && is.isSourceFile(one.parent.parent.parent));
  for (const node of nodesOf(git)) {
    if (calledName(node) === "command") {
      if (!inList(node)) found.push(shown(git, node, "a command of git outside its closed list"));
      for (const [at, why] of commandFaults(node)) found.push(shown(git, at, why));
    }
    // One is known by its mark, and only its maker writes that.
    const isMade = is.isPropertyAssignment(node) && is.isComputedPropertyName(node.name) && is.isIdentifier(node.name.expression) && node.name.expression.text === "LISTED";
    if (isMade && !over(node).some((one) => isFunction(one) && is.isFunctionDeclaration(one) && one.name?.text === "command")) found.push(shown(git, node, "a command of git outside its closed list"));
  }
  return found;
}

export const faults = (root: string): Promise<readonly string[]> => reading(root, async (tree) => [...(await commandsIn(tree)), ...(await gitIn(tree))]);

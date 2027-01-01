// A secret taken out of a command's text. Rules decide on the text as it was typed; what is kept or shown of it is a
// `MaskedText`, and only this file makes one. A secret is known by the place it stands in or by its shape. One that has
// neither, such as a bare argument, is not known and stays. Where a place is in doubt, more is covered and not less.
import type { RawText } from "./calls.ts";
import { commandsOf, type Held, type Read, readOf } from "./command-words.ts";

declare const covered: unique symbol;
/** A command's text with each known secret covered. It is text, so it can be a rule's fact and a member of a kept format. */
export type MaskedText = string & { readonly [covered]: true };

const MASK = "[masked]";

/** Whether a part of a text was covered. What was there nobody can tell any more, so two such texts that are alike may have had two secrets. */
export const isCovered = (text: string): boolean => text.includes(MASK);

/** A name that says its value is a secret. */
const SECRET = "(?:api[_-]?key|access[_-]?key|secret|token|passw(?:or)?d|passphrase|authorization)";

// ---- the places the shell's own words give: an option, an assignment, curl's user

/** An option whose next word is the secret. One such as `--password-stdin` says where the secret is, and is none. */
const OPTION = new RegExp(`^--?[\\w.-]*(?:${SECRET}|secret[_-]?key)$`, "i");
/** A word that gives a name its value: an assignment, or the quoted text of a header. */
const GIVEN = /^([\w.-]+[:=])[ \t]*[^ \t]/;
const SECRET_NAME = new RegExp(`${SECRET}(?:[a-z_]{0,40}=|[\\w-]{0,40}:)$`, "i");
/** A variable's name that is a secret's by its end. `PWD` alone is the folder a shell stands in. */
const SECRET_END = /(?:KEY|_PASS|_PWD)=$/;
/** curl's user and password, after any of its options that take nothing. */
const CURL_USER = /^(?:-[#0-9afgiIjJklLMnNOpqRsSvVZ]*[uU]|--(?:proxy-)?user=?)/;
/** Deeper than this nobody writes a command, and what stands there is covered whole. Each depth is one more reading, so without a limit the cost would grow as the square of the length. */
const DEEPEST = 20;

/** From one place of a text to another. */
type Span = readonly [from: number, to: number];

// ---- the places and the shapes that are known in any text: a file's lines, a JSON text, an address, a token

/**
 * A value: a quoted text, one whose quotes are escaped, or all up to a blank, a quote or a mark of the shell. The marks that
 * part it from the next member of a list are none of it.
 */
const VALUE = "(?:\\\\\"[^\"]*\"?|\"(?:[^\"\\\\]|\\\\[^])*\"?|'[^']*'?|(?:(?![,}\\]]{1,8}(?:[\\s\"'\\\\]|$))[^\\s\"'`;&|<>])+)";
/** Between a name and its value. The name may be quoted. A blank after `=` is part of it only where one stands before it too. */
const GIVES = "\\\\?[\"']?(?:==?|[ \\t]{1,8}==?[ \\t]{0,8}|[ \\t]{0,8}:=?[ \\t]{0,8})";

/** Each one's first group, where it has one, is kept. The lengths are the least at which a text is taken for that token. */
const ANYWHERE: readonly RegExp[] = [
  // The mask itself, so that what is found beside it or over a part of it takes all of it.
  /\[masked\]/g,
  // A private key. One with no end is covered as far as the text goes.
  /-----BEGIN [A-Z ]{0,40}PRIVATE KEY(?: BLOCK)?-----(?:[^]*?-----END [A-Z ]{0,40}PRIVATE KEY(?: BLOCK)?-----|[^]*)/g,
  // A header: the scheme and the credential after it, up to the quote or the line's end.
  /(authorization\\?["']?[ \t]{0,8}:[ \t]{0,8}(?:\\?["'])?)(?:[^"'\n\\]|\\(?!["']))+/gi,
  new RegExp(`(${SECRET}[a-z_]{0,32}${GIVES})${VALUE}`, "gi"),
  new RegExp(`((?:KEY|_PASS|_PWD)${GIVES})${VALUE}`, "g"),
  /(bearer[ \t]{1,8})[\w.~+/=-]{16,}/gi,
  // An address: the password in it; over the web its user too, which may be a token; and a key or a signature it is asked with.
  /(:\/\/[^\s/:@"'`]*:)[^\s/"'`]+(?=@)/g,
  /(https?:\/\/)[^\s/:@"'`]+(?=@)/gi,
  /([?&](?:key|sig|[\w-]{0,40}signature)=)[^\s&"'`#]+/gi,
  // Tokens: of two models' makers, of a code host, of a cloud, of a chat, of the web; and any long hexadecimal number.
  /(?<!\w)sk-ant-[\w-]{13,}/g,
  /(?<![\w-])sk-[\w-]{21,}/g,
  /(?<!\w)gh[pousr]_[A-Za-z0-9]{20,}/g,
  /(?<!\w)github_pat_\w{19,}/g,
  /(?<!\w)AKIA[0-9A-Z]{16,}/g,
  /(?<!\w)xox[abposr]-[A-Za-z0-9-]{10,}/g,
  /(?<!\w)eyJ[\w-]+\.[\w-]+\.[\w-]+/g,
  /[A-Fa-f0-9]{32,}/g,
];

/** Where a text that is known by its place or its shape stands. */
const atShapes = (text: string): readonly Span[] =>
  ANYWHERE.flatMap((one) => Array.from(text.matchAll(one), ({ 0: all, 1: kept = "", index }): Span => [index + kept.length, index + all.length]));

// ---- the two together, at each depth

/** What is no text of its own: a variable's name, a pattern. */
const NO_TEXT: ReadonlySet<Held["by"]> = new Set(["$", "*", "{", "~"]);
const textsIn = ({ by, read, holds }: Held): readonly Read[] => (NO_TEXT.has(by) ? holds.flatMap(textsIn) : [read]);
/** The marks that make a text a comment. What a comment says is read as a command, for one that was put aside holds its secret still. */
const COMMENT_MARKS = /(?<![^\s;|&()<>#])#+/g;

/** Where the secrets stand among the words of a text's commands, in what those words hold, and in its comments and here-documents. */
function atWords(text: string, depth: number): readonly Span[] {
  const found: Span[] = [];
  const within = ({ text: held, places }: Read): void => {
    for (const [first, end] of secretsIn(held, depth + 1)) found.push([places[first] ?? 0, (places[end - 1] ?? 0) + 1]);
  };
  const { commands, comments } = commandsOf(readOf(text));
  for (const { text: said, places } of comments) within({ text: said.replace(COMMENT_MARKS, (marks) => " ".repeat(marks.length)), places });
  for (const one of commands) {
    // What cannot be read is the place of a fault, and the words round it are in a command all the same.
    if (one.is === "unread") continue;
    for (const { target } of one.redirections) within(target.read);
    let [next, curl] = [false, false];
    for (const { from, to, text: typed, read, holds } of one.words) {
      const { text: said, places } = read;
      const quotes = (places[0] ?? from) - from;
      // A name in quotes gives all that is in them, unless they hold lines, which are commands or a file's.
      const given = quotes === 0 || !said.includes("\n") ? GIVEN.exec(said)?.[1] : undefined;
      const name = (curl ? CURL_USER.exec(said)?.[0] : undefined) ?? (given !== undefined && (SECRET_NAME.test(given) || SECRET_END.test(given)) ? given : undefined);
      if (next || (name !== undefined && name !== said)) {
        // The name stays, and the quotes round it. Where the name was typed in pieces, or the word ends in other quotes than it
        // begins with, no part of it can stay whole, and all of it goes.
        const whole = next || name === undefined || !typed.startsWith(name, quotes) || (quotes !== 0 && typed.at(-1) !== typed[quotes - 1]);
        if (whole) found.push([from, to]);
        else if (quotes === 0) found.push([from + name.length, to]);
        else found.push([places[name.length + said.slice(name.length).search(/[^ \t]/)] ?? from, (places.at(-1) ?? to) + 1]);
        next = false;
        continue;
      }
      next = OPTION.test(said) || name === said;
      curl ||= /^(?:[^]*\/)?curl$/.test(said);
      if (said !== typed) within(read);
      else for (const held of holds.flatMap(textsIn)) within(held);
    }
  }
  return found;
}

/** Where the secrets of a text stand. It may be a command, a file's lines, or both. */
function secretsIn(text: string, depth: number): readonly Span[] {
  if (text === "") return [];
  if (depth > DEEPEST) return [[0, text.length]];
  const found = [...atWords(text, depth), ...atShapes(text)];
  // And line by line: an apostrophe in a comment or in a file's lines sets each quote after it the wrong way round.
  let start = 0;
  for (const line of text.includes("\n") ? text.split("\n") : []) {
    for (const [from, to] of atWords(line, depth)) found.push([start + from, start + to]);
    start += line.length + 1;
  }
  return found.filter(([from, to]) => from < to);
}

function coveredText(text: string): string {
  let [covered, at] = ["", -1];
  for (const [from, to] of [...secretsIn(text, 0)].sort(([one], [other]) => one - other)) {
    if (from > at) covered += text.slice(Math.max(at, 0), from) + MASK;
    at = Math.max(at, to);
  }
  return covered + text.slice(Math.max(at, 0));
}

/** Text is masked when to mask it again changes nothing. */
const isMasked = (text: string): text is MaskedText => coveredText(text) === text;

/** It ends: a mask is never cut, so what changes a text leaves fewer characters outside the masks, or fewer masks. */
export function maskCommand({ raw }: RawText): MaskedText {
  let text = raw;
  while (!isMasked(text)) text = coveredText(text);
  return text;
}

/** Each word that could begin a mail address, with the rest of the address where it is one. So a long word is read once, and an address that stands against another is found too. */
const MAIL = /([._%+-]?)[A-Za-z0-9._%+-]+(@[A-Za-z0-9.-]+\.[A-Za-z]{2,})?/g;
const mailCovered = (text: string): string => text.replace(MAIL, (word, mark: string, rest: string | undefined) => (rest === undefined ? word : mark + MASK));
/**
 * A page that leaves the session it was written in has its mail addresses covered too: who reads it may be anybody. A command keeps
 * them, for `git@host` and a commit's author are addresses by their form, and a rule's answer names them. The secrets go first,
 * because a password in a web address may hold what looks like the beginning of a mail address.
 */
export const maskPage = (text: string): MaskedText => maskCommand({ raw: mailCovered(maskCommand({ raw: text })) });

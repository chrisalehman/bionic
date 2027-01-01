// A text as one word of a command.

/** What a shell takes as it stands. A `=` at the start is none of it: some shells put the path of a program in place of such a word. */
const PLAIN = /^(?!=)[\w@%+=:,./-]+$/;
/** As the shell reads it back whole. */
export const shellWord = (text: string): string => (PLAIN.test(text) ? text : `'${text.replaceAll("'", "'\\''")}'`);

/**
 * What a terminal gives two columns: a picture, and what stands in a part of Unicode that is set at full width, which is the
 * writing of East Asia and its signs.
 */
const WIDE = /\p{RGI_Emoji}|\p{Emoji}\u{fe0f}|[\p{Emoji_Presentation}\u{1100}-\u{115f}\u{2329}\u{232a}\u{2e80}-\u{303e}\u{3041}-\u{3247}\u{3250}-\u{a4cf}\u{a960}-\u{a97f}\u{ac00}-\u{d7a3}\u{f900}-\u{faff}\u{fe10}-\u{fe19}\u{fe30}-\u{fe6f}\u{ff01}-\u{ff60}\u{ffe0}-\u{ffe6}\u{16fe0}-\u{18dff}\u{1aff0}-\u{1b2ff}\u{1d300}-\u{1d376}\u{20000}-\u{3fffd}]/gv;
/** What takes none: a mark on the letter before it, a sign that is not drawn, and the later parts of a Korean syllable. */
const NONE = /[\p{Mn}\p{Me}\p{Cf}\u{1160}-\u{11ff}\u{d7b0}-\u{d7ff}]/gu;

/** The columns a line of text takes on a terminal, by which a table is lined up. */
export const columnsOf = (text: string): number => [...text.replace(WIDE, "..").replace(NONE, "")].length;

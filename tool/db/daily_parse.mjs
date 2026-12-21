// Parses the old app's Daily.xml (one <Date> per day of the year, no year)
// into clean fields for content.db's `daily` table.
//
// Source: https://margerges-church.com/MargergesXMLFile/Daily.xml (v59),
// saved as tool/db/sources/Daily_v59.xml.

const ENT = { '&gt;': '>', '&lt;': '<', '&amp;': '&', '&quot;': '"', '&apos;': "'", '&nbsp;': ' ' };
const decode = (s) => s.replace(/&(gt|lt|amp|quot|apos|nbsp);/g, (m) => ENT[m]);

/** Trim each line, drop empty ones; paragraphs separated by "\n". */
export const clean = (s) =>
  decode(s ?? '')
    .replace(/\r/g, '')
    .split('\n')
    .map((l) => l.replace(/[ \t ]+/g, ' ').replace(/\s+([.،,!؟?])/g, '$1').trim())
    .filter(Boolean)
    .join('\n');

/** Re-joins lines the source wrapped mid-sentence; a new paragraph only
 *  starts after a line that ends a sentence. */
const reflow = (s) => {
  const out = [];
  for (const line of s.split('\n')) {
    const prev = out[out.length - 1];
    if (prev !== undefined && !/[.!؟?:»"”)]$/.test(prev)) {
      out[out.length - 1] = prev + ' ' + line;
    } else {
      out.push(line);
    }
  }
  return out.join('\n');
};

const field = (d, t) => {
  const m = d.match(new RegExp('<' + t + '>([^]*?)</' + t + '>'));
  return m ? reflow(clean(m[1])) : '';
};

const TASHKEEL = /[ً-ْٰـ]/g;
const NUM = '[0-9٠-٩]+';
// Book: optional 1/2/3 + one word, or a two-word name ending in الأول/الثاني….
const BOOK =
  '(?:[123١٢٣]\\s*)?[\\u0621-\\u064A\\u064B-\\u0652]+(?:\\s+(?:الأول|الاول|الثاني|الأولى|الاولى|الثانية|الثالثة))?';
// "... اف 5 : 10" / "(عب 1: 6)" / "مت : 24 : 46، 47" / "لو 13" at the very end.
const REF_END = new RegExp(
  '[("“\\s]*(' + BOOK + ')\\s*[:：]?\\s*(' + NUM + ')(?:\\s*[:：]\\s*(' + NUM + '(?:[\\s\\-–،,؛:：]+' + NUM + ')*))?\\s*[)"”.\\s]*$',
);

/** Splits "text … اف 5 : 10" / "text "(عب 1: 6)"" → [text, ref]. */
export function splitVerse(raw) {
  let s = clean(raw).replace(/\n/g, ' ').trim();
  if (!s) return ['', ''];
  // Sources sometimes open the quote before the text: "(text "(ref
  s = s.replace(/^["“(]+/, '');
  const m = s.match(REF_END);
  if (!m) return [s.replace(/["“”]/g, '').trim(), ''];
  const ref = m[1] + ' ' + m[2] + (m[3] ? ' : ' + m[3].replace(/\s+/g, ' ').trim() : '');
  const text = s
    .slice(0, m.index)
    .replace(/["“”]/g, '')
    .replace(/[\s(]+$/, '')
    .trim();
  return [text, ref.replace(/\s+/g, ' ')];
}

// Titles that start a father's name at the end of a saying (no tashkeel).
const AUTHOR =
  /[\s.،"“”(]((?:ل?القديس(?:ة)?|البابا|الأب|الاب|أبونا|ابونا|الأنبا|الانبا|الشيخ|القمص|القس|مار|الراهب|العلامة|المتنيح|قداسة|نيافة|الطوباوي|الشهيد|المطران|الأسقف|الاسقف|أنبا|انبا|ماراسحق|مار اسحق)\s[^.!؟?"«»“”]{2,60}|العظيم أنطونيوس)$/;

/** "saying … القديس أغسطينوس" → [saying, author]. */
export function splitFather(raw) {
  const s = clean(raw).replace(/,,,,/g, '\n').replace(TASHKEEL, '');
  const lines = s.split('\n');
  const last = lines[lines.length - 1].replace(/[\s.)]+$/, '');
  const m = last.match(AUTHOR);
  if (m && m.index > 10) {
    lines[lines.length - 1] = last.slice(0, m.index + 1).replace(/[\s،"“”(]+$/, '').trim();
    return [lines.filter(Boolean).join('\n'), m[1].replace(/^ل(?=القديس)/, '').trim()];
  }
  // A last line that is just a name.
  if (lines.length > 1 && last.split(' ').length <= 6 && !/[.!؟?]$/.test(last)) {
    return [lines.slice(0, -1).join('\n'), last];
  }
  return [s, ''];
}

export function parseDaily(xml) {
  const rows = [];
  for (const m of xml.matchAll(/<Date>([^]*?)<\/Date>/g)) {
    const d = m[1];
    const month = +field(d, 'Month'), day = +field(d, 'Day');
    if (!month || !day) continue;
    const [verse, verseRef] = splitVerse(field(d, 'Verse'));
    const [ndVerse, ndRef] = splitVerse(field(d, 'DailyVerse'));
    const [father, fatherBy] = splitFather(field(d, 'Father'));
    const infoTitle = field(d, 'GeneralInfoTitle').replace(/[:：\s]+$/, '');
    rows.push({
      month, day,
      verse, verse_ref: verseRef,
      nd_verse: ndVerse, nd_ref: ndRef,
      meditation: field(d, 'Meditation'),
      exercise: field(d, 'Exercise'),
      father, father_by: fatherBy,
      question: field(d, 'Ques'),
      answer: field(d, 'Answer'),
      prayer: field(d, 'Pray'),
      info_title: infoTitle,
      info: field(d, 'GeneralInfo'),
      thought: field(d, 'Info'),
    });
  }
  return rows;
}

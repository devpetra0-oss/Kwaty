// Builds assets/db/hymns.db (الترانيم) from the old Android app's kwaty.db
// (tables Traneem + Traneem_Slides: one row per lyric line).
//   node tool/db/build_hymns.mjs <old kwaty.db> assets/db/hymns.db
//
// Hymn ids are the old app's t_num, so ids in meeting QR codes stay stable.
// Lines are grouped into sections: a line "القرار:" / "قرار:" / "ق:" starts
// the chorus, "1 - …" / "- …" starts a new stanza.
import { DatabaseSync } from 'node:sqlite';
import fs from 'fs';

const [src, out] = process.argv.slice(2);
const old = new DatabaseSync(src, { readOnly: true });
if (fs.existsSync(out)) fs.unlinkSync(out);
const db = new DatabaseSync(out);

const clean = (s) =>
  (s ?? '')
    .replace(/[‎‏‪-‮⁦-⁩﻿]/g, '')
    .replace(/[\r\n\t ]+/g, ' ')
    .replace(/ {2,}/g, ' ')
    .trim();
// Same as BibleDb.normalize in Dart (search is done on this form).
export const plain = (s) =>
  s
    .replace(/[ً-ْٰـ]/g, '')
    .replace(/[أإآٱ]/g, 'ا')
    .replace(/ى/g, 'ي')
    .replace(/ة/g, 'ه')
    .replace(/[«»"“”]/g, '')
    .replace(/\s+/g, ' ')
    .trim();
const letterOf = (title) => {
  const m = title.match(/[ء-ي]/);
  if (!m) return '#';
  return { 'آ': 'أ', 'إ': 'أ', 'ا': 'أ', 'ء': 'أ', 'ؤ': 'و', 'ئ': 'ي', 'ى': 'ي', 'ة': 'ه' }[m[0]] ?? m[0];
};

const CHORUS = /^(?:(?:ال)?قرار|ق)\s*[:：]\s*(.*)$|^(?:ال)?قرار$/;
const STANZA = /^(?:[0-9٠-٩]+\s*)?[-–]\s*/;

export function sections(lines) {
  const out = []; // { kind: 'v' | 'c', lines: [] }
  let cur = null;
  for (const raw of lines) {
    const t = clean(raw);
    if (!t) continue;
    const c = t.match(CHORUS);
    if (c) {
      cur = { kind: 'c', lines: [] };
      out.push(cur);
      if (c[1]) cur.lines.push(c[1]);
      continue;
    }
    if (STANZA.test(t) || cur === null) {
      cur = { kind: 'v', lines: [] };
      out.push(cur);
      const rest = t.replace(STANZA, '').trim();
      if (rest) cur.lines.push(rest);
      continue;
    }
    cur.lines.push(t);
  }
  return out.filter((s) => s.lines.length);
}

db.exec(`
  CREATE TABLE hymn (id INTEGER PRIMARY KEY, title TEXT NOT NULL,
    letter TEXT NOT NULL,          -- first letter, alef forms → أ
    plain TEXT NOT NULL,           -- normalized title (search)
    body_plain TEXT NOT NULL);     -- normalized lyrics (search)
  -- one lyric line; sec = section number, kind 'c' = chorus, 'v' = stanza
  CREATE TABLE hymn_line (hymn INTEGER NOT NULL, ord INTEGER NOT NULL,
    sec INTEGER NOT NULL, kind TEXT NOT NULL, text TEXT NOT NULL,
    PRIMARY KEY (hymn, ord)) WITHOUT ROWID;
  CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT);
  BEGIN;
`);
const insH = db.prepare('INSERT INTO hymn VALUES (?,?,?,?,?)');
const insL = db.prepare('INSERT INTO hymn_line VALUES (?,?,?,?,?)');
const lineQ = old.prepare(
  'SELECT slides FROM Traneem_Slides WHERE slide_num = ? ORDER BY slide_count, rowid',
);
let nLines = 0, withChorus = 0;
for (const h of old.prepare('SELECT t_num, t_name FROM Traneem ORDER BY t_num').all()) {
  const title = clean(h.t_name);
  const secs = sections(lineQ.all(h.t_num).map((r) => r.slides));
  if (secs.some((s) => s.kind === 'c')) withChorus++;
  let ord = 0;
  secs.forEach((s, i) => {
    for (const l of s.lines) insL.run(h.t_num, ++ord, i + 1, s.kind, l);
  });
  nLines += ord;
  const body = secs.flatMap((s) => s.lines).join(' ');
  insH.run(h.t_num, title, letterOf(title), plain(title), plain(body));
}
db.prepare('INSERT INTO meta VALUES (?,?)').run('source', 'kwaty.db Traneem (old Android app)');
db.prepare('INSERT INTO meta VALUES (?,?)').run('version', '1');
db.exec('COMMIT; VACUUM;');
const n = db.prepare('SELECT count(*) n FROM hymn').get().n;
console.log('hymns', n, 'lines', nLines, 'with chorus', withChorus);

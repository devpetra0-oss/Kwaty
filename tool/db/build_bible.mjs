import { DatabaseSync } from 'node:sqlite';
import fs from 'fs';
const [src, out] = process.argv.slice(2);
const old = new DatabaseSync(src, { readOnly: true });
if (fs.existsSync(out)) fs.unlinkSync(out);
const db = new DatabaseSync(out);
// App ids: OT 1–39 same as old; NT old 40–66 → app 49–75 (40–48 = deuterocanon, no text).
const appId = (o) => (o <= 39 ? o : o + 9);
// Search form: no tashkeel/tatweel, unify alef/ya/ta marbuta forms.
const plain = (s) => s
  .replace(/[\u064B-\u0652\u0670\u0640]/g, '')
  .replace(/[أإآٱ]/g, 'ا').replace(/ى/g, 'ي').replace(/ة/g, 'ه')
  .replace(/[«»"“”]/g, '').replace(/\s+/g, ' ').trim();
db.exec(`
  PRAGMA page_size=4096;
  CREATE TABLE book (id INTEGER PRIMARY KEY, name TEXT NOT NULL, abbr TEXT NOT NULL, testament INTEGER NOT NULL, chapters INTEGER NOT NULL);
  CREATE TABLE verse (book INTEGER NOT NULL, chapter INTEGER NOT NULL, verse INTEGER NOT NULL,
    heading TEXT, text TEXT NOT NULL, plain TEXT NOT NULL,
    PRIMARY KEY (book, chapter, verse)) WITHOUT ROWID;
  CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT);
`);
const insB = db.prepare('INSERT INTO book VALUES (?,?,?,?,?)');
const insV = db.prepare('INSERT INTO verse VALUES (?,?,?,?,?,?)');
db.exec('BEGIN');
for (const b of old.prepare('select b.id, b.name, b.abbreviation a, b.testament_id t, max(v.chapter) c from book b join verse v on v.book_id=b.id group by b.id').all())
  insB.run(appId(b.id), b.name, b.a, b.t, b.c);
let n = 0, h = 0;
for (const v of old.prepare('select book_id b, chapter c, verse v, text from verse order by b,c,v').all()) {
  let heading = null, text = v.text.replace(/\r/g, '');
  const i = text.indexOf('\n');
  if (i >= 0) { heading = text.slice(0, i).trim() || null; text = text.slice(i + 1); h++; }
  text = text.replace(/\s+/g, ' ').trim();
  insV.run(appId(v.b), v.c, v.v, heading, text, plain(text));
  n++;
}
db.prepare('INSERT INTO meta VALUES (?,?)').run('source', 'kwaty.db (old Android app)');
db.prepare('INSERT INTO meta VALUES (?,?)').run('version', '1');
db.exec('COMMIT'); db.exec('VACUUM');
console.log('verses', n, 'headings', h, 'size', fs.statSync(out).size);

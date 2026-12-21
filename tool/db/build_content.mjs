// Builds assets/db/content.db (Agpya, Senksar, Holy Week, Kiahk, daily content).
//   node tool/db/build_content.mjs <old kwaty.db> assets/db/content.db [Daily.xml]
// Daily.xml defaults to tool/db/sources/Daily_v59.xml (from
// https://margerges-church.com/MargergesXMLFile/Daily.xml).
import { DatabaseSync } from 'node:sqlite';
import fs from 'fs';
import { parseDaily } from './daily_parse.mjs';
const [src, out, dailyXml = new URL('./sources/Daily_v59.xml', import.meta.url)] =
  process.argv.slice(2);
const old = new DatabaseSync(src, { readOnly: true });
if (fs.existsSync(out)) fs.unlinkSync(out);
const db = new DatabaseSync(out);
const clean = (s) => (s ?? '').replace(/[‎‏‪-‮⁦-⁩﻿]/g, '').replace(/\r/g, '').replace(/\t/g, ' ').replace(/[ \u00A0]+\n/g, '\n')
  .replace(/\n{3,}/g, '\n\n').replace(/ {2,}/g, ' ').trim();
db.exec(`
  CREATE TABLE agpya_hour (id INTEGER PRIMARY KEY, name TEXT NOT NULL, intro TEXT);
  CREATE TABLE agpya_text (id INTEGER PRIMARY KEY, title TEXT NOT NULL, text TEXT NOT NULL);
  CREATE TABLE agpya_item (hour INTEGER NOT NULL, ord INTEGER NOT NULL, text_id INTEGER NOT NULL, PRIMARY KEY (hour, ord)) WITHOUT ROWID;
  -- month = Coptic month number (1 توت … 13 النسيء)
  CREATE TABLE coptic_month (month INTEGER PRIMARY KEY, name TEXT NOT NULL);
  CREATE TABLE senksar_day (month INTEGER NOT NULL, day INTEGER NOT NULL, difnar_title TEXT, difnar_adam TEXT, difnar_watos TEXT, PRIMARY KEY (month, day)) WITHOUT ROWID;
  CREATE TABLE senksar_entry (month INTEGER NOT NULL, day INTEGER NOT NULL, ord INTEGER NOT NULL, title TEXT NOT NULL, body TEXT NOT NULL, PRIMARY KEY (month, day, ord)) WITHOUT ROWID;
  CREATE TABLE holyweek_day (id INTEGER PRIMARY KEY, ord INTEGER NOT NULL, name TEXT NOT NULL, subtitle TEXT);
  CREATE TABLE holyweek_hour (id INTEGER PRIMARY KEY, day INTEGER NOT NULL, ord INTEGER NOT NULL, name TEXT NOT NULL, subtitle TEXT);
  -- one paragraph; consecutive rows with the same title form a section
  CREATE TABLE holyweek_text (hour INTEGER NOT NULL, ord INTEGER NOT NULL, title TEXT NOT NULL, subtitle TEXT, ar TEXT, co TEXT, PRIMARY KEY (hour, ord)) WITHOUT ROWID;
  CREATE TABLE kiahk_day (id INTEGER PRIMARY KEY, ord INTEGER NOT NULL, name TEXT NOT NULL, name_co TEXT);
  CREATE TABLE kiahk_title (id INTEGER PRIMARY KEY, day INTEGER NOT NULL, ord INTEGER NOT NULL, title TEXT NOT NULL, title_co TEXT);
  CREATE TABLE kiahk_text (title INTEGER NOT NULL, ord INTEGER NOT NULL, subtitle TEXT, subtitle_co TEXT, ar TEXT, co TEXT, PRIMARY KEY (title, ord)) WITHOUT ROWID;
  -- «رحلتك النهاردة»: one row per day of the year (no year), from Daily.xml
  CREATE TABLE daily (month INTEGER NOT NULL, day INTEGER NOT NULL,
    verse TEXT, verse_ref TEXT,          -- آية اليوم
    nd_verse TEXT, nd_ref TEXT, meditation TEXT, -- يوم جديد
    exercise TEXT,                       -- تدريب يومي
    father TEXT, father_by TEXT,         -- أقوال الآباء
    question TEXT, answer TEXT,          -- حاجة تحيّر
    prayer TEXT,                         -- صلاة ارتجالية
    info_title TEXT, info TEXT,          -- معلومة جديدة
    thought TEXT,                        -- حياتي أحلى (فكرة اليوم)
    PRIMARY KEY (month, day)) WITHOUT ROWID;
  CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT);
`);
db.exec('BEGIN');
// ── Agpya
for (const h of old.prepare('select pray_id, pray_name_ar, pray_intro from prayers_names order by pray_id').all())
  db.prepare('INSERT INTO agpya_hour VALUES (?,?,?)').run(h.pray_id, clean(h.pray_name_ar), clean(h.pray_intro) || null);
for (const t of old.prepare('select id, pra_title, pra_text from prayers_content').all())
  db.prepare('INSERT INTO agpya_text VALUES (?,?,?)').run(t.id, clean(t.pra_title).replace(/^\((.*)\)$/, '$1').trim(), clean(t.pra_text));
for (const i of old.prepare('select prayer_id, "order" o, prayers_content_id c from prayers order by prayer_id, "order"').all())
  db.prepare('INSERT INTO agpya_item VALUES (?,?,?)').run(i.prayer_id, i.o, i.c);
// ── Coptic months: old id → month number (= old "order")
const monthOf = {};
for (const m of old.prepare('select id, "order" o, month_name n from coptic_months').all()) {
  monthOf[m.id] = m.o;
  db.prepare('INSERT INTO coptic_month VALUES (?,?)').run(m.o, m.n);
}
// ── Senksar: "title*para*para#title*para…"
let entries = 0;
for (const r of old.prepare('select * from Seneksar').all()) {
  const month = monthOf[r.month_id], day = r.Day_id;
  const adam = clean(r.defnar_adam), watos = clean(r.defnar_wats);
  db.prepare('INSERT INTO senksar_day VALUES (?,?,?,?,?)').run(month, day,
    clean(r.defnar_title_adam) || null, adam || null, watos || null);
  let ord = 0;
  for (const g of (r.seneksar ?? '').split('#')) {
    const parts = g.split('*').map(clean).filter(Boolean);
    if (!parts.length) continue;
    const [title, ...paras] = parts;
    if (!paras.length) { // a group with no title: attach to previous entry
      if (ord > 0) db.prepare('UPDATE senksar_entry SET body = body || ? WHERE month=? AND day=? AND ord=?').run('\n\n' + title, month, day, ord);
      continue;
    }
    db.prepare('INSERT INTO senksar_entry VALUES (?,?,?,?,?)').run(month, day, ++ord, title, paras.join('\n\n'));
    entries++;
  }
}
// ── Holy Week (البصخة): day → hour → paragraphs (Hymns_Content via Hours_Content)
for (const d of old.prepare('select DN_ID, DN_Order, DN_Name, DN_Subtitle from Days_Nigths').all())
  db.prepare('INSERT INTO holyweek_day VALUES (?,?,?,?)').run(d.DN_ID, d.DN_Order, clean(d.DN_Name), clean(d.DN_Subtitle) || null);
let hwTexts = 0;
for (const h of old.prepare('select DNH_ID, DN_ID, DNH_Order, DNH_Name_Ar, DNH_Subtitle_Ar from Days_Nigths_Hours').all()) {
  db.prepare('INSERT INTO holyweek_hour VALUES (?,?,?,?,?)').run(h.DNH_ID, h.DN_ID, h.DNH_Order, clean(h.DNH_Name_Ar), clean(h.DNH_Subtitle_Ar) || null);
  const rows = old.prepare(`select hc.HC_ID id, ht.HT_Display t, ht.HT_Subtitle_Ar st, hc.HC_Ar ar, hc.HC_Co co
    from Hours_Content ho join Hymns_Content hc on hc.HC_ID = ho.HT_ID join Hymns_Titles ht on ht.HT_ID = hc.HT_ID
    where ho.DNH_ID = ? order by ho.HC_Order, hc.HC_Order`).all(h.DNH_ID);
  const seen = new Set(); let ord = 0;
  for (const x of rows) {
    if (seen.has(x.id)) continue; seen.add(x.id);
    const ar = clean(x.ar), co = clean(x.co);
    if (!ar && !co) continue;
    db.prepare('INSERT INTO holyweek_text VALUES (?,?,?,?,?,?)').run(h.DNH_ID, ++ord, clean(x.t), clean(x.st) || null, ar || null, co || null);
    hwTexts++;
  }
}
// ── Kiahk Psalmody (الأبصلمودية الكيهكية): day → title → subtitle → texts
let kTexts = 0;
for (const d of old.prepare('select * from hos_days').all())
  db.prepare('INSERT INTO kiahk_day VALUES (?,?,?,?)').run(d.Hos_DayID, d.Hos_DaysOrder, clean(d.Hos_DayName), clean(d.Hos_DayNameCoptic) || null);
for (const t of old.prepare('select h.Hos_Day_TitleID id, h.Hos_DayID day, h.Hos_Day_TitleOrder ord, t.Title_ID tid, t.Title_ArabicText a, t.Title_CopticText c from hos_days_titles h join title t on t.Title_ID = h.Hos_TitleID').all()) {
  db.prepare('INSERT INTO kiahk_title VALUES (?,?,?,?,?)').run(t.id, t.day, t.ord, clean(t.a), clean(t.c) || null);
  const rows = old.prepare(`select st.Subtitle_ArabicText sa, st.Subtitle_CopticText sc, mt.MainText_ArabicText ar, mt.MainText_CopticText co
    from title_subtitle ts join subtitle st on st.Subtitle_ID = ts.SubtitleID
    join title_subtitle_maintext tsm on tsm.TitleSubtitleID = ts.Title_Subtitle_ID
    join maintext mt on mt.MainText_ID = tsm.MainText_ID
    where ts.TitleID = ? order by ts.SubTite_Order, ts.Title_Subtitle_ID, tsm.MainTextOrder, tsm.Title_subtitle_mainText_ID`).all(t.tid);
  let ord = 0;
  for (const x of rows) {
    const ar = clean(x.ar), co = clean(x.co);
    if (!ar && !co) continue;
    db.prepare('INSERT INTO kiahk_text VALUES (?,?,?,?,?,?)').run(t.id, ++ord, clean(x.sa) || null, clean(x.sc) || null, ar || null, co || null);
    kTexts++;
  }
}
console.log('holy week texts', hwTexts, 'kiahk texts', kTexts);
// ── Daily content
const dailyRows = parseDaily(fs.readFileSync(dailyXml, 'utf8'));
const insD = db.prepare(`INSERT OR REPLACE INTO daily VALUES
  (:month,:day,:verse,:verse_ref,:nd_verse,:nd_ref,:meditation,:exercise,:father,:father_by,
   :question,:answer,:prayer,:info_title,:info,:thought)`);
for (const r of dailyRows) {
  const row = {};
  for (const [k, v] of Object.entries(r)) row[k] = v === '' ? null : v;
  insD.run(row);
}
console.log('daily days', dailyRows.length);
db.prepare('INSERT INTO meta VALUES (?,?)').run('daily_source', 'Daily.xml v59');
db.prepare('INSERT INTO meta VALUES (?,?)').run('source', 'kwaty.db (old Android app)');
db.prepare('INSERT INTO meta VALUES (?,?)').run('version', '3');
db.exec('COMMIT'); db.exec('VACUUM');
const c = (s) => db.prepare(s).get().n;
console.log('hours', c('select count(*) n from agpya_hour'), 'texts', c('select count(*) n from agpya_text'), 'items', c('select count(*) n from agpya_item'),
  'days', c('select count(*) n from senksar_day'), 'entries', entries, 'size', fs.statSync(out).size);
console.log(db.prepare("select month, day, ord, title, substr(body,1,60) b from senksar_entry where month=1 and day=1").all());
console.log(db.prepare("select month, count(*) n from senksar_day group by month").all().map(r=>r.month+':'+r.n).join(' '));
console.log(db.prepare("select title, length(title) l from senksar_entry order by l desc limit 3").all());

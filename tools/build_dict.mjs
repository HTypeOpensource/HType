#!/usr/bin/env node
// HType – Wörterbuch-Werkzeug. Baut Wörterbuchdateien im Format TDB1 und prüft sie.
//
//   node tools/build_dict.mjs build --lang de --out dict_de.tdb [Quellen] [Optionen]
//   node tools/build_dict.mjs info   dict_de.tdb
//   node tools/build_dict.mjs lookup dict_de.tdb <Präfix> [--prev <Wort>]
//
// Quellen für "build" (Wörter und Zählungen; mindestens eine der ersten drei):
//   --ranked <Datei>     Wörter in Rangfolge (häufigstes zuerst), durch Leerzeichen/Zeilen getrennt.
//                        Die Häufigkeit wird nach Zipf aus dem Rang berechnet (Platzhalterdaten).
//   --words <Datei>      Zeilen "Wort Anzahl" (auch Tabulator) oder Leipzig "ID Wort Anzahl".
//   --sentences <Datei>  Textzeilen, eine pro Satz (Leipzig: "ID<Tab>Satz"); liefert Wörter und Bigramme.
//   --bigrams <Datei>    Folgewörter: Zeilen "vorher: nachher1 nachher2 ..." (Rangfolge) oder
//                        "vorher<Tab>nachher<Tab>Gewicht". "^" steht für den Satzanfang.
// Optionen:
//   --min-count N        Wörter mit weniger Treffern entfallen (Standard 3; bei --ranked ohne Wirkung)
//   --max-words N        höchstens so viele Einträge (Standard 200000)
//   --row-size N         Folgewörter je Vorgänger (Standard 16), --start-row-size N für den Satzanfang (32)
//   --max-rows N         Vorgänger mit Folgewörtern (Standard 40000)
//   --keep-single a,i    Einbuchstaben-Wörter, die erlaubt sind (Standard: en = a,i; sonst keine)

import { readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

export const MAGIC = 'TDB1';
export const VERSION = 1;
/** Version 2: wie 1, dazu ein Block mit Dreiwort-Kontexten hinter den Zählungen (Lage im Kopf bei Byte 68). */
export const VERSION_TRI = 2;
export const TRI_MAGIC = 'TRI1';
export const TRI_HEADER_SIZE = 28;
export const TRI_RECORD_SIZE = 16;
export const HEADER_SIZE = 72;
const U32_MAX = 4294967295;
const RANK_SCALE = 200000000;
const RANK_OFFSET = 15;
const TOTAL_LIMIT = 4000000000;
/** Anteil der Fälle, die die Platzhalter-Folgewörter abdecken (Rest: andere Wörter). */
const LIST_COVER = 0.5;
const START = '^';

const WORD_RE = /^[\p{L}\p{M}]+(?:['’][\p{L}\p{M}]+)*$/u;
const TOKEN_RE = /[\p{L}\p{M}\p{N}]+(?:['’][\p{L}\p{M}]+)*/gu;

function cmp(a, b) {
  return a < b ? -1 : a > b ? 1 : 0;
}

export function normalizeApostrophe(text) {
  return text.replace(/’/g, "'");
}

export function capitalizeFirst(key) {
  return key.charAt(0).toUpperCase() + key.substring(1);
}

/** 0 = wie Schlüssel, 1 = erster Buchstabe groß, 2 = ganz groß, 3 = andere Schreibweise (extra gespeichert). */
export function caseKind(form, key) {
  if (form === key) {
    return 0;
  }
  if (form === capitalizeFirst(key)) {
    return 1;
  }
  if (key.length >= 2 && form === key.toUpperCase()) {
    return 2;
  }
  return 3;
}

function fail(message) {
  console.error('Fehler: ' + message);
  process.exit(1);
}

function readLines(path) {
  return readFileSync(path, 'utf8').split(/\r?\n/);
}

function parseArgs(argv) {
  const positional = [];
  const options = new Map();
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a.startsWith('--')) {
      const next = argv[i + 1];
      if (next === undefined || next.startsWith('--')) {
        options.set(a.substring(2), 'true');
      } else {
        options.set(a.substring(2), next);
        i++;
      }
    } else {
      positional.push(a);
    }
  }
  return { positional, options };
}

function intOption(options, name, fallback) {
  const raw = options.get(name);
  if (raw === undefined) {
    return fallback;
  }
  const value = Number.parseInt(raw, 10);
  if (!Number.isFinite(value) || value < 0) {
    fail(`--${name} braucht eine Zahl`);
  }
  return value;
}

// ---------------------------------------------------------------------------------------------
// Quellen einlesen

/** Wort -> Anzahl (genaue Schreibweise). */
function addCount(map, form, count) {
  map.set(form, (map.get(form) ?? 0) + count);
}

function readRanked(path, counts, stats) {
  let rank = 0;
  for (const line of readLines(path)) {
    if (line.trim().startsWith('#')) {
      continue;
    }
    for (const token of line.split(/\s+/)) {
      if (token.length === 0) {
        continue;
      }
      const form = normalizeApostrophe(token);
      if (!WORD_RE.test(form)) {
        stats.rejected++;
        continue;
      }
      rank++;
      addCount(counts, form, Math.max(1, Math.round(RANK_SCALE / (rank + RANK_OFFSET))));
    }
  }
}

function readWords(path, counts, stats) {
  for (const line of readLines(path)) {
    if (line.length === 0 || line.startsWith('#')) {
      continue;
    }
    const parts = line.split(/[\t ]+/).filter((p) => p.length > 0);
    let word;
    let count;
    if (parts.length >= 3 && /^\d+$/.test(parts[0]) && /^\d+$/.test(parts[2])) {
      word = parts[1];
      count = Number.parseInt(parts[2], 10);
    } else if (parts.length >= 2 && /^\d+$/.test(parts[1])) {
      word = parts[0];
      count = Number.parseInt(parts[1], 10);
    } else {
      stats.rejected++;
      continue;
    }
    const form = normalizeApostrophe(word);
    if (!WORD_RE.test(form)) {
      stats.rejected++;
      continue;
    }
    addCount(counts, form, count);
  }
}

/**
 * Zerlegt einen Satz in Wörter und ruft visit(Vorgänger, Schreibweise) je Wort auf. Vorgänger ist der
 * kleingeschriebene Schlüssel des Wortes davor, START nach Satzende, null bei Satzzeichen oder Zahlen dazwischen.
 */
function walkSentence(sentence, visit) {
  let prev = START;
  let lastEnd = -1;
  for (const m of sentence.matchAll(TOKEN_RE)) {
    if (lastEnd >= 0) {
      const gap = sentence.substring(lastEnd, m.index);
      if (/[.!?…]/.test(gap)) {
        prev = START;
      } else if (/\S/.test(gap)) {
        prev = null;
      }
    }
    const token = normalizeApostrophe(m[0]);
    if (WORD_RE.test(token)) {
      visit(prev, token);
      prev = token.toLowerCase();
    } else {
      prev = null;
    }
    lastEnd = m.index + m[0].length;
  }
}

function sentenceText(line) {
  const tab = line.indexOf('\t');
  if (tab > 0 && /^\d+$/.test(line.substring(0, tab))) {
    return line.substring(tab + 1);
  }
  return line;
}

function readSentencesForWords(path, counts, stats) {
  for (const line of readLines(path)) {
    if (line.length === 0) {
      continue;
    }
    stats.sentences++;
    walkSentence(sentenceText(line), (_prev, form) => {
      addCount(counts, form, 1);
    });
  }
}

// ---------------------------------------------------------------------------------------------
// Wörterbuch aufbauen

function chooseEntries(counts, options, lang, stats) {
  const keepRaw = options.get('keep-single') ?? (lang === 'en' ? 'a,i' : '');
  const keep = new Set(keepRaw.split(',').map((s) => s.trim().toLowerCase()).filter((s) => s.length > 0));
  const minCount = options.has('ranked') && !options.has('words') && !options.has('sentences') ?
    1 : intOption(options, 'min-count', 3);
  const maxWords = intOption(options, 'max-words', 200000);
  let entries = [];
  for (const [form, count] of counts) {
    if (count < minCount) {
      stats.rare++;
      continue;
    }
    const key = form.toLowerCase();
    if (key.length === 1 && !keep.has(key)) {
      stats.single++;
      continue;
    }
    entries.push({ form, key, count });
  }
  entries.sort((a, b) => b.count - a.count || cmp(a.form, b.form));
  if (entries.length > maxWords) {
    stats.cut = entries.length - maxWords;
    entries = entries.slice(0, maxWords);
  }
  entries.sort((a, b) => cmp(a.key, b.key) || cmp(a.form, b.form));
  return entries;
}

/** Index des ersten Eintrags je Schlüssel und Index je genauer Schreibweise. */
function indexEntries(entries) {
  const groupStart = new Map();
  const byForm = new Map();
  entries.forEach((e, i) => {
    if (!groupStart.has(e.key)) {
      groupStart.set(e.key, i);
    }
    byForm.set(e.form, i);
  });
  return { groupStart, byForm };
}

/** Folgewörter aus Sätzen zählen. Rückgabe: rows (Vorgänger-Schlüssel -> {total, next: Map}). */
function countBigramsFromSentences(path, entries, index, options) {
  const maxRows = intOption(options, 'max-rows', 40000);
  const order = entries.map((e, i) => ({ key: e.key, count: e.count, i }));
  order.sort((a, b) => b.count - a.count);
  const allowedRows = new Set([START]);
  for (const o of order) {
    if (allowedRows.size > maxRows) {
      break;
    }
    allowedRows.add(o.key);
  }
  const rows = new Map();
  for (const line of readLines(path)) {
    if (line.length === 0) {
      continue;
    }
    walkSentence(sentenceText(line), (prev, form) => {
      if (prev === null || !allowedRows.has(prev)) {
        return;
      }
      let row = rows.get(prev);
      if (row === undefined) {
        row = { total: 0, next: new Map() };
        rows.set(prev, row);
      }
      row.total++;
      const target = index.byForm.get(form);
      if (target !== undefined) {
        row.next.set(target, (row.next.get(target) ?? 0) + 1);
      }
    });
  }
  return rows;
}

function resolveNext(token, index, entries, stats) {
  const form = normalizeApostrophe(token);
  const exact = index.byForm.get(form);
  if (exact !== undefined) {
    return exact;
  }
  const start = index.groupStart.get(form.toLowerCase());
  if (start === undefined) {
    stats.bigramUnknown++;
    stats.unknownWords.add(form);
    return undefined;
  }
  let best = start;
  for (let i = start; i < entries.length && entries[i].key === entries[start].key; i++) {
    if (entries[i].count > entries[best].count) {
      best = i;
    }
  }
  stats.bigramFallback++;
  return best;
}

/** Folgewörter aus einer Liste: Gewichte werden je Vorgänger auf die Häufigkeit des Vorgängers verteilt. */
function readBigramList(path, entries, index, total, stats) {
  const raw = new Map();
  const add = (prevToken, nextToken, weight) => {
    const prevKey = prevToken === START ? START : normalizeApostrophe(prevToken).toLowerCase();
    if (prevKey !== START && !index.groupStart.has(prevKey)) {
      stats.bigramUnknown++;
      stats.unknownWords.add(prevKey);
      return;
    }
    const target = resolveNext(nextToken, index, entries, stats);
    if (target === undefined) {
      return;
    }
    let list = raw.get(prevKey);
    if (list === undefined) {
      list = [];
      raw.set(prevKey, list);
    }
    list.push({ target, weight });
  };
  for (const line of readLines(path)) {
    const text = line.trim();
    if (text.length === 0 || text.startsWith('#')) {
      continue;
    }
    const colon = text.indexOf(':');
    if (colon > 0 && !text.includes('\t')) {
      const prev = text.substring(0, colon).trim();
      const nexts = text.substring(colon + 1).trim().split(/\s+/).filter((s) => s.length > 0);
      nexts.forEach((n, pos) => add(prev, n, 1 / (pos + 1)));
    } else {
      const parts = text.split('\t');
      if (parts.length === 3) {
        add(parts[0], parts[1], Number.parseFloat(parts[2]));
      } else {
        stats.rejected++;
      }
    }
  }
  const rows = new Map();
  for (const [prevKey, list] of raw) {
    const rowTotal = prevKey === START ? Math.max(1, Math.round(total * 0.05)) : groupCount(entries, index, prevKey);
    const sum = list.reduce((s, x) => s + x.weight, 0);
    const next = new Map();
    for (const item of list) {
      const count = Math.max(1, Math.round(rowTotal * LIST_COVER * item.weight / sum));
      next.set(item.target, (next.get(item.target) ?? 0) + count);
    }
    rows.set(prevKey, { total: rowTotal, next });
  }
  return rows;
}

/** Summe der Häufigkeiten aller Schreibweisen eines Schlüssels. */
function groupCount(entries, index, key) {
  const start = index.groupStart.get(key);
  let sum = 0;
  for (let i = start; i < entries.length && entries[i].key === key; i++) {
    sum += entries[i].count;
  }
  return sum;
}

function u32(value) {
  return Math.min(U32_MAX, Math.max(0, Math.round(value)));
}

/**
 * tri (optional): Liste von Kontexten { a, b, total, next: Map(Zieleintrag -> Zählung) }, a und b sind Eintragsnummern
 * (a = Anzahl der Einträge steht für den Satzanfang), aufsteigend nach (a, b) sortiert.
 */
export function encodeTdb(lang, entries, index, rows, options, tri = undefined) {
  const n = entries.length;
  const rowSize = intOption(options, 'row-size', 16);
  const startRowSize = intOption(options, 'start-row-size', 32);
  let total = entries.reduce((s, e) => s + e.count, 0);
  let divisor = 1;
  if (total > TOTAL_LIMIT) {
    divisor = Math.ceil(total / TOTAL_LIMIT);
    console.log(`Hinweis: Zählungen werden durch ${divisor} geteilt (Summe zu groß).`);
  }
  const freq = entries.map((e) => Math.max(1, Math.round(e.count / divisor)));
  total = freq.reduce((s, f) => s + f, 0);

  const rowStart = new Array(n + 2).fill(0);
  const rowTotal = new Array(n + 1).fill(0);
  const nextList = [];
  const countList = [];
  const rowOwner = new Array(n + 1).fill(undefined);
  for (const [key, row] of rows) {
    const owner = key === START ? n : index.groupStart.get(key);
    if (owner !== undefined) {
      rowOwner[owner] = row;
    }
  }
  let m = 0;
  for (let r = 0; r <= n; r++) {
    rowStart[r] = m;
    const row = rowOwner[r];
    if (row === undefined) {
      continue;
    }
    rowTotal[r] = Math.max(1, Math.round(row.total / divisor));
    const limit = r === n ? startRowSize : rowSize;
    const sorted = [...row.next.entries()].sort((a, b) => b[1] - a[1] || a[0] - b[0]).slice(0, limit);
    for (const [target, count] of sorted) {
      nextList.push(target);
      countList.push(Math.max(1, Math.round(count / divisor)));
      m++;
    }
  }
  rowStart[n + 1] = m;

  const wordsBlob = Buffer.from(entries.map((e) => e.key + '\n').join(''), 'utf8');
  const kinds = Buffer.alloc(n);
  const mixedLines = [];
  entries.forEach((e, i) => {
    const kind = caseKind(e.form, e.key);
    kinds[i] = kind;
    if (kind === 3) {
      mixedLines.push(`${i}\t${e.form}\n`);
    }
  });
  const mixedBlob = Buffer.from(mixedLines.join(''), 'utf8');

  const align = (x) => (x + 3) & ~3;
  const offWords = HEADER_SIZE;
  const offCase = align(offWords + wordsBlob.length);
  const offMixed = align(offCase + n);
  const offFreq = align(offMixed + mixedBlob.length);
  const offRowStart = offFreq + 4 * n;
  const offRowTotal = offRowStart + 4 * (n + 2);
  const offNext = offRowTotal + 4 * (n + 1);
  const offCount = offNext + 4 * m;
  const baseLength = offCount + 4 * m;
  let triPairs = 0;
  if (tri !== undefined) {
    for (const c of tri) {
      triPairs += c.next.size;
    }
  }
  const offTri = tri !== undefined && tri.length > 0 ? align(baseLength) : 0;
  const offTriRec = offTri + TRI_HEADER_SIZE;
  const offTriNext = offTriRec + TRI_RECORD_SIZE * (tri?.length ?? 0);
  const offTriCount = offTriNext + 4 * triPairs;
  const fileLength = offTri > 0 ? offTriCount + 4 * triPairs : baseLength;

  const out = Buffer.alloc(fileLength);
  out.write(MAGIC, 0, 'ascii');
  out.writeUInt16LE(offTri > 0 ? VERSION_TRI : VERSION, 4);
  out.writeUInt16LE(0, 6);
  out.writeUInt32LE(n, 8);
  out.writeUInt32LE(u32(total), 12);
  out.writeUInt32LE(m, 16);
  out.writeUInt32LE(offWords, 20);
  out.writeUInt32LE(wordsBlob.length, 24);
  out.writeUInt32LE(offCase, 28);
  out.writeUInt32LE(offMixed, 32);
  out.writeUInt32LE(mixedBlob.length, 36);
  out.writeUInt32LE(offFreq, 40);
  out.writeUInt32LE(offRowStart, 44);
  out.writeUInt32LE(offRowTotal, 48);
  out.writeUInt32LE(offNext, 52);
  out.writeUInt32LE(offCount, 56);
  out.writeUInt32LE(fileLength, 60);
  out.write(lang.substring(0, 4), 64, 'ascii');
  out.writeUInt32LE(offTri, 68);
  wordsBlob.copy(out, offWords);
  kinds.copy(out, offCase);
  mixedBlob.copy(out, offMixed);
  freq.forEach((f, i) => out.writeUInt32LE(u32(f), offFreq + 4 * i));
  rowStart.forEach((v, i) => out.writeUInt32LE(v, offRowStart + 4 * i));
  rowTotal.forEach((v, i) => out.writeUInt32LE(u32(v), offRowTotal + 4 * i));
  nextList.forEach((v, i) => out.writeUInt32LE(v, offNext + 4 * i));
  countList.forEach((v, i) => out.writeUInt32LE(u32(v), offCount + 4 * i));
  if (offTri > 0) {
    out.write(TRI_MAGIC, offTri, 'ascii');
    out.writeUInt32LE(tri.length, offTri + 4);
    out.writeUInt32LE(triPairs, offTri + 8);
    out.writeUInt32LE(offTriRec, offTri + 12);
    out.writeUInt32LE(offTriNext, offTri + 16);
    out.writeUInt32LE(offTriCount, offTri + 20);
    let pos = 0;
    tri.forEach((c, i) => {
      const at = offTriRec + TRI_RECORD_SIZE * i;
      out.writeUInt32LE(c.a, at);
      out.writeUInt32LE(c.b, at + 4);
      out.writeUInt32LE(pos, at + 8);
      out.writeUInt32LE(u32(c.total), at + 12);
      const sorted = [...c.next.entries()].sort((x, y) => y[1] - x[1] || x[0] - y[0]);
      for (const [target, count] of sorted) {
        out.writeUInt32LE(target, offTriNext + 4 * pos);
        out.writeUInt32LE(u32(count), offTriCount + 4 * pos);
        pos++;
      }
    });
  }
  return out;
}

// ---------------------------------------------------------------------------------------------
// Lesen (zur Prüfung und für "info"/"lookup"; unabhängig von der ArkTS-Umsetzung)

export function parseTdb(buf) {
  if (buf.length < HEADER_SIZE || buf.toString('ascii', 0, 4) !== MAGIC) {
    throw new Error('keine TDB1-Datei');
  }
  const version = buf.readUInt16LE(4);
  if (version !== VERSION && version !== VERSION_TRI) {
    throw new Error(`Version ${version} wird nicht unterstützt`);
  }
  const h = {
    n: buf.readUInt32LE(8), total: buf.readUInt32LE(12), m: buf.readUInt32LE(16),
    offWords: buf.readUInt32LE(20), lenWords: buf.readUInt32LE(24), offCase: buf.readUInt32LE(28),
    offMixed: buf.readUInt32LE(32), lenMixed: buf.readUInt32LE(36), offFreq: buf.readUInt32LE(40),
    offRowStart: buf.readUInt32LE(44), offRowTotal: buf.readUInt32LE(48), offNext: buf.readUInt32LE(52),
    offCount: buf.readUInt32LE(56), fileLength: buf.readUInt32LE(60), lang: buf.toString('ascii', 64, 68).replace(/\0/g, '')
  };
  if (h.fileLength !== buf.length) {
    throw new Error('Dateilänge stimmt nicht');
  }
  const keys = buf.toString('utf8', h.offWords, h.offWords + h.lenWords).split('\n');
  keys.pop();
  if (keys.length !== h.n) {
    throw new Error('Wortzahl stimmt nicht');
  }
  const mixed = new Map();
  for (const line of buf.toString('utf8', h.offMixed, h.offMixed + h.lenMixed).split('\n')) {
    if (line.length > 0) {
      const tab = line.indexOf('\t');
      mixed.set(Number.parseInt(line.substring(0, tab), 10), line.substring(tab + 1));
    }
  }
  const forms = keys.map((key, i) => {
    const kind = buf[h.offCase + i];
    if (kind === 0) {
      return key;
    }
    if (kind === 1) {
      return capitalizeFirst(key);
    }
    if (kind === 2) {
      return key.toUpperCase();
    }
    return mixed.get(i) ?? key;
  });
  const freq = [];
  for (let i = 0; i < h.n; i++) {
    freq.push(buf.readUInt32LE(h.offFreq + 4 * i));
  }
  const rowStart = [];
  for (let i = 0; i < h.n + 2; i++) {
    rowStart.push(buf.readUInt32LE(h.offRowStart + 4 * i));
  }
  const rowTotal = [];
  for (let i = 0; i < h.n + 1; i++) {
    rowTotal.push(buf.readUInt32LE(h.offRowTotal + 4 * i));
  }
  const next = [];
  const count = [];
  for (let i = 0; i < h.m; i++) {
    next.push(buf.readUInt32LE(h.offNext + 4 * i));
    count.push(buf.readUInt32LE(h.offCount + 4 * i));
  }
  const offTri = version === VERSION_TRI ? buf.readUInt32LE(68) : 0;
  let tri = [];
  if (offTri > 0) {
    if (buf.toString('ascii', offTri, offTri + 4) !== TRI_MAGIC) {
      throw new Error('Dreiwort-Block fehlt');
    }
    const c = buf.readUInt32LE(offTri + 4);
    const pairs = buf.readUInt32LE(offTri + 8);
    const offRec = buf.readUInt32LE(offTri + 12);
    const offNext = buf.readUInt32LE(offTri + 16);
    const offCount = buf.readUInt32LE(offTri + 20);
    for (let i = 0; i < c; i++) {
      const at = offRec + TRI_RECORD_SIZE * i;
      const start = buf.readUInt32LE(at + 8);
      const end = i + 1 < c ? buf.readUInt32LE(at + TRI_RECORD_SIZE + 8) : pairs;
      const nx = [];
      for (let p = start; p < end; p++) {
        nx.push([buf.readUInt32LE(offNext + 4 * p), buf.readUInt32LE(offCount + 4 * p)]);
      }
      tri.push({ a: buf.readUInt32LE(at), b: buf.readUInt32LE(at + 4), total: buf.readUInt32LE(at + 12), next: nx });
    }
  }
  return { ...h, keys, forms, freq, rowStart, rowTotal, next, count, tri, version };
}

/** Strukturprüfung: Sortierung, Bereiche, Verweise. Gibt eine Liste von Problemen zurück. */
export function checkTdb(d) {
  const problems = [];
  for (let i = 1; i < d.keys.length; i++) {
    if (d.keys[i - 1] > d.keys[i]) {
      problems.push(`Reihenfolge: ${i}`);
      break;
    }
  }
  if (d.rowStart[d.n + 1] !== d.m) {
    problems.push('Zeilenende stimmt nicht mit der Zahl der Folgewörter überein');
  }
  for (let r = 0; r <= d.n; r++) {
    if (d.rowStart[r] > d.rowStart[r + 1]) {
      problems.push(`Zeile ${r} läuft rückwärts`);
      break;
    }
  }
  for (let i = 0; i < d.m; i++) {
    if (d.next[i] >= d.n) {
      problems.push(`Folgewort ${i} zeigt ins Leere`);
      break;
    }
  }
  for (let i = 0; i < d.tri.length; i++) {
    const c = d.tri[i];
    if (c.a > d.n || c.b >= d.n || (i > 0 && (d.tri[i - 1].a > c.a || (d.tri[i - 1].a === c.a && d.tri[i - 1].b >= c.b)))) {
      problems.push(`Dreiwort-Kontext ${i} ist falsch einsortiert oder zeigt ins Leere`);
      break;
    }
    if (c.next.some(([t]) => t >= d.n)) {
      problems.push(`Dreiwort-Kontext ${i} hat ein Folgewort ins Leere`);
      break;
    }
  }
  for (let i = 0; i < d.n; i++) {
    if (d.forms[i].toLowerCase() !== d.keys[i]) {
      problems.push(`Schreibweise ${i} passt nicht zum Schlüssel`);
      break;
    }
  }
  return problems;
}

function lowerBound(keys, prefix) {
  let lo = 0;
  let hi = keys.length;
  while (lo < hi) {
    const mid = (lo + hi) >>> 1;
    if (keys[mid] < prefix) {
      lo = mid + 1;
    } else {
      hi = mid;
    }
  }
  return lo;
}

function describe(d, limit) {
  console.log(`Sprache: ${d.lang}, Einträge: ${d.n}, Bigramme: ${d.m}, Summe der Häufigkeiten: ${d.total}`);
  const top = d.forms.map((f, i) => ({ f, c: d.freq[i] })).sort((a, b) => b.c - a.c).slice(0, limit);
  console.log('Häufigste Einträge: ' + top.map((t) => `${t.f} (${t.c})`).join(', '));
  const start = d.n;
  const row = [];
  for (let p = d.rowStart[start]; p < d.rowStart[start + 1] && row.length < 10; p++) {
    row.push(`${d.forms[d.next[p]]} (${d.count[p]})`);
  }
  console.log('Satzanfang: ' + row.join(', '));
}

function lookup(d, prefix, prev) {
  const key = normalizeApostrophe(prefix).toLowerCase();
  const lo = lowerBound(d.keys, key);
  const hi = lowerBound(d.keys, key + '￿');
  const row = new Map();
  let rowTotal = 1;
  if (prev !== undefined) {
    const owner = prev === START ? d.n : lowerBound(d.keys, prev.toLowerCase());
    if (prev === START || d.keys[owner] === prev.toLowerCase()) {
      rowTotal = d.rowTotal[owner];
      for (let p = d.rowStart[owner]; p < d.rowStart[owner + 1]; p++) {
        row.set(d.next[p], d.count[p]);
      }
    }
  }
  const scored = [];
  for (let i = lo; i < hi; i++) {
    const pUni = d.freq[i] / d.total;
    const pBi = (row.get(i) ?? 0) / rowTotal;
    scored.push({ form: d.forms[i], score: row.size > 0 ? 0.65 * pBi + 0.35 * pUni : pUni });
  }
  scored.sort((a, b) => b.score - a.score);
  console.log(scored.slice(0, 10).map((s) => `${s.form} (${s.score.toExponential(2)})`).join(', ') || '(nichts)');
}

// ---------------------------------------------------------------------------------------------

function build(options) {
  const lang = options.get('lang') ?? fail('--lang fehlt');
  const out = options.get('out') ?? fail('--out fehlt');
  if (!options.has('ranked') && !options.has('words') && !options.has('sentences')) {
    fail('Mindestens eine Quelle nötig: --ranked, --words oder --sentences');
  }
  const stats = { rejected: 0, rare: 0, single: 0, cut: 0, sentences: 0, bigramUnknown: 0, bigramFallback: 0,
    unknownWords: new Set() };
  const counts = new Map();
  if (options.has('ranked')) {
    readRanked(options.get('ranked'), counts, stats);
  }
  if (options.has('words')) {
    readWords(options.get('words'), counts, stats);
  }
  if (!options.has('ranked') && !options.has('words')) {
    readSentencesForWords(options.get('sentences'), counts, stats);
  }
  const entries = chooseEntries(counts, options, lang, stats);
  if (entries.length === 0) {
    fail('Keine Einträge übrig');
  }
  const index = indexEntries(entries);
  const total = entries.reduce((s, e) => s + e.count, 0);
  let rows = new Map();
  if (options.has('bigrams')) {
    rows = readBigramList(options.get('bigrams'), entries, index, total, stats);
  } else if (options.has('sentences')) {
    rows = countBigramsFromSentences(options.get('sentences'), entries, index, options);
  }
  const bytes = encodeTdb(lang, entries, index, rows, options);
  writeFileSync(out, bytes);
  const check = parseTdb(bytes);
  const problems = checkTdb(check);
  console.log(`Geschrieben: ${out} (${bytes.length} Bytes)`);
  console.log(`Verworfen: ${stats.rejected} ungültig, ${stats.rare} selten, ${stats.single} einzelne Buchstaben, ` +
    `${stats.cut} über dem Limit; Sätze: ${stats.sentences}; ` +
    `Folgewörter ohne Eintrag: ${stats.bigramUnknown}, auf andere Schreibweise gelegt: ${stats.bigramFallback}`);
  if (stats.unknownWords.size > 0) {
    console.log('Nicht im Wörterbuch (Folgewörter übersprungen): ' + [...stats.unknownWords].slice(0, 20).join(', '));
  }
  describe(check, 8);
  if (problems.length > 0) {
    fail('Prüfung fehlgeschlagen: ' + problems.join('; '));
  }
  console.log('Prüfung bestanden.');
}

function main() {
  const { positional, options } = parseArgs(process.argv.slice(2));
  const command = positional[0];
  if (command === 'build') {
    build(options);
  } else if (command === 'info' || command === 'lookup') {
    const file = positional[1] ?? fail('Dateiname fehlt');
    const d = parseTdb(readFileSync(file));
    const problems = checkTdb(d);
    if (command === 'info') {
      describe(d, 20);
      console.log(problems.length === 0 ? 'Prüfung bestanden.' : 'Probleme: ' + problems.join('; '));
    } else {
      lookup(d, positional[2] ?? fail('Präfix fehlt'), options.get('prev'));
    }
  } else {
    console.log('Aufruf: build | info | lookup (siehe Kopf dieser Datei)');
    process.exit(command === undefined ? 0 : 1);
  }
}

if (process.argv[1] !== undefined && fileURLToPath(import.meta.url) === process.argv[1]) {
  main();
}

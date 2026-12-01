#!/usr/bin/env node
// Lädt ein Satzkorpus der Leipzig Corpora Collection, holt die Satzdatei aus dem Archiv und baut daraus auf Wunsch
// gleich das Wörterbuch der Tastatur (ruft build_dict.mjs auf). Braucht nur Node.js ab Version 18, keine Zusatzpakete.
//
// Aufruf im Projektordner (Windows: in der Eingabeaufforderung oder PowerShell, der Pfad mit Schrägstrich geht auch dort):
//   node tools/fetch_corpus.mjs --lang de --build
//   node tools/fetch_corpus.mjs --lang en --build
//
// Optionen:
//   --lang <de|en>        Sprache (Pflicht)
//   --build               nach dem Laden das Wörterbuch bauen und in entry/src/main/resources/rawfile/ ablegen
//   --out <Ordner>        Arbeitsordner für Archive und Satzdatei (Standard: tools/corpus)
//   --news-size <Größe>   Größe des Nachrichtenkorpus: 100K, 300K oder 1M (Standard 1M)
//   --extra-size <Größe>  Größe des zweiten Korpus (Web oder Wikipedia, Alltagssprache): 100K, 300K, 1M oder none (Standard 300K)
//   --file <Archiv>       ein schon geladenes Archiv (.tar.gz) benutzen statt zu laden; mehrfach angebbar
//   --url <Adresse>       ein Archiv von dieser Adresse laden (statt der eingebauten Namen); mehrfach angebbar
//   --dict-out <Datei>    Ziel des Wörterbuchs (Standard: entry/src/main/resources/rawfile/dict_<lang>.tdb)
//   --min-count <N>       seltene Wörter weglassen (Standard 5)
//   --max-words <N>       höchstens so viele Einträge (Standard 150000 für de, 100000 für en)
//
// Die Namen der Korpora ändern sich von Jahr zu Jahr. Das Werkzeug probiert die jüngsten Jahre der Reihe nach und nimmt
// den ersten, den der Server liefert; es sagt, welchen. Klappt das nicht, lädt man ein Archiv von
// https://wortschatz.uni-leipzig.de/de/download von Hand und übergibt es mit --file.
//
// Lizenz der Korpora: CC BY (https://wortschatz.uni-leipzig.de/en/usage). Die Quelle gehört in den Info-Bereich der App.

import { createReadStream, createWriteStream, existsSync, mkdirSync, rmSync, statSync } from 'node:fs';
import { createGunzip } from 'node:zlib';
import { Readable } from 'node:stream';
import { pipeline } from 'node:stream/promises';
import { once } from 'node:events';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { spawnSync } from 'node:child_process';

const BASE_URL = 'https://downloads.wortschatz-leipzig.de/corpora/';
const HERE = dirname(fileURLToPath(import.meta.url));
const PROJECT = resolve(HERE, '..');
const DOWNLOAD_TIMEOUT_MS = 30 * 60 * 1000;

/** Namen ohne Größe; die Größe (_1M, _300K …) wird angehängt. Reihenfolge: jüngste zuerst. */
const CANDIDATES = {
  de: {
    news: ['deu_news_2024', 'deu_news_2023', 'deu_news_2022', 'deu_news_2021', 'deu_news_2020', 'deu_news_2019', 'deu_news_2018',
      'deu_news_2015'],
    extra: ['deu_web_2021', 'deu_web_2019', 'deu_web_2018', 'deu_wikipedia_2021', 'deu_wikipedia_2018', 'deu_wikipedia_2016',
      'deu_mixed-typical_2011', 'deu_web_2015']
  },
  en: {
    news: ['eng_news_2024', 'eng_news_2023', 'eng_news_2022', 'eng_news_2021', 'eng_news_2020', 'eng_news_2019', 'eng_news_2018',
      'eng_news_2016'],
    extra: ['eng_web_2018', 'eng_web_2016', 'eng_wikipedia_2016', 'eng_wikipedia_2010', 'eng_web-public_2018']
  }
};

function fail(message) {
  console.error('Fehler: ' + message);
  process.exit(1);
}

/** Wie in build_dict.mjs, aber mit Mehrfachangaben: --file a --file b. */
export function parseArgs(argv) {
  const options = new Map();
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (!a.startsWith('--')) {
      fail(`Unbekanntes Argument „${a}“`);
    }
    const name = a.substring(2);
    const next = argv[i + 1];
    let value = 'true';
    if (next !== undefined && !next.startsWith('--')) {
      value = next;
      i++;
    }
    if (!options.has(name)) {
      options.set(name, []);
    }
    options.get(name).push(value);
  }
  return options;
}

function cString(block, start, length) {
  let end = start;
  while (end < start + length && block[end] !== 0) {
    end++;
  }
  return block.toString('utf8', start, end);
}

/** Liest den Eintrag „path=…“ aus einem Pax-Kopf (Zeilen der Form „<Länge> <Name>=<Wert>\n“); null, wenn keiner da ist. */
function paxPath(meta) {
  let pos = 0;
  while (pos < meta.length) {
    const space = meta.indexOf(0x20, pos);
    if (space < 0) {
      break;
    }
    const length = Number.parseInt(meta.toString('latin1', pos, space), 10);
    if (!Number.isFinite(length) || length <= 0 || pos + length > meta.length) {
      break;
    }
    const record = meta.toString('utf8', space + 1, pos + length - 1);
    if (record.startsWith('path=')) {
      return record.substring(5);
    }
    pos += length;
  }
  return null;
}

/**
 * Liest ein .tar.gz als Strom und schreibt die Dateien, deren Name auf „sentences.txt“ endet, nacheinander in out
 * (an eine vorhandene Datei wird angehängt, wenn append gesetzt ist). Das Archiv wird nie ganz in den Speicher geladen.
 * Gibt die Zahl der geschriebenen Bytes zurück. Versteht Standard-, GNU- und Pax-Tar (lange Namen).
 */
export async function extractSentences(archive, out, append) {
  const target = createWriteStream(out, { flags: append ? 'a' : 'w' });
  const stream = createReadStream(archive).pipe(createGunzip());
  let header = Buffer.alloc(0);
  let state = 'header';
  let remaining = 0;
  let padding = 0;
  let writing = false;
  let longName = null;
  let longParts = [];
  let metaIsPax = false;
  let written = 0;
  let found = 0;
  try {
    for await (const chunk of stream) {
      let buf = chunk;
      while (buf.length > 0) {
        if (state === 'header') {
          const take = Math.min(512 - header.length, buf.length);
          header = Buffer.concat([header, buf.subarray(0, take)]);
          buf = buf.subarray(take);
          if (header.length < 512) {
            continue;
          }
          const block = header;
          header = Buffer.alloc(0);
          if (block.every((b) => b === 0)) {
            continue;
          }
          const ustar = block.toString('latin1', 257, 262) === 'ustar';
          const prefix = ustar ? cString(block, 345, 155) : '';
          const name = cString(block, 0, 100);
          const size = Number.parseInt(cString(block, 124, 12).trim() || '0', 8);
          const type = String.fromCharCode(block[156] === 0 ? 48 : block[156]);
          const full = longName ?? (prefix.length > 0 ? prefix + '/' + name : name);
          if (!Number.isFinite(size) || size < 0) {
            throw new Error('Archiv beschädigt (Größe eines Eintrags unlesbar)');
          }
          remaining = size;
          padding = (512 - (size % 512)) % 512;
          if (type === 'L' || type === 'x') {
            longParts = [];
            metaIsPax = type === 'x';
            state = remaining > 0 ? 'longname' : 'header';
          } else {
            longName = null;
            writing = type === '0' && full.endsWith('sentences.txt');
            if (writing) {
              found++;
            }
            state = remaining > 0 ? 'data' : 'padding';
          }
        } else if (state === 'longname') {
          const take = Math.min(remaining, buf.length);
          longParts.push(buf.subarray(0, take));
          buf = buf.subarray(take);
          remaining -= take;
          if (remaining === 0) {
            const meta = Buffer.concat(longParts);
            const name = metaIsPax ? paxPath(meta) : cString(meta, 0, meta.length);
            if (name !== null) {
              longName = name;
            }
            state = padding > 0 ? 'padding' : 'header';
          }
        } else if (state === 'data') {
          const take = Math.min(remaining, buf.length);
          if (writing) {
            if (!target.write(buf.subarray(0, take))) {
              await once(target, 'drain');
            }
            written += take;
          }
          buf = buf.subarray(take);
          remaining -= take;
          if (remaining === 0) {
            state = padding > 0 ? 'padding' : 'header';
          }
        } else {
          const take = Math.min(padding, buf.length);
          buf = buf.subarray(take);
          padding -= take;
          if (padding === 0) {
            state = 'header';
          }
        }
      }
    }
  } finally {
    target.end();
    await once(target, 'close');
  }
  if (found === 0) {
    throw new Error('Im Archiv steht keine Satzdatei (Name auf „sentences.txt“)');
  }
  return written;
}

async function download(url, destination) {
  let response;
  try {
    response = await fetch(url, { redirect: 'follow', signal: AbortSignal.timeout(DOWNLOAD_TIMEOUT_MS) });
  } catch (e) {
    return `keine Verbindung (${e.cause?.code ?? e.message})`;
  }
  if (!response.ok || response.body === null) {
    return `Antwort ${response.status}`;
  }
  try {
    await pipeline(Readable.fromWeb(response.body), createWriteStream(destination));
  } catch (e) {
    rmSync(destination, { force: true });
    return `Laden abgebrochen (${e.message})`;
  }
  return null;
}

/** Probiert die Namen der Reihe nach und gibt den Pfad des geladenen Archivs zurück, sonst null. */
async function fetchFirst(names, size, folder) {
  for (const name of names) {
    const base = `${name}_${size}`;
    const target = join(folder, base + '.tar.gz');
    if (existsSync(target) && statSync(target).size > 1024) {
      console.log(`Schon vorhanden: ${target}`);
      return target;
    }
    process.stdout.write(`Lade ${base} … `);
    const problem = await download(BASE_URL + base + '.tar.gz', target);
    if (problem === null) {
      console.log(`fertig (${(statSync(target).size / 1048576).toFixed(1)} MB)`);
      return target;
    }
    console.log(problem);
    rmSync(target, { force: true });
    if (problem.startsWith('keine Verbindung')) {
      return null;
    }
  }
  return null;
}

async function main() {
  const options = parseArgs(process.argv.slice(2));
  const one = (name, fallback) => options.get(name)?.[0] ?? fallback;
  const lang = one('lang', undefined) ?? fail('--lang fehlt (de oder en)');
  if (lang !== 'de' && lang !== 'en') {
    fail('--lang muss de oder en sein');
  }
  const folder = resolve(one('out', join(HERE, 'corpus')));
  mkdirSync(folder, { recursive: true });
  const archives = [...(options.get('file') ?? []).map((f) => resolve(f))];
  for (const file of archives) {
    if (!existsSync(file)) {
      fail(`Archiv nicht gefunden: ${file}`);
    }
  }
  let urlIndex = 0;
  for (const url of options.get('url') ?? []) {
    urlIndex++;
    const target = join(folder, `${lang}_url${urlIndex}.tar.gz`);
    process.stdout.write(`Lade ${url} … `);
    const problem = await download(url, target);
    if (problem !== null) {
      fail(problem);
    }
    console.log('fertig');
    archives.push(target);
  }
  if (archives.length === 0) {
    const news = await fetchFirst(CANDIDATES[lang].news, one('news-size', '1M'), folder);
    if (news === null) {
      fail('Kein Nachrichtenkorpus erreichbar. Lade von https://wortschatz.uni-leipzig.de/de/download ein Archiv von Hand ' +
        'und rufe das Werkzeug mit --file <Archiv.tar.gz> auf.');
    }
    archives.push(news);
    const extraSize = one('extra-size', '300K');
    if (extraSize !== 'none') {
      const extra = await fetchFirst(CANDIDATES[lang].extra, extraSize, folder);
      if (extra === null) {
        console.log('Hinweis: Kein zweites Korpus erreichbar; es bleibt beim Nachrichtenkorpus (die Alltagssprache fehlt dann).');
      } else {
        archives.push(extra);
      }
    }
  }
  const sentences = join(folder, `${lang}_sentences.txt`);
  let total = 0;
  for (let i = 0; i < archives.length; i++) {
    process.stdout.write(`Entpacke ${archives[i]} … `);
    const bytes = await extractSentences(archives[i], sentences, i > 0);
    total += bytes;
    console.log(`${(bytes / 1048576).toFixed(1)} MB Sätze`);
  }
  console.log(`Satzdatei: ${sentences} (${(total / 1048576).toFixed(1)} MB)`);

  const dictOut = resolve(one('dict-out', join(PROJECT, 'entry', 'src', 'main', 'resources', 'rawfile', `dict_${lang}.tdb`)));
  const minCount = one('min-count', '5');
  const maxWords = one('max-words', lang === 'de' ? '150000' : '100000');
  const buildArgs = ['--max-old-space-size=4096', join(HERE, 'build_dict.mjs'), 'build', '--lang', lang, '--sentences', sentences,
    '--out', dictOut, '--min-count', minCount, '--max-words', maxWords];
  if (!options.has('build')) {
    console.log('\nZum Bauen des Wörterbuchs:\n  node ' + buildArgs.map((a) => (a.includes(' ') ? `"${a}"` : a)).join(' '));
    return;
  }
  console.log('\nBaue das Wörterbuch (das dauert einige Minuten und braucht bis zu 4 GB Arbeitsspeicher) …');
  const result = spawnSync(process.execPath, buildArgs, { stdio: 'inherit' });
  if (result.status !== 0) {
    fail('Das Bauen des Wörterbuchs ist fehlgeschlagen (siehe oben).');
  }
  console.log(`\nFertig: ${dictOut}\nDie App neu bauen und installieren, dann gilt das neue Wörterbuch.`);
}

if (process.argv[1] !== undefined && fileURLToPath(import.meta.url) === resolve(process.argv[1])) {
  main().catch((e) => fail(e.message));
}

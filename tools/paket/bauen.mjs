#!/usr/bin/env node
// HType – Wörterbuch-Paket. Baut dict_<sprache>.tdb aus zwei Arten von Quellen:
//
//  1. Eine Häufigkeitsliste "Wort Anzahl" (kleingeschrieben, ohne Satzbezug), hier die OpenSubtitles-Listen
//     von Hermit Dave (FrequencyWords). Sie liefert die Alltagssprache: wie oft Wörter in gesprochenem
//     Deutsch, Englisch und Arabisch vorkommen.
//  2. Satzsammlungen mit richtiger Groß- und Kleinschreibung (Common-Voice-Sätze, Universal-Dependencies-
//     Baumbanken). Sie liefern die Schreibweise (Haus/haus, Essen/essen), die Folgewörter und, wo die
//     Untertitel fehlen (Apostrophwörter wie "don't", "geht's"), die Häufigkeit selbst.
//
// Aufruf (Beispiel Deutsch):
//   node tools/paket/bauen.mjs --lang de --out dict_de.tdb \
//     --list freq/de_full.txt --list-weight 0.6 \
//     --text alltag:0.30:cv/de/sentence-collector.txt,cv/de/jf99.txt \
//     --text wiki:0.25:cv/de/wiki.de.txt --conllu hdt:0.20:hdt/de_hdt-ud-train-a-1.conllu
//
// Quelle: "name:gewicht:datei,datei,…". Das Gewicht ist der Anteil der Quelle an der geschriebenen Sprache
// (die Gewichte werden auf 1 normiert), unabhängig davon, wie groß die Dateien sind.
// Optionen:
//   --max-words N   höchstens so viele Einträge (Standard 200000)
//   --max-rows N    Vorgänger mit Folgewörtern (Standard 30000)
//   --row-size N    Folgewörter je Vorgänger (Standard 20), --start-row-size N für den Satzanfang (40)
//   --tri-contexts N  Zahl der Zwei-Wort-Kontexte mit Dreiwort-Folgewörtern (Standard 250000; 0 = keine)
//   --tri-row-size N  Folgewörter je Kontext (Standard 8), --tri-vocab N: nur Wörter unter den N häufigsten als Kontext
//   --holdout N     jeder N-te Satz jeder Quelle wird nicht gelernt, sondern nach --holdout-out geschrieben
//   --holdout-out D Datei für die zurückgehaltenen Sätze
//   --min-sub N     Wörter, die nur in der Liste vorkommen, brauchen mindestens N Treffer plus einen Beleg in den
//                   Sätzen (Standard 40); --min-sub-alone N: ohne jeden Beleg in den Sätzen (Standard 12 · N)
//   --foreign F     Häufigkeitsliste einer anderen Sprache; Wörter, die dort mehr als 30-mal so häufig sind und in den
//                   Sätzen kaum vorkommen, fallen weg (englische Wörter in deutschen Untertiteln)
//   --report        Kennzahlen der Auswahl ausgeben
//   --typo-log D    Datei mit allen Wörtern, die ein häufigeres Nachbarwort haben (Tippfehler-Kandidaten), zum Prüfen
//   --typo-scan-written N  Tippfehler-Suche für Wörter mit höchstens N Belegen in geschriebenen Quellen (Standard 8; groß für das Log)
//   --typo-log-only  bricht nach dem Schreiben des Logs ab (schnelle Analyse)
//   --probe a,b,c   gibt für diese Schlüssel Anteile und Belege der Kandidaten aus
//   --typo-ratio N  Tippfehler-Filter: Nachbarwort mindestens N-mal häufiger und höchstens --typo-written (Standard 1)
//                   Belege in den Sätzen (Standard 1500; doppelte Schwelle bei bis zu drei Belegen). Arabisch: nur
//                   andere Schreibung desselben Lautes (Alif/Hamza, Ya/Alif maqsura, Waw), Verhältnis 150, höchstens 2 Belege
//   Zusätzlich fallen bekannte Rechtschreibfehler (EN_MISSPELLINGS, DE_MISSPELLINGS) und im Deutschen die Altschreibung
//   mit ß weg (daß, muß), wenn die Schreibung mit ss achtmal häufiger ist. DE_KEEP schützt echte Wörter (schone, wirr,
//   bieder), die der Tippfehler-Filter sonst fälschlich träfe.

import { readFileSync, writeFileSync } from 'node:fs';
import { caseKind, checkTdb, encodeTdb, parseTdb } from '../build_dict.mjs';

const START = '^';
const TOKEN_RE = /[\p{L}\p{M}\p{N}]+(?:['’][\p{L}\p{M}]+)*/gu;
const WORD_RE = /^[\p{L}\p{M}]+(?:['’][\p{L}\p{M}]+)*$/u;
/** Zähler werden mit diesem Faktor von „je Million“ auf ganze Zahlen gebracht. */
const SCALE = 1000;

// Erlaubte Schriftzeichen je Sprache. Lateinische Akzentbuchstaben sind erlaubt, weil sie in Namen vorkommen.
const LATIN_EXTRA = 'äöüßéèêëàâáíìîïóòôõúùûçñøåæœšžłčřšýÿ';
const ALLOWED = {
  de: new RegExp(`^[a-z${LATIN_EXTRA}'’]+$`),
  en: new RegExp(`^[a-z${LATIN_EXTRA}'’]+$`),
  ar: /^[ء-غف-يٱ-ۓۺ-ۿ]+$/
};

/** Bruchstücke der englischen Untertitel-Zerlegung ("don't" wird zu "don" und "'t"): keine eigenen Wörter. */
const EN_FRAGMENTS = new Set(['don', 'didn', 'doesn', 'isn', 'wasn', 'aren', 'couldn', 'wouldn', 'shouldn', 'hasn',
  'haven', 'hadn', 'weren', 'mustn', 'needn', 'ain', 'll', 've', 're', 's', 't', 'd', 'm', 'n', 'o', 'y', 'ma']);

/** Englische Schreibweisen ohne Apostroph, die in den Untertiteln als eigene Wörter auftauchen: Tippfehler, die die
 * Autokorrektur beheben soll (dont → don't), keine Wörter des Wörterbuchs. */
const EN_NO_APOSTROPHE = new Set(['dont', 'cant', 'wont', 'doesnt', 'didnt', 'isnt', 'wasnt', 'arent', 'couldnt', 'wouldnt',
  'shouldnt', 'hasnt', 'havent', 'hadnt', 'werent', 'im', 'ive', 'youre', 'youll', 'youve', 'youd', 'theyre', 'theyll',
  'theyve', 'thats', 'whats', 'hes', 'shes', 'theres', 'heres', 'wheres', 'whos', 'aint', 'itll', 'weve', 'wasn', 'ya']);

/** Bekannte Rechtschreibfehler, die in Untertiteln und Foren vorkommen; sie sollen korrigiert werden, nicht als Wörter gelten. */
const EN_MISSPELLINGS = new Set(['teh', 'hte', 'adn', 'taht', 'tehy', 'thier', 'wich', 'recieve', 'recieved', 'becuase', 'becasue',
  'definately', 'definatly', 'seperate', 'seperated', 'occured', 'occurence', 'untill', 'alot', 'freind', 'freinds',
  'wierd', 'realy', 'accomodate', 'acheive', 'beleive', 'calender', 'cemetary', 'collegue', 'comming', 'commited', 'concious',
  'dissapoint', 'embarass', 'enviroment', 'existance', 'foriegn', 'fourty', 'goverment', 'gaurd', 'harrass', 'immediatly',
  'independant', 'knowlege', 'liason', 'maintainance', 'millenium', 'neccessary', 'necesary', 'noticable', 'occassion',
  'persistant', 'posession', 'prefered', 'privelege', 'publically', 'reccomend', 'recomend', 'refered', 'relevent', 'resistence',
  'rythm', 'sieze', 'succesful', 'sucessful', 'supercede', 'tommorow', 'tomorow', 'tounge', 'truely', 'unforseen', 'unfortunatly',
  'writting', 'yeild', 'wether', 'woudl', 'coudl', 'shoudl', 'thsi', 'jsut', 'waht', 'whcih', 'abotu', 'aboutt', 'peopel',
  'pleae', 'pelase', 'thnak', 'thanx', 'thx']);
const DE_MISSPELLINGS = new Set(['vieleicht', 'villeicht', 'vileicht', 'viellleicht', 'standart', 'wiederstand', 'wiederspruch',
  'wiederspiegeln', 'seperat', 'maschiene', 'dannach', 'nähmlich', 'entgültig', 'eigendlich', 'garnich', 'nciht', 'nihct',
  'unnd', 'jezt', 'jetz', 'imer']);

/** Deutsche Wörter, die der Tippfehler-Filter fälschlich verwirft, weil ein häufigeres Wort einen Buchstaben entfernt liegt. */
const DE_KEEP = new Set(['schone', 'bieder', 'lebern', 'wirr', 'tauch', 'öden', 'sauen', 'bahren', 'besehen', 'wahrte', 'genas',
  'jein', 'fetzt', 'wallen', 'kurde', 'jahwe', 'parte', 'sire', 'pst']);

/** Wörter mit ß, die neben einer häufigeren Schreibung mit ss ein eigenes Wort sind. */
const SS_KEEP = new Set(['maße', 'maßen', 'buße', 'bußen', 'muße', 'grüße', 'füße', 'soße', 'soßen', 'spaß', 'gruß', 'fuß']);

/** Umgangssprachliche Wörter, die der Tippfehler-Filter nicht verwerfen darf. */
const KEEP = new Set(['coulda', 'woulda', 'shoulda', 'gotta', 'lemme', 'gimme', 'kinda', 'sorta', 'dunno', 'twas', 'ya', 'yeah', 'nope', 'yep']);

function isBlocked(lang, key) {
  return (lang === 'en' && (EN_FRAGMENTS.has(key) || EN_NO_APOSTROPHE.has(key) || EN_MISSPELLINGS.has(key))) ||
    (lang === 'de' && DE_MISSPELLINGS.has(key));
}

/** Endungen, bei denen ein unbekanntes deutsches Wort fast immer ein Substantiv ist (Großschreibung). */
const DE_NOUN_SUFFIXES = ['ung', 'heit', 'keit', 'schaft', 'tion', 'ität', 'tät', 'ismus', 'ling', 'nis', 'chen',
  'lein', 'ment', 'ik', 'ur', 'enz', 'anz', 'ion', 'ei', 'ie', 'tum', 'ant', 'ist', 'eur', 'age', 'ette'];

function fail(message) {
  console.error('Fehler: ' + message);
  process.exit(1);
}

function parseArgs(argv) {
  const options = new Map();
  const lists = { text: [], conllu: [] };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (!a.startsWith('--')) {
      fail('Unerwartetes Argument: ' + a);
    }
    const name = a.substring(2);
    const next = argv[i + 1];
    if (next === undefined || next.startsWith('--')) {
      options.set(name, 'true');
    } else {
      if (name === 'text' || name === 'conllu') {
        lists[name].push(next);
      } else {
        options.set(name, next);
      }
      i++;
    }
  }
  return { options, lists };
}

function num(options, name, fallback) {
  const raw = options.get(name);
  if (raw === undefined) {
    return fallback;
  }
  const value = Number(raw);
  if (!Number.isFinite(value)) {
    fail(`--${name} braucht eine Zahl`);
  }
  return value;
}

function parseSource(spec, kind) {
  const first = spec.indexOf(':');
  const second = spec.indexOf(':', first + 1);
  if (first < 1 || second < 0) {
    fail(`Quelle "${spec}" muss "name:gewicht:datei,datei" lauten`);
  }
  return { name: spec.substring(0, first), weight: Number(spec.substring(first + 1, second)),
    files: spec.substring(second + 1).split(',').filter((f) => f.length > 0), kind };
}

// ---------------------------------------------------------------------------------------------
// Sprachbezogenes

/** Arabisch: Zeichen vereinheitlichen und Vokalzeichen, Dehnungsstrich und Steuerzeichen entfernen. */
export /**
 * Untertitel enthalten viele Vertipper („teh“, „recieve“, „wich“). Ein Wort mit kaum Belegen in geschriebenen Texten,
 * das von einem mehrere hundert Mal häufigeren Wort nur einen Buchstaben entfernt ist, wird verworfen – so bleibt der
 * Tippfehler erkennbar und wird später korrigiert, statt als Wort zu gelten.
 */
const AR_VARIANTS = ['اآأإ', 'يىئ', 'وؤ'];

function dropTypos(lang, candidates, options) {
  const maxWritten = Number(options.get('typo-written') ?? 1);
  const minNeighborPm = 20;
  const pmOf = new Map(candidates.map((c) => [c.key, c.pm]));
  const alphabet = (lang === 'de' ? 'abcdefghijklmnopqrstuvwxyzäöüß' : lang === 'en' ? "abcdefghijklmnopqrstuvwxyz'" :
    lang === 'ar' ? 'ءآأؤإئابةتثجحخدذرزسشصضطظعغفقكلمنهوىي' : '').split('');
  if (alphabet.length === 0) {
    return [];
  }
  const scanWritten = Number(options.get('typo-scan-written') ?? 8);
  const found = [];
  for (const c of candidates) {
    if (c.rawWritten > Math.max(maxWritten, scanWritten) || c.key.includes("'") || c.key.length < 3) {
      continue;
    }
    const w = c.key;
    let bestKey = '';
    let bestPm = 0;
    const test = (n) => {
      const pm = pmOf.get(n);
      if (pm !== undefined && n !== w && pm > bestPm) {
        bestPm = pm;
        bestKey = n;
      }
    };
    if (lang === 'ar') {
      // Im Arabischen liegen echte Wörter nur einen Buchstaben auseinander; verworfen wird nur eine andere Schreibung
      // desselben Lautes (Alif mit/ohne Hamza oder Madda, Ya/Alif maqsura, Waw/Hamza auf Waw).
      for (let i = 0; i < w.length; i++) {
        for (const group of AR_VARIANTS) {
          if (group.includes(w[i])) {
            for (const a of group) {
              test(w.substring(0, i) + a + w.substring(i + 1));
            }
          }
        }
      }
    } else {
      for (let i = 0; i < w.length; i++) {
        test(w.substring(0, i) + w.substring(i + 1));
        if (i + 1 < w.length) {
          test(w.substring(0, i) + w[i + 1] + w[i] + w.substring(i + 2));
        }
        for (const a of alphabet) {
          test(w.substring(0, i) + a + w.substring(i + 1));
          test(w.substring(0, i) + a + w.substring(i));
        }
      }
      for (const a of alphabet) {
        test(w + a);
      }
    }
    if (bestPm >= minNeighborPm && bestPm >= c.pm * 100) {
      found.push({ key: c.key, pm: c.pm, rawWritten: c.rawWritten, nb: bestKey, ratio: bestPm / c.pm, pmSub: c.pmSub, pmWritten: c.pmWritten, subCount: c.subCount });
    }
  }
  return found;
}

function normalizeArabic(text) {
  return text.normalize('NFKC')
    .replace(/[ً-ٰٟـۖ-ۭ​-‏‪-‮⁦-⁩﻿]/g, '')
    .replace(/ک/g, 'ك').replace(/[یے]/g, 'ي').replace(/ہ/g, 'ه');
}

function prepare(lang, text) {
  return lang === 'ar' ? normalizeArabic(text) : text.replace(/[­​-‏]/g, '');
}

function normalizeApostrophe(text) {
  return text.replace(/’/g, "'");
}

function validToken(lang, form) {
  if (!WORD_RE.test(form)) {
    return false;
  }
  const lower = form.toLowerCase();
  if (lower.startsWith("'") || lower.endsWith("'")) {
    return false;
  }
  return ALLOWED[lang].test(lower) && lower.length <= 34;
}

/** Drei gleiche Buchstaben hintereinander sind meist Rauschen ("aaah"), kommen aber in "Schifffahrt" vor. */
function triple(lower) {
  return /(.)\1\1/u.test(lower);
}

// ---------------------------------------------------------------------------------------------
// Quellen lesen

function readSentences(source, lang, holdoutEvery, holdout) {
  const sentences = [];
  let counter = 0;
  for (const file of source.files) {
    const raw = readFileSync(file, 'utf8');
    let start = 0;
    while (start < raw.length) {
      let end = raw.indexOf('\n', start);
      if (end < 0) {
        end = raw.length;
      }
      let line = raw.substring(start, end);
      start = end + 1;
      if (source.kind === 'conllu') {
        if (!line.startsWith('# text = ')) {
          continue;
        }
        line = line.substring(9);
      }
      line = line.trim();
      if (line.length < 3) {
        continue;
      }
      counter++;
      if (holdoutEvery > 0 && counter % holdoutEvery === 0) {
        holdout.push(source.name + '\t' + line);
        continue;
      }
      sentences.push(prepare(lang, line));
    }
  }
  return sentences;
}

/**
 * Zerlegt einen Satz. visit(Schlüssel, Schreibweise, Satzanfang, Vorgänger) wird je Wort gerufen; Vorgänger ist der
 * Schlüssel des Wortes davor, START nach einem Satzende und null nach Satzzeichen oder Zahlen dazwischen.
 */
function walk(sentence, lang, visit) {
  let prev = START;
  let lastEnd = -1;
  let initial = true;
  for (const m of sentence.matchAll(TOKEN_RE)) {
    if (lastEnd >= 0) {
      const gap = sentence.substring(lastEnd, m.index);
      if (/[.!?…؟]/.test(gap)) {
        prev = START;
        initial = true;
      } else if (/\S/.test(gap)) {
        prev = null;
      }
    }
    const form = normalizeApostrophe(m[0]);
    if (validToken(lang, form)) {
      const key = form.toLowerCase();
      visit(key, form, initial, prev);
      prev = key;
    } else {
      prev = null;
    }
    initial = false;
    lastEnd = m.index + m[0].length;
  }
}

// ---------------------------------------------------------------------------------------------

function main() {
  const { options, lists } = parseArgs(process.argv.slice(2));
  const lang = options.get('lang') ?? fail('--lang fehlt');
  const out = options.get('out') ?? fail('--out fehlt');
  const listFile = options.get('list');
  const listWeight = num(options, 'list-weight', 0.6);
  const maxWords = num(options, 'max-words', 200000);
  const maxRows = num(options, 'max-rows', 30000);
  const rowSize = num(options, 'row-size', 20);
  const startRowSize = num(options, 'start-row-size', 40);
  const holdoutEvery = num(options, 'holdout', 0);
  const triContexts = num(options, 'tri-contexts', 250000);
  const triRowSize = num(options, 'tri-row-size', 8);
  const triVocab = num(options, 'tri-vocab', 40000);
  const minSub = num(options, 'min-sub', 40);
  const minSubAlone = num(options, 'min-sub-alone', minSub * 12);
  const cased = lang !== 'ar';
  const sources = [...lists.text.map((s) => parseSource(s, 'lines')), ...lists.conllu.map((s) => parseSource(s, 'conllu'))];
  if (sources.length === 0) {
    fail('Mindestens eine --text- oder --conllu-Quelle nötig');
  }
  const weightSum = sources.reduce((s, x) => s + x.weight, 0);
  sources.forEach((s) => {
    s.share = s.weight / weightSum;
  });
  const holdout = [];
  const foreignFile = options.get('foreign');

  // --- Durchgang 1: Zählen -------------------------------------------------------------------
  /** Schlüssel -> {forms: Map(Schreibweise -> Anteil je Million, nicht am Satzanfang), init: Map(…, am Satzanfang), raw, rawInit} */
  const written = new Map();
  const sentenceLists = [];
  for (const source of sources) {
    const sentences = readSentences(source, lang, holdoutEvery, holdout);
    sentenceLists.push(sentences);
    const local = new Map();
    let tokens = 0;
    for (const sentence of sentences) {
      walk(sentence, lang, (key, form, initial) => {
        tokens++;
        let rec = local.get(key);
        if (rec === undefined) {
          rec = { forms: new Map(), init: new Map(), raw: 0, rawInit: 0 };
          local.set(key, rec);
        }
        if (initial && cased) {
          rec.init.set(form, (rec.init.get(form) ?? 0) + 1);
          rec.rawInit++;
        } else {
          rec.forms.set(form, (rec.forms.get(form) ?? 0) + 1);
          rec.raw++;
        }
      });
    }
    source.tokens = tokens;
    const factor = source.share * 1e6 / Math.max(1, tokens);
    for (const [key, rec] of local) {
      if (rec.raw + rec.rawInit < 2 && !(options.has('keep-hapax'))) {
        continue;
      }
      let g = written.get(key);
      if (g === undefined) {
        g = { forms: new Map(), init: new Map(), raw: 0, rawInit: 0, pm: 0 };
        written.set(key, g);
      }
      for (const [form, count] of rec.forms) {
        g.forms.set(form, (g.forms.get(form) ?? 0) + count * factor);
      }
      for (const [form, count] of rec.init) {
        g.init.set(form, (g.init.get(form) ?? 0) + count * factor);
      }
      g.raw += rec.raw;
      g.rawInit += rec.rawInit;
      g.pm += (rec.raw + rec.rawInit) * factor;
    }
    console.log(`Quelle ${source.name}: ${sentences.length} Sätze, ${tokens} Wörter, ${local.size} verschiedene Schlüssel`);
  }

  // Untertitel-Liste
  const sub = new Map();
  let subTotal = 0;
  if (listFile !== undefined) {
    for (const line of readFileSync(listFile, 'utf8').split('\n')) {
      const space = line.lastIndexOf(' ');
      if (space < 1) {
        continue;
      }
      const count = Number(line.substring(space + 1));
      if (!Number.isFinite(count)) {
        continue;
      }
      const word = prepare(lang, line.substring(0, space));
      const form = normalizeApostrophe(word);
      if (!validToken(lang, form)) {
        continue;
      }
      const key = form.toLowerCase();
      if (isBlocked(lang, key)) {
        continue;
      }
      subTotal += count;
      sub.set(key, (sub.get(key) ?? 0) + count);
    }
    console.log(`Liste: ${sub.size} Wörter, ${subTotal} Vorkommen`);
  }

  // Fremdsprachenliste (nur Anteile je Million)
  const foreign = new Map();
  if (foreignFile !== undefined) {
    let total = 0;
    const raw = [];
    for (const line of readFileSync(foreignFile, 'utf8').split('\n')) {
      const space = line.lastIndexOf(' ');
      const count = Number(line.substring(space + 1));
      if (space < 1 || !Number.isFinite(count)) {
        continue;
      }
      const word = normalizeApostrophe(line.substring(0, space));
      if (/^[\p{L}]+$/u.test(word)) {
        raw.push([word.toLowerCase(), count]);
        total += count;
      }
    }
    for (const [word, count] of raw) {
      foreign.set(word, (foreign.get(word) ?? 0) + count / total * 1e6);
    }
  }

  // --- Auswahl und Schreibweisen ---------------------------------------------------------------
  const keys = new Set([...written.keys(), ...sub.keys()]);
  const candidates = [];
  for (const key of keys) {
    const w = written.get(key);
    const subCount = sub.get(key) ?? 0;
    const rawWritten = w === undefined ? 0 : w.raw + w.rawInit;
    if (key.length === 1 && !(lang === 'en' && (key === 'a' || key === 'i'))) {
      continue;
    }
    // Nicht belegte Rauschwörter: nur in den Untertiteln, selten.
    const strongSub = subCount >= minSubAlone;
    if (!(rawWritten >= 3 || (subCount >= minSub && rawWritten >= 1) || strongSub)) {
      continue;
    }
    if (triple(key) && rawWritten < 3) {
      continue;
    }
    if (isBlocked(lang, key)) {
      continue;
    }
    const pmSub = subTotal > 0 ? subCount / subTotal * 1e6 : 0;
    const apostrophe = key.includes("'");
    // Ein einzelner Zufallstreffer in einer kleinen Quelle darf nicht wie ein häufiges Wort zählen.
    const pmWritten = w === undefined ? 0 : (rawWritten >= 3 || listFile === undefined || apostrophe ? w.pm : 0);
    const pm = (listFile === undefined || apostrophe) ? pmWritten : listWeight * pmSub + (1 - listWeight) * pmWritten;
    if (pm <= 0) {
      continue;
    }
    if (cased && key.length <= 4 && pm < (key.length <= 2 ? 2 : key.length === 3 ? 1 : 0.4)) {
      continue;
    }
    const pmForeign = foreign.get(key) ?? 0;
    if (pmForeign > 30 * Math.max(pmSub, 0.001) && rawWritten < 20) {
      continue;
    }
    candidates.push({ key, pm, pmSub, pmWritten, subCount, rawWritten });
  }
  if (options.get('probe') !== undefined) {
    for (const k of options.get('probe').split(',')) {
      const c = candidates.find((x) => x.key === k);
      console.log(c === undefined ? `${k}: kein Kandidat` : `${k}: pm ${c.pm.toFixed(3)} (Liste ${c.pmSub.toFixed(3)}, geschrieben ${c.pmWritten.toFixed(3)}), Liste ${c.subCount}, Belege ${c.rawWritten}`);
    }
  }
  const allTypos = dropTypos(lang, candidates, options);
  const ratioLimit = Number(options.get('typo-ratio') ?? 1500);
  const writtenLimit = Number(options.get('typo-written') ?? 1);
  // Zwei Stufen: sehr deutlich bei höchstens 3 Belegen, oder deutlich bei höchstens einem Beleg (--typo-ratio/--typo-written).
  const typos = allTypos.filter((c) => !KEEP.has(c.key) && !(lang === 'de' && DE_KEEP.has(c.key))).filter((c) => lang === 'ar' ? (c.ratio >= 150 && c.rawWritten <= 2) : (c.ratio >= ratioLimit * 2 && c.rawWritten <= writtenLimit + 2) || (c.ratio >= ratioLimit && c.rawWritten <= writtenLimit));
  if (typos.length > 0) {
    console.log(`Tippfehler-Kandidaten verworfen: ${typos.length} (z. B. ${typos.slice(0, 14).map((c) => c.key).join(' ')})`);
  }
  const typoKeys = new Set(typos.map((c) => c.key));
  if (lang === 'de') {
    // Alte Rechtschreibung (daß, muß, Schloß): gilt nicht als Wort, wenn die Schreibung mit „ss“ mindestens achtmal häufiger ist.
    const pmOf = new Map(candidates.map((c) => [c.key, c.pm]));
    const old = [];
    for (const c of candidates) {
      if (c.key.includes('ß') && !SS_KEEP.has(c.key)) {
        const other = pmOf.get(c.key.replace(/ß/g, 'ss'));
        if (other !== undefined && other >= c.pm * 8) {
          typoKeys.add(c.key);
          old.push(c.key);
        }
      }
    }
    console.log(`Alte Rechtschreibung verworfen: ${old.length} (z. B. ${old.slice(0, 14).join(' ')})`);
  }
  if (options.get('typo-log') !== undefined) {
    writeFileSync(options.get('typo-log'), allTypos.sort((a, b) => b.ratio - a.ratio).map((c) => `${c.key}\t${c.pm.toFixed(3)}\t${c.rawWritten}\t${c.nb}\t${Math.round(c.ratio)}\t${c.pmSub.toFixed(3)}\t${c.pmWritten.toFixed(3)}\t${c.subCount}`).join('\n') + '\n');
    if (options.has('typo-log-only')) {
      process.exit(0);
    }
  }
  candidates.sort((a, b) => b.pm - a.pm || (a.key < b.key ? -1 : 1));
  const chosen = candidates.filter((c) => !typoKeys.has(c.key)).slice(0, maxWords);
  console.log(`Kandidaten: ${candidates.length}, gewählt: ${chosen.length}, kleinster Anteil: ${chosen.length > 0 ? chosen[chosen.length - 1].pm.toFixed(3) : '-'} je Million`);

  const entries = [];
  const dropped = { all: 0 };
  for (const c of chosen) {
    const w = written.get(c.key);
    const forms = pickForms(lang, c, w, cased, dropped);
    for (const [form, share] of forms) {
      entries.push({ form, key: c.key, count: Math.max(1, Math.round(c.pm * share * SCALE)) });
    }
  }
  entries.sort((a, b) => (a.key < b.key ? -1 : a.key > b.key ? 1 : a.form < b.form ? -1 : a.form > b.form ? 1 : 0));
  // Gleiche Schreibweisen zusammenfassen (kann nach der Auswahl nicht vorkommen, zur Sicherheit).
  const index = { groupStart: new Map(), byForm: new Map() };
  const best = new Map();
  entries.forEach((e, i) => {
    if (!index.groupStart.has(e.key)) {
      index.groupStart.set(e.key, i);
    }
    index.byForm.set(e.form, i);
    const b = best.get(e.key);
    if (b === undefined || entries[b].count < e.count) {
      best.set(e.key, i);
    }
  });
  console.log(`Einträge (mit Schreibweisen): ${entries.length}`);

  // --- Durchgang 2: Folgewörter --------------------------------------------------------------
  const keyTotals = new Map();
  for (const e of entries) {
    keyTotals.set(e.key, (keyTotals.get(e.key) ?? 0) + e.count);
  }
  const owners = [...keyTotals.entries()].sort((a, b) => b[1] - a[1]).slice(0, maxRows).map((x) => x[0]);
  const allowed = new Set(owners);
  allowed.add(START);
  const rows = new Map();
  sources.forEach((source, s) => {
    const factor = source.share * 1e6 / Math.max(1, source.tokens) * SCALE;
    for (const sentence of sentenceLists[s]) {
      walk(sentence, lang, (key, form, initial, prev) => {
        if (prev === null || !allowed.has(prev)) {
          return;
        }
        let row = rows.get(prev);
        if (row === undefined) {
          row = { total: 0, next: new Map() };
          rows.set(prev, row);
        }
        row.total += factor;
        let target = initial ? undefined : index.byForm.get(form);
        if (target === undefined) {
          target = best.get(key);
        }
        if (target !== undefined) {
          row.next.set(target, (row.next.get(target) ?? 0) + factor);
        }
      });
    }
  });
  for (const row of rows.values()) {
    row.total = Math.round(row.total);
    for (const [target, value] of row.next) {
      row.next.set(target, Math.max(1, Math.round(value)));
    }
  }

  const tri = countTrigrams({ sources, sentenceLists, lang, index, best, entries, owners, triContexts, triRowSize,
    triVocab });
  const opts = new Map([['row-size', String(rowSize)], ['start-row-size', String(startRowSize)]]);
  const bytes = encodeTdb(lang, entries, index, rows, opts, tri);
  writeFileSync(out, bytes);
  const check = parseTdb(bytes);
  const problems = checkTdb(check);
  console.log(`Geschrieben: ${out} (${bytes.length} Bytes, ${check.n} Einträge, ${check.m} Folgewörter)`);
  if (problems.length > 0) {
    fail('Prüfung fehlgeschlagen: ' + problems.join('; '));
  }
  console.log('Prüfung bestanden.');
  if (holdout.length > 0 && options.has('holdout-out')) {
    writeFileSync(options.get("holdout-out"), holdout.join('\n') + '\n');
    console.log(`Zurückgehalten: ${holdout.length} Sätze`);
  }
  if (options.has('report')) {
    report(check, dropped);
  }
}

/**
 * Schreibweisen eines Schlüssels mit ihrem Anteil. Beobachtet wird die Schreibweise mitten im Satz; Wörter am
 * Satzanfang werden nach diesem Verhältnis verteilt, weil sie dort immer groß geschrieben sind.
 */
function pickForms(lang, c, w, cased, dropped) {
  const key = c.key;
  if (!cased) {
    return [[key, 1]];
  }
  const result = [];
  const mid = w === undefined ? new Map() : w.forms;
  let midTotal = 0;
  for (const v of mid.values()) {
    midTotal += v;
  }
  const midEvidence = w !== undefined && w.raw >= 3;
  if (midEvidence) {
    const initTotal = [...w.init.values()].reduce((s, v) => s + v, 0);
    const weights = new Map();
    for (const [form, v] of mid) {
      weights.set(form, v);
    }
    // Satzanfangs-Vorkommen: nach dem Verhältnis in der Satzmitte verteilen.
    if (initTotal > 0 && midTotal > 0) {
      for (const [form, v] of mid) {
        weights.set(form, v + initTotal * v / midTotal);
      }
    }
    return selectForms(key, weights, dropped);
  }
  // Keine Belege aus der Satzmitte: Schreibweise raten.
  const initForms = w === undefined ? new Map() : w.init;
  let form = key;
  if (lang === 'de' && DE_NOUN_SUFFIXES.some((s) => key.endsWith(s) && key.length > s.length + 2)) {
    form = key.charAt(0).toUpperCase() + key.substring(1);
  } else if (initForms.size > 0 && key.length > 1) {
    // Nur am Satzanfang gesehen: Sonderschreibweisen (iPhone) bleiben, sonst die kleine Form.
    for (const f of initForms.keys()) {
      if (f !== key.charAt(0).toUpperCase() + key.substring(1) && f !== key && f !== key.toUpperCase()) {
        form = f;
      }
    }
  }
  return [[form, 1]];
}

function selectForms(key, weights, dropped) {
  let total = 0;
  for (const v of weights.values()) {
    total += v;
  }
  const sorted = [...weights.entries()].sort((a, b) => b[1] - a[1]);
  const kept = [];
  for (const [form, v] of sorted) {
    const share = v / total;
    const kind = caseKind(form, key);
    let limit = 0.10;
    if (kind === 2) {
      limit = 0.4; // GROSSGESCHRIEBEN nur, wenn es wirklich ein Kürzel ist
    } else if (kind === 3) {
      limit = 0.4; // iPhone, GmbH
    }
    if (kept.length === 0 || share >= limit) {
      kept.push([form, v]);
    } else {
      dropped.all++;
    }
  }
  let keptTotal = 0;
  for (const [, v] of kept) {
    keptTotal += v;
  }
  return kept.map(([form, v]) => [form, v / keptTotal]);
}

/**
 * Dreiwort-Kontexte: Durchgang A zählt, wie oft jedes Wortpaar (vorletztes, letztes Wort) vorkommt, und wählt die
 * häufigsten Paare; Durchgang B zählt für diese Paare die Folgewörter. Der Satzanfang zählt als vorletztes Wort.
 */
function countTrigrams(c) {
  if (c.triContexts <= 0) {
    return undefined;
  }
  if (c.entries.length >= 1 << 20) {
    fail('Zu viele Einträge für die Dreiwort-Kontexte');
  }
  const ids = new Map([[START, 0]]);
  c.owners.slice(0, c.triVocab).forEach((key, i) => ids.set(key, i + 1));
  const SHIFT = 65536;
  const total = c.entries.length;
  /** Ruft use(vorletztes, letztes, Wort, Schreibweise, Satzanfang, Gewicht) für jedes Wort mit Dreiwort-Kontext. */
  const eachTrigram = (use) => {
    c.sources.forEach((source, si) => {
      const factor = source.share * 1e6 / Math.max(1, source.tokens) * SCALE;
      for (const sentence of c.sentenceLists[si]) {
        let lastKey = null;
        let lastPrev = null;
        walk(sentence, c.lang, (key, form, initial, prev) => {
          if (prev !== null && prev !== START && lastKey === prev && lastPrev !== null) {
            const a = ids.get(lastPrev);
            const b = ids.get(prev);
            if (a !== undefined && b !== undefined) {
              use(a * SHIFT + b, key, form, initial, factor);
            }
          }
          lastKey = key;
          lastPrev = prev;
        });
      }
    });
  };
  const pairTotals = new Map();
  eachTrigram((pair, _key, _form, _initial, factor) => {
    pairTotals.set(pair, (pairTotals.get(pair) ?? 0) + factor);
  });
  const chosen = [...pairTotals.entries()].sort((x, y) => y[1] - x[1]).slice(0, c.triContexts);
  const ordinal = new Map();
  chosen.forEach(([pair], i) => ordinal.set(pair, i));
  const totals = new Float64Array(chosen.length);
  const counts = new Map();
  eachTrigram((pair, key, form, initial, factor) => {
    const o = ordinal.get(pair);
    if (o === undefined) {
      return;
    }
    totals[o] += factor;
    let target = initial ? undefined : c.index.byForm.get(form);
    if (target === undefined) {
      target = c.best.get(key);
    }
    if (target !== undefined) {
      const k = o * 1048576 + target;
      counts.set(k, (counts.get(k) ?? 0) + factor);
    }
  });
  const perContext = new Array(chosen.length);
  for (const [k, value] of counts) {
    const o = Math.floor(k / 1048576);
    (perContext[o] ??= []).push([k - o * 1048576, value]);
  }
  const keyOfId = new Map();
  for (const [key, id] of ids) {
    keyOfId.set(id, key);
  }
  const entryOf = (id) => (id === 0 ? total : c.index.groupStart.get(keyOfId.get(id)));
  const contexts = [];
  chosen.forEach(([pair], o) => {
    const list = perContext[o];
    if (list === undefined) {
      return;
    }
    list.sort((x, y) => y[1] - x[1] || x[0] - y[0]);
    const next = new Map();
    for (const [target, value] of list.slice(0, c.triRowSize)) {
      next.set(target, Math.max(1, Math.round(value)));
    }
    const a = entryOf(Math.floor(pair / SHIFT));
    const b = entryOf(pair % SHIFT);
    if (a !== undefined && b !== undefined) {
      contexts.push({ a, b, total: Math.max(1, Math.round(totals[o])), next });
    }
  });
  contexts.sort((x, y) => x.a - y.a || x.b - y.b);
  console.log(`Dreiwort-Kontexte: ${contexts.length} von ${pairTotals.size} Paaren, ${contexts.reduce((s, x) => s + x.next.size, 0)} Folgewörter`);
  return contexts;
}

function report(d, dropped) {
  const caps = d.forms.filter((f, i) => d.keys[i] !== f).length;
  console.log(`Schreibweisen abweichend vom Schlüssel: ${caps}, verworfene Nebenformen: ${dropped.all}`);
  const top = d.forms.map((f, i) => ({ f, c: d.freq[i] })).sort((a, b) => b.c - a.c).slice(0, 40);
  console.log('Häufigste: ' + top.map((t) => t.f).join(' '));
}

main();

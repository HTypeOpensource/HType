import { Board } from '../layout/Board';
import { Dictionary } from '../predict/Dictionary';
import { PersonalDictionary } from '../predict/PersonalDictionary';
import { WordContext } from '../predict/WordContext';
import { LetterKeys } from './SwipeKeys';
import { SwipeLexicon } from './SwipeLexicon';
import { describeMatches, SwipeMatcher, SwipeMatches } from './SwipeMatcher';
import { SwipeQuery } from './SwipeQuery';
import { SwipeResult } from './SwipeResult';
import { Safe } from '../guard/Safe';

/** Was aus einer Suche geworden ist. */
export enum SearchStatus {
  /** Die Suche lief; die Kandidaten stehen in matches (sie können leer sein). */
  READY = 0,
  /** Der Wisch-Index des Wörterbuchs wird noch aufgebaut. */
  BUILDING = 1,
  /** Es ist kein Wörterbuch geladen. */
  NO_DICTIONARY = 2,
  /** Der Pfad hat zu wenige Punkte. */
  NO_PATH = 3
}

export class SwipeOutcome {
  readonly status: SearchStatus;
  readonly matches: SwipeMatches | undefined;

  constructor(status: SearchStatus, matches: SwipeMatches | undefined) {
    this.status = status;
    this.matches = matches;
  }

  /** Kurzer Text für die Entwickleranzeige: die besten Kandidaten oder der Grund, warum es keine gibt. */
  describe(count: number): string {
    const found: SwipeMatches | undefined = this.matches;
    if (this.status === SearchStatus.READY && found !== undefined) {
      return describeMatches(found, count);
    }
    if (this.status === SearchStatus.BUILDING) {
      return 'Wörterbuch wird vorbereitet';
    }
    if (this.status === SearchStatus.NO_DICTIONARY) {
      return 'kein Wörterbuch';
    }
    return '–';
  }
}

/** Ein Wisch zählt nur als Pfad, wenn er mindestens so viele abgetastete Punkte hat. */
const MIN_PATH_POINTS: number = 2;

/**
 * Die Wortsuche der Tastatur: hält den Wisch-Index je Wörterbuch und führt die Suche aus. Der Index wird beim Laden
 * des Wörterbuchs in kleinen Schritten aufgebaut (prepare); wischt jemand vorher, meldet die Suche BUILDING und
 * liefert keine Kandidaten.
 */
export class SwipeSearch {
  private readonly lexicons: Map<Dictionary, SwipeLexicon> = new Map<Dictionary, SwipeLexicon>();
  private building: SwipeLexicon | undefined = undefined;
  private timer: number = -1;
  private keysBoard: Board | undefined = undefined;
  private keys: LetterKeys | undefined = undefined;

  /** Stellt sicher, dass der Index für dieses Wörterbuch gebaut wird oder schon steht. */
  prepare(dict: Dictionary | undefined): void {
    if (dict === undefined || this.lexicons.has(dict)) {
      return;
    }
    if (this.building !== undefined && this.building.dict === dict) {
      return;
    }
    this.building = new SwipeLexicon(dict);
    this.schedule();
  }

  /** Bricht den Aufbau ab (die Tastatur wird beendet). */
  dispose(): void {
    if (this.timer !== -1) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
    this.building = undefined;
  }

  search(dict: Dictionary | undefined, result: SwipeResult, ctx: WordContext, personal: PersonalDictionary): SwipeOutcome {
    if (dict === undefined) {
      return new SwipeOutcome(SearchStatus.NO_DICTIONARY, undefined);
    }
    this.prepare(dict);
    const lexicon: SwipeLexicon | undefined = this.lexicons.get(dict);
    if (lexicon === undefined) {
      return new SwipeOutcome(SearchStatus.BUILDING, undefined);
    }
    if (result.path.xs.length < MIN_PATH_POINTS) {
      return new SwipeOutcome(SearchStatus.NO_PATH, undefined);
    }
    const query: SwipeQuery = new SwipeQuery(result.path, this.keysFor(result.board));
    return new SwipeOutcome(SearchStatus.READY, SwipeMatcher.find(lexicon, query, ctx, personal));
  }

  private keysFor(board: Board): LetterKeys {
    const cached: LetterKeys | undefined = this.keys;
    if (cached !== undefined && this.keysBoard === board) {
      return cached;
    }
    const created: LetterKeys = LetterKeys.of(board);
    this.keys = created;
    this.keysBoard = board;
    return created;
  }

  private schedule(): void {
    if (this.timer !== -1) {
      return;
    }
    this.timer = Safe.later('Wortsuche zum Wischen', (): void => {
      this.timer = -1;
      this.buildStep();
    }, 0);
  }

  private buildStep(): void {
    const lexicon: SwipeLexicon | undefined = this.building;
    if (lexicon === undefined) {
      return;
    }
    if (lexicon.step()) {
      this.lexicons.set(lexicon.dict, lexicon);
      this.building = undefined;
      return;
    }
    this.schedule();
  }
}

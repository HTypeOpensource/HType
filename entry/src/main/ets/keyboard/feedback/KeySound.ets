import { audio } from '@kit.AudioKit';
import { media } from '@kit.MediaKit';
import { fileIo } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Log } from '../../common/Log';
import { buildClickWav } from './ClickWave';

/** Name der erzeugten Klickdatei im Cache der Tastatur. */
export const CLICK_FILE: string = 'tasta_click.wav';
/** Wie viele Klicks gleichzeitig klingen dürfen (bei sehr schnellem Tippen überlappen sie). */
const MAX_STREAMS: number = 3;
/** Nach so vielen Fehlern beim Abspielen schaltet sich der Ton für diese Sitzung ab. */
const MAX_FAILURES: number = 3;

/**
 * Tastenton mit SoundPool (Media Kit), gedacht für kurze Töne mit geringer Verzögerung. Es braucht keine Berechtigung
 * und keine Tondatei in den Ressourcen: Der Klick entsteht im Code (ClickWave), wird einmal in den Cache geschrieben
 * und beim ersten Tastendruck mit eingeschaltetem Ton geladen. Dieser erste Druck bleibt stumm.
 *
 * Als Stream-Typ dient STREAM_USAGE_MUSIC; laut Doku spielt SoundPool damit im Mischmodus und unterbricht andere Töne
 * nicht. Die Lautstärke folgt dadurch der Medien-Lautstärke des Geräts. Ob der Tastaturprozess Töne ausgeben darf, habe
 * ich nicht auf einem Gerät geprüft; schlägt etwas fehl, schaltet sich der Ton still ab und die Tastatur arbeitet weiter.
 */
export class KeySound {
  private dir: string = '';
  private pool: media.SoundPool | undefined = undefined;
  private input: fileIo.File | undefined = undefined;
  private soundId: number = -1;
  private ready: boolean = false;
  private starting: boolean = false;
  private failed: boolean = false;
  private failures: number = 0;
  private params: media.PlayParameters | undefined = undefined;
  private paramsVolume: number = -1;

  /** Cache-Ordner der Tastatur (Context.cacheDir). */
  attach(cacheDir: string): void {
    this.dir = cacheDir;
  }

  /** Ist der Ton bereit? Erst nach dem Laden und solange kein Fehler aufgetreten ist. */
  isReady(): boolean {
    return this.ready && !this.failed;
  }

  /** Einen Klick abspielen; „volume“ liegt zwischen 0 und 1. */
  play(volume: number): void {
    if (this.failed || volume <= 0) {
      return;
    }
    const pool: media.SoundPool | undefined = this.pool;
    if (!this.ready || pool === undefined) {
      this.start();
      return;
    }
    try {
      pool.play(this.soundId, this.paramsFor(volume), (err: BusinessError): void => {
        if (err) {
          this.fail('Abspielen fehlgeschlagen', err);
        }
      });
    } catch (e) {
      this.fail('Abspielen fehlgeschlagen', e as Error);
    }
  }

  /** Gibt SoundPool und die geöffnete Datei frei. */
  release(): void {
    const pool: media.SoundPool | undefined = this.pool;
    const input: fileIo.File | undefined = this.input;
    this.pool = undefined;
    this.input = undefined;
    this.ready = false;
    this.starting = false;
    if (pool !== undefined) {
      try {
        pool.off('loadComplete');
        pool.off('error');
        pool.release().catch((err: BusinessError): void => {
          Log.fail('Ton', 'SoundPool ließ sich nicht freigeben', err);
        });
      } catch (e) {
        Log.fail('Ton', 'SoundPool ließ sich nicht freigeben', e as Error);
      }
    }
    if (input !== undefined) {
      try {
        fileIo.closeSync(input);
      } catch (e) {
        Log.fail('Ton', 'Klickdatei ließ sich nicht schließen', e as Error);
      }
    }
  }

  private paramsFor(volume: number): media.PlayParameters {
    const existing: media.PlayParameters | undefined = this.params;
    if (existing !== undefined && this.paramsVolume === volume) {
      return existing;
    }
    const created: media.PlayParameters = {
      loop: 0,
      rate: audio.AudioRendererRate.RENDER_RATE_NORMAL,
      leftVolume: volume,
      rightVolume: volume,
      priority: 0
    };
    this.params = created;
    this.paramsVolume = volume;
    return created;
  }

  private start(): void {
    if (this.starting || this.dir.length === 0) {
      return;
    }
    this.starting = true;
    this.load().catch((err: Error): void => {
      this.disable('Laden fehlgeschlagen', err);
    });
  }

  private async load(): Promise<void> {
    const bytes: Uint8Array = buildClickWav();
    const path: string = `${this.dir}/${CLICK_FILE}`;
    const out: fileIo.File = fileIo.openSync(path,
      fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC | fileIo.OpenMode.WRITE_ONLY);
    try {
      fileIo.writeSync(out.fd, bytes.buffer);
    } finally {
      fileIo.closeSync(out);
    }
    const input: fileIo.File = fileIo.openSync(path, fileIo.OpenMode.READ_ONLY);
    this.input = input;
    const info: audio.AudioRendererInfo = {
      usage: audio.StreamUsage.STREAM_USAGE_MUSIC,
      rendererFlags: 0
    };
    const pool: media.SoundPool = await media.createSoundPool(MAX_STREAMS, info);
    this.pool = pool;
    pool.on('loadComplete', (id: number): void => {
      this.soundId = id;
      this.ready = true;
    });
    pool.on('error', (err: BusinessError): void => {
      this.fail('Fehler im SoundPool', err);
    });
    await pool.load(input.fd, 0, bytes.length);
  }

  /** Ein Fehler beim Abspielen; erst der dritte schaltet den Ton ab. */
  private fail(what: string, err: Error): void {
    this.failures++;
    if (this.failures >= MAX_FAILURES) {
      this.disable(what, err);
    }
  }

  /** Der Ton bleibt für den Rest der Sitzung aus; die Tastatur arbeitet ohne ihn weiter. */
  private disable(what: string, err: Error): void {
    if (this.failed) {
      return;
    }
    this.failed = true;
    this.ready = false;
    Log.fail('Ton', `${what}, schalte den Ton ab`, err);
  }
}

/** Abtastrate des Klicks in Hertz. Niedrig gehalten, damit die Datei winzig bleibt. */
export const CLICK_RATE: number = 22050;
/** Dauer des Klicks in Millisekunden. */
export const CLICK_MS: number = 26;
/** Tonhöhe des Klicks in Hertz. */
const CLICK_HZ: number = 1650;
/** Zeitkonstante des Ausklingens in Millisekunden. */
const DECAY_MS: number = 4.5;
/** Einschwingen in Millisekunden, damit es nicht knackt. */
const ATTACK_MS: number = 0.6;
/** Spitzenpegel (0 bis 1) vor der Lautstärke; die Lautstärke regelt SoundPool beim Abspielen. */
const PEAK: number = 0.9;
const HEADER_BYTES: number = 44;

function put16(bytes: Uint8Array, at: number, value: number): void {
  bytes[at] = value & 0xFF;
  bytes[at + 1] = (value >> 8) & 0xFF;
}

function put32(bytes: Uint8Array, at: number, value: number): void {
  bytes[at] = value & 0xFF;
  bytes[at + 1] = (value >> 8) & 0xFF;
  bytes[at + 2] = (value >> 16) & 0xFF;
  bytes[at + 3] = (value >> 24) & 0xFF;
}

function putText(bytes: Uint8Array, at: number, text: string): void {
  for (let i = 0; i < text.length; i++) {
    bytes[at + i] = text.charCodeAt(i);
  }
}

/**
 * Ein kurzer Klick als WAV-Datei (RIFF, PCM, 16 Bit, Mono): eine abklingende Sinusschwingung. Die Datei entsteht erst
 * im Speicher und wird einmal in den Cache geschrieben; so braucht die App keine Tondatei in den Ressourcen.
 * Das Containerformat WAV mit PCM ist in der Doku der Demuxer des AVCodec Kits aufgeführt; ob SoundPool diese Datei
 * auf dem Gerät annimmt, ist ungeprüft (bei einem Fehler schaltet sich der Ton still ab).
 */
export function buildClickWav(): Uint8Array {
  const samples: number = Math.round(CLICK_RATE * CLICK_MS / 1000);
  const dataBytes: number = samples * 2;
  const bytes: Uint8Array = new Uint8Array(HEADER_BYTES + dataBytes);
  putText(bytes, 0, 'RIFF');
  put32(bytes, 4, 36 + dataBytes);
  putText(bytes, 8, 'WAVE');
  putText(bytes, 12, 'fmt ');
  put32(bytes, 16, 16);
  put16(bytes, 20, 1);
  put16(bytes, 22, 1);
  put32(bytes, 24, CLICK_RATE);
  put32(bytes, 28, CLICK_RATE * 2);
  put16(bytes, 32, 2);
  put16(bytes, 34, 16);
  putText(bytes, 36, 'data');
  put32(bytes, 40, dataBytes);
  for (let i = 0; i < samples; i++) {
    const t: number = i * 1000 / CLICK_RATE;
    const attack: number = Math.min(1, t / ATTACK_MS);
    const envelope: number = attack * Math.exp(-t / DECAY_MS);
    const value: number = Math.sin(2 * Math.PI * CLICK_HZ * t / 1000) * envelope * PEAK;
    const pcm: number = Math.round(value * 32767);
    put16(bytes, HEADER_BYTES + i * 2, pcm);
  }
  return bytes;
}

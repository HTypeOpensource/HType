import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN: number = 0x5A57;
const TAG: string = 'HType';

/**
 * Protokoll ohne Nutzertext: Es werden nur Ort und Art eines Ereignisses geschrieben,
 * nie getippte Zeichen, Vorschläge oder Feldinhalte.
 */
export class Log {
  static info(scope: string, message: string): void {
    hilog.info(DOMAIN, TAG, '%{public}s: %{public}s', scope, message);
  }

  static warn(scope: string, message: string): void {
    hilog.warn(DOMAIN, TAG, '%{public}s: %{public}s', scope, message);
  }

  static error(scope: string, message: string): void {
    hilog.error(DOMAIN, TAG, '%{public}s: %{public}s', scope, message);
  }

  static fail(scope: string, what: string, err: Error): void {
    hilog.error(DOMAIN, TAG, '%{public}s: %{public}s (%{public}s)', scope, what, err.message);
  }
}

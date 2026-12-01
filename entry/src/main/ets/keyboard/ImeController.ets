import { inputMethod, inputMethodEngine, InputMethodExtensionContext, InputMethodSubtype } from '@kit.IMEKit';
import { display } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { Want } from '@kit.AbilityKit';
import { resourceManager } from '@kit.LocalizationKit';
import { Log } from '../common/Log';
import { CLIP_SEEN_FILE, ClipSeenFile } from './clip/ClipSeenFile';
import { ClipboardReader } from './clip/ClipboardReader';
import { EditorProfile, PATTERN_UNSPECIFIED } from './EditorProfile';
import { CrashGuard } from './guard/CrashGuard';
import { CRASH_FILE } from './guard/CrashLog';
import { RUN_FILE, RunLog } from './guard/RunLog';
import { Safe } from './guard/Safe';
import { SmsSink } from './sms/SmsPayload';
import { SmsCodeWatcher } from './sms/SmsCodeWatcher';
import { SMS_TRIAL } from './sms/SmsPermission';
import { KeyboardRuntime } from './KeyboardRuntime';
import { SettingKey } from './KeyboardSettings';
import { LANG_DE, LANG_EN } from './lang/Languages';
import { SandboxFileIo } from './predict/PersonalStorage';
import { SUBTYPE_EN, subtypeToSwitch } from './SubtypeSync';
import { LaunchTarget, passwordVaultTargets, SystemLauncher } from './SystemLauncher';

const PANEL_PAGE: string = 'keyboard/pages/KeyboardPage';
/** Höchstanteil der Bildschirmhöhe: Das System erlaubt für Tastaturpanels bis zu 70 %, wir bleiben bei 60 %. */
const MAX_PANEL_SHARE: number = 0.6;

/** Verbindet das Ereignis „SMS empfangen“ (Teil 35) mit der Leiste und dem Bericht der Entwickler-Seite. */
class SmsBridge implements SmsSink {
  private readonly rt: KeyboardRuntime;
  private readonly runLog: RunLog;

  constructor(rt: KeyboardRuntime, runLog: RunLog) {
    this.rt = rt;
    this.runLog = runLog;
  }

  code(code: string): void {
    this.rt.actions.clipOffer.codeReceived(code);
  }

  report(text: string): void {
    this.runLog.noteSms(text, Date.now());
  }
}

/**
 * Verbindet die Tastatur mit dem System: Panel anlegen und in Größe und Lage halten, Eingabesitzungen
 * annehmen, Feldeigenschaften und Cursor weitergeben, Anzeige- und Untermodus-Wechsel verarbeiten.
 */
export class ImeController {
  private readonly ctx: InputMethodExtensionContext;
  /** Teil 66: Öffnet den Passwort-Tresor (Knopf der Werkzeugleiste). */
  private readonly launcher: SystemLauncher = new SystemLauncher();
  private readonly rt: KeyboardRuntime;
  private ability: inputMethodEngine.InputMethodAbility | undefined = undefined;
  private delegate: inputMethodEngine.KeyboardDelegate | undefined = undefined;
  private panel: inputMethodEngine.Panel | undefined = undefined;
  private controller: inputMethodEngine.KeyboardController | undefined = undefined;
  private client: inputMethodEngine.InputClient | undefined = undefined;
  private ready: boolean = false;
  private stopped: boolean = false;
  private moveToFailed: boolean = false;
  private sizeBusy: boolean = false;
  private sizeDirty: boolean = false;
  private density: number = 3;
  private screenW: number = 1080;
  private screenH: number = 2400;
  private displayId: number = 0;
  private displayRead: boolean = false;
  private ignoredDisplayEvents: number = 0;
  private immersiveApplied: inputMethodEngine.ImmersiveMode | undefined = undefined;
  private subtypeSeen: string = '';
  private readonly displayCallback: (id: number) => void;
  private readonly inputStopCallback: () => void;
  /** Fängt unerwartete Ausnahmen ab, die sonst den Tastaturprozess beenden würden (Teil 29). */
  private readonly guard: CrashGuard = new CrashGuard();
  /** Lebenslauf: Starts, Enden ohne sauberes Ende und Blockaden, für die Entwickler-Seite der App (Teil 32). */
  private readonly runLog: RunLog = new RunLog();
  /** Zugang zur Zwischenablage des Systems: Änderungen beobachten, mit Berechtigung lesen (Teil 29). */
  private readonly clipReader: ClipboardReader = new ClipboardReader();
  /** Hört auf das Ereignis „SMS empfangen“ und zeigt einen erkannten Bestätigungscode in der Leiste (Teil 35, Versuch). */
  private readonly smsWatcher: SmsCodeWatcher;
  /** Größe in Pixeln, die das Panel zuletzt bekommen hat; dieselbe Größe wird kein zweites Mal gesetzt. */
  private appliedW: number = -1;
  private appliedH: number = -1;

  constructor(ctx: InputMethodExtensionContext, rt: KeyboardRuntime) {
    this.ctx = ctx;
    this.rt = rt;
    this.smsWatcher = new SmsCodeWatcher(new SmsBridge(rt, this.runLog));
    // Teil 45: Der Bericht des Cursor-Tests geht in den Lebenslauf (Entwickler-Seite und Bericht).
    rt.engine.onProbeReport = (report: string): void => {
      this.runLog.noteProbe(report, Date.now());
    };
    this.displayCallback = (id: number): void => {
      Safe.run('Anzeige geändert', (): void => {
        if (id === this.displayId) {
          this.readDisplay();
        }
      });
    };
    this.inputStopCallback = (): void => {
      // Den Client behalten: Käme das Ereignis verspätet nach dem Start eines neuen Feldes,
      // dürfte es das Tippen nicht abschalten.
      Log.info('Feld', 'Eingabe endet');
      this.runLog.alive(Date.now());
      Safe.run('Feld endet: Cursorbericht', (): void => {
        this.runLog.noteCursor(this.rt.engine.cursorSummary(), Date.now());
      });
      Safe.run('Feld endet: Eingabebericht', (): void => {
        this.runLog.noteEdit(this.rt.engine.editSummary(), Date.now());
      });
      // Jeder Schritt für sich: Scheitert einer, laufen die anderen trotzdem (sonst bliebe das Feld als „offen“ stehen).
      // Solange das Textende noch bekannt ist: eine fertig getippte E-Mail-Adresse merken.
      Safe.run('Feld endet: Adresse merken', (): void => {
        this.rt.actions.beforeFieldEnds();
      });
      Safe.run('Feld endet: Eingabe anhalten', (): void => {
        this.rt.engine.suspend();
      });
      Safe.run('Feld endet: Zustand', (): void => {
        this.rt.state.stopField();
      });
    };
  }

  start(): void {
    const rt: KeyboardRuntime = this.rt;
    // Zuerst der Schutz: Eine Ausnahme irgendwo in der Tastatur beendet den Prozess dann nicht mehr (für den Nutzer sah das
    // aus, als schlösse und öffnete sich die Tastatur von selbst). Nach einem Fehler werden nur laufende Berührungen und
    // Anzeigen verworfen.
    this.guard.start(new SandboxFileIo(this.ctx.filesDir, CRASH_FILE, 'Schutz'), (): void => {
      rt.router.cancelAll();
      rt.state.clearOverlays();
    });
    // Der Lebenslauf: Hat der letzte Lauf kein sauberes Ende gefunden, steht das ab jetzt auf der Entwickler-Seite.
    Safe.run('Lebenslauf beginnen', (): void => {
      this.runLog.begin(new SandboxFileIo(this.ctx.filesDir, RUN_FILE, 'Lauf'), Date.now());
    });
    rt.watcher.onStall = (lateMs: number): void => {
      this.runLog.noteStall(lateMs, Date.now());
    };
    rt.state.onPanelSizeChanged = (): void => {
      this.applyPanelSize();
    };
    rt.actions.showPicker = (): void => {
      this.showPicker();
    };
    rt.actions.hideKeyboard = (): void => {
      this.hideKeyboard();
    };
    rt.actions.vaultHook = (): void => {
      this.openPasswordVault();
    };
    rt.actions.languageHook = (language: string): void => {
      this.syncSystemSubtype(language);
    };

    const ability: inputMethodEngine.InputMethodAbility = inputMethodEngine.getInputMethodAbility();
    const delegate: inputMethodEngine.KeyboardDelegate = inputMethodEngine.getKeyboardDelegate();
    this.ability = ability;
    this.delegate = delegate;

    // Jeder Rückruf des Systems läuft in Safe.run (Teil 32): Ein Fehler in der Tastatur darf nie bis zum System
    // durchkommen, sonst beendet es den Prozess und startet ihn neu.
    ability.on('inputStart', (controller: inputMethodEngine.KeyboardController,
      client: inputMethodEngine.InputClient): void => {
      Safe.run('Eingabe beginnt', (): void => {
        this.controller = controller;
        this.client = client;
        Log.info('Feld', `Eingabe beginnt (Tastatur bereit: ${this.ready})`);
        this.runLog.alive(Date.now());
        if (this.ready) {
          this.beginField(client);
        }
      });
    });
    ability.on('inputStop', this.inputStopCallback);
    ability.on('keyboardHide', (): void => {
      Log.info('Feld', 'Tastatur wird ausgeblendet');
      this.runLog.alive(Date.now());
      Safe.run('Ausblenden: Cursorbericht', (): void => {
        this.runLog.noteCursor(this.rt.engine.cursorSummary(), Date.now());
      });
      Safe.run('Ausblenden: Eingabebericht', (): void => {
        this.runLog.noteEdit(this.rt.engine.editSummary(), Date.now());
      });
      Safe.run('Ausblenden: Adresse merken', (): void => {
        this.rt.actions.beforeFieldEnds();
      });
      Safe.run('Ausblenden: Anzeigen schließen', (): void => {
        this.rt.state.quickSettingsOpen = false;
        this.rt.state.closeEditing();
        this.rt.state.cancelTouches();
        this.rt.state.clearOverlays();
      });
    });
    ability.on('setSubtype', (subtype: InputMethodSubtype): void => {
      Safe.run('Untermodus gewechselt', (): void => {
        this.handleSubtype(subtype.id);
      });
    });
    delegate.on('editorAttributeChanged', (attr: inputMethodEngine.EditorAttribute): void => {
      Safe.run('Feldeigenschaften geändert', (): void => {
        this.handleAttributeChange(attr);
      });
    });
    delegate.on('selectionChange', (oldBegin: number, oldEnd: number, newBegin: number, newEnd: number): void => {
      Safe.run('Auswahl geändert', (): void => {
        this.rt.engine.onSelectionChange(oldBegin, oldEnd, newBegin, newEnd);
      });
    });
    display.on('change', this.displayCallback);

    this.boot().catch((err: Error): void => {
      Log.fail('Panel', 'Start fehlgeschlagen', err);
    });
  }

  stop(): void {
    this.stopped = true;
    this.ready = false;
    this.rt.watcher.stop();
    this.clipReader.unwatch();
    Safe.run('SMS-Abo beenden', (): void => {
      this.smsWatcher.stop();
    });
    // Zeitgeber anhalten und sichern, was nur im Arbeitsspeicher steht (Wörterbuch, Anpassung, Adressen).
    this.rt.shutdown();
    try {
      display.off('change', this.displayCallback);
    } catch (e) {
      Log.fail('Panel', 'Anzeige-Beobachter nicht entfernbar', e as Error);
    }
    const ability: inputMethodEngine.InputMethodAbility | undefined = this.ability;
    if (ability !== undefined) {
      try {
        ability.off('inputStart');
        ability.off('inputStop', this.inputStopCallback);
        ability.off('keyboardHide');
        ability.off('setSubtype');
      } catch (e) {
        Log.fail('Panel', 'Ereignisse nicht abmeldbar', e as Error);
      }
    }
    const delegate: inputMethodEngine.KeyboardDelegate | undefined = this.delegate;
    if (delegate !== undefined) {
      try {
        delegate.off('editorAttributeChanged');
        delegate.off('selectionChange');
      } catch (e) {
        Log.fail('Panel', 'Tastaturereignisse nicht abmeldbar', e as Error);
      }
    }
    this.rt.engine.detach();
    const panel: inputMethodEngine.Panel | undefined = this.panel;
    this.panel = undefined;
    if (ability !== undefined && panel !== undefined) {
      ability.destroyPanel(panel).catch((err: BusinessError): void => {
        Log.fail('Panel', 'Panel nicht freigebbar', err);
      });
    }
    // Das saubere Ende vermerken, bevor der Schutz abgemeldet wird; wer nach diesem Punkt endet, hinterlässt kein „beendet“.
    this.runLog.end(Date.now());
    this.guard.stop();
  }

  private async boot(): Promise<void> {
    this.readDisplay();
    const ability: inputMethodEngine.InputMethodAbility | undefined = this.ability;
    if (ability === undefined) {
      return;
    }
    // FLG_FIXED: Das System zeigt und versteckt das Panel selbst, wir rufen weder show() noch hide().
    const info: inputMethodEngine.PanelInfo = {
      type: inputMethodEngine.PanelType.SOFT_KEYBOARD,
      flag: inputMethodEngine.PanelFlag.FLG_FIXED
    };
    const panel: inputMethodEngine.Panel = await ability.createPanel(this.ctx, info);
    if (this.stopped) {
      await ability.destroyPanel(panel);
      return;
    }
    this.panel = panel;
    await this.resizePanel();
    await panel.setUiContent(PANEL_PAGE);
    try {
      await this.rt.init(this.ctx);
    } catch (e) {
      // Scheitert das Laden der Einstellungen oder Dateien, arbeitet die Tastatur mit den Standardwerten weiter. Ohne das blieb sie
      // für immer „nicht bereit“: Sie nahm keine Felder an, und das System zeigte eine leere Fläche.
      Log.fail('Panel', 'Start der Tastatur nur mit Standardwerten', e as Error);
    }
    if (this.stopped) {
      return;
    }
    this.subtypeSeen = this.rt.settings.lastSubtype;
    // Teil 40: Verbindung zur Einstellungs-App (die Tastatur sieht die Dateien der App nicht, siehe common/PeerLink.ets).
    Safe.run('Verbindung starten', (): void => {
      this.rt.startPeer(this.ctx);
    });
    // Die Zwischenablage beobachten (das braucht keine Berechtigung); gelesen wird erst, wenn ein Eingabefeld offen ist.
    this.rt.actions.clipOffer.attach(this.clipReader,
      new ClipSeenFile(new SandboxFileIo(this.ctx.filesDir, CLIP_SEEN_FILE, 'Zwischenablage')));
    this.clipReader.watch((): void => {
      Safe.run('Zwischenablage geändert', (): void => {
        this.rt.actions.clipOffer.systemChanged();
      });
    });
    // Das Ereignis „SMS empfangen“ abonnieren, wenn die Berechtigung erteilt ist (Teil 35, Versuch; ab Teil 37 abgeschaltet).
    Safe.run('SMS-Abo starten', (): void => {
      if (SMS_TRIAL) {
        this.smsWatcher.start();
      }
    });
    this.ready = true;
    const waiting: inputMethodEngine.InputClient | undefined = this.client;
    if (waiting !== undefined) {
      this.beginField(waiting);
    }
  }

  /**
   * Bildschirmgröße und Dichte lesen und der Oberfläche melden. Das System meldet Anzeigeänderungen auch
   * dann, wenn sich Größe und Dichte nicht ändern (zum Beispiel bei Wechseln der Bildwiederholrate);
   * solche Ereignisse werden übergangen, weil ein neues Layout laufende Tastendrücke verwirft.
   */
  private readDisplay(): void {
    try {
      const d: display.Display = display.getDefaultDisplaySync();
      const density: number = d.densityPixels > 0 ? d.densityPixels : 1;
      if (this.displayRead && d.id === this.displayId && d.width === this.screenW && d.height === this.screenH &&
        density === this.density) {
        if (this.ignoredDisplayEvents < 3) {
          this.ignoredDisplayEvents++;
          Log.info('Panel', 'Anzeige-Ereignis ohne Änderung übergangen');
        }
        return;
      }
      this.displayRead = true;
      this.displayId = d.id;
      this.density = density;
      this.screenW = d.width;
      this.screenH = d.height;
      const widthVp: number = d.width / density;
      const heightVp: number = d.height / density;
      Log.info('Panel', `Anzeige: ${d.width} x ${d.height} px, Dichte ${density}`);
      this.rt.state.setScreen(Math.min(widthVp, heightVp), Math.max(widthVp, heightVp), widthVp > heightVp);
      // Wechselt das Gerät nur die Auflösung (Pixel und Dichte ändern sich, die Maße in vp nicht), baut der Zustand kein
      // neues Layout und meldet keine neue Größe. Das Panel braucht trotzdem seine neue Größe in Pixeln.
      this.applyPanelSize();
    } catch (e) {
      Log.fail('Panel', 'Bildschirmgröße nicht lesbar', e as Error);
    }
  }

  /**
   * Ein Eingabefeld beginnt: Profil bestimmen, Mitlesen nur in nicht privaten Feldern. Lassen sich die
   * Feldeigenschaften nicht lesen, gilt das Feld wie eines ohne Feldtyp: Es wird vorgeschlagen und korrigiert,
   * aber nichts gelernt.
   */
  private beginField(client: inputMethodEngine.InputClient): void {
    let pattern: number = PATTERN_UNSPECIFIED;
    let enterKey: number = 0;
    let immersive: number | undefined = undefined;
    let readable: boolean = true;
    try {
      const attr: inputMethodEngine.EditorAttribute = client.getEditorAttributeSync();
      pattern = attr.inputPattern;
      enterKey = attr.enterKeyType;
      immersive = attr.immersiveMode;
    } catch (e) {
      readable = false;
      Log.fail('Feld', 'Feldeigenschaften nicht lesbar, behandle das Feld als Feld ohne Feldtyp', e as Error);
    }
    const profile: EditorProfile = new EditorProfile(pattern, enterKey);
    // Mitgelesen wird in normalen Textfeldern und in E-Mail-Feldern (für die Adressvorschläge), nie in Passwortfeldern.
    const tracking: boolean = profile.readsText;
    Log.info('Feld', `Feld verbunden: Muster ${pattern}, Eingabetaste ${enterKey}, lesbar ${readable}, ` +
      `privat ${profile.privateInput}, Lernen ${profile.learns}, Mitlesen ${tracking}`);
    this.rt.engine.attach(client, tracking);
    this.rt.state.startField(profile);
    this.rt.actions.onFieldStart();
    // Die App erfährt bei jedem Feld, dass die Tastatur läuft, und schickt dann, was sie noch nicht loswerden konnte.
    Safe.run('Verbindung melden', (): void => {
      this.rt.announcePeer();
    });
    // Wurde die Berechtigung seit dem Start erteilt, gilt das ab dem nächsten Feld.
    Safe.run('SMS-Abo prüfen', (): void => {
      if (SMS_TRIAL) {
        this.smsWatcher.start();
      }
    });
    this.rt.watcher.start();
    this.applyImmersive(immersive);
  }

  private handleAttributeChange(attr: inputMethodEngine.EditorAttribute): void {
    const current: EditorProfile = this.rt.state.profile;
    if (current.pattern !== attr.inputPattern || current.enterKeyType !== attr.enterKeyType) {
      const profile: EditorProfile = new EditorProfile(attr.inputPattern, attr.enterKeyType);
      this.rt.engine.setTracking(profile.readsText);
      this.rt.state.setProfile(profile);
      this.rt.actions.onProfileChanged();
    }
    this.applyImmersive(attr.immersiveMode);
  }

  /**
   * Immersives Licht nur, wenn die App es verlangt und die Einstellung „Farbe der App übernehmen“ an ist (Standard: aus).
   * Im immersiven Modus zeichnet das System die Tastatur durchsichtig in den Farben der App und färbt die Leiste darunter
   * mit; das ergibt in Apps wie dem Huawei-Browser eine rötliche, an den oberen Ecken aufgehellte Fläche statt des
   * deckenden Schwarz. Bei „IMMERSIVE“ entscheidet der Systemmodus hell oder dunkel.
   */
  private applyImmersive(requested: number | undefined): void {
    const panel: inputMethodEngine.Panel | undefined = this.panel;
    if (panel === undefined) {
      return;
    }
    let target: inputMethodEngine.ImmersiveMode = inputMethodEngine.ImmersiveMode.NONE_IMMERSIVE;
    if (!this.rt.state.followImmersive) {
      target = inputMethodEngine.ImmersiveMode.NONE_IMMERSIVE;
    } else if (requested === inputMethodEngine.ImmersiveMode.IMMERSIVE) {
      let dark: boolean = false;
      try {
        dark = this.ctx.resourceManager.getConfigurationSync().colorMode === resourceManager.ColorMode.DARK;
      } catch (e) {
        Log.fail('Panel', 'Farbmodus nicht lesbar', e as Error);
      }
      target = dark ? inputMethodEngine.ImmersiveMode.DARK_IMMERSIVE : inputMethodEngine.ImmersiveMode.LIGHT_IMMERSIVE;
    } else if (requested === inputMethodEngine.ImmersiveMode.LIGHT_IMMERSIVE) {
      target = inputMethodEngine.ImmersiveMode.LIGHT_IMMERSIVE;
    } else if (requested === inputMethodEngine.ImmersiveMode.DARK_IMMERSIVE) {
      target = inputMethodEngine.ImmersiveMode.DARK_IMMERSIVE;
    }
    this.rt.state.immersive = target !== inputMethodEngine.ImmersiveMode.NONE_IMMERSIVE;
    if (this.immersiveApplied === target) {
      return;
    }
    try {
      panel.setImmersiveMode(target);
      this.immersiveApplied = target;
    } catch (e) {
      Log.fail('Panel', 'Immersivmodus nicht setzbar', e as Error);
    }
  }

  /** Größenänderungen laufen nacheinander; kommt während einer Anpassung eine neue, folgt genau eine weitere. */
  private applyPanelSize(): void {
    if (this.panel === undefined) {
      return;
    }
    if (this.sizeBusy) {
      this.sizeDirty = true;
      return;
    }
    this.sizeBusy = true;
    this.resizePanel().then((): void => {
      this.sizeBusy = false;
      if (this.sizeDirty) {
        this.sizeDirty = false;
        this.applyPanelSize();
      }
    }).catch((err: Error): void => {
      this.sizeBusy = false;
      Log.fail('Panel', 'Größenanpassung fehlgeschlagen', err);
    });
  }

  /** Breite des Bildschirms, Höhe nach Layout (höchstens 60 %), unten am Bildschirmrand ausgerichtet. */
  private async resizePanel(): Promise<void> {
    const panel: inputMethodEngine.Panel | undefined = this.panel;
    if (panel === undefined) {
      return;
    }
    const wanted: number = Math.round(this.rt.state.panelHeightVp * this.density);
    const height: number = Math.min(wanted, Math.floor(this.screenH * MAX_PANEL_SHARE));
    if (this.appliedW === this.screenW && this.appliedH === height) {
      // Dieselbe Größe noch einmal zu setzen, ließe das System Fenster und App unnötig neu anordnen.
      return;
    }
    try {
      await panel.resize(this.screenW, height);
      this.appliedW = this.screenW;
      this.appliedH = height;
    } catch (e) {
      Log.fail('Panel', 'Größe nicht setzbar', e as Error);
      return;
    }
    if (this.moveToFailed) {
      return;
    }
    try {
      await panel.moveTo(0, this.screenH - height);
    } catch (e) {
      // Bei festen Panels kann das System die Lage selbst bestimmen; dann nicht weiter versuchen.
      this.moveToFailed = true;
      Log.fail('Panel', 'Lage nicht setzbar, überlasse sie dem System', e as Error);
    }
  }

  private showPicker(): void {
    try {
      inputMethod.getSetting().showOptionalInputMethods().catch((err: BusinessError): void => {
        Log.fail('Panel', 'Auswahlfenster fehlgeschlagen', err);
      });
    } catch (e) {
      Log.fail('Panel', 'Auswahlfenster nicht verfügbar', e as Error);
    }
  }

  /**
   * Teil 66: Öffnet den Passwort-Tresor des Systems über den Kontext der Tastatur (InputMethodExtensionContext.startAbility, ab API 12).
   * Welche Seite das System annimmt, probiert SystemLauncher der Reihe nach durch (zuletzt die Systemeinstellungen).
   */
  private openPasswordVault(): void {
    const ctx: InputMethodExtensionContext = this.ctx;
    this.launcher.openFirst(passwordVaultTargets(), (target: LaunchTarget): Promise<void> => {
      const want: Want = {
        bundleName: target.bundle,
        abilityName: target.ability
      };
      if (target.uri.length > 0) {
        want.uri = target.uri;
      }
      return ctx.startAbility(want);
    }).catch((err: Error): void => {
      Log.fail('Panel', 'Passwort-Tresor nicht startbar', err);
    });
  }

  private hideKeyboard(): void {
    const controller: inputMethodEngine.KeyboardController | undefined = this.controller;
    if (controller === undefined) {
      return;
    }
    try {
      controller.hide().catch((err: BusinessError): void => {
        Log.fail('Panel', 'Ausblenden fehlgeschlagen', err);
      });
    } catch (e) {
      Log.fail('Panel', 'Ausblenden nicht verfügbar', e as Error);
    }
  }

  /** Das System hat den Untermodus gewechselt (zum Beispiel über die Sprachwahl des Systems). */
  private handleSubtype(id: string): void {
    if (id === this.subtypeSeen) {
      return;
    }
    this.subtypeSeen = id;
    this.rt.settings.setString(SettingKey.LAST_SUBTYPE, id);
    this.rt.actions.showLanguage(id === SUBTYPE_EN ? LANG_EN : LANG_DE);
  }

  /** Die Sprache wurde gewechselt (lange Leertaste): den Untermodus des Systems nachziehen (bestmöglich). */
  private syncSystemSubtype(language: string): void {
    // Steht das System schon im richtigen Untermodus (zum Beispiel, weil es den Wechsel selbst ausgelöst hat), gibt es nichts zu tun.
    const id: string | undefined = subtypeToSwitch(language, this.subtypeSeen);
    if (id === undefined) {
      return;
    }
    this.subtypeSeen = id;
    this.rt.settings.setString(SettingKey.LAST_SUBTYPE, id);
    try {
      const setting = inputMethod.getSetting();
      setting.listCurrentInputMethodSubtype().then((list: Array<InputMethodSubtype>): void => {
        for (let i = 0; i < list.length; i++) {
          if (list[i].id === id) {
            inputMethod.switchCurrentInputMethodSubtype(list[i]).catch((err: BusinessError): void => {
              Log.fail('Panel', 'Untermodus nicht wechselbar', err);
            });
            return;
          }
        }
      }).catch((err: BusinessError): void => {
        Log.fail('Panel', 'Untermodi nicht lesbar', err);
      });
    } catch (e) {
      Log.fail('Panel', 'Untermodus-Abgleich nicht verfügbar', e as Error);
    }
  }
}

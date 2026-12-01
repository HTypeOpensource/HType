# HType – private Tastatur für HarmonyOS (Stand: Phase 5 abgeschlossen)

*English summary: [README.md](README.md). Der Code steht unter der MIT-Lizenz ([LICENSE](LICENSE)); Hinweise zu Daten von Dritten stehen in [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md). Bauanleitung (englisch): [BUILD.md](BUILD.md).*

**Abschluss:** Regressionsliste über alle Phasen, bekannte Grenzen, Wartungshinweise (Wörterbuch, Modellparameter) und Fehlersuche stehen in [ABSCHLUSS.md](ABSCHLUSS.md).

Stand: Phase 1 (Gerüst und Tastatur im Celia-Look), Phase 2 (Wörterbuch, Wortergänzung, Folgewort-Vorhersage, Autokorrektur, Komposita, persönliches Wörterbuch mit Verwaltung in der App, Ausblenden einzelner Vorschläge, Schalter für Vorschläge und Lernen, Messwerte) und Phase 3 (Tippmodell) sind komplett. Teil 7 brachte das Tippmodell (Verteilung der Berührungen je Taste), den Speicher der Berührungspunkte und ein Overlay in der Entwickleranzeige; Teil 8 nutzt die Berührungspunkte für Autokorrektur und Vorschläge (Bayes-Dekodierung mit dem Sprachmodell); Teil 9 passt das Modell an deine Finger an (Lernen beim Schreiben, Kalibrierübung, Zurücksetzen in der App); Teil 10 prüft das Ganze mit einer Simulation im Entwicklermenü und stellt die Konstanten ein. Phase 4 (Wischen) ist komplett: Teil 11 erkennt die Wischgeste und zeichnet die Spur; Teil 12 sucht zum Pfad die passenden Wörter (Index, Formvergleich, Sprachmodell); Teil 13 fügt das beste Wort mit Leerzeichen ein, bietet zwei Alternativen in der Leiste an, nimmt es per Rückschritt zurück und schaltet Wischen standardmäßig ein. Phase 5 (Feinschliff) hat begonnen: Teil 14 bringt die Textbearbeitung (Cursor über die Leertaste, Bearbeitungsfläche mit Pfeilen, Auswahl, Alles, Ausschneiden, Kopieren, Einfügen). Teil 15 bringt den Verlauf der Zwischenablage (20 Einträge, fixieren, löschen, nach einer Stunde automatisch gelöscht), der sich über den Einfügen-Knopf des Systems füllt. Teil 16 bringt die Emoji-Ebene (neun Kategorien und „Zuletzt benutzt“, Suche nach deutschen und englischen Namen, Hauttöne, ganze Emoji beim Löschen), mit den Daten aus einer Datei in der App und ohne Bilddateien. Teil 17 bringt zwei Sprachen zugleich: Die Vorschläge, die Autokorrektur und das Wischen folgen der Sprache der letzten Wörter, bei der Ergänzung kommen Treffer der anderen Sprache dazu, und die Sprache der Tastatur wechselt auch mit langem Druck auf die Leertaste. Teil 18 prüft die Spracheingabe und baut sie bewusst nicht: Es gibt keine Mikrofon-Taste, die Tastatur verlangt weiterhin nur die Berechtigung für die Vibration. Teil 19 bringt das Erscheinungsbild: Darstellung (Automatisch, Hell, Dunkel), Glas-Stärke, Akzentfarbe, Tastenrand, Einhandmodus (nur Handy) sowie Vibration und einen Tastenton in je drei Stufen, alle in den Tastatur-Einstellungen und sofort wirksam. Teil 20 bringt die Einstellungs-App: Die App „HType“ hat vier Reiter (Start, Tastatur, Datenschutz, Mehr) und Seiten für Sprachen und Layout, Eingabe, Erscheinungsbild, eigenes Wörterbuch, Tippgenauigkeit, Entwickler sowie Info und Lizenzen; Änderungen gelten in der Tastatur sofort, und alle persönlichen Daten lassen sich sichern, einlesen und löschen.

Paket: `de.privat.tasta` · Modul `entry` · Stage-Modell · ArkTS · Mindest-API 23 (HarmonyOS 6.1.0)

## Projekt öffnen

1. DevEco Studio: *File → Open* und den Ordner `Tasta` wählen. Warten, bis die Synchronisierung fertig ist.
2. *File → Project Structure → Signing Configs*: „Automatically generate signature“ (nur Debug-Signierung, keine AppGallery).
3. Gerät per USB oder Funk verbinden, Modul `entry` wählen, *Run*.
4. In der App „HType“ die Schritte 1 und 2 ausführen (Tastatur einschalten, HType auswählen), danach in den Testfeldern tippen.

**Falls DevEco die Gerüstdateien beanstandet** (Meldung zu `modelVersion`, hvigor oder SDK): `build-profile.json5`, `oh-package.json5`, `hvigor/hvigor-config.json5` und die `hvigorfile.ts`-Dateien sind ungeprüfte Vorgaben. Dann in DevEco ein neues Projekt „Empty Ability“ (Stage-Modell, Paketname `de.privat.tasta`, Modul `entry`, API 23) anlegen, dessen Standarddateien `entry/src/main/ets`, `entry/src/main/resources` und `AppScope` löschen und stattdessen `AppScope/` sowie `entry/src/main/` aus diesem Ordner hineinkopieren (`module.json5` ersetzen).

## Aufbau

```
AppScope/                        Paketangaben, App-Symbol (mehrschichtig)
entry/src/main/
  module.json5                   IntroAbility (App) und KeyboardService (Tastatur)
  ets/common/                    Log, Symbole, Fensterdaten, Uhr
  ets/keyboard/                  Kern der Tastatur
    KeyboardService.ets          Einstiegspunkt der Tastaturerweiterung
    ImeController.ets            Panel, Eingabesitzung, Anzeige, Untermodus
    KeyboardRuntime.ets          gemeinsame Instanz von Zustand, Engine, Aktionen
    KeyboardState.ets            Anzeigezustand (State Management V2)
    KeyboardSettings.ets         Einstellungen der Tastatur im Speicher; liest und schreibt die gemeinsame Datei (Teil 20)
    SettingsStore.ets            gemeinsame Einstellungsdatei von App und Tastatur: atomares Schreiben, Lesen, Standardwerte, Löschvermerk (Teil 20)
    SettingsWatcher.ets          prüft bei offenem Feld jede Sekunde, ob die App etwas geändert hat (Teil 20); misst nebenbei Blockaden der Tastatur (Teil 32)
    SubtypeSync.ets              entscheidet, ob beim Sprachwechsel der Untermodus des Systems gesetzt werden muss (Teil 32)
    CursorPilot.ets              führt Cursorschritte so aus, dass langsame Felder (EasyAbroad, Droitong) nicht nachlaufen (Teil 24, neu gebaut in Teil 33)
    guard/                       Fehlerschutz (Teil 29, überarbeitet in Teil 32)
      Safe.ets                   Fehlergrenze um Rückrufe des Systems, Berührungen und alle Zeitgeber der Tastatur (Teil 32)
      CrashGuard.ets             nimmt die Fehler entgegen (Safe und errorManager), vermerkt sie und räumt Berührungen und Anzeigen ab
      CrashLog.ets               der letzte Fehler als kleine Datei fehler.json (nur Meldung und Zeit, nie getippter Text)
      RunLog.ets                 Lebenslauf lauf.json: Starts, Enden ohne sauberes Ende, Blockaden (Teil 32)
    DevStatsFile.ets             schreibt die Messwerte als Datei, damit die App sie anzeigen kann; nie Text (Teil 20)
    InputEngine.ets              schreibt in das Feld, spiegelt das Textende
    KeyActions.ets               Bedeutung der Tasten, Umschalter, Auto-Großschreibung
    TouchRouter.ets              Berührungen, Gleiten, Langdruck, Löschen mit Wiederholung, Cursor über die Leertaste (Teil 14), Sprachwechsel mit langem Druck auf die Leertaste (Teil 17)
    KeyRepeater.ets              Wiederholung gehaltener Pfeiltasten der Bearbeitungsfläche (Teil 14)
    Haptics.ets                  Rückmeldung beim Tastendruck: Vibration in drei Stufen und Tastenton (Teil 19)
    Metrics.ets                  Messwerte (Tastenreaktion, Rechenzeit und Verzögerung der Vorschläge), nie Text
    predict/                     Wörterbuch und Vorhersage (Teil 4)
      Dictionary.ets             Leser für das Format TDB1, Präfixsuche, häufigste Einträge, Folgewörter
      DictionaryLoader.ets       lädt ein Wörterbuch in kleinen Schritten (die Oberfläche bleibt frei)
      DictionaryStore.ets        liest dict_de.tdb und dict_en.tdb (und beim ersten Gebrauch dict_ar.tdb) aus resources/rawfile
      WordContext.ets            angefangenes Wort, Vorgängerwort, Satzanfang, Groß-/Kleinschreibung
      Suggester.ets              wählt die drei besten Vorschläge
      LanguageDetector.ets       erkennt die Sprache der letzten Wörter (Deutsch oder Englisch), merkt sich den Stand beim Sprachwechsel (Teil 17)
      BilingualSuggester.ets     mischt die Vorschläge beider Wörterbücher beim Vollenden eines Wortes (Teil 17)
      Scoring.ets                Wahrscheinlichkeit eines Wortes nach Vorgänger (gemeinsam für Vorschläge und Korrektur)
      Variants.ets               alle Schreibweisen eines Schlüssels
      AutocorrectLevel.ets       Stärke der Autokorrektur (aus, mild, normal, stark)
      EditCosts.ets              Kosten von Tippfehlern (Nachbartasten, Vertauschung, doppelte Buchstaben)
      Corrector.ets              sucht Korrekturen im Wörterbuch (Suche im Präfixbaum mit Abstandstabelle)
      TouchCosts.ets             Tauschkosten aus den Berührungspunkten (Teil 8)
      TouchDecoder.ets           Strahlsuche über Wortanfänge mit Berührungsangaben (Teil 8)
      KeyGroups.ets              Hilfen für Gruppen gleicher Buchstaben im sortierten Wörterbuch (Teil 8)
      NextLetters.ets            Verteilung des nächsten Buchstabens aus dem Wörterbuch (Teil 8)
      Compounds.ets              erkennt deutsche Zusammensetzungen, damit sie nicht „korrigiert“ werden
      PersonalDictionary.ets     eigene Wörter, Wortpaare und ausgeblendete Wörter, Lernen, Export und Import als JSON
      PersonalStorage.ets        Datei personal.json im privaten Bereich der App
    DevSimulation.ets            Steuerung der Simulation im Entwicklermenü (in Scheiben, Teil 10)
    touch/                       Tippmodell (Teil 7 bis 10)
      TouchModel.ets             Normalverteilung je Taste, Wahrscheinlichkeit jeder Taste für einen Berührungspunkt
      TouchEvidence.ets          Berührungsangaben des Wortes je Stelle: getippte Taste und Alternativen mit Anteil (Teil 8)
      TouchTrail.ets             rohe Berührungspunkte des angefangenen Wortes
      TouchView.ets              Daten für das Overlay (Punkte, Marken mit Prozent)
      TouchAdaptation.ets        Versatz je Taste und Haltung, Lernen beim Schreiben, Datei touch.json (Teil 9)
      TouchSimulation.ets        vier simulierte Tipper, drei Bedingungen, Kennzahlen (Teil 10)
    swipe/                       Wischen (Teil 11 bis 13)
      SwipePath.ets              Rohpunkte eines Wischens, Abtasten in festen Abständen, Glätten, 64 gleiche Abtastpunkte
      SwipeGate.ets              entscheidet nach Strecke, Zeit und Tasten, ob eine Berührung Tippen oder Wischen ist
      SwipeResult.ets            Auswertung nach dem Loslassen: Tasten entlang des Pfads, Start- und Endtaste
      SwipeTrail.ets             sichtbare Spur (letzte 240 vp) mit Rückrufen für die Oberfläche
      TrailRuns.ets              teilt die Spur in Stücke gleicher Breite und Deckkraft (wenige Striche je Neuzeichnung)
      LetterFold.ets             Wort → Tastenfolge a–z (ä→a, ß→s, Akzente, doppelte Buchstaben zusammengefasst) (Teil 12)
      SwipeLexicon.ets           Index der Wörterbuchwörter nach erstem und letztem Buchstaben (676 Fächer), Aufbau in Schritten
      SwipeKeys.ets              Mitten der 26 Buchstabentasten und Tastenabstände des aktuellen Bretts
      SwipeQuery.ets             Pfad in Tastenabständen: Start-/Endtasten, billige Prüfung, Formvergleich (DTW im Band)
      SwipeMatcher.ets           Kandidatensuche: Vorfilter, Sprachmodell, Formvergleich, Kosten, Anteile der besten acht
      SwipeSearch.ets            Fassade für KeyActions: baut den Index im Hintergrund, meldet BUILDING/READY/NO_DICTIONARY
      SwipeInsert.ets            Abstand vor dem Wort, Schreibweise, die drei Wörter für die Leiste, Merkzettel zum letzten Wischen (Teil 13)
    clip/                        Verlauf der Zwischenablage (Teil 15)
      ClipboardHistory.ets       Modell: 20 Einträge, bis zu 10 fixiert, Ablauf nach einer Stunde, keine Doppelten (ohne Oberfläche, Datei, Uhr)
      ClipboardStorage.ets       sichert nur die fixierten Einträge in clips.json; bemerkt, wenn die App die Datei ändert
      ClipboardController.ets    Bedeutung der Bedienung: öffnen, übernehmen, einfügen, fixieren, löschen; sperrt private Felder
      ClipboardReader.ets        die einzige Stelle, die die Zwischenablage liest (mit Zugriff selbst, sonst nach dem Einfügen-Knopf des Systems); hört auf „geändert“
      ClipOffer.ets              das Angebot „Einfügen: …“ in der Leiste (Teil 29): Modi TEXT/BUTTON/FAILED/CODE, fünf Minuten, Wettlauf-Schutz, ohne Oberfläche
      ClipSeenFile.ets           merkt den zuletzt gesehenen Änderungszähler (clipseen.txt) über Neustarts des Tastaturprozesses
      CodeDetector.ets           holt einen Bestätigungscode (4 bis 8 Ziffern) aus kopiertem Text, ohne reguläre Ausdrücke (Teil 34)
    email/                       E-Mail-Gedächtnis und Domain-Vorschläge (Teil 30)
      EmailMemory.ets            erkennt Adressen, merkt bis zu 30 mit Zähler und letzter Nutzung, Datei emails.json, Sicherung, Löschen
      EmailSuggest.ets           die Vorschläge der Leiste: gemerkte Adressen nach Anfang, Domains nach „@“ (eigene zuerst, dann 27 gängige)
    sms/                         SMS-Bestätigungscodes direkt aus dem Systemereignis (Teil 35, Versuch)
      SmsPayload.ets             liest die Parameter des Ereignisses in jeder denkbaren Form (Zahlenliste, Hex-Text, Text), SmsCodeReader, Bericht ohne Inhalt
      SmsCodeWatcher.ets         abonniert „SMS empfangen“ (commonEventManager), lässt das System das Rohformat lesen (sms.createMessage), reicht den Code an die Leiste
      SmsPermission.ets          prüft und erfragt `ohos.permission.RECEIVE_SMS` (Frage in der App, nicht in der Tastatur)
    emoji/                       Emoji-Ebene (Teil 16)
      EmojiText.ets              Vergleichsform für die Suche (klein, ohne Umlautpunkte und Akzente, ß = ss)
      EmojiCatalog.ets           Kategorien, Zellen mit Hautton-Vorlage, Katalog, Suche mit Rangfolge, Leser der Datei emoji_de.txt
      EmojiRecent.ets            „Zuletzt benutzt“ (32) und gewählter Hautton, Ablage in emoji.json
      EmojiController.ets        Bedeutung der Bedienung: öffnen, Reiter, Hautton, Suche, einfügen; lädt die Daten erst beim ersten Öffnen
    look/                        Erscheinungsbild (Teil 19)
      Appearance.ets             Stufen und Werte ohne Oberfläche: Darstellung, Glas, Tastenrand, Einhandmodus, Vibration, Ton, sieben Akzentfarben
      LookActions.ets            prüft, speichert und setzt eine Einstellung des Erscheinungsbilds (eine Stelle für Schnelleinstellungen und Einhand-Knöpfe)
    feedback/                    Tastenton (Teil 19)
      ClickWave.ets              erzeugt den Klick als WAV im Speicher (kurze, abklingende Schwingung, 26 ms)
      KeySound.ets               schreibt den Klick einmal in den Cache und spielt ihn mit SoundPool ab; bei Fehlern schaltet er sich still ab
    layout/                      Tastenmodell, Layouts (DE/EN, Symbole, Zahlen, Telefon), Tastenfläche
    ui/                          Tastenkappe, Symbole, Vorschlagsleiste, Schnelleinstellungen, Vorschau, Overlay des Tippmodells,
                                 SwipeLayer.ets = Glas-Spur beim Wischen (Canvas), EditPanel.ets = Bearbeitungsfläche (Teil 14),
                                 ClipboardPanel.ets = Verlauf der Zwischenablage mit Einfügen-Knopf (Teil 15),
                                 EmojiPanel.ets = Emoji-Fläche, EmojiSearchBar.ets = Leiste während der Emoji-Suche (Teil 16),
                                 ThemeBridge.ets = Darstellung und Weichzeichner für ArkUI, OneHandStrip.ets = Knöpfe neben der schmalen Tastatur (Teil 19)
    pages/KeyboardPage.ets       Oberfläche des Panels
  ets/dictionary/                Verwaltung des eigenen Wörterbuchs in der App
    DictionaryModel.ets          Liste, Suche, Löschen, Wiederanzeigen, Zurücksetzen, Export/Import als Text
    UserFiles.ets                Speichern und Öffnen über den Dateimanager des Systems (DocumentViewPicker); auch für die Sicherungsdatei (Teil 20)
  ets/adaptation/                Kalibrierübung und Übersicht der gelernten Werte in der App
    AdaptModel.ets              Übung (jede Buchstabentaste zweimal), Ergebnisansicht, Zurücksetzen (Teil 9)
  ets/introability/              IntroAbility lädt pages/SettingsPage (Teil 20; vorher Einführungsseite)
  ets/pages/                     SettingsPage.ets = Einstieg der App: Titelleiste, schwebende Tab-Leiste, Seitenzuordnung (Teil 20);
                                 DictionaryPage.ets = Seite „Eigenes Wörterbuch“, TouchAdaptPage.ets = Seite „Tippgenauigkeit“
  ets/settings/                  Logik der Einstellungs-App ohne Oberfläche (Teil 20)
    SettingsModel.ets            Zustand der Einstellungsseiten, schreibt in die gemeinsame Datei
    PrivacyModel.ets             Bestand der Daten, Sichern, Einlesen, Löschen, Einstellungen zurücksetzen
    ClipPermission.ets           fragt den Zugriff auf die Zwischenablage an (Dialog, dann Berechtigungsseite; Teil 29)
    DataBackup.ets               Format der Sicherungsdatei (alle persönlichen Dateien in einer JSON-Datei), Prüfung beim Einlesen
    DeveloperModel.ets           liest die Messwerte der Tastatur aus der Datei
    DisplayText.ets              Zahlen, Zeit und Größen als deutscher Text (09.11.2026, 07:05; 1 Eintrag · 812 Byte), Ziele der Messwerte
  ets/settings/ui/               Oberfläche der Einstellungs-App (Teil 20)
    Chrome.ets                   SettingsFrame (Seitenrahmen mit großem Titel), TabBody; HdsNavDestination oder NavDestination
    Material.ets                 einzige Stelle mit hdsMaterial (Material der schwebenden Tab-Leiste)
    SettingsNav.ets              Pfadnamen der Seiten und der gemeinsame NavPathStack
    Rows.ets                     Gruppen, Karten und Zeilen (Schalter, Auswahl, Stufen, Navigation, Info, Aktion)
    Prompts.ets                  Hinweis (Toast) und Rückfrage vor dem Löschen
    StartTab.ets, KeyboardTab.ets, PrivacyTab.ets, MoreTab.ets   die vier Reiter
    LanguagePage.ets, InputPage.ets, AppearancePage.ets, DeveloperPage.ets, AboutPage.ets   die Seiten
  resources/                     Texte (Deutsch), Farben (hell und dunkel), Profile
  resources/rawfile/             dict_de.tdb, dict_en.tdb, dict_ar.tdb (echte Wörterbücher, Teil 27, gebaut mit tools/paket),
                                 emoji_de.txt (1871 Emoji mit deutschen und englischen Namen, erzeugt mit tools/build_emoji.py)
tools/
  build_dict.mjs                 baut und prüft Wörterbuchdateien (Node.js, ohne Zusatzpakete)
  paket/bauen.mjs                baut ein Wörterbuch aus Wortliste, Sätzen und Baumbanken (Teil 27); paket/bauen_alle.sh: alle drei Sprachen
  fetch_corpus.mjs               älterer Weg: lädt Leipzig-Korpora, entpackt die Satzdateien und ruft build_dict.mjs auf
  data/                          Wortlisten von Hand (nur für den älteren Weg und für Tests)
  build_emoji.py                 erzeugt emoji_de.txt aus den Emoji-Namen der GTK-3-Ressourcen (Python 3 mit PyGObject)
  README.md                      Anleitung für echte Daten (Leipzig Corpora Collection, CC BY) und für die Emoji-Datei
```

## Vorschläge (Teil 4)

- Die Leiste über den Tasten zeigt drei Felder. In der Mitte steht der beste Vorschlag, links der zweite, rechts der dritte.
- Während du ein Wort tippst, werden Wörter vorgeschlagen, die so beginnen (nach Häufigkeit, bei bekanntem Vorgängerwort mit dem Gewicht „folgt häufig auf …“). Tippen auf einen Vorschlag ersetzt das angefangene Wort und hängt ein Leerzeichen an. Ein Satzzeichen direkt danach nimmt dieses Leerzeichen wieder zurück.
- Nach einem Leerzeichen werden Folgewörter angeboten, am Satzanfang und im leeren Feld die üblichen Satzanfänge.
- In Passwort-, Zahlen-, Telefon-, E-Mail- und URL-Feldern gibt es nie Vorschläge, und es wird nichts gelesen. Auf der Symbol-Ebene ebenfalls nicht.
- Ist in einem Feld schon Text vorhanden oder wurde der Cursor von außen bewegt, wird kein Wort ergänzt, bis ein Leerzeichen oder Satzzeichen getippt wurde. Grund: Die Tastatur sieht nur den Text vor dem Cursor; stünde der Cursor mitten in einem Wort, bliebe dessen Rest nach dem Ersetzen stehen.
- Die Wörterbücher entstehen offline mit `tools/paket/bauen.mjs` (Teil 27). Die mitgelieferten Dateien sind echte Wörterbücher mit 208 000 deutschen, 129 000 englischen und 108 000 arabischen Einträgen.

## Autokorrektur und eigenes Wörterbuch (Teil 5)

- **Wann korrigiert wird:** Ein unbekanntes Wort wird ersetzt, sobald du ein Leerzeichen oder `.` `,` `!` `?` `;` `)` `]` tippst. Nicht bei Enter, `:` oder Anführungszeichen. „dsa “ wird zu „das “, im englischen Modus wird „teh “ zu „the “.
- **Rückschritt nimmt die Korrektur zurück:** Das Original steht wieder da (ohne das Leerzeichen), und das Wort wird beim nächsten Mal nicht mehr korrigiert. Das zählt als Bestätigung; tippst du das Wort danach noch einmal, gilt es als eigenes Wort.
- **Anzeige:** Gibt es für ein unbekanntes Wort keine Ergänzung, zeigt die Mitte den Korrekturvorschlag. Wird er beim Leerzeichen automatisch eingesetzt, steht links das Getippte in Anführungszeichen. Tippen darauf behält die Schreibweise und lernt sie sofort.
- **Stärke:** in den Schnelleinstellungen („Autokorrektur“: Aus, Mild, Normal, Stark). „Aus“ zeigt die Korrektur nur als Vorschlag.
- **Was nie korrigiert wird:** Wörter mit Ziffern, Akzenten oder Sonderzeichen, Wörter in GROSSBUCHSTABEN, Wörter mit Großbuchstaben mitten im Wort (iPhone), Teile von Adressen (hinter `@`, `/`, `-`, `#`, Punkt; `www`, `http`), Wörter, die in einem der beiden Wörterbücher stehen, deutsche Zusammensetzungen aus bekannten Wörtern (Haustür, Arbeitszeit, Wohnungsschlüssel) und eigene Wörter.
- **Eigenes Wörterbuch:** Wörter und Wortpaare, die du oft tippst, werden gezählt. Ab drei Verwendungen gilt ein Wort als eigenes Wort: Es wird nicht mehr korrigiert, als Ergänzung vorgeschlagen und beeinflusst die Folgewörter. Die Daten liegen nur in der Datei `personal.json` im privaten Bereich der App. In Passwort-, Zahlen-, Telefon-, E-Mail- und URL-Feldern wird nichts gelernt, gelesen oder vorgeschlagen. Das Protokoll enthält nie getippten Text. Gezählt wird jedes getippte Wort aus Buchstaben, nicht nur die gelernten (sonst gäbe es keine Häufigkeiten und Wortpaare); die Datei und der Export enthalten daher auch diese Wörter, nie aber Zahlen, Teile von Adressen (hinter `@`, `/`, `-`, `#` oder einem Punkt) oder Eingaben aus den gesperrten Feldern.
- Verwalten, löschen, sichern und zurücksetzen kannst du das Wörterbuch seit Teil 6 in der App (siehe unten).

## Vorschläge ausblenden, Schalter, Messwerte und Wörterbuch-Seite (Teil 6)

- **Vorschlag dauerhaft ausblenden:** Ein Vorschlagsfeld lange (gut eine halbe Sekunde) gedrückt halten. Das Wort erscheint danach weder als Ergänzung noch als Korrektur. Gilt für alle Schreibweisen des Wortes, auch ohne Lernen. Das „Getippte“ in Anführungszeichen (links) lässt sich nicht ausblenden. Zurückholen geht in der App unter „Eigenes Wörterbuch → Ausgeblendet“.
- **Schnelleinstellungen:** „Vorschläge anzeigen“ leert die Leiste; die Autokorrektur arbeitet weiter nach ihrer eigenen Stufe. „Aus meinem Schreiben lernen“ stoppt das Zählen und Lernen vollständig; bereits Gelerntes bleibt, bis du es löschst. Ausblenden bleibt auch ohne Lernen gespeichert.
- **Verzögerte Vorschläge:** Die Tasten werden zuerst behandelt, die Vorschläge folgen einen Wimpernschlag später (Ziel: 95 % höchstens 30 ms nach dem Tastendruck). Mehrere schnelle Tasten ergeben nur eine Berechnung. Tippst du ein Feld an, das sich inzwischen geändert hat, wird die Aktion verworfen statt falsch angewendet.
- **Entwickleranzeige:** Schnelleinstellungen → „Entwickleranzeige“. Zeigt Mittel, 95-%-Wert und Maximum für Tastenreaktion, Rechenzeit der Vorschläge und Verzögerung, dazu „Ziel erreicht/verfehlt“. Mit „Aktualisieren“ neu lesen, mit „Zurücksetzen“ leeren. Gemessen wird nur Zeit im Code, nie Text; die Zeit bis zum Zeichnen ist nicht enthalten.
- **Seite „Eigenes Wörterbuch“ (in der App, Karte unter den Testfeldern):**
  - Liste der gelernten Wörter mit Zahl der Eingaben, Suche, „Löschen“ je Zeile; Liste der ausgeblendeten Wörter mit „Wieder anzeigen“. Angezeigt werden höchstens 300 Zeilen je Liste (Suche nutzen).
  - **Sichern:** schreibt `tasta-woerterbuch.json` über den Dateimanager an einen Ort deiner Wahl. **Einlesen:** liest eine solche Datei und führt sie mit dem Vorhandenen zusammen (höchstens 4 MiB). **Alles löschen** fragt vorher nach und löscht Wörter, Wortpaare und Ausgeblendetes.
  - Format: `{"format":"tasta-personal","version":1,"words":[…],"pairs":[…],"hidden":[…]}`. Dateien aus Teil 5 (ohne `hidden`) bleiben lesbar.
  - Änderungen in der App gelten in der Tastatur ab dem nächsten Eingabefeld (Tastatur und App teilen sich dieselbe Datei `personal.json`).

**Test, ob App und Tastatur dieselbe Datei sehen:** In einem Testfeld ein unbekanntes Wort dreimal tippen (jeweils mit Leerzeichen), dann in der App „Eigenes Wörterbuch“ öffnen. Steht das Wort in der Liste, ist alles in Ordnung. Bleibt die Liste leer, obwohl die Tastatur das Wort nicht mehr korrigiert, liegen die Dateien in verschiedenen Ordnern; dann bitte melden (Abhilfe: gemeinsamer Speicherort über ein anderes Verfahren).

## Tippmodell und Overlay (Phase 3, Teil 7)

- **Modell:** Für jede Taste gibt es eine zweidimensionale Normalverteilung der Berührungen (Mittelpunkt plus Versatz, Streuung je Achse, ohne Kopplung). Die Anfangsstreuung ist 30 % des Tastenmaßes, begrenzt auf 5 bis 13 vp, weil die Ungenauigkeit des Fingers nicht mit der Tastenbreite wächst. Der Versatz ist zuerst 0; die Anpassung an dich kommt in Teil 9. Aus den Verteilungen folgt für jeden Berührungspunkt die Wahrscheinlichkeit jeder Taste (gleiche Vorwahrscheinlichkeit; das Sprachmodell kommt in Teil 8).
- **Berührungspunkt:** Es zählt die Stelle, an der der Finger aufsetzt. Ist der Finger auf eine andere Taste geglitten, zählt die Stelle beim Anheben, weil sie die Taste bestimmt.
- **Speicher:** Die Spur hält die Punkte der letzten Zeichen des Wortes (höchstens 48). Sie wird bei Leerzeichen, Satzzeichen, Enter, Ebenenwechsel, Sprachwechsel, Vorschlag und neuem Feld geleert; Rückschritt nimmt den letzten Punkt heraus. Zeichen aus der Alternativenleiste stehen ohne Punkt in der Spur. Wer die Spur benutzt, prüft mit `forWord`, ob sie zum Wort im Feld passt; passt sie nicht oder gehört sie zu einer älteren Tastenfläche, wird sie ignoriert.
- **Overlay:** Schnelleinstellungen → „Entwickleranzeige“ einschalten → „Tippmodell-Anzeige“ einschalten. Danach zeigt die Tastatur die Berührungspunkte des Wortes (der letzte größer) und rahmt die drei wahrscheinlichsten Tasten des letzten Tippens mit ihrem Prozentwert. Tasten unter 0,1 % werden weggelassen. Ausgeschaltet kostet das Overlay nichts.
- **Wirkung:** Das Tippmodell ändert nie, welches Zeichen im Feld landet; die Taste bleibt die, die unter dem Finger lag. Seit Teil 8 nutzen Vorschläge und Autokorrektur die Berührungspunkte (siehe unten).

**Test:** In einem Testfeld bei eingeschaltetem Overlay „wer“ tippen, das „e“ dabei knapp neben die Grenze zum „r“ setzen. Das Overlay zeigt an den beiden Tasten plausible Prozentwerte (genau auf der Grenze 50 zu 50, wenige vp daneben etwa 70 zu 30 bis 85 zu 15).

## Dekodierung: Berührung und Sprachmodell (Phase 3, Teil 8)

- **Idee:** Wer „wer“ tippt und das „e“ auf die Grenze zum „r“ setzt, hat vielleicht „wrr“ im Feld, meinte aber „wer“. Die Tastatur wägt jetzt ab: Wie wahrscheinlich ist ein Wort laut Wörterbuch und Vorgängerwort, und wie wahrscheinlich ist es, dass dein Finger an diesen Stellen so aufgesetzt hat, wenn du dieses Wort meinst. Beides zusammen entscheidet (Bayes).
- **Berührungsangaben (`TouchEvidence`):** Aus den Berührungspunkten des Wortes entsteht für jede Stelle der Anteil jeder Buchstabentaste (nur Buchstaben, Anteile zusammen 1). Alternativen zur getippten Taste sind Tasten mit mindestens 2 % Anteil. Stellen ohne Punkt (Alternativenleiste, Vorschlag) haben keine Angaben und behalten die festen Kosten.
- **Autokorrektur (`TouchCosts`):** Der Tausch einer getippten Taste gegen eine andere kostet so viel, wie die Berührung die andere Taste unwahrscheinlicher macht (in Kosteneinheiten der Autokorrektur, begrenzt auf die Kosten eines beliebigen Tauschs). Ein Punkt genau auf der Grenze macht den Tausch fast kostenlos, ein Punkt in der Tastenmitte macht ihn teuer. Ein vergessener Umlaut bleibt billig. Die Stufen „mild“, „normal“ und „stark“ gewichten die Berührung über ihr eigenes Gewicht.
- **Vorschläge (`TouchDecoder`):** Beginnt das getippte Wort mit einem Anfang, der Wörter hat, suchen Vorschläge zusätzlich Anfänge, die die Berührungspunkte plausibel machen (Strahlsuche mit Breite 8, höchstens 4 Alternativen). Ihre Wörter werden mit einem Faktor aus den Berührungskosten abgewertet. Hat der getippte Anfang keine Wörter, bleibt die Korrektur zuständig, damit die Anzeige des Getippten in Anführungszeichen unverändert bleibt.
- **Nächster Buchstabe (`NextLetters`):** Aus dem Wörterbuch folgt die Verteilung des nächsten Buchstabens nach dem bisherigen Anfang; zusammen mit dem Anteil der Berührung ergibt sich die wahrscheinlichste Taste. Das wird nur in der Entwickleranzeige gebraucht und ändert die Taste im Feld nicht.
- **Overlay:** Mit der Tippmodell-Anzeige zeigt ein schmaler Streifen am unteren Rand der Vorschlagsleiste „Wort … · Taste …“: die besten Wörter mit Prozent und die wahrscheinlichsten Tasten für die letzte Berührung, nach Berührung und Sprachmodell zusammen.
- **Leertaste:** Die Spur wird erst nach der Korrektur geleert, damit die Korrektur beim Leerzeichen die Berührungspunkte noch sieht.

**Test:** Entwickleranzeige und Tippmodell-Anzeige einschalten, in einem Testfeld nach einem Wort und Leerzeichen „wer“ tippen und das „e“ auf die Grenze zum „r“ setzen, also „wrr“ im Feld. Dann Leerzeichen: Steht danach „wer “ im Feld, hat die Berührung gewirkt. In der Mitte der Vorschlagsleiste steht bis dahin „wer“. Zum Gegentest „wer“ mit Tipps in der Tastenmitte: nichts ändert sich, „wer“ ist ein bekanntes Wort. Wörter, die das Wörterbuch kennt, werden nie ersetzt, auch wenn die Berührung etwas anderes nahelegt.

## Anpassung an deine Finger (Phase 3, Teil 9)

- **Idee:** Jeder trifft die Tasten etwas anders (Daumen, Hand, Haltung). HType schätzt für jede Buchstabentaste den Versatz zwischen Tastenmitte und dem Punkt, an dem dein Finger sie trifft, und verschiebt die Verteilung des Tippmodells entsprechend. Es gibt vier getrennte Schätzungen: Handy und Tablet, jeweils hochkant und quer.
- **Lernen beim Schreiben:** Die Berührungen eines Wortes gelten erst, wenn du das Wort stehen lässt (Leertaste ohne Korrektur-Rücknahme). Ein Rückschritt direkt danach verwirft sie. In Passwort-, Zahlen-, E-Mail- und Webadress-Feldern, in Feldern ohne Feldtyp und bei ausgeschaltetem Lernen geschieht nichts. Schalter: App → „Tippgenauigkeit“ → „Beim Schreiben anpassen“.
- **Kalibrierübung:** App → „Tippgenauigkeit“ → „Übung starten“. Jede Buchstabentaste kommt zweimal in zufälliger Reihenfolge dran; die Berührung zählt für die markierte Taste, auch wenn der Finger daneben landet. Die Übung ersetzt die Werte der Haltung, in der das Gerät gerade gehalten wird.
- **Zurücksetzen:** „Alles zurücksetzen“ löscht die Werte aller vier Haltungen; danach zählt wieder genau die Tastenmitte.
- **Speicher:** Die Datei `touch.json` im privaten Bereich der App (Format `tasta-touch`, Version 1). Gespeichert werden je Taste nur Summen von Abständen zur Tastenmitte und Gewichte, nie Text. Die Tastatur schreibt beim Ende eines Eingabefeldes und liest beim nächsten Feld neu, falls die App sie geändert hat.
- **Vorsicht gegen Zufall:** Eine Taste mit wenigen Berührungen folgt dem gemeinsamen Versatz aller Tasten (`KEY_PRIOR` = 16), ein Versatz überschreitet nie 30 % des Tastenmaßes und nie 12 vp, Berührungen weiter als 75 % des Tastenmaßes von der Mitte zählen nicht, alte Berührungen verlieren langsam an Gewicht (`DECAY` = 0,995).

**Test:** App → „Tippgenauigkeit“ → Übung machen. Unter „Gelernte Werte“ stehen Berührungen und mittlerer Versatz in Millimetern. „Alles zurücksetzen“ bringt „Noch keine Werte“ zurück.

## Simulation im Entwicklermenü (Phase 3, Teil 10)

- **Wo:** Schnelleinstellungen → „Entwickleranzeige“ einschalten → nach unten scrollen zu „Simulation: Tippmodell“ → „Simulation starten“.
- **Was:** Vier simulierte Tipper (sorgfältig, normal, ungenau, Daumen-Versatz) schreiben je 1000 Wörter aus dem Wörterbuch (häufige Wörter öfter) mit zufällig danebenliegenden Fingern. Dieselben Berührungen laufen dreimal durch Vorschläge und Autokorrektur: ohne Tippmodell, mit Tippmodell und mit Tippmodell samt Versatz aus einer simulierten Übung. Die Tastatur und deine gelernten Daten bleiben unberührt (eigenes Tastenfeld, eigene Modelle, leeres persönliches Wörterbuch, keine Messwerte).
- **Wie:** Der Zufall ist festgelegt (Startwert 20260601), jeder Lauf liefert dieselben Zahlen. Die Rechnung läuft in kleinen Scheiben mit Pausen dazwischen, damit die Oberfläche bedienbar bleibt; Schließen der Einstellungen bricht ab. Gilt die Autokorrektur-Stufe „Aus“, rechnet die Simulation mit „Normal“.
- **Kennzahlen je Tipper und Bedingung:** Wortfehlerrate, richtig korrigierte Tippfehler, falsch korrigierte Wörter, Wort in der Vorschlagsleiste nach Tippfehler, Wort in der Leiste bei halbem Wort mit Fehler beziehungsweise ohne Fehler (Gegenprobe), richtig erkannte Tasten, Anzahl besser/schlechter gewordener Wörter.
- **Eingestellt mit der Simulation:** `TOUCH_COST_SCALE` 8 → 10, `KEY_PRIOR` 6 → 16; `SIGMA_FACTOR` (0,3), `TOUCH_WEIGHT` (1), `BEAM_WIDTH` (8) und die übrigen Werte blieben, weil der Bereich um sie flach ist.
- **Referenzwerte** (Handy 360×780 vp hochkant, Deutsch, Stufe „Normal“, Platzhalterwörterbuch), Wortfehlerrate ohne / Tippmodell / angepasst: sorgfältig 0,4 / 0,3 / 0,3 %, normal 2,8 / 1,4 / 1,4 %, ungenau 7,9 / 6,0 / 6,0 %, Daumen 5,3 / 3,6 / 3,5 %.

**Test:** Simulation starten, am Ende „Rechenzeit insgesamt“ notieren, „Noch einmal“ muss identische Zahlen liefern.

## Wischen: Erkennung und Spur (Phase 4, Teil 11)

- **Schalter:** Schnelleinstellungen → „Wischen über die Buchstaben“. Seit Teil 13 standardmäßig **an** (in Teil 11 und 12 war es aus, weil noch keine Wörter eingefügt wurden). In Passwort-, Zahlen-, Telefon-, E-Mail-, Adress- und Benutzernamenfeldern sowie auf der Symbol- und Zahlenebene ist Wischen immer aus.
- **Tippen oder Wischen:** Jede Berührung, die auf einer Buchstabentaste beginnt, bleibt ein Tippen, solange sich der Finger weniger als 14 vp bewegt (Zittern, Rutschen). Danach ist es ein Wischen, sobald der Finger innerhalb von 800 ms mindestens 36 vp zurückgelegt und mindestens drei verschiedene Buchstabentasten berührt hat. Wer nach der Spannschwelle zu langsam ist oder nur zwei Tasten überfährt (Rutschen auf die Nachbartaste), tippt wie bisher die Taste unter dem Finger. Ein zweiter Finger macht aus jeder offenen Entscheidung ein Tippen; während eines Wischens werden weitere Finger ignoriert. Nach 6 s oder 600 Rohpunkten wird das Wischen abgebrochen.
- **Pfad:** Rohpunkte mit mindestens 1,5 vp Abstand. Zum Auswerten wird der Linienzug erst in festen Abständen von 3 vp abgetastet (damit das Tempo keine Ecken abschneidet), dann dreimal mit den Gewichten 1-2-1 geglättet und in 64 gleichen Abständen abgetastet. Diese 64 Punkte nutzt Teil 12 für den Formvergleich.
- **Tasten entlang des Pfads:** Start- und Endtaste immer; dazwischen jede Buchstabentaste, in der mindestens zwei Abtastpunkte hintereinander liegen oder an der der Pfad um mehr als 60 Grad abbiegt.
- **Spur:** ein weicher, nach hinten schmaler und durchsichtiger werdender Schweif (letzte 240 vp) in drei Lagen auf einem Canvas, blendet nach dem Loslassen in 320 ms aus. Farben in Hell und Dunkel gleich.
- **Entwickleranzeige:** Mit „Entwickleranzeige“ zeigt eine Zeile über der Tippmodell-Zeile das letzte Wischen (Start → Ende, Länge, Dauer, Tasten entlang des Pfads, Zeit der Auswertung). Unter „Messwerte“ stehen die Zeit der Auswertung nach dem Loslassen und die Zähler getippt / mit Rutschen / gewischt / abgebrochen.

**Test:** Wischen und Entwickleranzeige einschalten. Rund 30 Wörter normal tippen: „gewischt“ muss 0 bleiben (aktualisieren). Zehn Wörter wischen („heute“, „danke“, „morgen“): Spur erscheint, blendet aus, die Zeile zeigt Start- und Endtaste richtig, „gewischt“ steigt um zehn. Im Passwortfeld erscheint keine Spur.

## Wischen: Kandidatensuche (Phase 4, Teil 12)

- **Was passiert nach dem Loslassen:** Die Tastatur sucht zum Pfad die wahrscheinlichsten Wörter. Die besten Kandidaten mit Anteil stehen in der Entwickleranzeige (z. B. „heute 62 %  ·  heut 20 %“), dazu die Zeit der Auswertung und die der Suche. Eingefügt wird seit Teil 13.
- **Index:** Aus dem Wörterbuch wird einmal je Sprache ein Index gebaut: jedes Wort als Folge der Buchstaben a–z (ä, ö, ü, ß und Akzente fallen auf den Grundbuchstaben, doppelte Buchstaben werden zu einem, Wörter mit weniger als drei verschiedenen Tasten sind nicht wischbar), sortiert in 676 Fächer nach erstem und letztem Buchstaben. Der Aufbau läuft in Schritten zu je 3000 Einträgen im Hintergrund; wischt man davor, zeigt die Entwickleranzeige „Wörterbuch wird vorbereitet“.
- **Auswahl:** Nur Wörter, deren erster und letzter Buchstabe nahe am Anfang und Ende des Pfads liegen (bis 1,4 Tastenabstände). Dann eine billige Prüfung: Jeder Buchstabe des Wortes muss höchstens 1,5 Tastenabstände vom Pfad entfernt liegen, die Länge der Tastenfolge muss zur Weglänge passen (0,55- bis 1,9-fach). Wer bestanden hat, bekommt eine Sprachmodellwahrscheinlichkeit (Vorwort wie bei den Folgewörtern, Bigramm 0,65 + Unigramm 0,35, persönliche Häufigkeit eingerechnet, ausgeblendete Wörter fehlen). Höchstens 400 Wörter mit den besten vorläufigen Kosten kommen in den Formvergleich.
- **Formvergleich:** Der geglättete Pfad (64 Punkte) wird mit der Linie durch die Tastenmitten des Wortes verglichen (Dynamic Time Warping, Band 6, in Tastenabständen). Kosten = Form · 80 + Abdeckung · 8 + Enden · 40 + Sprachmodell · 1 (−ln P). Die acht besten Kandidaten bekommen aus den Kosten einen Anteil (Softmax).
- **Eigene Wörter:** Gelernte Wörter, die nicht im Wörterbuch stehen, sind Kandidaten wie die übrigen.
- **Vorwort:** Nach einem fertigen Wort („Guten “) zählt es für das Sprachmodell; mitten in einem angefangenen Wort wird ohne Vorwort gesucht.
- **Unveränderte Regeln:** In Passwort-, Zahlen-, E-Mail- und Adressfeldern bleibt Wischen aus, daher auch keine Suche.

**Test:** Entwickleranzeige einschalten. „heute“, „danke“, „morgen“ je mehrmals wischen: das Wort steht vorn in der Zeile, die Zeit „Wischen: Kandidatensuche“ unter Messwerte füllt sich. (Seit Teil 13 erscheint das Wort außerdem im Feld; siehe unten.)

## Wischen: Wort einfügen (Phase 4, Teil 13)

- **Einfügen:** Nach dem Loslassen wird das beste Wort samt Leerzeichen dahinter eingefügt (ein Schreibauftrag). Die Schreibweise stammt aus dem Wörterbuch („Haus“, „heute“); am Satzanfang, mit der Umschalttaste oder der automatischen Großschreibung beginnt es groß, mit Feststelltaste ist es ganz groß.
- **Abstand davor:** Steht der Cursor im leeren Feld, nach Leerzeichen, Tabulator, Zeilenumbruch, öffnender Klammer, Anführungszeichen, Bindestrich, Schrägstrich, @ oder # , kommt das Wort direkt. Steht ein Wort (auch ein angefangenes oder eine Zahl) davor, wird es zuerst abgeschlossen wie bei der Leertaste (Autokorrektur, Lernen) und ein Leerzeichen eingefügt; ebenso nach . , ! ? ; : ) ] } … und %. Hinter Anführungszeichen fehlt das Leerzeichen bewusst (öffnende und schließende sind nicht zu unterscheiden).
- **Leiste:** Die Mitte zeigt das eingefügte Wort, links und rechts stehen die nächsten zwei Kandidaten. Tippen auf eine Alternative ersetzt das Wort (das Leerzeichen dahinter bleibt) und lernt die Alternative; Tippen auf die Mitte bestätigt das Wort. Die Leiste bleibt so, bis du weiterschreibst oder der Text sich ändert. Langer Druck blendet diese Vorschläge nicht aus. Bei ausgeschaltetem Schalter „Vorschläge“ bleibt die Leiste leer, das Wort wird trotzdem eingefügt.
- **Rückschritt:** Gleich nach einem Wischen nimmt er das ganze Wort samt Leerzeichen dahinter (und dem eingefügten Abstand davor) zurück; gelernt wird nichts. Der nächste Rückschritt löscht wie gewohnt ein Zeichen.
- **Lernen:** Das gewischte Wort zählt (wie getippt, nur mit „Lernen“ an und in Feldern mit Feldtyp) erst, wenn du weiterschreibst, wischst oder eine Alternative wählst, nicht schon beim Einfügen. Ein Satzzeichen danach nimmt das Leerzeichen zurück („Guten Morgen.“), zwei Leerzeichen schnell nacheinander ergeben „. “.
- **Wann nichts eingefügt wird:** kein Wörterbuch oder Index noch im Aufbau; keine Treffer; Feldtext noch unbekannt (kurz nach Feldwechsel oder Cursorsprung); Text ausgewählt; Cursor womöglich mitten in einem Wort (Feld mit vorhandenem Text, bis der Cursor an einer Wortgrenze stand). Der Grund steht in der Entwickleranzeige.
- **Standard:** Wischen ist ab diesem Teil an. Wer den Schalter schon einmal bedient hat, behält seine Einstellung; alle anderen haben Wischen jetzt an. In Passwort-, Zahlen-, E-Mail-, Adress- und Benutzernamenfeldern sowie auf Symbol- und Zahlenebene bleibt es aus.
- **Entwickleranzeige:** Die Zeile zum Wischen zeigt „Auswertung + Suche = gesamt“ in ms (gesamt = Loslassen bis das Wort an das Eingabefeld übergeben ist, ohne die Zeit, die das Feld zum Zeichnen braucht) und ggf. den Grund, warum nichts eingefügt wurde. Unter „Messwerte“ steht „Wischen: Loslassen bis Wort übergeben“ (vorher nur die Auswertung, ab Teil 12 inklusive Suche) mit dem Ziel 95 % ≤ 50 ms.

**Test:** Wischen einschalten (ist an). Leeres Feld: „heute“ wischen → „Heute “, Leiste: „Heute“ in der Mitte, zwei Alternativen. „danke“ wischen → „Heute danke “. Rückschritt → „Heute “. Tippe „Hallo“ und wische „heute“ → „Hallo heute “. Nach „Guten “ „morgen“ wischen, dann „.“ tippen → „Guten Morgen.“. Alternative links antippen → ersetzt das Wort. Im Passwortfeld erscheint weder Spur noch Wort. Messwerte: Ziel „Wischen“ in der Entwickleranzeige.

## Textbearbeitung (Phase 5, Teil 14)

- **Cursor über die Leertaste:** Finger auf der Leertaste waagerecht bewegen. Ab 16 vp Weg beginnt der Cursor-Modus (die Buchstaben der Tasten werden abgeblendet, die Leertaste zeigt einen Textcursor), danach springt der Cursor je 13 vp um ein Zeichen nach links oder rechts. Beim Loslassen wird nichts geschrieben. Ein kurzes Tippen schreibt weiter ein Leerzeichen. Abschaltbar in den Schnelleinstellungen („Cursor mit der Leertaste“, standardmäßig an).
- **Bearbeitungsfläche:** In der Leiste das Textcursor-Symbol neben den Schnelleinstellungen antippen. Die Tasten werden durch ein Kreuz aus vier Pfeilen (Mitte: „Auswahl“) und rechts „Alles“, „Ausschneiden“, „Kopieren“, „Einfügen“ und „ABC“ (zurück) ersetzt. Die Mitte der Leiste zeigt „Text bearbeiten“ statt der Vorschläge. Die Pfeile wirken beim Aufsetzen und wiederholen sich beim Halten (nach 380 ms alle 70 ms, nach 12 Wiederholungen alle 36 ms). Hoch und Runter bewegen den Cursor zeilenweise, soweit das Eingabefeld das kann.
- **Auswahl:** „Auswahl“ antippen (wird farbig), dann erweitern die Pfeile die Auswahl, statt den Cursor zu bewegen. Nochmal antippen beendet den Modus; ein Pfeil ohne Modus hebt die Auswahl auf. „Alles“ wählt den ganzen Text aus. Tippen oder Rückschritt ersetzt beziehungsweise löscht die Auswahl.
- **Zwischenablage ohne Berechtigung:** Ausschneiden, Kopieren und Einfügen schickt die Tastatur als Auftrag an das Eingabefeld (`sendExtendAction`); das Feld führt es selbst aus. Diese drei Tasten brauchen keinen Zugriff der Tastatur auf die Zwischenablage. Der Verlauf (Teil 15, unten) füllt sich deshalb nur über den Einfügen-Knopf des Systems.
- **Danach:** Nach jeder Cursor- oder Auswahländerung ist der Text vor dem Cursor unbekannt. Die Tastatur liest ihn nach einer kurzen Ruhepause (90 ms) neu; bis dahin gibt es keine Vorschläge, keine Korrektur und kein Wischen (Cursor womöglich mitten im Wort). Berührungsspur, letzte Korrektur und ein gewischtes, noch unbestätigtes Wort werden dabei verworfen, nichts davon wird gelernt.
- **Schließen:** „ABC“, das Symbol in der Leiste, ein neues Eingabefeld, das Ende des Feldes oder das Ausblenden der Tastatur schließen die Bearbeitungsfläche und den Auswahl-Modus. Die Schnelleinstellungen schließen sie beim Öffnen nicht; umgekehrt schließt die Bearbeitungsfläche die Schnelleinstellungen.

**Test:** Feld mit Text füllen, auf der Leertaste nach links wischen: der Cursor wandert, kein Leerzeichen entsteht. Kurz auf die Leertaste tippen: Leerzeichen. Textcursor-Symbol in der Leiste: Bearbeitungsfläche. Pfeile antippen und halten. „Auswahl“, dann Pfeil links dreimal: drei Zeichen markiert. „Kopieren“, Pfeil rechts, „Einfügen“: der Text steht doppelt. „Alles“, „Ausschneiden“: Feld leer. „ABC“: Tasten zurück. Zum Schluss Cursor mitten in ein Wort setzen und tippen: es erscheint an der Cursorstelle, es wird kein Wort ergänzt.

## Verlauf der Zwischenablage (Phase 5, Teil 15)

**Stand Teil 15 (überholt durch Teil 29, siehe unten):** Seit Teil 29 gibt es zusätzlich den Zugriff über `READ_PASTEBOARD` und das Angebot in der Leiste; der Einfügen-Knopf in der Fläche lädt den Text nur noch in den Verlauf.

**Warum nicht automatisch?** Eine Tastatur kann die Zwischenablage nur mit der Berechtigung `ohos.permission.READ_PASTEBOARD` selbst lesen. Sie ist eine Berechtigung mit Nutzerfreigabe, die nach den Quellen, die ich gefunden habe, für Apps nur mit Freigabe durch Huawei zu bekommen ist (eingeschränkt freigegeben seit API 12). Das passt nicht zu dieser privaten Debug-Version ohne AppGallery. Ein Mitlesen aller Kopiervorgänge im Hintergrund gibt es deshalb nicht, und die Tastatur hat keine neue Berechtigung (`module.json5` ist unverändert, weiterhin nur `VIBRATE`).

**Was stattdessen geht:** Der Einfügen-Knopf des Systems (`PasteButton`, eine Sicherheitskomponente) gibt der App beim Tippen darauf für kurze Zeit das Recht, die Zwischenablage zu lesen, ohne Berechtigung und ohne Rückfrage. Der Verlauf nutzt genau das:

- **Einschalten:** Schnelleinstellungen → „Verlauf der Zwischenablage“ (standardmäßig aus). In der Leiste erscheint ein Klemmbrett-Symbol neben dem Textcursor-Symbol.
- **Öffnen:** Das Klemmbrett-Symbol ersetzt die Tasten durch die Fläche „Zwischenablage“. Oben stehen der Einfügen-Knopf des Systems („Einfügen“ mit Symbol), „Leeren“ und „ABC“ (zurück zu den Tasten); darunter die Einträge.
- **Übernehmen:** Text irgendwo kopieren, in ein Feld wechseln, Klemmbrett-Symbol, „Einfügen“ tippen. Der Text wird ins Feld eingefügt und steht oben im Verlauf, die Fläche schließt. Ein Text, der schon im Verlauf steht, rückt nach oben (kein doppelter Eintrag).
- **Einträge:** Tippen auf den Text fügt ihn ein (die Fläche schließt). Die Nadel fixiert den Eintrag (er steht dann oben und bleibt), das Kreuz löscht ihn. „Leeren“ löscht alle nicht fixierten Einträge; fixierte bleiben (die Leiste sagt es).
- **Grenzen des Verlaufs:** 20 Einträge, davon höchstens 10 fixiert (so bleibt immer Platz für neue; beim elften Fixieren sagt die Leiste „Höchstens 10 fixierte Einträge“). Nicht fixierte Einträge verschwinden nach einer Stunde. Texte über 5000 Zeichen und leere Texte nimmt der Verlauf nicht auf und fügt sie auch nicht ein (die Leiste nennt den Grund; Einfügen geht dann weiter über die Bearbeitungsfläche).
- **Was auf das Gerät kommt:** Nur fixierte Einträge, in `clips.json` im App-Speicher der Tastatur (derselbe Ordner wie `personal.json`). Nicht fixierte Einträge liegen nur im Arbeitsspeicher des Tastaturprozesses; beendet das System den Prozess, sind sie weg. Ausschalten des Schalters löscht die nicht fixierten Einträge sofort, die fixierten bleiben gespeichert, bis du sie löschst. Wird `clips.json` von außen gelöscht oder geändert (die Einstellungs-App kommt in Phase 5), übernimmt die Tastatur das beim nächsten Öffnen der Fläche.
- **Private Felder:** In Passwort-, Zahlen-, Telefon-, E-Mail- und Adressfeldern und überall, wo die Tastatur nicht mitliest, gibt es das Symbol nicht, die Fläche öffnet nicht, und nichts wird übernommen. Wird ein offenes Feld zum Passwortfeld, schließt die Fläche. Ein neues Feld, das Ende des Feldes und das Ausblenden der Tastatur schließen sie ebenfalls.
- **Protokoll:** Der Inhalt von Einträgen und der Zwischenablage wird nie protokolliert, nur Fehlercodes.
- **Wenn das System nicht freigibt:** Meldet das System, dass der Knopf nicht freigegeben wurde (zum Beispiel weil es ihn als verdeckt oder unleserlich ansieht), steht in der Leiste „Einfügen nicht freigegeben“, und im Protokoll steht der Fehlercode (1: interner Fehler, 2: Darstellung des Knopfes, etwa Kontrast, abgeschnittener Text oder verdeckt). Solange die Fläche offen ist, liegen die Ebenen für Wischspur, Vorschau und Alternativen deshalb nicht über ihr.

**Test:** Schnelleinstellungen → „Verlauf der Zwischenablage“ an, Fertig. In einem anderen Feld oder einer anderen App einen Text kopieren, in ein HType-Testfeld wechseln. Klemmbrett-Symbol → leere Liste mit Hinweis. „Einfügen“ tippen: Der Text steht im Feld, Fläche zu. Klemmbrett-Symbol: Der Text steht in der Liste. Anderen Text kopieren und übernehmen: neuer Eintrag oben. Tippen auf den alten Eintrag: wird eingefügt. Nadel auf einem Eintrag: er steht oben; Tastatur ausblenden, Tastaturprozess beenden (zum Beispiel Tastatur wechseln und zurück): der fixierte Eintrag ist noch da, die anderen nicht. Kreuz löscht, „Leeren“ löscht alle nicht fixierten. Im Passwortfeld fehlt das Symbol. Ohne Freigabe des Systems (falls der Knopf nicht funktioniert): Meldung in der Leiste und Fehlercode im Protokoll (`hilog`, Suchwort „Zwischenablage“).

## Emoji-Ebene (Phase 5, Teil 16)

**Bedienung:** Ein langer Druck auf das Komma (in normalen Textfeldern; ein eigenes Emoji-Symbol gibt es nicht mehr) ersetzt die Tastenfläche durch die Emoji-Fläche: oben zehn Reiter (Zuletzt benutzt, Smileys, Menschen, Natur, Essen, Reisen, Aktivitäten, Objekte, Symbole, Flaggen), darunter ein Raster, das mit dem Finger gescrollt wird. Tippen fügt das Emoji ein, die Fläche bleibt offen. Unten: **ABC** zurück zu den Buchstaben, Lupe = Suche, Hand = Hautton, Löschen-Taste. **Hautton:** Antippen der Hand zeigt sechs Töne (ohne Hautton und fünf Stufen); der Ton gilt für alle Emoji mit Hautton und wird gespeichert. Langes Drücken auf ein Emoji mit Hautton zeigt dessen sechs Formen; die gewählte wird eingefügt, der Ton ändert sich dabei nicht. **Suche:** Die Lupe lässt die Buchstabentastatur sichtbar und ersetzt die Leiste durch ein Suchfeld mit den Treffern in einer Reihe; Tippen auf einen Treffer fügt ihn ein, Eingabe-Taste das erste. Gesucht wird nach Wortanfängen in deutschen und englischen Namen und Stichwörtern, ohne Beachtung von Umlauten, Akzenten und Groß-/Kleinschreibung („kat“, „herz“, „thumbs“). Der Pfeil links beendet die Suche.

**Daten:** `entry/src/main/resources/rawfile/emoji_de.txt` (1871 Einträge, rund 200 KB) wird erst beim ersten Öffnen der Fläche gelesen, in Stücken von 400 Zeilen. Die Namen und Stichwörter stammen aus den Annotationen des Unicode-CLDR-Projekts, die in den GTK-3-Ressourcen (`de.data`, `en.data`) stecken (Unicode License / MIT-ähnlich, Quellenhinweis gehört in den Info-Bereich der Einstellungs-App). Die Datei enthält Emoji bis Unicode/Emoji 15.0; neuere Emoji fehlen absichtlich, weil ich nicht weiß, welche Schrift das Gerät hat. Neu erzeugen: siehe `tools/README.md`.

**Zuletzt benutzt:** höchstens 32 Emoji, zuletzt benutzte zuerst, in `emoji.json` im Ordner der Tastatur. Es wird nur gelernt, wenn „Lernen“ in den Schnelleinstellungen an ist und das Feld es erlaubt (nicht in Passwort-, PIN-, E-Mail-, Adress- und Zahlenfeldern). Ist Lernen aus, bleibt die Liste, wie sie war. Der Hautton wird auch dann gespeichert, wenn die Liste leer bleibt.

**Löschen:** Die Löschtaste (auch die der Buchstabentastatur) entfernt ein ganzes Emoji samt Hautton, Variantenselektor, Tastenkappe, ZWJ-Folge (Familien, Berufe) und Flagge. Das setzt voraus, dass `deleteBackward` in UTF-16-Einheiten zählt, wie es die Tastatur bisher angenommen hat.

**Test:**
1. Schnelleinstellungen: Lernen an. Ein Testfeld öffnen, Emoji-Symbol tippen. Beim ersten Mal kurz „Emoji werden geladen“, dann Reiter „Smileys“ (ohne Verlauf gibt „Zuletzt benutzt“ nur einen Hinweis). Ein Emoji tippen: steht im Feld, Fläche bleibt. Reiter wechseln: das Raster beginnt jedes Mal oben.
2. Das erste Emoji erscheint danach unter „Zuletzt benutzt“ ganz links; zweimal dasselbe Emoji erzeugt keinen zweiten Eintrag. Mehr als 32 verschiedene: das älteste fällt heraus.
3. Hand tippen, mittleren Hautton wählen, Reiter „Menschen“: Hände und Personen zeigen den Ton; ein Herz oder ein Gesicht bleibt gleich. Tastatur ausblenden und wieder öffnen: Ton bleibt. Langes Drücken auf eine Hand: sechs Formen, eine wählen.
4. Lupe tippen, „kat“ tippen: Treffer erscheinen in der Leiste, Katzen vorn. „herz“ (das rote Herz ist unter den ersten Treffern), „thumbs“ (findet den Daumen über den englischen Namen), „fuss“ findet „Fuß“. Rückschritt löscht im Suchfeld, nicht im Text. Pfeil links beendet die Suche; das Feld bleibt unverändert.
5. Ein Hand-Emoji mit Hautton, eine Familie, eine Flagge und ein rotes Herz einfügen und je einmal Löschen drücken: jedes verschwindet ganz, nie bleibt ein halbes Zeichen oder ein Quadrat.
6. Im Passwortfeld: kein Eintrag in „Zuletzt benutzt“. Lernen aus: kein neuer Eintrag.

## Zwei Sprachen (Phase 5, Teil 17)

**Bedienung:** Die Tasten gehören immer zu einer Sprache der Tastatur (Deutsch QWERTZ oder English QWERTY). Wechseln: das Kürzel rechts in der Leiste antippen (der lange Druck auf die Leertaste wechselt die Sprache seit Teil 21 nicht mehr; eine Globus-Taste gibt es nicht). Ein kurzes Tippen auf die Leertaste schreibt ein Leerzeichen. Die Auswahl der Tastaturen des Systems öffnet die Zeile „Tastatur wechseln“ ganz oben in den Schnelleinstellungen. In der Emoji-Suche wechselt der lange Druck die Sprache nicht.

**Vorschläge:** Schnelleinstellungen → „Deutsch und Englisch zusammen“ (Standard: an). Die Vorschläge folgen dann der Sprache der letzten Wörter, nicht nur der der Tastatur:

- **Erkennung:** Die Tastatur sieht sich die letzten bis zu acht ganzen Wörter vor dem Cursor an; das Wort, das du gerade tippst, zählt noch nicht, neuere zählen mehr (jedes ältere Wort mit dem Faktor 0,75). Zu jedem Wort fragt sie beide Wörterbücher: Steht es nur in einem, spricht es voll für diese Sprache; steht es in beiden, entscheidet das Verhältnis der Häufigkeiten (zwei Zehnerpotenzen Unterschied zählen voll). Umlaute und ß sprechen für Deutsch, ein einzelnes großes „I“ und Verkürzungen wie „don't“ oder „we're“ für Englisch. Die Sprache der Tastatur ist der Normalfall; die andere übernimmt erst, wenn sie um mehr als 1,2 vorn liegt. Ein einzelnes englisches Wort in einem deutschen Satz ändert also nichts, zwei hintereinander schon.
- **Nach einem Wechsel:** Wechselst du selbst die Sprache der Tastatur, zählen die Wörter davor nicht mehr; erst was du danach schreibst, kann die Erkennung wieder umstimmen. Ein neues Feld beginnt ohne Vorgeschichte.
- **Ergänzung:** Ab zwei getippten Buchstaben treten die besten Wörter beider Wörterbücher gegeneinander an. Die Sprache des Satzes zählt voll, die andere mit dem Gewicht 0,5 geteilt durch (1 + Vorsprung / 2): bei unklarem Satz also 0,5, bei eindeutigem weniger. So bleibt die Satzsprache vorn, und ein viel häufigeres Wort der anderen Sprache schafft es trotzdem in die Leiste. Dasselbe Wort aus beiden Wörterbüchern erscheint nur einmal.
- **Folgewörter** nach einem Leerzeichen kommen nur aus der Sprache des Satzes, weil Wortpaare an die Sprache gebunden sind.
- **Autokorrektur und Wischen** benutzen das Wörterbuch der Satzsprache. Wörter, die in einem der beiden Wörterbücher stehen, werden nie „korrigiert“ (das galt schon vorher); mit zwei Sprachen gelten auch deutsche Zusammensetzungen im englischen Satz als Wörter.
- **Aus:** Ohne den Schalter gilt überall nur die Sprache der Tastatur.

**Test:**
1. Tastatur Deutsch (Leertaste zeigt „Deutsch“). In ein Testfeld „I think we are ha“ tippen: In der Mitte steht „have“. In einem neuen Feld „I think we are taht“ und die Leertaste: Aus „taht“ wird „that“. Die Leertaste zeigt weiter „Deutsch“.
2. Neues Feld: „Ich habe das ha“: Mitte „habe“, „have“ steht als Gast in der Leiste. „Ich habe das th“: „the“ steht in der Leiste.
3. Im Feld „Ich habe das mor“ tippen (Mitte „morgen“), dann die Leertaste lange drücken (oder das Kürzel in der Leiste antippen). Die Leertaste zeigt „English“, die Mitte zeigt „more“ statt „morgen“. Löschen bis „Ich habe das “ und noch einmal „Ich habe das mor“ schreiben: Es steht wieder „morgen“ in der Mitte.
4. Leertaste halten (etwa eine halbe Sekunde): Sprache wechselt, kein Leerzeichen. Kurz antippen: Leerzeichen. Halten und sofort zur Seite wandern: Cursor bewegt sich, die Sprache bleibt.
5. Schnelleinstellungen → „Deutsch und Englisch zusammen“ aus: im englischen Satz kommen nur deutsche Vorschläge, „taht“ wird nicht zu „that“. Wieder an: wirkt sofort.

## Spracheingabe (Phase 5, Teil 18)

**Ergebnis: Es gibt keine Mikrofon-Taste.** Die Funktion ist nicht gebaut, nicht nur ausgeblendet; im Quelltext steht kein Code dafür, und es gibt keine Einstellung dazu. Das ist der im Auftrag vorgesehene Ausweg („sonst Taste ausblenden und unter Grenzen erklären“). Die Gründe:

1. **Sprachen:** Die Spracherkennung des Core Speech Kit (`speechRecognizer`) unterstützt laut Huawei-Dokumentation nur Mandarin (zh-CN, englische Wörter im chinesischen Satz eingeschlossen) und läuft offline. Deutsch und Englisch kann sie nicht. Eine Taste, die auf Deutsch diktieren soll und Chinesisch erwartet, wäre keine Hilfe.
2. **Zugriffsmodus der Tastatur:** Eine Tastatur läuft im Basismodus (nur Tippen, eingeschränkter Netzwerkzugriff) oder im Modus mit vollem Zugriff. HType ist für den Basismodus gebaut und setzt keinen vollen Zugriff voraus; es nutzt kein Netzwerk und verlangt keine Berechtigung außer der Vibration. Eine Spracherkennung bräuchte zusätzlich die Berechtigung `ohos.permission.MICROPHONE` (vom Nutzer zu erteilen).
3. **Berechtigungsfrage:** Ob sich die Mikrofon-Berechtigung aus dem Prozess einer Tastatur überhaupt abfragen lässt (die Abfrage braucht einen Ability-Kontext der App), habe ich nicht klären können.

**Was stattdessen geht:** In den Schnelleinstellungen „Tastatur wechseln“ öffnet die Auswahl der Tastaturen des Systems. Dort lässt sich für ein Diktat vorübergehend eine Tastatur mit eigener Spracheingabe wählen und danach wieder HType.

**Was es bräuchte, falls es später geht:** eine Offline-Erkennung für Deutsch und Englisch im SDK (dann `listLanguages` des Kits prüfen), dazu die Mikrofon-Berechtigung mit Begründung in `module.json5` und eine klar erklärte Abfrage beim ersten Gebrauch. Bis dahin bleibt die Tastatur ohne Mikrofon und ohne Netzwerk.

**Test:**
1. Tastatur öffnen: Es gibt keine Mikrofon-Taste, weder in der Leiste noch auf einer Ebene.
2. In den Systemeinstellungen die Berechtigungen der App HType ansehen (der Weg dorthin unterscheidet sich je nach Systemversion): Es steht höchstens die Vibration, kein Mikrofon und kein Netzwerk.
3. Schnelleinstellungen öffnen, „Tastatur wechseln“ antippen: Die Tastaturauswahl des Systems erscheint.

## Erscheinungsbild und Rückmeldung (Phase 5, Teil 19)

Alles steht in den **Tastatur-Einstellungen** (Regler-Symbol ganz links in der Vorschlagsleiste) im Abschnitt „Erscheinungsbild und Rückmeldung“. Jede Änderung wirkt sofort und bleibt gespeichert. Die Standardwerte sind das Aussehen von Teil 18.

| Einstellung | Stufen | Wirkung |
|---|---|---|
| Darstellung | Automatisch, Hell, Dunkel | Automatisch folgt dem System; Hell und Dunkel gelten nur für die Tastatur (`WithTheme`) |
| Glas | Aus, Dezent, Mittel, Stark | Weichzeichner und Deckkraft der Fläche und der Tasten. „Dezent“ ist der bisherige Stand, „Aus“ eine voll deckende Fläche |
| Akzentfarbe | System, Blau, Türkis, Grün, Orange, Rot, Violett | Enter-Taste, aktive Symbole in der Vorschlagsleiste, Hervorhebungen in der Bearbeitungs-, Zwischenablage- und Emoji-Fläche, Auswahl in den Einstellungen. „System“ nimmt die Markenfarbe des Systems |
| Tastenrand | Aus, Dünn, Kräftig | Randlinie um jede Taste |
| Einhandmodus | Aus, Links, Rechts | Tastenfläche höchstens 80 % der kurzen Bildschirmseite, an einer Seite; daneben zwei Knöpfe (zurück zur vollen Breite, auf die andere Seite). Nur auf dem Handy, nicht auf dem Tablet |
| Vibration | Aus, Leicht, Mittel, Kräftig | Dauer des Impulses 5, 9 und 16 ms. „Mittel“ ist der bisherige Impuls. Wer die Haptik früher ausgeschaltet hatte, bleibt bei „Aus“ |
| Tastenton | Aus, Leise, Mittel, Laut | Ein kurzer Klick bei jedem Tastendruck, im Code erzeugt (keine Tondatei). Folgt der Medien-Lautstärke, braucht keine Berechtigung |

Die Tastenhöhe (seit Teil 61 85 bis 140 %, vorher 85 bis 120 %) gab es schon und bleibt sonst unverändert.

**Test auf dem Gerät:**
1. Regler-Symbol antippen, Abschnitt „Erscheinungsbild und Rückmeldung“ suchen. Darstellung auf „Dunkel“ stellen: Tastatur, Panel und Vorschlagsleiste werden dunkel, auch wenn das System hell ist. Auf „Hell“ und „Automatisch“ zurück: gleiche Prüfung umgekehrt, und bei „Automatisch“ dem Systemwechsel folgen.
2. Glas auf „Aus“, „Dezent“, „Mittel“, „Stark“ stellen und mit einer App dahinter prüfen, die Text zeigt: Je stärker, desto mehr scheint durch. Prüfen, ob die Tastenbeschriftung lesbar bleibt.
3. Akzentfarbe wählen: Enter-Taste, aktive Symbole in der Vorschlagsleiste, Auswahl in den Einstellungen und Hervorhebungen in Emoji-, Bearbeitungs- und Zwischenablagefläche wechseln mit. „System“ stellt die Systemfarbe wieder her.
4. Tastenrand auf „Aus“ und „Kräftig“: Linien um die Tasten verschwinden beziehungsweise werden deutlich, in Hell und Dunkel.
5. Einhandmodus „Links“: Die Tasten rücken an den linken Rand, rechts erscheinen zwei Knöpfe. Mit dem oberen Knopf zurück auf volle Breite, mit dem unteren auf die rechte Seite. Hoch- und Querformat prüfen. Auf dem Tablet fehlt die Zeile in den Einstellungen.
6. Vibration auf „Leicht“, „Mittel“, „Kräftig“ stellen und tippen: drei Stufen müssen fühlbar verschieden sein. „Aus“ ist still.
7. Tastenton auf „Leise“ oder „Mittel“ stellen. **Der erste Druck danach bleibt stumm** (der Klick wird erst geladen), ab dem zweiten klickt jede Taste. Medien-Lautstärke des Geräts auf null: kein Ton. Läuft Musik, darf sie nicht unterbrochen werden.
8. Tastatur schließen, Prozess neu starten (Tastatur wechseln und zurück): Alle Werte sind noch da.

**Grenzen:**
- (Erledigt in Teil 20) Die Einstellungs-App ändert diese Werte jetzt über die gemeinsame Datei `settings.json`.
- Die Bearbeitungs-, Zwischenablage- und Emoji-Fläche wechseln im Einhandmodus nicht an eine Seite; sie belegen weiter die volle Breite.
- Glas „Stark“ kann je nach App dahinter die Lesbarkeit verschlechtern. Die Tasten behalten mindestens 70 % Deckkraft.

## Einstellungs-App (Phase 5, Teil 20)

Die App „HType“ (UIAbility) ist jetzt die Einstellungs-App. Sie öffnet mit dem Reiter **Start** (Tastatur einschalten, auswählen, Testfelder). Die Einführungsseite der früheren Teile ist darin aufgegangen.

| Reiter oder Seite | Inhalt |
|---|---|
| Start | Schritte zum Einschalten, Stand der Tastatur, Testfelder |
| Tastatur | Verteiler zu den Seiten unten sowie „Eigenes Wörterbuch“ und „Tippgenauigkeit“ (die Seiten der Teile 6 und 9) |
| Sprachen und Layout | Schreibsprache (Deutsch, Englisch), zwei Sprachen zugleich, Zahlenreihe, Tastenhöhe 85 bis 140 % in Fünferschritten (bis Teil 60: 120 %), Einhandmodus |
| Eingabe | Autokorrektur (Stufen), Vorschläge, Lernen, automatische Großschreibung, Punkt nach doppeltem Leerzeichen, Tastenvorschau, Wischen, Cursor über die Leertaste, Zwischenablage |
| Erscheinungsbild | Darstellung, Glas, Akzentfarbe, Tastenrand, Vibration, Tastenton |
| Datenschutz | Liste aller gespeicherten Daten mit Größe, Sichern, Einlesen, Einstellungen zurücksetzen, alle Daten löschen |
| Mehr → Entwickler | Entwicklermodus und Berührungs-Overlay der Tastatur ein- und ausschalten, Messwerte mit Zielwerten, Messwerte löschen |
| Mehr → Info und Lizenzen | Version, Quellen und Lizenzen, Schalter für die klassische Navigation |

**Wie die App die Tastatur steuert.** App und Tastatur laufen in zwei Prozessen und teilen sich keinen Speicher. Beide lesen und schreiben deshalb dieselbe Datei `settings.json` im `filesDir` (`SettingsStore`; geschrieben wird erst in eine Hilfsdatei, dann umbenannt, damit nie eine halbe Datei liegt). Die Tastatur liest sie bei jedem neuen Eingabefeld und, solange ein Feld offen ist, einmal pro Sekunde (`SettingsWatcher`, ein Zeitgeber, der sich nach jedem Lauf neu stellt; ohne offenes Feld läuft nichts). Eine Änderung in der App wirkt also in der offenen Tastatur nach spätestens einer Sekunde, ohne dass man sie schließen muss. Auch Änderungen in den Schnelleinstellungen der Tastatur landen in derselben Datei und erscheinen beim nächsten Öffnen der App.

**Sichern, einlesen, löschen.** „Alles sichern“ schreibt eine einzige JSON-Datei (`tasta-sicherung.json`) an einen Ort, den du im Dateimanager wählst: eigenes Wörterbuch samt Wortpaaren und ausgeblendeten Wörtern, Tippgenauigkeit, fixierte Zwischenablage, gemerkte E-Mail-Adressen, zuletzt benutzte Emoji und Einstellungen. Die Messwerte sind nicht darin. „Sicherung einlesen“ prüft jeden Teil einzeln: Das Wörterbuch wird zum vorhandenen hinzugefügt (bei Überschneidungen gilt der größere Wert), die übrigen Teile ersetzen den bisherigen Stand; ungültige Teile werden übergangen und gezählt. „Alle Daten löschen“ entfernt alle Dateien, setzt die Einstellungen auf die Standardwerte und schreibt einen Löschvermerk (`erased_at`) in die Einstellungsdatei. Sobald die Tastatur ihn sieht, leert sie auch ihren Arbeitsspeicher (Wörterbuch, Tippanpassung, Zwischenablage, Emoji, Messwerte); sonst würde sie das Gelöschte beim nächsten Speichern wieder in eine Datei schreiben.

**Darstellung der App.** Die App folgt dem Stil von HarmonyOS 6: `HdsNavigation` als Titelleiste mit großem Titel, `HdsTabs` als schwebende Tab-Leiste mit dem Material des Systems, Karten mit Weichzeichner, nur Systemfarben und Systemsymbole. Alle HDS-Namen stehen in drei Dateien (`pages/SettingsPage.ets`, `settings/ui/Chrome.ets`, `settings/ui/Material.ets`). Unter **Mehr → Info und Lizenzen → Klassische Navigation** lässt sich auf `Navigation` und `Tabs` mit Weichzeichner umschalten (wirkt nach dem nächsten Start der App). Das ist der Rückweg, falls die HDS-Bausteine auf dem Gerät anders heißen oder sich anders verhalten, als ich sie aus der Dokumentation gelesen habe.

**Test auf dem Gerät:**
1. App öffnen: vier Reiter unten, schwebend über dem Inhalt; die Listen laufen darunter durch und enden mit Abstand. Titel groß, beim Scrollen kleiner. Dunkelmodus und Hellmodus des Systems wechseln.
2. Reiter „Tastatur“ → „Erscheinungsbild“: Akzentfarbe ändern. In einem Textfeld (zweites Fenster oder Testfeld im Reiter „Start“) die Tastatur offen lassen, zur App wechseln, ändern, zurück: Die Farbe der Enter-Taste wechselt ohne Neustart.
3. „Sprachen und Layout“: Tastenhöhe mit + und − ändern und Einhandmodus wählen (nur Handy).
4. „Eingabe“: Autokorrektur auf „Aus“ stellen; in der Tastatur prüfen, dass nichts mehr korrigiert wird. „Wischen“ ausschalten: Gleiten über die Tasten fügt dann kein Wort mehr ein.
5. Reiter „Datenschutz“: Liste zeigt je Art die Zahl der Einträge und die Größe. Ein Wort in der Tastatur lernen lassen, zurück: Der Eintrag „Eigenes Wörterbuch“ wächst.
6. „Alles sichern“, Ort im Dateimanager wählen, Meldung abwarten. Dann „Alle Daten löschen“ und bestätigen: Die Liste zeigt überall „Keine“. In der Tastatur darf kein gelerntes Wort mehr vorgeschlagen werden, auch ohne Neustart.
7. „Sicherung einlesen“, die Datei wählen: Meldung „Eingelesen: n Teile übernommen“, das Wort ist wieder da. Eine fremde Datei wählen: Meldung „Das ist keine Sicherung von HType“, nichts ändert sich.
8. „Mehr“ → „Info und Lizenzen“ → „Klassische Navigation“ einschalten, App beenden und neu starten: Tabs und Titelleiste im alten Stil.

**Grenzen:**
- Nichts davon ist gebaut oder auf einem Gerät gelaufen. Die Logik (Einstellungsdatei, Abgleich, Sicherung, Löschen, Messwerte, Texte) ist am Rechner mit dem strengen Compiler und 175 Prüfungen getestet; die Oberfläche der Einstellungs-App ist nicht kompiliert (siehe unten).
- Es gibt keine Zwei-Spalten-Ansicht für das Tablet. Die Seiten stehen einspaltig, höchstens 640 vp breit und zentriert; das ist ruhig, nutzt das MatePad aber nicht aus.
- Die Simulation des Tippmodells lässt sich nur im Entwicklermenü der Tastatur starten, nicht aus der App. Die App zeigt deren Ergebnis nur als Messwerte.
- Die Tastatur fragt die Einstellungsdatei einmal pro Sekunde ab, solange ein Eingabefeld offen ist. Der Aufwand ist klein (eine kurze Datei), aber nicht null.
- Die Sicherung ist unverschlüsselt. Wer sie auf einem Cloud-Laufwerk ablegt, gibt sein Wörterbuch dorthin.
- Die Zwischenablage-Einträge, die nicht fixiert sind, liegen nur im Arbeitsspeicher der Tastatur und sind nicht in der Sicherung.

## Was ich nicht prüfen konnte

*Hinweis zu Teil 27:* Aussagen unten über „Platzhalterwörterbücher“ beschreiben den Stand der Messung in dem jeweiligen Teil. Seit Teil 27 sind echte Wörterbücher dabei; die Messwerte aus Teil 5, 8, 10, 12, 13 und 17 sind damit überholt, nicht aber die Hinweise, dass nichts am Gerät geprüft wurde.

Nichts davon wurde in DevEco gebaut oder auf einem Gerät gestartet. Die Typen der eigenen Logik habe ich gegen Nachbildungen der Kit-Schnittstellen geprüft, nicht gegen das echte SDK. Die wichtigsten offenen Punkte:

- Namen der Systemsymbole (`sys.symbol.*`) und Systemfarben (`sys.color.*`) sind ungeprüft; falsche Namen zeigen leere Symbole oder Standardfarben.
- Lage und Größe des Tastaturpanels (`resize` und `moveTo` bei `FLAG_FIXED`) und der Abstand unter dem Navigationsindikator.
- Ob der Weichzeichner im Panel das Hintergrundbild der App zeigt (hängt von der Transparenz des Panelfensters ab).
- Zahlenwerte für Feldtypen und Enter-Tasten (nach der Doku von `inputMethod.TextInputType` und `EnterKeyType`).
- Rückschritt bei markiertem Text, Haptik im Tastaturprozess, `changedTouches` bei mehreren Fingern.
- Öffnen der Systemeinstellungen (`com.huawei.hmos.settings`) aus der App.
- Teil 4: Lesen der Wörterbuchdateien mit `resourceManager.getRawFileContent` im Tastaturprozess und Dauer des Ladens echter, großer Wörterbücher auf dem Gerät (im Test am Rechner liegt der längste Ladeschritt bei wenigen Millisekunden).
- Teil 4: Die Anzeige der drei Vorschlagsfelder (Schriftgröße, Abstände) habe ich nur am Quelltext geprüft, nicht gesehen.
- Teil 5: Zugriff auf `personal.json` mit `@kit.CoreFileKit` und `filesDir` im Tastaturprozess; das Ergebnis von `JSON.parse(...) as ...` und alle Konstruktionen, die der ArkTS-Prüfer beanstanden könnte, sind nur gegen Nachbildungen geprüft.
- Teil 5: Die Schwellen der Autokorrektur (Gewicht der Tippfehler, Schwelle je Stärke) sind begründete Schätzwerte. Sie müssen mit einem echten Wörterbuch und echtem Tippen auf dem Gerät eingestellt werden; mit den Platzhalter-Wörterbüchern sagt das Verhalten wenig über den Alltag.
- Teil 5: Dauer der Korrektursuche auf dem Gerät. Am Rechner: Mittel 0,6 ms, schlimmster Fall 8 ms bei 31 000 Einträgen; auf dem Telefon rechne ich mit dem Mehrfachen.
- Teil 5: Das Aussehen der Auswahlfelder für die Stärke in den Schnelleinstellungen habe ich nicht gesehen.
- Teil 6: Ob die App (UIAbility) und die Tastatur (Erweiterung) in `filesDir` denselben Ordner sehen, habe ich nicht geprüft. Der Test steht oben; schlägt er fehl, zeigt die Seite zwar eine Datei, aber nicht die der Tastatur.
- Teil 6: `systemDateTime.getUptime` für die Uhr der Messwerte ist in seiner ArkTS-Signatur nicht gegen die Doku geprüft; gibt es Probleme, fällt die Uhr auf `Date.now()` zurück (gröber, aber ausreichend).
- Teil 6: Ob `GestureGroup` mit Langdruck und Tippen auf einem Vorschlagsfeld auf dem Gerät sauber trennt (kein Einsetzen beim langen Druck), ist ungeprüft.
- Teil 6: Aussehen der Wörterbuch-Seite (Navigation, Ränder oben und unten, möglicherweise doppelter Abstand unter der Statusleiste), Dateiauswahl mit `DocumentViewPicker` (Dateiendung, Abbrechen, Kürzen einer bestehenden Datei) und `$r()` mit Zahlen im Text sind nur am Quelltext geprüft.
- Teil 6: Die Messwerte erfassen die Zeit im Code, nicht bis das Bild auf dem Schirm steht. Das Ziel „30 ms“ ist damit am Gerät nur näherungsweise belegt.
- Teil 6: Ausgeblendete Wörter lassen sich nur in der App zurückholen, nicht in der Tastatur.
- Teil 7: Ob die Berührungskoordinaten (`TouchObject.x` und `y`) im Panel wirklich in vp und bezogen auf die Berührungsebene ankommen, ist ungeprüft; davon hängt ab, dass die Punkte im Overlay auf den Tasten liegen. Liegen sie versetzt oder skaliert, ist das ein Fehler in der Einheit (vp gegen px) und bitte zu melden.
- Teil 7: Die Anfangsstreuung (30 % des Tastenmaßes, 5 bis 13 vp) ist eine begründete Schätzung. Erst die Anpassung (Teil 9) und die Simulation (Teil 10) zeigen, ob sie zu deinem Tippen passt.
- Teil 7: Aussehen des Overlays (Rahmen, Prozentwerte unten in der Taste, Punktgrößen) habe ich nur am Quelltext geprüft.
- Teil 8: Alle Konstanten der Dekodierung sind begründete Schätzwerte: Umrechnung nats in Kosten `TOUCH_COST_SCALE` = 10 (in Teil 10 von 8 auf 10 gesetzt), Gewicht der Strahlsuche `TOUCH_WEIGHT` = 1, Alternativen ab 2 % Anteil, Strahlbreite 8. Die Werte habe ich mit der Simulation am Rechner gewählt (4 war zu streng, 8 bis 15 liegen dicht beieinander). Die Simulation erzeugt die Berührungen aus derselben Normalverteilung wie das Modell und schmeichelt ihm daher; echte Finger streuen anders.
- Teil 8: Die Simulation lief nur mit dem Platzhalterwörterbuch (rund 1000 Wörter). Mit einem echten, großen Wörterbuch gibt es mehr ähnliche Wörter; dort kann das Ergebnis schlechter oder besser sein.
- Teil 8: Ein Wort, das das Wörterbuch kennt, wird nicht ersetzt, auch wenn die Berührung „wir“ statt „wer“ sagt. Das Tippmodell korrigiert nur unbekannte Wörter und ordnet die Vorschläge neu.
- Teil 8: Am Satzanfang bevorzugen die Folgewörter des Platzhalterwörterbuchs „Wir“ stark; dort gewinnt „Wir“ gegen „Wer“, auch bei Berührung auf der Grenze. Das ist das ehrliche Ergebnis der Rechnung mit diesen Daten, nicht ein Fehler der Berührung.
- Teil 8: `NextLetters` ignoriert das persönliche Wörterbuch und liest den Bereich linear; es wird nur für die Entwickleranzeige gerufen. Ob der Streifen mit „Wort … · Taste …“ am unteren Rand der Vorschlagsleiste gut lesbar ist, habe ich nur am Quelltext geprüft.
- Teil 9: Ob die Seite „Tippgenauigkeit“ auf dem Gerät so aussieht und funktioniert wie geplant (Übungsansicht, Punkte der Ergebnisansicht, Tastenfläche in der Größe der Tastatur), habe ich nicht gesehen. Die Logik (Übung, Speichern, Zurücksetzen, Lernen beim Schreiben) ist mit Tests am Rechner geprüft.
- Teil 9: Ob App und Tastatur die Datei `touch.json` im selben Ordner sehen, gilt wie bei `personal.json` als ungeprüft (siehe Test im Abschnitt zum Wörterbuch).
- Teil 9: Das Lernen beim Schreiben habe ich offline mit simulierten Wörtern geprüft: Ein Daumen-Versatz ist nach etwa 300 Wörtern zu rund 70 % gelernt. Auf dem Gerät ist das nicht nachgemessen.
- Teil 10: Die Simulation lief nur mit dem Platzhalterwörterbuch (979 deutsche, 645 englische Wörter). Die Prozentwerte sind Größenordnungen, kein Maß für den Alltag; mit dem großen Wörterbuch muss sie wiederholt werden. Namen und Fremdwörter kommen darin nicht vor.
- Teil 10: Die simulierten Finger streuen gleichmäßig (Normalverteilung), echte Finger haben längere Ausreißer und wechselnde Haltung. Die Simulation ist daher für das Tippmodell eher günstig.
- Teil 10: Die Rechenzeit der Simulation auf dem Gerät ist unbekannt (am Rechner rund 1 s reine Rechenzeit). Das Panel im Entwicklermenü (`QuickSettings`) ist nicht kompiliert; Risiken: `Progress`, `ForEach` über Ergebnisobjekte, `@Local` mit einer `@ObservedV2`-Klasse.
- Teil 10: Die Tastenreaktion (Ziel unter 16 ms) und die Verzögerung der Vorschläge (Ziel unter 30 ms) messen nur den Code, nicht das Zeichnen auf dem Bildschirm; die Abnahme steht auf dem Gerät noch aus.
- Teil 11: Die Oberfläche der Spur (`SwipeLayer`: Canvas, `onReady`, `animateTo` mit `@Local`) und die neuen Zeilen in `QuickSettings` und `TouchLayer` sind nicht kompiliert. Dass der Canvas in vp zeichnet und Berührungskoordinaten in derselben Einheit ankommen, ist nur der Dokumentation nach angenommen.
- Teil 11: Die Schwellen (14 vp, 36 vp, drei Tasten, 800 ms) sind begründete Schätzwerte. Am Rechner mit simulierten Fingern gab es kein falsches Wischen beim Tippen und keine verpassten Wischgesten; echte Finger müssen das bestätigen, besonders beim schnellen Tippen mit zwei Daumen.
- Teil 11: Doppelte Buchstaben („Mann“, „Hallo“) bilden in der Tastenfolge nur einen Eintrag; Teil 12 gleicht das aus, indem es sie im Index zusammenfasst und über die Form des Pfads vergleicht. Die Tastenfolge ist nur eine Hilfe: Ecken streifen Tasten manchmal nur, dann fehlt der Buchstabe.
- Teil 11: Die Auswertungszeit auf dem Gerät ist unbekannt (am Rechner unter 1 ms für 600 Punkte). Die Zahl steht unter „Messwerte“.
- Teil 12: Das Wörterbuch in der App ist nur ein Platzhalter (rund 1000 deutsche, 650 englische Wörter). Die Trefferquoten stammen von einem englischen Testwörterbuch mit 61 000 Wörtern und erfundenen Häufigkeiten und von **simulierten** Fingern: sorgfältig 97,8 % / normal 93,4 % / ungenau 70,0 % auf Platz 1 (unter den ersten drei 99,4 / 98,6 / 83,6 %). Echte Finger und ein echtes deutsches Wörterbuch können deutlich schlechter oder besser abschneiden.
- Teil 12: Die Gewichte (Form 80, Abdeckung 8, Enden 40, Sprachmodell 1) und die Schwellen (1,4 und 1,5 Tastenabstände, Verhältnis 0,55 bis 1,9, 400 Wörter im Formvergleich) sind am Rechner mit der Simulation eingestellt. Sie müssen mit echtem Wischen nachgestellt werden.
- Teil 12: Die Suchzeit liegt am Rechner im Mittel bei 3 bis 4 ms, 95 % unter 7 ms (61 000 Wörter). Auf dem Telefon ist sie unbekannt; sie steht unter „Messwerte“ als „Wischen: Kandidatensuche“. Reicht sie nicht für die 50 ms nach dem Loslassen, kommt C++/NAPI in Frage.
- Teil 12: Wörter mit Umlaut oder ß konkurrieren mit dem Wort ohne („schon“ / „schön“, „fur“ / „für“); es entscheidet allein das Sprachmodell. Doppelte Buchstaben können vom Pfad nicht unterschieden werden („Mann“ / „Man“).
- Teil 12: Der Index braucht Speicher (für 60 000 Wörter etwa 2 bis 3 MB: knapp 1 MB Tastenfolgen, dazu Zeiger und Fächer) und wird nach jedem Neuladen des Wörterbuchs neu gebaut. Der Aufbau in Schritten ist am Rechner geprüft, nicht auf dem Gerät.
- Teil 12: Die geänderte Anzeige in `TouchLayer` und `QuickSettings` ist nicht kompiliert.
- Teil 13: Nichts davon ist auf einem Gerät gelaufen. Die Prüfung am Rechner (1068 Prüfungen insgesamt, 103 neue) benutzt simulierte Finger und ein nachgebildetes Eingabefeld, das Schreibaufträge sofort ausführt. Wie schnell das Wort im echten Feld erscheint, hängt von der App ab und ist in „Loslassen bis Wort übergeben“ nicht enthalten.
- Teil 13: Am Rechner liegt die Gesamtzeit im Mittel bei 0,7 ms, 95 % bei 1,2 ms, höchstens 2,7 ms (Platzhalterwörterbuch). Mit 61 000 Wörtern kommen 3 bis 4 ms für die Suche dazu (Teil 12). Auf dem Telefon sind die Zeiten unbekannt; erst dort zeigt sich, ob C++/NAPI nötig ist.
- Teil 13: Das Platzhalterwörterbuch hat rund 1000 deutsche Wörter. Zusammengesetzte Wörter (Komposita) lassen sich nur wischen, wenn sie im Wörterbuch stehen; die Wortbildung der Autokorrektur gilt hier nicht.
- Teil 13: Das Wort wird nicht gelernt, wenn nach dem Wischen das Feld wechselt oder die Tastatur schließt, ohne dass weitergeschrieben wurde. Das ist Absicht (ein unbestätigtes Wort soll nicht zählen), kostet aber manchmal ein Wort.
- Teil 13: Während der Index im Aufbau ist (bei 60 000 Wörtern rund 10 ms am Rechner, auf dem Gerät unbekannt) und kurz nach einem Feldwechsel (20 ms bis zum ersten Lesen des Feldtextes, nach einem Cursorsprung rund 90 ms) wird nichts eingefügt.
- Teil 13: `SwipeSearch.dispose()` wird nirgends aufgerufen, weil es keinen Abschluss-Haken für die Tastatur gibt; ein laufender Aufbau endet mit dem Prozess.
- Teil 13: Anführungszeichen: Nach einem schließenden Zeichen fehlt das Leerzeichen vor dem gewischten Wort (bewusst, siehe oben). Hinter Emojis ebenso.
- Teil 13: Die Alternativen in der Leiste erscheinen nur bei eingeschaltetem „Vorschläge“. Wischen funktioniert auch ohne, nur lässt sich ein Fehltreffer dann nur per Rückschritt und neues Wischen beheben.
- Teil 13: Die geänderten Teile der Oberfläche (`TouchLayer`, `QuickSettings`, Texte) sind nicht kompiliert. Die Typen der Logik sind mit dem strengen Compiler gegen Nachbildungen der Kit-Schnittstellen geprüft (keine Fehler).
- Teil 14: Nichts davon ist auf einem Gerät gelaufen; die Oberfläche (`EditPanel`, geänderte `SuggestionBar`, `KeyCap`, `QuickSettings`, `KeyboardPage`) ist nicht kompiliert. Die Logik ist mit dem strengen Compiler gegen Nachbildungen geprüft (1139 Prüfungen insgesamt, 71 neue; ein nachgebildetes Feld mit Cursor, Auswahl und Zwischenablage).
- Teil 14: Die Signaturen von `moveCursor`, `selectByMovement`, `sendExtendAction` und die Werte von `Direction` und `ExtendAction` habe ich nur der OpenHarmony-Referenz (5.0.3) entnommen, nicht dem installierten HarmonyOS-SDK. Ob alle drei im Tastaturprozess ohne Berechtigung laufen und in welchen Apps das Feld sie unterstützt, ist offen. Scheitert ein Aufruf, wird er übersprungen, die Warteschlange läuft weiter.
- Teil 14: Was `selectByMovement` und `moveCursor` bei bestehender Auswahl tun, bestimmt die App (die Nachbildung hebt die Auswahl bei „links/rechts“ auf). Der Zustand „Auswahl“ in der Tastatur folgt den `selectionChange`-Ereignissen des Feldes.
- Teil 14: Kein Sprung zum Wort- oder Zeilenanfang und -ende, keine wortweise Bewegung. Die Tasten „Ausschneiden“, „Kopieren“, „Einfügen“ werden nie ausgegraut, weil die Tastatur nicht weiß, ob etwas markiert oder kopiert ist.
- Teil 14: Hoch und Runter über das Feld hinaus (mehrzeilige Felder) hängen vom Feld ab; in einzeiligen Feldern tun sie oft nichts.
- Teil 14: Die Schrift der Tasten in der Bearbeitungsfläche schrumpft bei Platzmangel (`minFontSize`), aussehen kann ich das nicht prüfen. Die Schwellen (16 vp, 13 vp je Zeichen) sind Schätzwerte.
- Teil 14: Der Tastenimpuls (Haptik) kommt beim Wandern des Cursors höchstens alle 40 ms; ob das auf dem Gerät angenehm oder zu viel ist, ist ungeprüft.
- Teil 15: **Der Einfügen-Knopf im Tastaturpanel ist die größte Unbekannte.** Ob das System den `PasteButton` in einem Tastaturfenster (Eingabemethoden-Panel) freigibt, steht in keiner Doku, die ich gefunden habe. Die Doku verlangt, dass der Knopf sichtbar, lesbar und nicht verdeckt ist und dass sein Elternteil ihn nicht verformt oder weichzeichnet; das Panel hat einen Weichzeichner-Hintergrund (nur Hintergrund, nicht die Inhalte). Gibt das System den Knopf nicht frei, funktioniert der Verlauf nicht, und die Leiste meldet es. Dann bleibt der Weg über die Bearbeitungsfläche („Einfügen“ führt das Feld selbst aus).
- Teil 15: Signaturen von `PasteButton` (`PasteButtonOptions` mit `icon`, `text`, `buttonType`; Werte `PasteIconStyle.LINES`, `PasteDescription.PASTE`; `PasteButtonOnClickResult`; dritter Parameter `BusinessError<void>` des Rückrufs ab API 18) stammen aus der OpenHarmony-Referenz, nicht aus dem installierten SDK. Dass die Sicherheitskomponente die Attribute `fontColor`, `iconColor`, `backgroundColor`, `fontSize` und `padding` annimmt, habe ich aus der Beschreibung der gemeinsamen Attribute von Sicherheitskomponenten übernommen, nicht gesehen. Der Rückruf hat den Parameter `event` vor `result`; er wird nicht benutzt (der Prüfer meldet das womöglich als ungenutzten Parameter, obwohl er vor einem benutzten steht).
- Teil 15: `pasteboard.getSystemPasteboard().getData()` und `PasteData.getPrimaryText()` sind in der Referenz vorhanden; ob eine der beiden in API 23 als veraltet markiert ist, habe ich nicht prüfen können. Bei Bildern oder anderen Nicht-Texten liefert `getPrimaryText` wohl leer; die Tastatur sagt dann „Zwischenablage ohne Text“. Formatierter Text (HTML) kommt als einfacher Text an.
- Teil 15: Die Logik (Modell, Ablage, Bedienung, Anbindung an Zustand, Aktionen und Router) ist mit dem strengen Compiler gegen Nachbildungen der Kit-Schnittstellen geprüft und mit 118 neuen Prüfungen getestet (1257 Prüfungen insgesamt, alle bestanden). Zusätzlich prüft der Test am Quelltext, dass nur `ClipboardReader` die Zwischenablage anfasst, nur nach der Freigabe des Knopfes, dass `module.json5` keine Berechtigung dafür enthält und dass die Verlaufsdateien keinen Inhalt protokollieren.
- Teil 15: Die Fläche (`ClipboardPanel`), der geänderte `SuggestionBar`, `KeyboardPage`, `QuickSettings` und `KeyGlyph` (neue Symbole: Klemmbrett, Nadel, Kreuz) sind nicht kompiliert und nicht gesehen. Die Mindesthöhe des Knopfes (44 vp in der Kopfzeile) ist geschätzt; im Querformat am Handy bleiben für die Liste nur etwa zwei Zeilen.
- Teil 15: Die Leiste hat mit dem zusätzlichen Symbol weniger Platz für Vorschläge (bei 360 vp Breite etwa 13 vp je Feld weniger). Das Symbol erscheint nur, wenn der Verlauf eingeschaltet ist.
- Teil 15: (Erledigt in Teil 20) Die Einstellungs-App sichert, ersetzt und löscht `clips.json` über den Reiter „Datenschutz“. Ob App und Tastatur denselben `filesDir` sehen, ist wie bei `personal.json` ungeprüft; davon hängt auch die ganze Einstellungs-App ab.
- Teil 15: Die Uhr für den Ablauf ist die Systemzeit (`Date.now()`); der Ablauf wird beim Öffnen der Fläche und bei jeder Änderung geprüft, nicht mit einem Zeitgeber. Eine offene Fläche zeigt einen abgelaufenen Eintrag also bis zur nächsten Aktion an. Stellt jemand die Uhr zurück, gelten Einträge aus der Zukunft als gerade eben gespeichert.
- Teil 15: Nicht fixierte Einträge sind nach dem Beenden des Tastaturprozesses weg. Das ist Absicht (Datenschutz), macht den Verlauf aber kürzer, als man es von Gboard kennt.
- Teil 16: **Die ganze Emoji-Fläche ist nicht kompiliert und nicht gesehen** (`EmojiPanel`, `EmojiSearchBar`, geänderte `KeyboardPage`, `SuggestionBar`, `KeyCap`, `KeyGlyph`). Die Logik (Datei, Katalog, Suche, Hautton, Speicher, Bedienung, Löschen) ist mit dem strengen Compiler gegen Nachbildungen geprüft und mit 172 neuen Prüfungen getestet (1429 insgesamt, alle bestanden). Die UI-Dateien habe ich von Hand auf die strengen ArkTS-Regeln durchgesehen.
- Teil 16: Ob das Gerät alle Emoji bis Version 15.0 zeichnet, weiß ich nicht. Fehlt eines, erscheint ein Quadrat; das lässt sich nur in der Daten-Datei beheben (Zeile löschen). Neuere Emoji (15.1 und höher) fehlen absichtlich.
- Teil 16: Es gibt nur **einen** Hautton für alle Emoji. Paare mit zwei verschiedenen Tönen, auch die Unicode-Folgen für „Händedruck“ und „Paar“ in gemischten Tönen, sind nicht enthalten.
- Teil 16: Die Anordnung (42 vp Zellbreite am Handy, 52 vp am Tablet), die Höhe der Reiter und das Verhalten von Langdruck (380 ms) und Tippen in einer Gruppe auf dem Gerät sind ungeprüft. Ebenso das Scrollen des Rasters in einem Tastaturfenster.
- Teil 16: Löschen in der Emoji-Fläche wiederholt sich beim Halten nicht (die Taste in der Buchstabentastatur schon).
- Teil 16: Die Cursor-Pfeile der Bearbeitungsfläche und die Leertaste bewegen den Cursor in UTF-16-Einheiten; sie können ein Emoji in der Mitte teilen. Löschen danach entfernt den Rest als eigenes Zeichen.
- Teil 16: Der Emoji-Schalter lässt sich auch in der Einstellungs-App nicht abschalten (es gibt keinen solchen Schalter). Die Datei `emoji.json` sichert und löscht die Einstellungs-App seit Teil 20 über den Reiter „Datenschutz“.
- Teil 16: „Zuletzt benutzt“ lernt nur bei eingeschaltetem Lernen. Wer Lernen ausschaltet, sieht die Liste weiter, neue Emoji kommen nicht dazu.
- Teil 16: Die Suche findet nur Wortanfänge und kennt weder Tippfehler noch Wortteile mitten im Wort („ugen“ findet „Augen“ nicht). Umlaute zählen als Grundbuchstabe (ö = o), „oe“ findet also kein „ö“.
- Teil 17: Nichts davon ist auf einem Gerät gelaufen. Die neue Zeile in `QuickSettings` ist nicht kompiliert; der lange Druck auf die Leertaste (520 ms) ist ein Schätzwert, der auf dem Gerät zwischen „versehentlich“ und „zu träge“ liegen kann. Er lässt sich nicht abschalten.
- Teil 17: Die Erkennung kennt nur Deutsch und Englisch und stützt sich auf die Wörterbücher. Die Platzhalter-Wörterbücher (979 und 645 Wörter) kennen viele Wörter nicht; mit den großen Wörterbüchern teilen sich beide Sprachen viele Wörter (Namen, Fremdwörter), dort muss die Erkennung nachgestellt werden. Alle Zahlen (Fenster 8 Wörter, Faktor 0,75, Schwelle 1,2, Gewicht der zweiten Sprache 0,5) sind begründete Schätzwerte, am Rechner mit den Platzhaltern geprüft.
- Teil 17: Das erste Wort eines Satzes in der anderen Sprache hat keine Vorgeschichte: Dort folgen die Vorschläge der Tastatur. Wer eine englische Nachricht auf der deutschen Tastatur beginnt, bekommt ab dem zweiten englischen Wort englische Vorschläge; oder er wechselt vorher die Sprache.
- Teil 17: Das Kürzel DE oder EN in der Leiste zeigt die Sprache der Tastatur, nicht die erkannte Sprache des Satzes. Die Entwickleranzeige und die Simulation benutzen weiterhin nur die Sprache der Tastatur.
- Teil 17: Wischen sucht in einer Sprache je Wisch, der Sprache des Satzes. Ist deren Wisch-Index noch nicht gebaut (die andere Sprache als die der Tastatur, erster Wisch), wird bei diesem Wisch nichts eingefügt, der Aufbau läuft im Hintergrund. Der zusätzliche Index braucht Speicher; mit großen Wörterbüchern ist das ungeprüft.
- Teil 17: Das persönliche Wörterbuch kennt keine Sprache: Gelerntes erscheint in beiden. Wörter werden in beiden Wörterbüchern geprüft, bevor sie als „eigene“ zählen.
- Teil 17: Die Erkennung liest nur das mitgeführte Textende (höchstens etwa 100 Zeichen); ist es vorn gekürzt, gleicht sie den Stand vom Sprachwechsel über die Überschneidung ab. Ändert sich der Text von außen, vergisst sie den Stand und zählt alle Wörter.
- Teil 18: Es ist nichts gebaut und nichts auf einem Gerät gelaufen. Die Aussage, dass das Core Speech Kit offline nur Mandarin erkennt, stammt aus Auszügen der Huawei-Dokumentation (die Seite selbst ließ sich nicht abrufen); ob eine neuere SDK-Version weitere Sprachen mitbringt, ist ungeprüft.
- Teil 18: Dass das Mikrofon im Basismodus einer Tastatur gesperrt ist, steht in der offiziellen Dokumentation nur als „Basismodus: nur Tippen, kein Zugriff auf Online-Dienste“; die Sperre des Mikrofons selbst fand ich nur in Beiträgen aus der Entwickler-Community und in deinem Auftrag. Der Hauptgrund gegen die Taste ist darum die fehlende deutsche und englische Offline-Erkennung.
- Teil 18: Mein Rechnertest dazu (nicht Teil des Projekts) prüft nur, dass das Projekt keine Mikrofon-, Sprach-, Audio-, Netzwerk- oder Berechtigungsabfrage-Bausteine enthält; er sagt nichts darüber, wie sich die Tastatur auf dem Gerät verhält.
- Teil 19: Nichts davon ist auf einem Gerät gelaufen, die Oberfläche (`KeyboardPage` mit den zwei Glas-Schichten, `KeyCap`, `OneHandStrip`, `QuickSettings`, `ThemeBridge`) ist nicht kompiliert und nicht gesehen. Geprüft sind die Logik (Stufen, Speichern und Laden, Übernahme der alten Haptik, Akzentfarben mit Kontrast, WAV-Aufbau, Geometrie des Einhandmodus) mit dem strengen Compiler gegen Nachbildungen der Kit-Schnittstellen und mit eigenen Tests.
- Teil 19: Ob `WithTheme` im Fenster des Tastaturpanels die Systemfarben (`sys.color.*`) und die eigenen Ressourcen aus `dark/` auf Hell oder Dunkel umstellt, ist ungeprüft. Die Doku beschreibt es für Seiten und Dialoge. Der Weichzeichner bekommt den Modus zusätzlich ausdrücklich mit; ob er ihm folgt, ist offen.
- Teil 19: Weichzeichner und Deckkraft lassen sich auf einem Knoten nicht mischen, deshalb gibt es zwei Schichten (Weichzeichner, darüber die Farbschicht mit Deckkraft). Wie viel von der App dahinter durchscheint, hängt von der Transparenz des Panelfensters ab (siehe oben, offener Punkt zum Weichzeichner).
- Teil 19: Der Tastenton ist der unsicherste Teil. Ob `SoundPool` die im Code erzeugte WAV-Datei annimmt und ob der Tastaturprozess Ton abspielen darf, weiß ich nicht. Geht etwas schief, schaltet sich der Ton nach dem Fehler still ab und es steht ein Eintrag im Protokoll; die Tastatur tippt weiter. Die Stufen (Lautstärkefaktoren 0,18, 0,45, 0,9) und die Klangform (1650 Hz, 26 ms) sind Schätzwerte; der Ton läuft über die Medien-Lautstärke, nicht über die Systemklänge der Tasten.
- Teil 19: Die drei Vibrationsstufen (5, 9, 16 ms) sind eine Annahme darüber, wie sich der Motor anfühlt. Ob „Leicht“ auf deinem Gerät überhaupt spürbar ist und „Kräftig“ nicht zu grob, zeigt nur das Ausprobieren.
- Teil 19: Im Einhandmodus gilt die Anpassung an die Finger (Teil 9) für beide Betriebsarten gemeinsam, obwohl die Tasten schmaler sind. Die Simulation im Entwicklermenü prüft das Tippmodell weiter auf der vollen Breite.
- Teil 19: Die Tasten in der Bearbeitungs-, Zwischenablage- und Emoji-Fläche folgen der Glas-Stärke nicht (sie behalten ihre volle Deckkraft); die Akzentfarbe gilt dort.
- Teil 19: In `KeyActions` gibt es noch einen toten Zweig für den alten Haptik-Schalter (`SettingKey.HAPTICS`); er wird nicht mehr erreicht. Das Overlay des Tippmodells (`TouchLayer`) benutzt weiter die Systemfarbe.
- Teil 19: Die Akzentfarben habe ich nach Kontrast gewählt (mindestens 3 : 1 gegen Weiß sowie gegen die helle und die dunkle Fläche). Ob sie dir gefallen, ist Geschmack.
- Teil 20: **Die ganze Oberfläche der Einstellungs-App ist nicht kompiliert und nicht gesehen** (`SettingsPage`, `Chrome`, `Rows`, `Prompts`, alle Reiter und Seiten, geänderte `DictionaryPage`, `TouchAdaptPage`). Die Logik ist mit dem strengen Compiler gegen Nachbildungen der Kit-Schnittstellen geprüft; die Oberfläche nur mit Regeln am Quelltext (keine Emoji, keine festen Farben, Symbole nur über `Symbols`, jeder Text aus den Ressourcen, jede Einstellung erreichbar, Klammern ausgeglichen).
- Teil 20: Die Bausteine des Harmony Design Systems (`HdsNavigation`, `HdsNavDestination`, `HdsTabs`, `barFloatingStyle`, `hdsMaterial`) habe ich aus Auszügen der offiziellen Dokumentation gelesen, nicht gegen das installierte SDK geprüft. Unsicher sind vor allem: Form von `titleBar` und `bindToScrollable`, `hideTitleBar`, `onBackPressed` und `onShown` an `HdsNavDestination`, die Farbe `maskColor` als Ressource, das Verhalten des einklappenden Titels (ich setze keinen Titelmodus). Schlägt ein Name im Build fehl, steht er in genau einer der drei Dateien `SettingsPage.ets`, `Chrome.ets`, `Material.ets`; die klassische Navigation ist die Ausweichlösung.
- Teil 20: Das Material der Tab-Leiste steht auf „Adaptiv“ (das System entscheidet). Die Karten benutzen Weichzeichner und Systemfarbe, nicht `hdsMaterial`; ob sie sich neben der schwebenden Leiste stimmig anfühlen, ist Geschmack und ungesehen.
- Teil 20: Neue Symbolnamen (`house`, `lock`, `ellipsis`, `chevron_right`) sind wie alle früheren ungeprüft. Ebenso `bundleManager.getBundleInfoForSelfSync` für die Versionsanzeige, `TabBarSymbol` für die Symbole der Tab-Leiste und die Ränder: Ob `enableComponentSafeArea` zusammen mit meinem eigenen Abstand oben doppelt Platz lässt, und ob 104 vp unten (`TAB_BAR_CLEARANCE`) für die schwebende Leiste auf dem Handy und dem Tablet reichen, zeigt nur das Gerät.
- Teil 20: Die Seiten benutzen `Scroll` statt `List`, damit sich der Titel einklappen lässt; bei langen Listen (Wörterbuch-Seite) bleibt es bei `List`. Bei sehr vielen Zeilen ist `Scroll` weniger sparsam mit dem Speicher; die Einstellungsseiten haben nur wenige Dutzend Zeilen.
- Teil 20: Der Austausch über `settings.json` setzt voraus, dass die UIAbility und die Tastaturerweiterung denselben `filesDir` sehen (siehe Teil 6). Ist das nicht so, ändern Schalter in der App nichts an der Tastatur, und die Liste unter „Datenschutz“ bleibt leer. Der Test steht oben beim Wörterbuch; er prüft dasselbe.
- Teil 20: Die Tastatur sieht einen Löschvermerk erst am nächsten Eingabefeld oder nach höchstens einer Sekunde bei offenem Feld. Bis dahin liegen gelernte Wörter noch im Arbeitsspeicher und wirken in Vorschlägen.
- Teil 20: Eine eingelesene Sicherung gilt in der Tastatur ab dem nächsten Eingabefeld (Einstellungen, Wörterbuch, Tippanpassung) beziehungsweise ab dem nächsten Öffnen der Zwischenablage- oder Emoji-Fläche. Erkannt wird die Änderung am Stempel der Datei; das habe ich am Rechner geprüft, nicht auf dem Gerät. Hat die Tastatur im selben Moment ein gelerntes Wort noch nicht geschrieben (kurze Verzögerung vor dem Speichern), liest sie nicht neu und schreibt danach ihren Stand über die eingelesene Datei. Dann hilft es, die Sicherung noch einmal einzulesen, ohne dazwischen zu tippen.
- Teil 20: Die Zahl der Einträge in der Liste unter „Datenschutz“ kommt aus den Dateien; bei Messwerten gibt es keine Zahl, nur die Größe.

## Änderungen nach dem Gerätetest (Easyabroad, Doitong)

- **Autokorrektur ohne Flackern:** Ersetzt die Tastatur ein Wort, ändert sie im Feld nur den Teil, der sich ändert („nciht“ zu „nicht“ lässt das „n“ stehen), und schickt es als ein Löschen und ein Einfügen ab, statt als Kette einzelner Aufrufe (bisher: erst ein Zeichen, dann der Rest, dann das neue Wort, jeweils bis zu 60 ms auseinander).
- **Doppelte Leertaste:** Das zweite Leerzeichen wird auch dann zu „. “, wenn die Tastatur das Textende gerade nicht kennt (das Feld antwortet langsam). Die Tastatur verlässt sich dann darauf, dass sie selbst eben ein Leerzeichen hinter einem Wort geschrieben hat.
- **Shift beim Öffnen:** Ein Feld, dessen Text noch nicht gelesen ist, gilt zunächst als Satzanfang. Die Umschalttaste steht sofort, und zeigt das Lesen etwas anderes, geht sie zurück.
- **Untere Reihe:** Keine Globus- und keine Emoji-Taste mehr. Die Leertaste hat fünf statt drei Einheiten Breite. Langer Druck auf das Komma öffnet die Emoji-Ebene, langer Druck auf die Leertaste wechselt die Sprache, „Tastatur wechseln“ steht in den Schnelleinstellungen.
- **Cursorereignisse:** Antwortet ein Feld langsam, gelten Cursorbewegungen länger (bis 1,5 s) als von der eigenen Eingabe verursacht.
- **Großes Wörterbuch:** Seit Teil 27 sind echte Wörterbücher dabei (Abschnitt „Wörterbuch-Paket“ unten, Einzelheiten in `tools/README.md`). Sie laufen am Rechner ohne spürbare Verzögerung (Laden in kleinen Schritten, Vorschläge 0,04 ms, Autokorrektur im Mittel 1,6 bis 6,6 ms); auf dem Handy nicht gemessen.
- **Nicht am Gerät geprüft:** Alles oben ist nur am Rechner mit einem nachgebauten Feld getestet. Ob das Flackern in den beiden Apps verschwindet und ob die Eingabetaste dort schneller reagiert, zeigt erst der Test auf dem Gerät.
- **Eingabetaste und Zeilenumbruch:** Wie lange eine App dafür braucht, steht für die ersten drei Fälle je Feld im Protokoll („Zeilenumbruch: Antwort des Feldes true nach … ms“, nie mit Text). Zeigt der Wert hunderte Millisekunden, liegt die Verzögerung in der App und nicht in der Tastatur.

## Änderungen nach dem Gerätetest, zweite Runde (Aussehen wie iOS 26)

- **Aussehen:** Farben, Abstände und Rundungen sind nach Screenshots der iOS-Tastatur gemessen (dunkel: Fläche #1F1F1F, Tasten #434343 bis #454545, Eingabetaste #007BFD; hell: Fläche #E2E3E8, Tasten weiß, Eingabetaste #017AFF). Alle Tasten haben im dunklen Modus eine Farbe, die Randlinie der Tasten ist dort durchsichtig. Die Tasten sind etwa 43 vp hoch, die Reihen 11 vp, die Tasten 6 vp auseinander, Rundung 10 vp; die obere Kante der Fläche ist abgerundet (`panelRadius`). Auf der Leertaste steht unten rechts „DE“ beziehungsweise „EN“. Die Zahlen stehen in `layout/Board.ets` und in den beiden `color.json`.
- **Bewegung:** Eine gedrückte Taste färbt sich ohne Verzögerung, nach dem Loslassen blendet sie in 160 ms zurück. Der Pfeil „>“ dreht sich mit einer Federkurve.
- **Farbe der unteren Systemleiste:** Die Leiste mit Globus und Zahnrad zeichnet das System, nicht die Tastatur; eine App kann sie nicht umfärben. Das Glas „Dezent“ deckt mit 97 %. Die Glasstufen „Mittel“ und „Stark“ lassen die App dahinter durchscheinen; dann stimmen die Farben noch weniger mit der Leiste überein. Welche Fläche die Tastatur dunkel hat, steht seit der dritten Runde unten.
- **Leiste oben:** Links stehen nur der Pfeil „>“ und, wenn der Verlauf eingeschaltet ist, die Zwischenablage. Der Pfeil blendet die Werkzeugleiste (Bearbeiten, Emoji, Tastatur wechseln, Einstellungen) anstelle der Vorschläge ein; Tippen auf eine Taste schließt sie wieder.
- **Leertaste beim Kaltstart:** Die Tasten bekommen jetzt einen Schlüssel, der den Stand der Berechnung des Layouts enthält. Vorher behielt `ForEach` bei einer Größenänderung des Fensters die Geometrie aus dem ersten Aufbau, was die Leertaste nach oben schob. Das ist die wahrscheinlichste Ursache, aber am Gerät nicht bestätigt.
- **Symbole zu klein:** Die Vektorsymbole der Tasten hatten die Zeichenfläche in der falschen Einheit (vp statt px) und erschienen klein in der Ecke. Die Größe der Zeichenfläche wird jetzt aus der Dichte des Bildschirms berechnet (`KeyGlyph.ets`).
- **Nicht am Gerät geprüft:** Nichts davon. Offen sind vor allem: die Farbe der Systemleiste im hellen Modus (#E2E3E8 ist geschätzt, ich brauche dafür einen Screenshot), ob die abgerundeten oberen Ecken sichtbar werden (das Tastaturfenster muss dafür durchsichtig sein), und ob die Leertaste jetzt auch beim ersten Öffnen richtig sitzt.

## Änderungen nach dem Gerätetest, dritte Runde (Symbole, Farben, Tastenanimation)

- **Symbole:** Auf dem Screenshot waren alle Symbole zu dicken Klumpen geworden (Zwischenablage als gefülltes Quadrat). Ursache: Das Shape skaliert die Linienstärke mit dem Verhältnis von Fläche zu viewPort (hier 22 vp zu 8 vp, also 2,75), die Stärke stand aber mit 2 vp in Fläche statt in Rasterschritten. Jetzt ist sie 1,75 Rasterschritte, ausgedrückt im Maß des viewPort (geteilt durch die Dichte), das sind bei 22 vp Kantenlänge etwa 1,6 vp. Pfeil der Umschalttaste und das Löschen-Symbol (abgerundete Ecken rechts) sind neu gezeichnet. Aus dem Screenshot gemessen, nicht in der Dokumentation belegt: dass das Shape die Stärke mit dem viewPort mitskaliert.
- **Dunkle Farben nach iOS:** Fläche und Leiste #1F1F1F, alle Tasten #444444, Beschriftung und Symbole reinweiß statt 90 % Weiß (neue Farbe `key_label`, hell schwarz), Eingabetaste in iOS-Blau (#007BFD dunkel, #017AFF hell; neue Farbe `accent_ios`) statt im Blau des Systems (#307AF7). Bei der Akzentfarbe „System“ gilt dieses Blau nur für Eingabetaste und Umschaltsperre; Schalter und Auswahl behalten die Systemfarbe, jede andere Akzentfarbe gilt überall. **Nebenwirkung:** Die Systemleiste unten ist #242424, die Tastatur jetzt #1F1F1F; zwischen beiden liegt eine feine Kante. Wer sie nicht will, setzt `panel_base` und `panel_tint` in `resources/dark/element/color.json` auf #242424 (Tasten dann #474747).
- **Tastenanimation:** Eine gedrückte Buchstabentaste ändert ihre Farbe nicht mehr; die Vorschaublase zeigt den Druck an, wie bei iOS. Die Blase reicht in die Taste hinein, die Taste wird in der Farbe der Blase darübergelegt (eine Fläche), der Buchstabe steht oben. Sie wächst in 80 ms aus der Taste (Skalierung 0,9 auf 1 mit Einblenden) und blendet nach dem Loslassen in 120 ms aus. Funktionstasten färben sich beim Drücken sofort um und blenden in 160 ms zurück. Ist die Tastenvorschau ausgeschaltet, färben sich auch Buchstaben um. Die Zeiten und die Form der Blase sind geschätzt nach dem Verhalten der iOS-Tastatur, nicht von dort gemessen.
- **Eingabetaste „Suchen“:** Die Beschriftung verkleinert sich bis 10 vp, statt abgeschnitten zu werden („Suche“ auf dem Screenshot).
- **Nicht am Gerät geprüft:** Nichts davon. Offen: ob die Blase mit der Taste zusammen schön aussieht (die Fläche entsteht aus zwei Rechtecken, an der Naht ist eine kleine Einbuchtung gewollt), ob die Stärke der Linien stimmt, und die Kante zur Systemleiste.

## Vierte Runde nach dem Gerätetest (nur Deutsch, Leertaste, Eingabetaste)

- **Leertaste halten = nur Cursor.** Gut eine Drittelsekunde auf der Leertaste halten (oder waagerecht ab 16 vp wandern) startet den Cursormodus; weiter waagerecht wandern bewegt den Cursor um Zeichen, senkrecht um Zeilen. Die Sprache wechselt die Tastatur auf diesem Weg nie mehr. Die Funktion `longPressSpace` gibt es nicht mehr; die Sprache wechselt nur noch das Feld „DE/EN“ in der Leiste (es erscheint seit Teil 26, sobald mehr als eine Sprache aktiv ist) oder die Einstellung in der App.
- **Doppel-Leertaste in Apps wie EasyAbroad.** Ob aus zwei Leerzeichen „. “ wird, entscheidet jetzt, was die Tastatur selbst geschrieben hat (Wort, Leerzeichen, zweites Leerzeichen innerhalb von 650 ms). Das Textende des Feldes darf nur noch widersprechen; ist es leer, unbekannt oder verspätet, gilt die Eigenmitschrift. Lehnt das Feld das Löschen des ersten Leerzeichens ab, folgt ein zweites Leerzeichen, nie „ . “. Ein Auswahlende von −1 gilt nicht mehr als Auswahl. Im Protokoll (hilog, Stichwort `Eingabe`) steht in den ersten Fällen, woran es lag.
- **Cursor ohne Warten.** Cursorschritte gehen alle gleichzeitig an das Feld, statt auf die Antwort jedes einzelnen zu warten (in Apps mit langsamer Antwort kostete jedes Zeichen sonst deren ganze Antwortzeit).
- **Zahlen- und Symbolebene.** Die Leertaste führt dort zurück zu den Buchstaben (nicht in Zahlen- und Telefonfeldern).
- **Verschluckte Buchstaben (l → o, s → e, untere Reihe → mittlere Reihe).** Ursache: Die Tastenvorschau ist eine Ebene über der Tastenfläche, die auch unsichtbar (Deckkraft 0) an der Stelle der zuletzt getippten Taste stehen bleibt. `HitTestMode.None` gilt laut Dokumentation nur für das Element selbst; der Text in der Blase hatte den Standardmodus und blockierte deshalb die Tastenfläche darunter, also die Taste direkt über der zuletzt getippten. Jetzt hat jedes Element der Ebenen über den Tasten (Vorschau, Alternativenleiste, Overlay des Tippmodells) selbst `HitTestMode.None`; ein Test prüft das im Quelltext.
- **Tasten am Rand.** Die Berührungsfläche reicht zusätzlich bis zur Leiste, an die Seitenränder und bis zum unteren Rand des Panels; vorher lagen dort tote Streifen. Das Sprachfeld hat eine Tippfläche in voller Leistenhöhe.
- **Langsame Felder (EasyAbroad).** „. “ wartet auf die Antwort des Löschens nur 150 ms und hält die Warteschlange höchstens 320 ms an (vorher bis zu 1,5 s je Antwort, daher stand die Tastatur sekundenlang still und der Punkt kam nicht). Cursoraufträge halten die Warteschlange höchstens 200 ms an.
- **Eingabetaste im Browser.** Bei Aktionstypen (Los, Suchen, Senden, Weiter, Fertig, Zurück) sendet die Tastatur zuerst den Typ des Feldes als Funktionstaste, bei Ablehnung oder Fehler danach „Bestätigen“ (1). Am Gerät nicht geprüft.
- **Nur Deutsch.** „Deutsch und Englisch zusammen“ ist ab Werk aus; einmalig beim ersten Start dieser Fassung wird auch die Sprache auf Deutsch gestellt (Stand der Standardwerte `defaults_rev` in der Einstellungsdatei). Wer Englisch zusätzlich will, schaltet es in der App wieder ein.
- **Wörterbuch.** Seit Teil 27 liegen echte Wörterbücher im Projekt (`dict_de.tdb`, `dict_en.tdb`, `dict_ar.tdb`). Beim Einspielen dieses ZIPs die drei `.tdb`-Dateien **mit übernehmen**; sie ersetzen Platzhalter oder mit `tools\woerterbuch-bauen.cmd` selbst gebaute Dateien. Dieses Skript (älterer Weg, Leipzig-Korpora) nicht mehr ausführen, es würde die besseren Dateien überschreiben.

## Fünfte Runde nach dem Gerätetest (deckendes Schwarz, Ecken, Leiste unten)

- **Ursache der rötlichen, durchsichtigen Fläche.** Apps wie der Huawei-Browser (und das Testfeld der Einstellungs-App mit `keyboardAppearance(IMMERSIVE)`) bitten die Tastatur um „immersives Licht“. Die Tastatur hat das bisher immer befolgt: Dann zeichnet das System die Tastatur durchsichtig in den Farben der App, färbt die Leiste darunter (Weltkugel, Einstellungen) mit und setzt einen Lichtsaum an die oberen Ecken. Daher der Rotstich, die aufgehellten Ecken und die grünliche Leiste unten.
- **Neu: „Farbe der App übernehmen“ (Einstellungen › Erscheinungsbild), ab Werk aus.** Aus: Die Tastatur setzt den Immersivmodus immer auf „keiner“ und bleibt in jeder App gleich. Wirkt ab dem nächsten Eingabefeld.
- **Glas ab Werk „Aus“.** Voll deckende Fläche ohne Weichzeichner (Tasten #444444). Beim ersten Start dieser Fassung wird die gespeicherte Glas-Stärke einmal auf „Aus“ gestellt (Stand der Standardwerte 3, `defaults_rev`); danach gilt die eigene Wahl. Ungültige gespeicherte Werte werden ebenfalls zu „Aus“.
- **Keine Randlinie oben, keine gerundeten Ecken mehr, Farbe #242424.** Der zweite Screenshot zeigte: Das System füllt das Fenster der Tastatur und die Leiste darunter selbst mit #242424 (neutrales Grau). Meine Fläche in #1F1F1F lag darin; mit den gerundeten Ecken blieben hellere Dreiecke in der Farbe des Systemfensters stehen, und die Leiste war 5 Stufen heller als die Tasten. Jetzt ist die Fläche eckig und im dunklen Modus #242424, also eine durchgehende Fläche von der Vorschlagsleiste bis zur Leiste unten. iOS hat #1F1F1F; der Unterschied von 5 Stufen ist kleiner als die Naht, die er vorher hatte.
- **Tastenanimationen wie bei iOS.** Gedrückte Taste: Die Fläche wechselt beim Aufsetzen sofort die Farbe und beim Loslassen sofort zurück (vorher 160 ms Rückblende). Tastenvorschau: Die Blase erscheint beim Aufsetzen sofort und ist beim Loslassen sofort weg (vorher 80 ms Wachsen mit Skalierung 0,9 und 120 ms Ausblenden). Ein Test prüft, dass `KeyCap` und die Vorschau keine Animation und keine Skalierung enthalten.
- **Grenze: die Leiste unten.** Die Leiste mit Weltkugel und Einstellungen ist das „Systempanel“ von HarmonyOS (im Programmierer-Teil als `inputMethodSystemPanelManager` ein System-Interface). Eine Tastatur-App kann ihre Farbe nicht setzen, sondern nur über den Immersivmodus beeinflussen. Ob sie mit „Immersiv: keiner“ ebenfalls schwarz wird, ist am Gerät zu prüfen; bleibt sie heller, liegt das am System.

## Sechste Runde nach dem Gerätetest (EasyAbroad: Cursor ohne Nachlaufen)

*Stand Teil 24. In EasyAbroad und Droitong blieb der Cursor danach unbrauchbar langsam; der Pilot wurde in Teil 33 neu gebaut, siehe „Cursor in EasyAbroad und Droitong (Teil 33)“ unten. Die Aussagen zu Wartezeit (0,2 s) und zum Verwerfen von Schritten gelten nur noch für schnelle Felder.*

- **Ursache.** Jeder Schritt des Cursors ist ein eigener Aufruf an das Feld (`moveCursor`). Die Android-Umgebung von EasyAbroad arbeitet die Aufrufe nacheinander ab und braucht für jeden eine spürbare Zeit. Beim Wischen auf der Leertaste entstehen mehr Schritte je Sekunde, als sie schafft; die Warteschlange im Feld wuchs, und der Cursor lief noch Sekunden weiter, nachdem der Finger stand. Zusätzlich lief bei jedem Schritt die Nachbereitung der Tastatur (Berührungsspur, Korrektur, Vorschläge).
- **Neu: `CursorPilot`.** Er führt die Cursoraufträge so aus, dass das Feld nie mehr Arbeit bekommt, als es in etwa 0,3 s schafft. In schnellen Feldern geht alles wie bisher auf einmal hinaus (höchstens 126 Aufrufe). Die Antwortzeit je Schritt misst er an den ersten Aufträgen (zuerst nur 6 Schritte). Ab 35 ms je Schritt gilt ein Feld als langsam.
- **Langsames Feld, ohne direktes Setzen:** Eine Gruppe ist so groß, wie das Feld sie in etwa 0,3 s abarbeitet; der Rest verfällt. Der Cursor bleibt dem Finger etwas hinterher, läuft aber nicht nach.
- **Langsames Feld mit direktem Setzen (ab 4 Schritten; weniger gehen als Einzelschritte schneller hinaus):** Die Stelle wird mit einem Aufruf gesetzt (`selectByRange` mit gleichem Anfang und Ende) und danach gelesen (`getTextIndexAtCursor`), unabhängig von der Zahl der Zeichen. Die Schnittstelle sagt nicht, was Anfang gleich Ende bedeutet, und „gesendet“ heißt nicht „angewandt“. Darum zählt nur, was das Lesen danach zeigt. Stimmt die Stelle, ist der Weg bewiesen; bleibt sie beim Wandern nach links zweimal unverändert, lässt sie sich nicht lesen oder lehnt das Feld ab, bleibt es in diesem Feld bei Schritten (nichts wird doppelt bewegt). Im Protokoll (hilog, Stichwort `Cursor`) steht in den ersten Fällen, was geschah.
- **Wege heben sich auf.** Wandert der Finger zurück, bevor der letzte Cursorauftrag abgeschickt wurde, schrumpft dieser (oder kehrt die Richtung um), statt dass das Feld hin und her bewegt wird.
- **Weniger Arbeit je Schritt.** Beim Wischen setzt nur der erste Schritt eines Weges Berührungsspur, Korrektur und Wischwort zurück; die Vorschläge werden beim Loslassen einmal neu berechnet (`cursorDragEnded` im `TouchRouter`).
- **Reihenfolge bleibt.** Getippt wird nach dem Wischen an der neuen Stelle: Cursoraufträge halten die Warteschlange 0,2 s an, das direkte Setzen (Lesen, Setzen, Lesen) bis zu 0,8 s. Antwortet das Feld darauf nie, geht es nach dieser Zeit trotzdem weiter.
- **Grenze.** Alles hier ist gegen ein simuliertes langsames Feld geprüft (60 ms je Aufruf), nicht gegen EasyAbroad selbst. Ob EasyAbroad `selectByRange` und `getTextIndexAtCursor` überhaupt versteht, ist offen; dann arbeitet der Pilot mit begrenzten Schritten.

## Tastenanimation zur Wahl (Teil 25)

*Stand Teil 25. Die Zeiten und der Ablauf wurden in Teil 31 überarbeitet; die aktuellen Werte stehen im Abschnitt „Tastenanimationen überarbeitet (Teil 31)“ unten.*

Einstellungen › Erscheinungsbild › Rückmeldung › „Tastenanimation“ (und in den Schnelleinstellungen der Tastatur). Wirkt sofort, auch in einem offenen Feld.

- **iOS (Voreinstellung):** Wie seit Teil 23: Taste und Blase wechseln sofort, ohne Übergang.
- **Sanft:** Die Animation vor Teil 23, nachgebaut nach meinen früheren Angaben (der alte Code ist nicht mehr da): Die Taste blendet beim Loslassen in 160 ms zurück; die Blase wächst in 80 ms von 90 % auf 100 % und blendet in 120 ms aus. Die Größenänderung geht jetzt vom oberen Rand der Taste aus (vorher von der Mitte der ganzen Tastatur).
- **Gboard:** Nach den Werten der Android-Tastatur (AOSP LatinIME, auf der Gboard aufbaut): Die Vorschau wächst in 35 ms von 70 % auf 100 %, bleibt nach dem Loslassen 70 ms stehen und blendet in 40 ms aus. Die Blase schwebt als eigene Fläche über der Taste (ohne Hals, 6 vp Abstand) und deckt sie nicht ab. Auf der Taste läuft statt der Umfärbung eine Welle von der Berührungsstelle aus: Sie wächst in 180 ms von 20 % auf die volle Größe und blendet beim Loslassen in 160 ms aus (auf der Akzentfarbe weiß mit 30 %). Gboard selbst ist nicht quelloffen; die Welle und die Maße der schwebenden Blase sind Nachbauten nach meiner Erinnerung, nicht nach dem Original.
- **Technik:** `KeyAnimation` und `KeyAnimSpec` in `look/Appearance.ets`; Schlüssel `key_animation` in der Einstellungsdatei (fehlt er oder ist ungültig, gilt iOS). `KeyCap` überblendet die Fläche mit `.animation`, die Welle ist ein Element mit asymmetrischem `TransitionEffect` (wachsen beim Erscheinen, nur ausblenden beim Verschwinden). `TouchRouter` merkt sich die Stelle der Berührung in der Taste (`pressX`, `pressY`).
- **Nicht am Gerät geprüft:** Alles davon. Offen: ob `TransitionEffect` im Fenster der Tastatur wie erwartet läuft, ob die Welle in der Rundung der Taste bleibt (`clip`), wie die schwebende Blase an den Rändern aussieht.


## Sprachen: Arabisch, Arabisch transkribiert, QWERTZ erweitert (Teil 26)

Einstellungen › Sprachen und Layout. Alles wirkt in der Tastatur sofort.

**Aktive Sprachen.** Vier Schalter: Deutsch, Englisch, Arabisch, Arabisch transkribiert. Mindestens eine bleibt aktiv (der letzte Schalter ist ausgegraut). Voreinstellung: nur Deutsch. Wer vorher Englisch gewählt oder die zweisprachigen Vorschläge an hatte, behält Deutsch und Englisch aktiv (einmalige Umstellung, Stand 4 der Standardwerte). Darunter steht „Schreibsprache“: die Sprache, in der sich die Tastatur öffnet, zur Wahl stehen nur die aktiven. Rechts in der Leiste, links neben dem Pfeil nach unten, steht das Sprachfeld (DE, EN, AR, a→ع); es ist immer da (ab Teil 28), auch mit nur einer aktiven Sprache. Sind mehrere aktiv, wechselt ein Tippen zur nächsten aktiven Sprache; ist nur eine aktiv, öffnet ein Tippen die Sprachauswahl. Ein langer Druck öffnet die Auswahl immer. Wählt das System über seine Sprachumschaltung Deutsch oder Englisch, wird diese Sprache dabei aktiv.

**Deutsch: Tastenanordnung.** „Wie bisher“ (10, 9 und 7 Buchstaben, Umlaute und ß als Alternativen bei langem Druck auf A, O, U, S) oder „QWERTZ erweitert“: Ü steht am Ende der oberen Reihe, Ö und Ä am Ende der mittleren, ß hinter dem M. Die Reihen haben dann elf Tasten (oben und mitte) beziehungsweise acht Buchstaben (unten) und sind schmaler. Bei langem Druck bleiben die Akzentvarianten (zum Beispiel ú ù û bei u).

**Arabisch.** Arabische Belegung in drei Reihen (elf, elf und acht Buchstaben, die 28 Buchstaben des Alphabets sind alle Tasten), ohne Umschalttaste. Bei langem Druck: Hamza-Formen (ا: أ إ آ ء ٱ), ؤ bei و, ئ und ى bei ي, ة bei ه, die Zusatzbuchstaben پ چ ژ ڤ گ, und bei ل die Ligaturen لا لأ لإ لآ. Links unten steht die Taste für die Vokalzeichen (Harakat): Sie öffnet die zweite Symbolebene, deren obere Reihe Fatha, Damma, Kasra, Schadda, Sukun, die drei Tanwin, das Dolch-Alif und das Tatweel trägt. Der Beistrich ist ‚،‘, bei langem Druck auf ihn stehen , ؛ ؟ und andere Zeichen; ? und ; haben ؟ und ؛ als Alternative auf der Symbolebene. Ziffern bleiben westlich, die östlich-arabischen (١ ٢ ٣ …) stehen bei langem Druck auf der Ziffer. Die Schreibrichtung und das Verbinden der Buchstaben erledigt das System und die App.

**Arabisch transkribiert.** Deutsche Tasten (folgen der gewählten Anordnung), die Ausgabe ist arabische Schrift. Die Zuordnung ist meine Wahl nach der üblichen Umschrift mit lateinischen Buchstaben, kein Standard:

- Einzelne Buchstaben: a ا, b ب, c ك, d د, e ي, f ف, g غ, h ه, i ي, j ج, k ك, l ل, m م, n ن, o و, p ب, q ق, r ر, s س, t ت, u و, v ڤ, w و, x كس, y ي, z ز. Mit der erweiterten Anordnung: ä ع, ö غ, ü خ, ß ص.
- Folgen werden zu einem Buchstaben, indem die vorigen ersetzt werden: sch und sh ش, ch und kh خ, gh غ, th ث, dh ذ, ph ف, ck ك, qu كو, tsch چ, dsch ج. Doppelte Vokale ergeben den einen langen (aa ا, ii und ee ي, oo und uu و).
- Umschalttaste (einmal oder gesperrt): S ص, T ط, D ض, Z ظ, H ح, K ق, A أ, E ء, I ئ, O ؤ, Y ى. Die automatische Großschreibung am Satzanfang ist in dieser Sprache aus.
- Bei langem Druck auf eine Taste stehen die passenden weiteren Buchstaben (zum Beispiel bei s: ص ش ث, bei h: ح خ ة, bei a: ع أ إ آ ء).
- Der Rückschritt direkt nach einem zusammengezogenen Buchstaben trennt ihn wieder (ث aus „th“ wird ت und ه), statt ihn zu löschen; der nächste Rückschritt löscht wie gewohnt. Vokale werden immer geschrieben; kurze Vokale zwischen Konsonanten lässt die Umschrift nicht weg („salam“ ergibt سالام). Zusammengezogen wird nur, solange der Text vor dem Cursor noch von den eigenen Buchstaben stammt; nach Leerzeichen, Eingabe, Ebenenwechsel oder wenn der Text sich von außen ändert, beginnt die Kette neu.

**Für beide arabischen Sprachen** gibt es seit Teil 27 ein Wörterbuch mit Vorschlägen, Autokorrektur und Lernen (Abschnitt unten), aber kein Wischen und keine Großschreibung. Auf Arabisch lässt sich das Zeichen weiterhin aus dem Popup oder den Symbolebenen schreiben. Das Wörterbuch für Deutsch und Englisch wird unverändert geladen.

**Technik.** `keyboard/lang/Languages.ets` (Kennungen `de`, `en`, `ar`, `ar-tr`, Liste der aktiven Sprachen, Eigenschaften je Sprache), `keyboard/lang/Arabic.ets` (arabische Reihen, Popups, Harakat, Umschrift als reine Funktion `transliterate`), `LayoutProvider.get(..., germanLayout)`. Einstellungen `active_languages` (Text, durch Komma getrennt) und `german_layout` (0/1), Stand der Standardwerte 4. `KeyActions.commitTranslit` ersetzt mit `InputEngine.replaceTail`; `setLanguage` schaltet eine Sprache ein, falls sie es nicht ist. Die System-Untermodi bleiben `de_DE` und `en_US`; Arabisch hat keinen eigenen Untermodus, „Arabisch transkribiert“ meldet `de_DE`.

**Nicht am Gerät geprüft:** Alles davon. Offen: wie das System die arabischen Tasten und die Harakat auf Tatweel darstellt (Schriftart), ob die elf schmaleren Tasten der erweiterten Anordnung gut zu treffen sind, ob die Umschrift in Apps mit langsamem Textfeld (EasyAbroad) sauber ersetzt (sie braucht pro zusammengezogenem Buchstaben einen Lösch- und einen Schreibaufruf), ob die Zuordnung der Umschrift so gemeint war.

## Wörterbuch-Paket: Deutsch, Englisch, Arabisch (Teil 27)

Die Tastatur bringt jetzt echte Wörterbücher mit, gebaut aus öffentlichen Daten (Einzelheiten, Quellen, Lizenzen und Messwerte in `tools/README.md`). Meine Lesart deiner Bitte: „Wörterbuch-Paket für Deutsch, Englisch und Arabisch, Deutsch am wichtigsten, Autokorrektur, Buchstaben- und Wortvorhersage und Rechtschreibung auf Gboard-Niveau“ heißt hier: große, saubere Wörterbücher mit Wortpaaren und Dreiwort-Zusammenhängen und die Anpassung der Engine daran. Ein neuronales Modell wie bei Gboard ist es nicht (siehe Grenzen).

**Was neu ist.**
- `dict_de.tdb` (208 000 Einträge), `dict_en.tdb` (129 000), `dict_ar.tdb` (108 000, neu), zusammen 49 MB im Ordner `rawfile`. Wortformen mit richtiger Schreibung (Haus, I, Paris), Häufigkeit aus gesprochener und geschriebener Sprache gemischt, Folgewörter von rund 30 000 Wörtern und Dreiwort-Kontexte (Folgewörter von Wortpaaren, Dateiformat TDB2; TDB1-Dateien lädt die App weiter).
- **Dreiwort-Wahrscheinlichkeit.** Hinter „ich habe“ zählt das Wortpaar, nicht nur „habe“: „mich“ statt „ich“ (das Zwei-Wort-Muster „habe ich“ stammt aus Fragen). Das Gewicht des Wortpaares wächst mit seiner Belegmenge (`TRIGRAM_PRIOR` 3000, höchstens 0,9). Weil die gespeicherten Zeilen auf die acht häufigsten Folgewörter gekürzt sind, darf ein Wort, das nicht darin steht, nie wahrscheinlicher sein als das seltenste gespeicherte; so bleiben seltene richtige Wörter („vielleicht“) für die Korrektur erreichbar. Am Rechner mit zurückgehaltenen Sätzen: Treffer unter den drei Vorschlägen im Deutschen 15,1 % → 17,8 %, gesparte Buchstaben 49,9 % → 51,2 %.
- **Bereinigte Daten.** Beim Bauen fallen Rauschwörter der Untertitel weg: englische Wörter in deutschen Listen und umgekehrt, Bruchstücke („don“ + „'t“), bekannte Rechtschreibfehler und Tippfehler mit hundertfach häufigerem Nachbarwort (teh, thier, wich, nciht), im Deutschen die Altschreibung (daß, muß, Schloß), im Arabischen Rauschvarianten desselben Wortes mit anderem Hamza-Sitz (مرحبآ, شكرأ, هنآك). Englische Schreibungen ohne Apostroph („dont“, „im“) sind keine Wörter und werden zu „don't“, „I'm“ korrigiert.
- **Arabisch** nutzt dasselbe Wörterbuch für „Arabisch“ und „Arabisch transkribiert“, geladen beim ersten Gebrauch (`DictionaryStore.ensure`). Vorschläge zum Wortanfang und zum nächsten Wort, Autokorrektur beim Leerzeichen, Lernen. In der Umschrift kostet das Weglassen von ا, و, ي wenig, sodass „salam“ → „سالام“ → „سلام“ und „kayf“ → „كيف“ korrigiert werden. Hamza-, Alif-, Ya- und Ta-marbuta-Varianten liegen bei den Korrekturkosten nah beieinander. Kein Wischen, keine Berührungsmodell-Anpassung, keine Großschreibung.
- **Fremdwörter nur bei zwei Sprachen.** Ein Wort aus dem Wörterbuch der anderen Sprache gilt nur dann als bekannt, wenn „Deutsch und Englisch zusammen“ an ist; sonst bliebe ein deutscher Tippfehler, der zufällig ein englisches Wort ergibt, unkorrigiert.
- Der Dreher kostet in der Korrektur 0,6 statt 0,7 (häufigster Tippfehler); die Altlast `TRIGRAM_WEIGHT` und die festen Gewichte sind entfallen.

**Wie du es einspielst.** Das neue ZIP vollständig übernehmen, auch die drei `.tdb`-Dateien. Das Skript `tools\woerterbuch-bauen.cmd` nicht mehr ausführen (es fragt jetzt nach). Du brauchst kein Node.js.

**Messung am Rechner** (1500 zurückgehaltene Sätze aus Alltagsquellen, die beim Bauen fehlten; Tippfehler selbst erzeugt: Nachbartaste, ausgelassener, zusätzlicher, vertauschter, doppelter Buchstabe, fehlender Umlaut):

| | im Wörterbuch | nächstes Wort unter den 3 (Platz 1) | Buchstaben gespart | Tippfehler richtig / falsch / nicht korrigiert |
|---|---|---|---|---|
| Deutsch | 96,2 % | 17,8 % (9,8 %) | 51,2 % | 58,7 % / 7,2 % / 34,2 % |
| Englisch | 98,6 % | 24,7 % (14,3 %) | 53,0 % | 61,3 % / 6,9 % / 31,9 % |
| Arabisch | 91,9 % | 25,8 % (16,8 %) | 46,5 % | 53,0 % / 9,2 % / 37,8 % |

Richtige, aber unbekannte Wörter (Namen, Fachwörter) ersetzt die Autokorrektur zu 4,3 % (Deutsch), 21 % (Englisch) und 9,3 % (Arabisch) fälschlich. Die Autokorrektur-Schwelle (−13,5, Gewicht 4) bleibt, weil Änderungen nur Treffer gegen Fehlkorrekturen tauschten.

**Technik.** `tools/paket/bauen.mjs` (Bau, Filter, Holdout, Dreiwort-Block), `tools/paket/bauen_alle.sh` (drei Sprachen), `tools/build_dict.mjs` (Format TDB1/TDB2). In der App: `keyboard/predict/Scoring.ets` (`ContextRow` mit Dreiwort-Gewichtung), `Dictionary.ets` (`triFind`, `hasTrigrams`), `WordContext.ets` (`prev2`), `EditCosts.ets` (Modi Lateinisch, Arabisch, Umschrift), `Corrector.ets` (Umschrift-Parameter), `DictionaryStore.ets` (`ensure`), `Languages.ets` (`dictionaryLanguage('ar')` = `ar`), `KeyActions.ets` (`isPlainWord` mit arabischen Buchstaben, `isKnown` nur bei zwei Sprachen mit Fremdwörterbuch).

**Grenzen, ehrlich.**
- **Nicht Gboard.** Eine statistische Wortliste mit Zwei- und Drei-Wort-Zusammenhängen versteht keinen längeren Satz, keine Grammatik und keine Bedeutung. „Wie geht es …“ schlägt „um“ statt „dir“ vor, weil die Satzquellen kaum Chat-Sprache enthalten. Die Untertitel liefern nur Worthäufigkeiten, keine Wortpaare; Wortpaare stammen aus Sätzen von Nutzern, Wikipedia, Parlament und Zeitungs-/Technik-Texten. Chatsprache, Slang, Namen, Emoji-Zusammenhang und persönliche Vorlieben kommen nur durch das lernende persönliche Wörterbuch dazu.
- **Messung ist eine Annäherung.** Die Tippfehler sind selbst erzeugt und gleichen echten nur ungefähr; die Sätze stammen aus denselben Quellfamilien wie die Wörterbücher (andere Sätze, aber ähnliche Art). Das Arabische ist im Test besonders optimistisch, weil die Common-Voice-Sätze sich wiederholen. Echte Zahlen liefert nur Tippen auf dem Gerät.
- **Englisch ersetzt unbekannte richtige Wörter zu oft (21 % von nur 66 Testfällen, also grob).** Namen und Fachwörter, die nicht im Wörterbuch stehen, werden eher „korrigiert“. Das Lernen nach wiederholtem Tippen und das persönliche Wörterbuch fangen das ab, aber es bleibt lästig. Abhilfe wäre eine höhere Schwelle für Englisch.
- **Arabisch.** Nur modernes Hocharabisch und etwas Alltagssprache; Dialekte kaum. Rund 8 % der Wörter echter Sätze fehlen im Wörterbuch. Schreibweisen ohne Hamza („الى“, „انشاء“) gelten als Wörter und werden nicht „verbessert“. Kurze Vokale (Harakat) werden nicht vorgeschlagen. Die Umschrift „h“ → ه schreibt „marhaba“ als „مارهابا“ (ح braucht Umschalttaste H); die Korrektur ändert das nicht.
- **Ladezeit und Speicher am Gerät ungemessen.** Der Rechner lädt alle drei in 1,3 s und baut je Sprache rund 100 000 bis 200 000 Zeichenketten im Speicher auf. Auf dem Handy kann das Laden einige Sekunden dauern (Deutsch und Englisch laden beim Start im Hintergrund, Arabisch erst beim ersten Gebrauch), und der Tastaturprozess braucht deutlich mehr Speicher als mit den kleinen Platzhaltern. Wenn das Probleme macht, lässt sich die Größe beim Bauen verkleinern (`--max-words 100000`).
- **Rechtliches.** Die Quelldaten stehen unter verschiedenen Lizenzen (CC BY-SA, CC0, eine nur für Forschung bei HDT, eine nicht-kommerzielle bei PADT). Die Wörterbücher sind nur für private, nicht-kommerzielle Nutzung gedacht; für HDT (nur Wissenschaft) und PADT (nicht-kommerziell) gelten Einschränkungen. Sie liegen in dieser öffentlichen Fassung nicht im Projekt; BUILD.md erklärt, wie man sie selbst baut. Der Quellcode von HType steht unter der MIT-Lizenz (`LICENSE`); sie gilt nicht für die Quelldaten und nicht für Wörterbücher, die du daraus baust.

**Nicht am Gerät geprüft** (alles in diesem Teil; am Rechner laufen 40 Testsuiten):
- ☐ Die App startet, die Tastatur zeigt nach dem Laden Vorschläge (Protokoll „Wörterbuch“: `dict_de.tdb: 208321 Einträge geladen`, entsprechend en und beim ersten arabischen Tippen ar).
- ☐ Ladezeit: Wie lange nach dem Start (und nach dem ersten Wechsel zu Arabisch), bis Vorschläge erscheinen? Läuft das Tippen währenddessen flüssig? Tastaturprozess nach einigen Minuten nicht beendet?
- ☐ Deutsch: „Vielen Dank “ → für; „Ich habe “ → mich; „Mit freundlichen “ → Grüßen; „vieleicht “ → vielleicht; „nciht “ → nicht; „Danke fuer “ → für; „Straße“ bleibt, „daß“ wird zu „dass“.
- ☐ Englisch (Englisch aktiv): „teh “ → the; „dont “ → don't; „Im “ → I'm; „becuase “ → because; „recieve “ → receive.
- ☐ Arabisch: Wortanfang „مرح“ zeigt مرحبا; „مرحبآ “ wird zu „مرحبا “; „السلام “ zeigt عليكم; Umschrift: „salam “ → سلام, „kayf “ → كيف.
- ☐ Namen, Fachwörter und Anglizismen im deutschen Text: werden sie zu oft geändert? (Das Verhalten lässt sich über die Autokorrektur-Stärke verstellen.)
- ☐ Dein eigener Eindruck gegenüber Gboard: Was fehlt am meisten? (Wortpaare für Chatsprache, Namen, Satzzeichenvorschläge?)

### Sprachfeld und Sprachauswahl in der Leiste (Teil 28)

Das Sprachfeld rechts in der Leiste (Kürzel DE, EN, AR oder a→ع, links neben dem Pfeil nach unten) ist jetzt immer sichtbar; vorher gab es es nur bei mehr als einer aktiven Sprache, sodass es mit der Voreinstellung „nur Deutsch“ fehlte.

- **Tippen** wechselt zur nächsten aktiven Sprache. Ist nur eine aktiv, gibt es nichts zu wechseln, und das Tippen öffnet stattdessen die Sprachauswahl.
- **Langer Druck** (rund 0,45 s, mit kurzem Impuls) öffnet die Sprachauswahl immer.
- **Sprachauswahl:** Sie ersetzt die drei Vorschlagsfelder durch die vier Sprachen nebeneinander (DE, EN, AR, a→ع). Die gerade geschriebene Sprache ist mit dem Akzent und einer Fläche hervorgehoben, noch nicht aktive Sprachen stehen blasser. Ein Tippen auf eine Sprache wechselt und schließt die Auswahl; eine bisher nicht aktive Sprache wird dabei aktiv und gespeichert (wie beim Wechsel über das System). Das Sprachfeld selbst steht dabei im Akzent; ein Tippen darauf schließt die Auswahl ohne Wechsel.
- Die Auswahl schließt außerdem beim Tippen einer Taste, beim Öffnen der Werkzeugleiste, der Bearbeitungs-, Zwischenablage- oder Emoji-Fläche und der Schnelleinstellungen sowie bei einem neuen Feld.
- Die Auswahl zeigt Kürzel statt Namen, damit vier Felder in die schmale Leiste passen; für Sprachausgaben tragen sie den ausgeschriebenen Namen.

### Kopierter Text in der Vorschlagsleiste (Teil 29, Punkt 1)

Wie bei Gboard: Wer in irgendeiner App Text kopiert und dann ein Textfeld öffnet, sieht in der Vorschlagsleiste ein Feld „Einfügen: [Anfang des Textes]“. Ein Tippen darauf fügt den Text an der Cursorstelle ein. Das Feld ersetzt die drei Vorschläge, solange es steht.

**Woher die Tastatur weiß, dass kopiert wurde.** Sie hört auf die Meldung des Systems „Zwischenablage geändert“ (`pasteboard.on('update')`) und merkt sich den Änderungszähler (`getChangeCount`). Ein Hintergrunddienst läuft nicht; die Meldung kommt nur, solange der Tastaturprozess lebt. Wurde kopiert, während die Tastatur gar nicht lief, erkennt der neue Prozess es am gespeicherten Zähler (`clipseen.txt`, nur eine Zahl, nie ein Inhalt) und bietet den Text im ersten Feld an. Beim allerersten Start gilt der vorhandene Inhalt als alt und wird nicht angeboten.

**Zwei Wege, je nach Berechtigung:**
- **Mit Zugriff (`ohos.permission.READ_PASTEBOARD`):** Die Tastatur liest den Text selbst und zeigt ihn („Einfügen: …“, auf 48 Zeichen gekürzt). Ein Tippen fügt ihn direkt ein. Ist der Verlauf der Zwischenablage an, steht der Text auch dort.
- **Ohne Zugriff:** Die Leiste zeigt den Einfügen-Knopf des Systems (`PasteButton`). Ein Tippen darauf gibt der Tastatur das Lesen für diesen Moment frei, der Text wird eingefügt.

**Fallback, wenn das System das Lesen oder Einfügen blockiert.** Es stürzt nichts ab, jeder Fehlerfall ist abgefangen:
- Gibt das System den Knopf in der Leiste nicht frei oder scheitert das Lesen (auch mit Ausnahme), meldet die Leiste 2,5 Sekunden lang „Einfügen nicht freigegeben“ und fügt nichts ein. Das Feld selbst bleibt benutzbar (lang drücken › Einfügen, oder die Einfügen-Taste der Bearbeitungsfläche).
- Im Menü der Zwischenablage (Klemmbrett-Symbol) lädt „Einfügen“ den Text seit Teil 29 **nur in den Puffer der Tastatur**, also in den Verlauf, und fügt ihn nicht von selbst ein. Die Leiste sagt „Übernommen – Eintrag antippen zum Einfügen“, die Fläche bleibt offen. Erst ein Tippen auf den Eintrag fügt ihn ein. So geht der Text nicht verloren, auch wenn das direkte Einfügen vom System gesperrt wird.

**Wann nichts angeboten wird:** im Passwortfeld nie (es wird dort auch nicht gelesen); wenn die Zwischenablage keinen Text enthält (Bild, Datei), nur Leerraum oder mehr als 5000 Zeichen; wenn der Schalter „Kopierten Text anbieten“ (Schnelleinstellungen und Einstellungen › Eingabe, Voreinstellung an) aus ist; und kein zweites Mal für denselben Text, wenn er schon benutzt oder weggetippt wurde. E-Mail-Felder bekommen das Angebot (kopierte Adressen sind der häufigste Fall).

**Wann es verschwindet:** sobald du eine Taste tippst, wischst, die Leertaste, Löschen oder Eingabe drückst, oder auf eine Taste aufsetzt (beim Knopf des Systems, damit nichts über ihm liegt); beim Ende des Feldes; nach fünf Minuten; und beim Kopieren eines neuen Textes wird es durch das neue Angebot ersetzt.

**Zugriff erlauben.** Einstellungen-App › Eingabe › „Zugriff auf die Zwischenablage erlauben“ fragt das System. Hast du früher abgelehnt, zeigt das System den Dialog nicht noch einmal; dann öffnet sich ein Systemfenster mit dem Schalter der Berechtigung. Der Zugriff lässt sich dort jederzeit zurücknehmen.

**Wichtig für die Installation:** `READ_PASTEBOARD` ist eine eingeschränkt freigegebene Berechtigung. In DevEco Studio gelingt die Installation mit **File › Project Structure › Signing Configs › „Automatically generate signature“**, weil die Debug-Signatur sie dann mitnimmt. Schlägt die Installation mit **Fehler 9568289** fehl (Berechtigung nicht erlaubt), lösche in `entry/src/main/module.json5` in `requestPermissions` den ganzen Eintrag `{ "name": "ohos.permission.READ_PASTEBOARD", … }` (elf Zeilen) und das Komma davor. Danach läuft alles weiter, nur über den Weg ohne Zugriff (Knopf des Systems). Die Zeile „Zugriff erlauben“ in den Einstellungen bleibt dann ohne Wirkung.

**Test (am Gerät):** Schnelleinstellungen › „Kopierten Text anbieten“ ist an. In einer anderen App Text kopieren, in ein Textfeld mit HType wechseln: Die Leiste zeigt „Einfügen: …“ (oder den Einfügen-Knopf des Systems, wenn der Zugriff nicht erlaubt ist). Tippen: Der Text steht im Feld. Erneut Feld öffnen: Das Angebot ist weg. Passwortfeld: kein Angebot. Eine Taste tippen, bevor du das Angebot benutzt: es verschwindet. Tastaturprozess beenden (Tastatur wechseln und zurück), vorher in einer App kopiert: Im ersten Feld steht das Angebot. Zwischenablage-Menü › „Einfügen“ ohne Zugriff: „Übernommen – Eintrag antippen zum Einfügen“, Feld bleibt leer, Tippen auf den Eintrag fügt ein.

**Nicht am Gerät geprüft (ehrlich):** ob `pasteboard.on('update')`, `getChangeCount` und `hasDataType` im Tastaturprozess ohne Berechtigung funktionieren (der Quelltext fängt Fehler ab, im schlechtesten Fall fehlt nur die automatische Erkennung, und der Knopf des Systems bleibt); ob der Knopf in der Leiste vom System als „nicht verdeckt“ freigegeben wird und das Lesen danach aus dem Tastaturprozess gelingt; ob die Installation mit der Berechtigung durchgeht. Am Rechner laufen 30 Testsuiten mit 2368 Prüfungen (82 neu für dieses Angebot: Zustandsmaschine mit einer Nachbildung der Zwischenablage, alle Fehlerfälle, Neustart, Wettlauf bei späten Antworten, Passwortfeld, Verdrahtung in `KeyActions`, Oberfläche am Quelltext).

**Hinweis zum Stand des Projekts:** Der Ordner enthält außerdem Vorarbeiten für Punkt 5 deiner großen Anfrage (Aufräumen beim Beenden, weniger unnötiges Neuzeichnen und die verzögerte Korrektursuche; Punkt 2, das E-Mail-Gedächtnis, ist seit Teil 30, Punkt 3, die Tastenanimationen, seit Teil 31 und Punkt 4, das Schließen und Öffnen von selbst, seit Teil 32 durchgesehen und getestet, siehe unten). Sie sind noch nicht durchgesehen und nicht wie Punkt 1 am Gerät oder in eigenen Testsuiten geprüft; die bisherigen Suiten (Teil 23 und 25 für die Animationen) sind auf die neuen Werte angepasst. Sie werden in den nächsten Schritten einzeln ausgearbeitet.

### E-Mail-Gedächtnis und Domain-Vorschläge (Teil 30, Punkt 2)

**Domains nach „@“.** Sobald ein „@“ hinter einem Anfang einer Adresse steht („max@“), zeigt die Leiste sofort drei Domains: in der Mitte die wahrscheinlichste, links und rechts die nächsten. Ohne gemerkte Adressen sind das gmail.com, outlook.com und icloud.com; die weiteren gängigen stehen in dieser Reihenfolge dahinter: gmx.de, web.de, yahoo.com, hotmail.de, hotmail.com, t-online.de, outlook.de, gmx.net, googlemail.com, yahoo.de, live.de, freenet.de, posteo.de, mail.de, proton.me, protonmail.com, me.com, aol.com, mailbox.org, arcor.de, online.de, gmx.at, gmx.ch, bluewin.ch (27 insgesamt). Es erscheinen immer nur drei Felder; mit jedem weiteren Buchstaben wird gefiltert („h“ zeigt hotmail.de und hotmail.com, „gm“ gmail.com, gmx.de und gmx.net). Ein Tippen setzt die Domain ein und ersetzt, was von ihr schon dasteht. Domains aus Adressen, die du schon benutzt hast, stehen vor den gängigen. Das funktioniert in jedem Feld, in dem die Tastatur mitliest (also auch im Fließtext, dort folgt nach dem Einsetzen ein Leerzeichen); „@name“ (eine Erwähnung) und zwei „@“ lösen nichts aus. Die Domains kommen auch, wenn das Merken ausgeschaltet ist.

**Gemerkte Adressen.** Die Tastatur merkt sich Adressen, die du tippst oder aus der Leiste wählst:
- **Wann:** wenn die Adresse fertig ist, also bei Leerzeichen, Eingabetaste, einem Zeichen, das in keiner Adresse vorkommt (Komma, Doppelpunkt, Klammer), nach dem Wählen eines Vorschlags und am Ende des Feldes oder beim Ausblenden der Tastatur. Ein Punkt am Ende („… an max@web.de.“) gehört nicht zur Adresse. Halbe Adressen, Erwähnungen und Uhrzeiten werden nicht gemerkt.
- **Was gemerkt wird:** höchstens 30 Adressen mit Zähler und Zeitpunkt der letzten Nutzung; die Domain wird klein geschrieben, der Teil vor dem „@“ so, wie du ihn getippt hast. Eine Adresse in anderer Groß-/Kleinschreibung zählt hoch statt doppelt zu stehen. Ist die Liste voll, fällt die am längsten nicht benutzte heraus.
- **Wo sie erscheinen:** In E-Mail- und Benutzernamenfeldern zeigt die Leiste gemerkte Adressen, die so beginnen, schon im leeren Feld die am meisten benutzten (die beste in der Mitte). Ein Tippen ersetzt das Getippte durch die ganze Adresse, im Adressfeld ohne Leerzeichen danach. In normalen Textfeldern gibt es vor dem „@“ keine Adressvorschläge; dort gehören die Felder den Wortvorschlägen.
- **Vergessen:** Ein langer Druck auf eine Adresse in der Leiste vergisst sie. Domains lassen sich nicht ausblenden (feste Liste).
- **Veraltete Leiste:** Hinkt die Leiste dem Text einen Moment hinterher (schnelles Tippen), ersetzt ein Tippen auf ihren alten Stand nichts; sie rechnet neu, und das nächste Tippen wirkt.

**Datenschutz.**
- Die Adressen liegen nur im Arbeitsspeicher der Tastatur und in einer kleinen Datei `emails.json` im App-Speicher (Adresse, Zähler, Zeit). Die Datei überlebt das Beenden des Tastaturprozesses, sonst wäre das Gedächtnis oft leer. Es gibt keinen Netzzugriff und keine neue Berechtigung; keine andere App kann die Datei lesen.
- **Nie in Passwortfeldern:** Dort wird nichts gelesen, gemerkt oder vorgeschlagen, auch keine Domains (gilt für alle vier Passwort-Feldtypen).
- Adressen werden nie protokolliert (`hilog` enthält höchstens Fehlernamen).
- **Ausschalten:** „E-Mail-Adressen merken“ in den Schnelleinstellungen und unter Einstellungen › Eingabe (Voreinstellung an). Aus: nichts wird gemerkt, gemerkte Adressen werden nicht mehr angeboten (die Domains bleiben); die Liste bleibt in der Datei, bis du sie löschst. Sind die Wortvorschläge insgesamt aus, gibt es auch keine E-Mail-Vorschläge.
- **Löschen:** Einstellungen › Datenschutz › „Gemerkte E-Mail-Adressen löschen“; „Alle Daten löschen“ entfernt sie ebenfalls, und „Alles sichern“ und „Sicherung einlesen“ enthalten sie als eigenen Teil. Löscht die App die Datei, gilt das in der Tastatur ab dem nächsten Feld.

**Test (am Gerät):** In einem E-Mail-Feld (Mail-App, Anmeldeseite) „max@“ tippen: Die Leiste zeigt outlook.com, gmail.com, icloud.com (gmail.com in der Mitte). „g“ dazu: gmx.de, gmail.com, gmx.net. Mitte tippen: „max@gmail.com“. Feld verlassen, neues E-Mail-Feld öffnen: In der Mitte steht „max@gmail.com“; „m“ tippen, Mitte tippen: Die Adresse steht im Feld. Lang auf die Adresse drücken: Sie ist weg. In einem Passwortfeld „a@“ tippen: Die Leiste bleibt leer. Schnelleinstellungen › „E-Mail-Adressen merken“ aus: Adressen erscheinen nicht mehr, Domains nach „@“ schon.

**Nicht am Gerät geprüft:** Die Logik (Erkennung, Gedächtnis, Vorschläge, Anbindung an Eingabe, Leiste, Einstellungen, Löschen) ist am Rechner mit einem nachgebildeten Feld geprüft: 31 Testsuiten, 2492 Prüfungen, davon 124 neu (`teil30Test`). Offen bleibt am Gerät: ob die Felder in deinen Apps ihren Typ als E-Mail oder Benutzername melden (Apps mit eigenem Eingabefeld melden oft „kein Muster“; dort gibt es Domains nach „@“, aber keine Adressvorschläge vor dem „@“), ob die Breite der drei Felder für lange Adressen reicht (sie werden mit „…“ gekürzt, das Einsetzen nutzt immer die ganze Adresse) und wie schnell die Leiste nach dem „@“ erscheint (die Berechnung selbst dauert unter einer Millisekunde, dazu kommen vier Millisekunden Wartezeit der Leiste).

### Tastenanimationen überarbeitet (Teil 31, Punkt 3)

Die Einstellung „Tastenanimation“ (iOS, Sanft, Gboard) ist dieselbe wie seit Teil 25; geändert haben sich die Zeiten, der Ablauf beim Loslassen und das Verhalten bei mehreren Fingern.

**Was vorher störte.** Bei iOS verschwanden Taste und Blase im selben Bild wie das Loslassen. Ein schnelles Tippen dauert 30 bis 60 ms, also nur zwei bis vier Bilder bei 60 Hz; die Rückmeldung war dann kaum zu sehen und wirkte abgehackt. Beim Tippen mit zwei Daumen nahm das Loslassen des ersten Fingers die Blase des zweiten mit weg.

**Mindestdauer (neu).** Jede Animation hat eine Mindestdauer ab dem Aufsetzen, in der die Taste gedrückt gezeichnet bleibt und die Blase steht (`holdMs`): iOS 70 ms, Sanft 60 ms, Gboard 100 ms. Bei der Blase zählt das Verweilen nach dem Loslassen mit (Gboard: 100 ms, davon 70 Verweilen; die Blase wird also nach 30 ms weggenommen und die Ebene lässt sie 70 ms stehen). Das Tippen selbst verzögert das nicht: Das Zeichen steht beim Loslassen im Feld. Wer länger als die Mindestdauer drückt, sieht keinen Nachlauf.

**Die Werte:**

| | iOS | Sanft | Gboard |
|---|---|---|---|
| Taste beim Aufsetzen | sofort | sofort | Welle: 30 ms Einblenden, wächst in 150 ms von 25 % auf voll (schnell, dann langsamer) |
| Taste beim Loslassen | 90 ms zurück (vorher sofort) | 160 ms zurück | Welle blendet in 180 ms aus |
| Blase hinein | sofort | 80 ms, ab 90 % | 50 ms, ab 80 % |
| Verweilen nach dem Loslassen | 0 | 0 | 70 ms |
| Blase hinaus | 60 ms (vorher sofort) | 120 ms | 60 ms, schrumpft auf 80 % |
| Mindestdauer ab Aufsetzen | 70 ms | 60 ms | 100 ms |

Die Blase blendet mit „Beschleunigen“ (`FastOutLinearIn`) aus und mit „Verlangsamen“ (`LinearOutSlowIn`) ein, die Fläche der Taste färbt beim Aufsetzen linear um und blendet beim Loslassen mit `EaseOut` zurück.

**Zu den Gboard-Werten:** Die Android-Tastatur (AOSP LatinIME) nutzt für die Vorschau 35 ms hinein (ab 70 %), 70 ms Verweilen und 40 ms hinaus (auf 70 %); das stand bis Teil 30 hier. 35 und 40 ms sind bei 60 Hz nur zwei Bilder, deshalb sind es jetzt 50 und 60 ms (drei bis vier Bilder; bei 120 Hz, wie am MatePad Pro, sechs bis sieben) und 80 % statt 70 %. Das ist meine Abwägung, nicht gemessen. Wer die Werte des Originals will, ändert sie in `KEY_ANIM_SPECS` in `look/Appearance.ets` (eine Zeile je Animation). Die Welle ist ein Nachbau, Gboard selbst ist nicht quelloffen.

**Ablauf im TouchRouter:**
- Jeder Finger besitzt die Blase seiner Taste. Beim Tippen mit zwei Daumen nimmt das Loslassen des ersten nur seine eigene Blase weg; die des zweiten bleibt.
- Hält ein zweiter Finger dieselbe Taste, bleibt sie gedrückt gezeichnet, bis auch er losgelassen hat.
- Tippt man dieselbe Taste kurz nacheinander („ee“), setzt der Zeitgeber des ersten Tippens sie nicht zurück.
- Gleiten auf die nächste Taste, langer Druck (Alternativen, Emoji), Wischen und Cursor über die Leertaste nehmen Taste und Blase sofort weg (kein Nachlauf).
- Layoutwechsel, App-Wechsel und Abbruch (`cancelAll`) räumen alle Zeitgeber und Zustände sofort ab; danach hängt nichts mehr am Router.

**Test (am Gerät):** Einstellungen › Erscheinungsbild › Tastenanimation: je einmal iOS, Sanft und Gboard wählen und in einem Textfeld sehr schnell tippen („hallo welt“), dann langsam. Achte darauf: Ist bei schnellem Tippen jede Taste kurz zu sehen? Wirkt die Blase ruhig, ohne zu flackern? Beim Tippen mit zwei Daumen: bleibt die Blase der zweiten Taste stehen, wenn die erste losgelassen wird? Doppelte Buchstaben („ll“): bleibt die Taste gedrückt, ohne zu flackern?

**Nicht am Gerät geprüft (ehrlich):** Wie die Bewegung aussieht, lässt sich am Rechner nicht prüfen. Geprüft ist der Ablauf (Zeitpunkte, Reihenfolge, Zustände) mit einem nachgebildeten Feld und echten Zeitgebern: 32 Testsuiten, 2544 Prüfungen, davon 52 neu (`teil31Test`); die beiden Behebungen (Verweilen zählt mit, zwei Finger auf derselben Taste) fallen in den Tests durch, wenn man sie ausbaut. Offen am Gerät: ob die Zeiten sich gut anfühlen (sie sind meine Wahl, die Zeiten am Anfang lassen sich in `KEY_ANIM_SPECS` einzeln verstellen), ob `TransitionEffect` der Welle im Tastaturfenster wie erwartet läuft, ob die Welle in der Rundung der Taste bleibt (`clip`), wie die schwebende Blase an den Rändern aussieht und ob die Bildrate beim schnellen Tippen hält (`animation` auf Fläche, Welle und Blase; die Blase ist eine Ebene für alle Tasten und rechnet bei jedem Tippen neu).

### Die Tastatur schließt und öffnet sich von selbst (Teil 32, Punkt 4)

Dein Hinweis: Manchmal, aber selten, schließt und öffnet sich die Tastatur einfach so. Von hier aus lässt sich das nicht nachstellen, und ohne Gerät kann ich den Grund nicht sehen. Ich habe deshalb jede Stelle durchgesehen, an der die Tastatur, ihr Prozess oder ihr Panel sich neu aufbauen kann, und alles behoben, was HType selbst auslösen kann. Dazu kommt eine Anzeige, die beim nächsten Mal zeigt, was passiert ist.

**Drei mögliche Gründe, die von außen gleich aussehen:**
1. Der Prozess der Tastatur wurde beendet (Fehler im Code, Hänger, Speicher) und vom System neu gestartet. Das kann HType verhindern oder zumindest sichtbar machen.
2. Das System hat die Erweiterung sauber neu gestartet (zum Beispiel nach einem Wechsel der Tastatur). Daran ändert HType nichts.
3. Der Prozess lief weiter, aber die App hat ihr Eingabefeld neu aufgebaut oder den Fokus neu gesetzt; das System blendet die Tastatur dann aus und wieder ein. Das passiert mit jeder Tastatur und liegt an der App.

**Was geändert wurde:**
- **Fehlergrenze (`Safe`).** Ein Fehler in der Tastatur, den niemand abfängt, beendet den Prozess; danach startet das System ihn neu (Grund 1). Alles, was die Tastatur an das System hängt, läuft jetzt in einer Fehlergrenze: alle acht Rückrufe in `ImeController` (Eingabe beginnt und endet, Tastatur ausgeblendet, Untermodus, Feldeigenschaften, Auswahl, Anzeige, Zwischenablage), die Verarbeitung jeder Berührung im `TouchRouter` und alle 23 Zeitgeber der Tastaturlogik (`Safe.later` statt `setTimeout`). Ein Fehler dort wird gemeldet, laufende Berührungen und Anzeigen werden verworfen, und die Tastatur arbeitet weiter. Ein Test prüft am Quelltext, dass kein ungeschützter Zeitgeber mehr da ist und jedes `.then(` ein `.catch(` hat.
- **Jeder Schritt für sich.** Beim Ende eines Feldes und beim Ausblenden laufen die Schritte einzeln geschützt: Scheitert der erste, laufen die anderen trotzdem. Vorher blieb das Feld dann als „offen“ stehen.
- **Start ohne Einstellungen.** Scheitert das Laden der Einstellungen oder Dateien, arbeitet die Tastatur mit den Standardwerten. Vorher blieb sie für immer „nicht bereit“, nahm kein Feld an, und das System zeigte eine leere Fläche.
- **Kein überflüssiger Untermodus-Wechsel.** Wechselt das System selbst auf Englisch, folgte die Tastatur und rief danach das System noch einmal auf, auf Englisch zu wechseln. Dieser Rückruf konnte das System dazu bringen, die Tastatur neu aufzubauen. Er entfällt (`SubtypeSync.subtypeToSwitch`). Der Wechsel auf der Tastatur selbst wirkt wie bisher.
- **Fehlerschutz in zwei Stufen.** Was trotzdem durchkommt (zum Beispiel ein Fehler in der Oberfläche), fängt der Beobachter des Systems (`errorManager.on('error')`). Häufen sich die Fehler (mehr als 12 in 10 Sekunden), meldet er sich ab; der nächste Fehler beendet den Prozess dann wie ohne Schutz. Geschrieben wird `fehler.json` jetzt höchstens 12-mal je Zeitfenster.
- **Bereits in Teil 29 vorbereitet, jetzt geprüft:** Ein neues Eingabefeld, die Meldung eines Feldes über seine Eigenschaften und der Abgleich der Einstellungen bauen die Tasten nur noch neu, wenn sich etwas an ihnen ändert; die Größe des Panels wird nur gesetzt, wenn sie sich ändert, Änderungen laufen nacheinander (drei Änderungen während einer laufenden Anpassung: eine sofort, eine am Ende).

**Neu in der App unter Mehr › Entwickler, Gruppe „Fehler und Neustarts“** (die Anzeige braucht keinen eingeschalteten Schalter; die Tastatur führt den Lebenslauf immer):
- **Starts der Tastatur** und **ohne sauberes Ende:** Beim Start schreibt die Tastatur „läuft“ in `lauf.json`, beim sauberen Ende (`onDestroy`) „beendet“. Findet der nächste Start noch „läuft“ vor, ist der Prozess verschwunden: Fehler, Hänger, Speicher oder das System hat ihn beendet. Die Seite zeigt auch, wann die Tastatur zuletzt noch lebte.
- **Blockaden über 1,5 s:** Der Zeitgeber der Tastatur (ein Schlag pro Sekunde, solange ein Feld offen ist) misst, wie spät er kommt. Das System beendet einen Prozess, dessen Oberfläche sechs Sekunden hängt; kürzere Hänger zeigen, dass es in die Richtung geht.
- **Letzter Fehler** wie bisher, jetzt mit Ort („Zeitgeber der Vorschläge: …“).
- **So liest du es:** Schließt sich die Tastatur und „Starts“ steigt, wurde der Prozess neu gestartet; steigt auch „ohne sauberes Ende“, war es Grund 1. Steigt keine Zahl, war es Grund 3 (die App hat das Feld neu gesetzt), und HType ist nicht beteiligt. Gib dazu „Vermerke löschen“ vor dem Test, damit du bei null beginnst.

**Test (am Gerät):** In der App HType unter Mehr › Entwickler „Vermerke löschen“ tippen, dann einen Tag normal tippen, bis es wieder passiert. Danach die Seite wieder öffnen und die Zahlen lesen. Sag mir bitte, was dort steht (Starts, ohne sauberes Ende, Blockaden, Fehlertext) und in welcher App es passiert ist.

**Nicht am Gerät geprüft (ehrlich):**
- Ob das seltene Schließen und Öffnen bei dir wirklich von HType kommt, weiß ich nicht. Geprüft sind die Stellen im Code und die Wirkung jeder Behebung (Testsuite `teil32Test`, 113 Prüfungen mit nachgebildeter Eingabemethoden-Schnittstelle, Gegenprobe: jeder Schutz einzeln ausgebaut lässt Tests durchfallen).
- Die Referenz von Huawei empfiehlt, nach einem gemeldeten Fehler den Prozess selbst zu beenden. HType tut das bewusst nicht, weil ein Neustart genau das ist, was du siehst. Das Risiko: Ein Fehler kann den inneren Zustand durcheinanderbringen. Darum werden bei jedem Fehler Berührungen, Blasen und Zeitgeber verworfen; fällt dir danach etwas Seltsames auf (hängende Taste, leere Leiste), melde es mir mit der Fehlermeldung.
- Fehler in Rückrufen der Oberfläche (zum Beispiel Antippen einer Taste der Schnelleinstellungen) laufen nicht über `Safe`, sondern nur über den Beobachter des Systems.
- „Ohne sauberes Ende“ zählt auch, wenn das System die Erweiterung beendet, ohne `onDestroy` aufzurufen; ob es das bei einem Wechsel der Tastatur tut, ist mir nicht bekannt. Lies die Zahl deshalb zusammen mit den Zeiten.
- Die Blockade-Messung kann zu viel zählen, wenn das Gerät bei offenem Feld für 1,5 bis 6 Sekunden angehalten wird (Bildschirm aus und wieder an); längere Pausen zählen nicht.
- Offen: Beim allerersten Start nach einem Neustart des Prozesses bekommt das Panel zuerst die Standardhöhe und nach dem Laden deiner Einstellungen die eingestellte; weicht deine Tastenhöhe vom Standard ab, springt die Tastatur dann einmal kurz. Das Ändern der Reihenfolge (Einstellungen vor Panel) kann ich ohne Gerät nicht sicher beurteilen und habe es nicht getan.

### Cursor in EasyAbroad und Droitong (Teil 33)

Dein Hinweis: In EasyAbroad und Droitong funktioniert der Cursor nach dem Halten der Leertaste zwar, aber mit riesiger Verzögerung, so dass er unbrauchbar ist. Das war schon in Teil 24 ein Thema; die Lösung von damals (der `CursorPilot`) reichte offenbar nicht.

**Ursache (am Rechner nachgestellt, nicht am Gerät gesehen).** Der Pilot maß, wie schnell das Feld die Cursorschritte *beantwortet*, und hielt daran die Menge der Schritte klein. Die Android-Umgebungen quittieren einen Aufruf aber vermutlich sofort und wenden ihn erst später an, einen nach dem anderen. Der Pilot hielt sie dann für schnell, schickte alle Schritte auf einmal, und das Feld war danach noch lange beschäftigt. Mein Nachbau eines solchen Feldes (Antwort nach 3 ms, Anwenden nach 40, 100 oder 150 ms je Schritt) lief nach 1,5 s Wischen noch 2,5, 8,5 und 13,5 Sekunden nach. Das passt zu „massive Verzögerung“; ob dein Gerät genau so arbeitet, zeigt erst die neue Anzeige (siehe unten).

**Was geändert wurde (`CursorPilot`, neu geschrieben; `InputEngine`, `KeyActions`, `TouchRouter` angepasst):**
- **Er misst an den Meldungen des Feldes, nicht an den Antworten.** Jeder angewandte Schritt löst im Feld die Meldung über die neue Cursorstelle aus (`selectionChange`; die Engine bekam sie schon, reichte sie aber nicht an den Piloten). Eine Gruppe Schritte gilt erst als fertig, wenn das Feld alle gemeldet hat (oder eine Weile nichts mehr meldet). Daraus folgt die echte Zeit je Schritt, und die nächste Gruppe wird so groß, wie das Feld in etwa 0,3 s schafft. Meldet ein Feld gar nicht, zählt wie bisher die Antwort (einmalige Prüfung beim ersten Wischen, höchstens 0,25 s Pause; meldet es später doch, wird das erkannt).
- **Ein Rückstand statt einer Kette von Aufträgen.** Was beim Wischen zu bewegen ist, sammelt der Pilot (rechts/links und oben/unten getrennt, Rückwärtswischen hebt auf) und schickt es in Gruppen hinaus. Der Rückstand ist auf etwa 0,3 s Arbeit des Feldes begrenzt: Der Cursor läuft nach dem Loslassen höchstens noch so lange nach, der Rest verfällt. Vorher war nur eine einzelne Gruppe begrenzt, aufeinanderfolgende Aufträge stauten sich.
- **Der Finger muss in langsamen Feldern weiter wandern (Zahnrad).** Ab 40 ms je Schritt wächst die Strecke je Zeichen mit der Zeit je Schritt, bis zum Vierfachen (ab 160 ms je Schritt); in schnellen Feldern und wenn das direkte Setzen der Stelle geht, bleibt es bei 13 vp je Zeichen und 26 vp je Zeile. Ohne das liefe der Finger dem Cursor davon, und der größte Teil der Strecke verfiele. Mit Zahnrad bleiben beide zusammen: In meinen Nachbauten blieb der Rückstand beim Loslassen bei höchstens gut 0,1 s, und der Cursor stand dort, wohin der Finger ihn wies.
- **Direktes Setzen mit Beweis durch die Meldung.** Setzt das Feld die Stelle (`selectByRange`), beweist die Meldung des Feldes die neue Stelle, ohne dass sie noch einmal gelesen wird (ein Aufruf weniger). Bleibt die Stelle nach rechts dreimal unverändert (bisher unbegrenzt oft), gilt das Setzen in diesem Feld als unbrauchbar.
- **Tippen nach dem Wischen.** Ein Buchstabe nach dem Wischen kommt weiter erst nach den Schritten an; die Warteschlange wartet dazu in langsamen Feldern ohne direktes Setzen bis 1 s (vorher 0,2 s), im Normalfall endet das Warten früher, wenn der Rückstand abgearbeitet ist.
- **Textrand.** Am Textanfang oder -ende ändert sich nichts, es kommt keine Meldung. Das gilt nicht als „Feld meldet nicht“, solange es schon einmal gemeldet hat.

**Neu auf der Entwickler-Seite (App HType › Mehr › Entwickler, Gruppe „Fehler und Neustarts“):** eine Zeile „Cursor im zuletzt bewegten Feld (Uhrzeit): …“ mit Zeit je Schritt, ob das Feld seine Cursorstelle meldet, ob das direkte Setzen geht, Zahl der Schritte, verworfene Schritte und längster Rückstand. Sie enthält nie Text aus dem Feld und lässt sich kopieren. Wisch einmal in EasyAbroad und einmal in Droitong auf der Leertaste, verlasse das Feld, öffne die Seite und schick mir die Zeile; daran sehe ich, ob die Annahme stimmt.

**Nicht am Gerät geprüft (ehrlich):**
- Alles stützt sich auf Nachbauten (Testsuite `teil33Test`, 72 Prüfungen; `teil24Test` ist auf die neue Arbeitsweise angepasst). Ob EasyAbroad und Droitong die Cursorstelle melden, ob sie so arbeiten wie der Nachbau und ob sie `selectByRange` verstehen, ist offen. Melden sie nicht, kann der Pilot ihre Verzögerung nicht sehen; dann bleibt es beim Verhalten wie vorher (Messung an der Antwort), und nur die Zeile auf der Entwickler-Seite zeigt es.
- Die Zahlen (0,3 s Gruppe, 0,3 s Rückstand, Zahnrad 40 ms bis Faktor 4) sind meine Wahl. Bei 150 ms je Schritt braucht der Cursor für 10 Zeichen etwa 1,5 s und der Finger etwa 500 vp: ein langsames Feld bleibt langsam, aber der Cursor folgt dem Finger und bleibt nach dem Loslassen stehen.
- In Feldern mit schneller Anwendung ändert sich nichts Spürbares, außer dass beim ersten Wischen einer Sitzung zuerst sechs Schritte hinausgehen und das Feld kurz beobachtet wird (wie vorher), und in Feldern, die keine Meldung schicken, einmal 0,25 s Pause.


### SMS-Bestätigungscodes in der Leiste (Teil 34)

Dein Wunsch: Kommt eine SMS mit Bestätigungscode, soll die Leiste den Code von selbst anzeigen.

**Was nicht geht, und warum.** Eine Tastatur kann SMS nicht selbst mitlesen. Das System kennt dafür die Berechtigungen `ohos.permission.RECEIVE_SMS` und `ohos.permission.READ_MESSAGES`; laut Huawei-Dokumentation sind beide von der Stufe `system_basic` und nur über eine Freigabe im Zertifikat (ACL) nutzbar, also nur für Apps, die Huawei dafür freigibt. Ob das mit dem Debug-Zertifikat dieses privaten Projekts trotzdem geht, ist offen: Die Zwischenablage (`READ_PASTEBOARD`, ebenfalls `system_basic`) funktioniert ohne Antrag, weil DevEco Studio beim automatischen Signieren ein Debug-Zertifikat mit ACL-Rechten erzeugt, und beide SMS-Berechtigungen sind in der Dokumentation als per ACL beantragbar vermerkt. Ob Huaweis Nachrichten-App SMS überhaupt an andere Apps meldet, und ob die Berechtigung hier angenommen wird, zeigt nur ein Versuch am Gerät. Teil 34 selbst nimmt deshalb keine SMS-Berechtigung auf, weil ein Zertifikat, das sie nicht trägt, die Installation der ganzen App scheitern lässt; der Versuch dafür ist Teil 35 (unten) und lässt sich mit einem Handgriff wieder herausnehmen. Das „Smart Fill“ des Systems (Scenario Fusion Kit) füllt Codes in Felder von Apps aus, braucht aber ebenfalls Antrag und Freigabe und gilt für die App mit dem Feld, nicht für die Tastatur. Eine Benachrichtigung abhören darf eine normale App ebenfalls nicht.

**Was jetzt geht (Weg über die Zwischenablage).** Sobald du den Code kopierst, erkennt ihn die Tastatur. Kopieren kannst du, wie es dein Gerät anbietet: den Kopieren-Knopf an der SMS-Benachrichtigung (falls die Nachrichten-App ihn zeigt) oder die SMS lang drücken und kopieren. Dann zeigt die Leiste im nächsten offenen Feld nur den Code in einer runden Fläche („Code 482913“); ein Tippen fügt nur den Code ein, nicht die ganze SMS. Das Feld erscheint fünf Minuten lang und verschwindet, sobald du tippst oder es wegwischst. Es ist dasselbe Angebot wie „Kopierten Text anbieten“ (Teil 29), und es gelten dieselben Regeln: nie in Passwortfeldern, ausschaltbar mit demselben Schalter.

**Wie erkannt wird (`CodeDetector`).**
- Steht nur der Code in der Zwischenablage (4 bis 8 Ziffern, auch „123 456“, „123-456“ und „G-123456“), ist er es.
- Steht eine ganze SMS da, zählt die Ziffernfolge von 4 bis 8 Ziffern, die einem Stichwort am nächsten steht (höchstens 60 Zeichen entfernt): Code, Bestätigung, Verifizierung, Sicherheit, Passwort, Einmal…, TAN (auch pushTAN, mTAN), PIN, OTP, Login, Freigabe und englische Entsprechungen. Kurze Stichwörter (TAN, PIN, OTP) nur als ganzes Wort.
- Übergangen werden Beträge (1234,56; 1500 €; 20 %), Uhrzeiten und Daten (14:30; 10.11.2026), Telefonnummern (+49 …, in Gruppen geschrieben), Bestell- und Kartennummern (mit Bindestrichen oder Vierergruppen) und Zahlen, an denen Buchstaben kleben (A123456).
- Findet sich kein Code, bleibt alles wie in Teil 29: Die Leiste zeigt den kopierten Text.
- Ein Code kommt nie in den Verlauf der Zwischenablage (er ist kurzlebig und heikel); gewöhnlicher Text kommt weiter hinein. Code und Text werden nirgends protokolliert.

**Dazu:** Felder für Bestätigungscodes (Feldtyp „Einmalcode“, in der Dokumentation ab API 20 mit dem Wert 13) zeigen jetzt den Zahlenblock statt der Buchstabentastatur.

**Nicht am Gerät geprüft (ehrlich):**
- Die Erkennung ist an 43 nachgebauten Texten (SMS-Formen und Texte ohne Code) und 20 000 Zufallstexten geprüft (Testsuite `teil34Test`, 92 Prüfungen), nicht an echten SMS deines Anbieters. Eine Rechnungsnummer in der Nähe eines Stichworts („Nr. 20261110 … bitte bestätigen“) kann als Code durchgehen; die Leiste zeigt dann diese Zahl, und du siehst es vor dem Tippen. Buchstaben-Zahlen-Codes („A1B2C3“) erkenne ich nicht.
- Der Code erscheint nur, wenn die Tastatur die Zwischenablage lesen darf (Zeile „Zugriff auf die Zwischenablage erlauben“ in Einstellungen › Eingabe). Ohne sie zeigt die Leiste den Einfügen-Knopf des Systems und fügt beim Tippen den ganzen kopierten Text ein; erkennen kann sie den Code dann nicht, weil sie den Text nicht sieht.
- Ob die Nachrichten-App auf deinem Gerät in der Benachrichtigung einen Kopieren-Knopf für den Code zeigt, kann ich von hier nicht prüfen.
- Der Feldtyp 13 ist nach der Dokumentation eingetragen und nicht am Gerät gesehen.


### SMS-Code direkt aus dem Systemereignis (Teil 35, Versuch)

Dein Hinweis: Die Zwischenablage läuft bei dir ohne Antrag, DevEco Studio warnt nur vor der Veröffentlichung. Dasselbe könnte für SMS gelten. Ob das stimmt, kann ich von hier nicht wissen; Teil 35 baut den Versuch so, dass er dir Klarheit gibt, ohne die Tastatur zu gefährden.

**Was der Versuch tut.** Mit der Berechtigung `ohos.permission.RECEIVE_SMS` hört die Tastatur auf das Systemereignis „SMS empfangen“ (`commonEventManager`). Kommt eines an, sucht sie darin den Text der SMS (oder das Rohformat, das das System über `sms.createMessage` lesen kann), holt mit dem `CodeDetector` aus Teil 34 den Code und zeigt ihn in der Leiste („Code 482913“, Tippen fügt nur die Ziffern ein, fünf Minuten lang, nie im Verlauf). Der Weg über die Zwischenablage bleibt als Rückfall unverändert.

**Was in der App neu ist.**
- Einstellungen › Eingabe › Gruppe „Bestätigungscodes aus SMS (Versuch)“, Zeile „SMS-Codes automatisch zeigen“: fragt nach der Freigabe. Gefragt wird in der App, nicht in der Tastatur (die hat kein Fenster dafür). Hat der Nutzer früher abgelehnt, öffnet die zweite Anfrage den Schalter in den Systemeinstellungen.
- Die Tastatur abonniert das Ereignis beim Hochfahren und prüft bei jedem neuen Feld erneut; wurde die Freigabe inzwischen erteilt, beginnt sie dann zu hören. Beim Beenden meldet sie sich ab.
- HType › Mehr › Entwickler zeigt die Zeile „SMS-Ereignis (Zeit): …“. Sie sagt, ob abonniert wurde (und warum nicht), wie das Ereignis aufgebaut war (Namen und Art der Parameter, zum Beispiel `pdu:Liste(31)`), wie viele Rohformate gelesen wurden und ob ein Code erkannt wurde. Nie steht dort der Code oder ein Wort der SMS.
- `module.json5`: neuer Block `ohos.permission.RECEIVE_SMS` mit reason und usedScene.

**Was ich nicht wissen kann (deshalb ein Versuch).**
1. **Die Installation.** `RECEIVE_SMS` gehört, wie `READ_PASTEBOARD`, zu den ACL-Rechten der Stufe `system_basic`. Trägt dein automatisch erzeugtes Debug-Zertifikat auch dieses Recht nicht, scheitert schon die Installation („Berechtigung nicht signiert“ o. ä.). Dann den ganzen Block `ohos.permission.RECEIVE_SMS` in `entry/src/main/module.json5` löschen (er ist dort kommentiert); die Tastatur arbeitet wie in Teil 34, der Zwischenablage-Weg bleibt. Der Ordner `keyboard/sms/` kann bleiben; ohne Berechtigung tut er nichts.
2. **Der Ereignisname.** Die Dokumentation nennt `COMMON_EVENT_SMS_RECEIVE_COMPLETED` (Wert `usual.event.SMS_RECEIVE_COMPLETED`); eine Seite schreibt „RECEIVED“. Ich abonniere beide Schreibweisen. Ein Name, den es nicht gibt, kostet nichts: Das Ereignis kommt dann nie.
3. **Die Parameter.** Die Dokumentation sagt nicht, wie das Ereignis die SMS mitgibt. Deshalb nimmt der Versuch alles, was nach einer SMS aussieht: fertigen Text, eine Zahlenliste (Rohformat), einen langen Hex-Text oder eine Liste davon. Die Entwickler-Zeile zeigt, was wirklich ankam.
4. **Ob das System das Ereignis an eine Tastatur gibt.** Die Berechtigung allein sagt nicht, dass Huaweis Nachrichten-App und das System es an Dritte weiterreichen.
5. **Hintergrund.** Das Abonnement lebt nur, solange der Tastaturprozess lebt. Beendet das System ihn im Hintergrund, kommt eine SMS in der Zwischenzeit nicht an. Einen Hintergrunddienst baue ich dafür nicht (Vorgabe: kein Polling im Hintergrund).
6. **Die SDK-Typen.** Ich habe `commonEventManager`, `sms.createMessage` und die Berechtigungsnamen nicht gegen dein installiertes SDK geprüft; sie stammen aus der Dokumentation. Meldet der Compiler dort einen Fehler, schick mir die Zeile.

**Datenschutz.** Der SMS-Text wird nicht gespeichert und nicht protokolliert. Fehler im Bericht nennen nur die Art des Fehlers, nie dessen Meldung. Der Code lebt nur im Arbeitsspeicher, höchstens fünf Minuten. Die Berechtigung lässt sich jederzeit in den Systemeinstellungen zurücknehmen.

**Tests (am Rechner, nicht am Gerät).** `teil35Test`, 123 Prüfungen: Lesen der Parameter in allen Formen (Zahlenlisten mit Vorzeichen, Hex-Text, verschachtelte Listen, Textfeld, leer), Leser mit nachgebautem System-Decoder (auch Fehler und mehrteilige SMS), Abonnieren und Abmelden mit nachgebautem `commonEventManager` (kein doppeltes Abonnieren, Abmelden vor dem Erstellen, Fehler beim Erstellen und Abonnieren, später erteilte Freigabe), Angebot in der Leiste (ersetzt altes, läuft ab, nie im Verlauf), Bericht in der Lauf-Datei, Datenschutz und Verdrahtung anhand des Quelltextes. Die Prüfungen aus früheren Teilen, die „genau zwei Berechtigungen“ verlangten, nennen jetzt drei.


### „. “ nach zwei Leerzeichen in trägen Feldern (Teil 36)

Dein Hinweis: In EasyAbroad und Droitong wirkt „. “ nach zwei Leerzeichen und auch eine automatische Korrektur komisch; auf Nachfrage: Der Text springt im Feld, und der Cursor ruckelt.

**Ursache.** „. “ statt zwei Leerzeichen sind zwei Aufrufe an das Feld: das Leerzeichen davor löschen, dann „. “ einfügen. Diese Apps (die Android-Umgebungen auf dem Huawei-Gerät) wenden jeden Aufruf einzeln und mit Verzögerung an und zeigen dabei jeden Zwischenstand. Im nachgebauten Feld sieht der alte Weg so aus: `hallo` → `hallo ` → `hallo` → `hallo. `. Das Leerzeichen verschwindet kurz wieder, und der Cursor springt einen Schritt zurück und dann zwei vor. Das ist, was du gesehen hast.

**Was jetzt anders ist (nur in trägen Feldern).**
- Die Tastatur misst an den Meldungen des Feldes über seine Cursorstelle (`selectionChange`), wie lange das Feld braucht, bis eine Eingabe bei ihm ankommt (gleitender Mittelwert). Ab 45 ms gilt das Feld als träge; auch die Zeit je Cursorschritt aus Teil 33 zählt dazu. Schnelle Felder und Felder, die ihre Cursorstelle nicht melden, bleiben beim bisherigen Weg.
- In einem trägen Feld hält die Tastatur ein Leerzeichen **hinter einem Wort** bis zu 240 ms zurück (in der Mitschrift steht es sofort, Vorschläge und Großschreibung reagieren wie immer). Folgt ein **zweites Leerzeichen**, geht „. “ als **ein einziger Aufruf** hinaus: Es gibt nichts zu löschen, das Feld zeigt nur `hallo` → `hallo. `, und der Cursor geht nur vor.
- Folgt etwas anderes (Buchstabe, Rückschritt, Zeilenumbruch, Eingabetaste, Cursorbewegung, Ersetzen, Feldwechsel), geht das Leerzeichen zuerst hinaus, in dieser Reihenfolge. Folgt ein Buchstabe, fließen Leerzeichen und Buchstabe sogar zu einem Aufruf zusammen. Kommt das zweite Leerzeichen erst nach den 240 ms, ist der Ablauf wie bisher (Leerzeichen, Löschen, „. “).
- Nie zurückgehalten wird in privaten Feldern, mit Auswahl im Feld, bei ausgeschalteter Doppel-Leertaste und hinter Satzzeichen.

**Die Autokorrektur bleibt, wie sie ist.** Das falsche Wort steht schon im Feld; es zu ersetzen heißt Löschen und Einfügen, also zwei Aufrufe. Schon bisher wird nur der Teil getauscht, der sich ändert („nciht“ → „nicht“ lässt das „n“ stehen). Einen Aufruf, der Text atomar ersetzt, gibt es in der Schnittstelle nicht. Die Vorschau-Schnittstelle (`setPreviewText`, ab API 12) setzt voraus, dass das Feld Vorschautext kennt; ob die Android-Umgebungen das tun, weiß ich nicht, und ich habe sie nicht eingebaut. Bei der Autokorrektur sieht man in diesen Apps also weiterhin kurz das verkürzte Wort.

**Entwickler-Seite.** Neue Zeile „Eingaben im zuletzt benutzten Feld“: nach wie vielen Millisekunden Eingaben im Feld ankommen, ob Leerzeichen zurückgehalten werden, wie oft das geschah und wie oft „. “ als ein Schritt oder als zwei hinausging. Nur Zahlen und feste Wörter, nie Text aus dem Feld.

**Nicht am Gerät geprüft (ehrlich).**
- Die Prüfung läuft an einem nachgebauten Feld (Aufrufe nacheinander angewandt, frühe Antwort, Meldung der Cursorstelle nach jedem Aufruf). Ob EasyAbroad und Droitong sich wirklich so verhalten, zeigt nur das Gerät. Das Feld muss seine Cursorstelle melden, sonst bleibt es beim alten Weg.
- Die Zeit vom Abschicken bis zur Meldung ist kein reines Maß für die Anwendezeit; sie enthält die Warteschlange im Feld. Für die Entscheidung („träge ja/nein“) genügt das. Die Schwelle (45 ms) und die 240 ms sind meine Wahl.
- Das erste Leerzeichen eines Feldes wird erst zurückgehalten, wenn die Tastatur die Trägheit gemessen hat, also nach den ersten Buchstaben.
- Ein Leerzeichen, das ein Feld erst 240 ms nach dem Tippen sieht, ist in trägen Feldern kaum zu bemerken (der Cursor rückt später vor). Wer schnell nach dem Leerzeichen den Cursor im Feld antippt, kann es dort eingefügt bekommen; das ist sehr selten.



### Installationsfehler 9568289 und der abgeschaltete SMS-Versuch (Teil 37)

Nach Teil 35 ließ sich die App nicht mehr installieren: „install failed due to grant request permissions failed“ (Fehler 9568289). Ursache war die Berechtigung `ohos.permission.RECEIVE_SMS` in `module.json5`. Sie gehört zu den ACL-Rechten, die ein Zertifikat ausdrücklich tragen muss. Das von DevEco Studio automatisch erzeugte Debug-Zertifikat trägt nur einen Teil dieser Rechte: `READ_PASTEBOARD` geht bei dir, `RECEIVE_SMS` nicht. Meine frühere Aussage, die SMS-Berechtigung verhalte sich wie die der Zwischenablage, war zu optimistisch.

Geändert:
- `entry/src/main/module.json5`: nur noch `VIBRATE` und `READ_PASTEBOARD`; an der Stelle von `RECEIVE_SMS` steht ein Kommentar.
- `keyboard/sms/SmsPermission.ets`: neuer Schalter `SMS_TRIAL`, ausgeliefert mit `false`.
- `keyboard/ImeController.ets`: beide Starts des SMS-Abonnements stehen hinter `if (SMS_TRIAL)`.
- `settings/ui/InputPage.ets`: die Gruppe „Bestätigungscodes aus SMS (Versuch)“ erscheint nur bei `SMS_TRIAL = true`.

Unverändert: Der Weg aus Teil 34. Kopierst du den Code aus der SMS (oder tippst auf „Kopieren“ in der Benachrichtigung), erscheint er in der Leiste. Das braucht nur `READ_PASTEBOARD`.

Wieder einschalten (nur mit einem Zertifikat, das RECEIVE_SMS trägt): den Block für `ohos.permission.RECEIVE_SMS` mit `reason` `$string:sms_reason` und `usedScene` (Fähigkeiten `KeyboardService` und `IntroAbility`, `when` `always`) wieder in `module.json5` eintragen und `SMS_TRIAL` auf `true` setzen. Der Code in `keyboard/sms/` ist unverändert und getestet (teil35Test).


### Fester Schalter, Versionsnummer und Bericht (Teil 38)

Dein Hinweis nach Teil 37: In EasyAbroad bleiben Cursor, Autokorrektur und Punkt nach zwei Leerzeichen unsauber. Zwei Dinge können dahinterstecken, und beide habe ich behandelt:

1. **Teil 36 war vermutlich nie auf deinem Handy.** Seit Teil 35 ließ sich die App wegen der SMS-Berechtigung nicht installieren (Fehler 9568289); Teil 36 enthielt sie noch. Und die Version stand von Anfang an auf „1.0.0“, du konntest also nie sehen, welcher Stand läuft. Jetzt steht in HType › Mehr › Info bei „Version“ die Nummer **1.0.38**. Zeigt dein Handy etwas anderes, läuft ein alter Stand.
2. **Teil 36 greift nur, wenn das Feld seine Cursorstelle meldet.** Meldet EasyAbroad sie nicht, kennt die Tastatur die Trägheit nicht und hält nichts zurück; im Test mit einem Feld ohne Meldungen sah man dann wieder Leerzeichen, Löschen und „. “. Der neue Schalter **Einstellungen › Eingabe › „Leerzeichen in trägen Apps zurückhalten“** hält das Leerzeichen hinter einem Wort immer kurz zurück (bis 240 ms), unabhängig von der Messung. Kommt ein zweites Leerzeichen, geht „. “ als ein Aufruf hinaus. Er ist ab Werk aus; schalte ihn für EasyAbroad und Droitong ein. In normalen Apps merkst du davon höchstens, dass der Cursor nach einem Leerzeichen eine Winzigkeit später vorrückt.

**Bericht kopieren** (HType › Mehr › Entwickler, Gruppe „Fehler und Neustarts“): ein Knopf, der Version, Gerät und alle Zeilen der Seite (Cursor, Eingaben, Blockaden, letzter Fehler) als einen Text in die Zwischenablage legt. Zum Ablauf: In EasyAbroad ein paar Wörter tippen, zwei Leerzeichen, den Cursor über die Leertaste bewegen, dann HType öffnen und den Bericht kopieren und mir einfügen. Er enthält nie Text aus einem Feld. Das Schreiben in die Zwischenablage braucht keine Berechtigung.

**Nicht geändert:** der Cursor und die Autokorrektur. Für den Cursor fehlt mir jede Zahl von deinem Gerät, und die Autokorrektur bleibt in trägen Feldern zwei Aufrufe (Löschen und Einfügen), also bleibt ein kurzes Schrumpfen. Der Bericht zeigt, wie sich EasyAbroad dabei verhält.

**Geänderte Dateien:** `AppScope/app.json5`, `keyboard/KeyboardSettings.ets`, `KeyboardState.ets`, `KeyActions.ets`, `InputEngine.ets`, `settings/SettingsModel.ets`, `settings/ui/InputPage.ets`, `DeveloperPage.ets`, `AboutPage.ets`, `resources/base/element/string.json`; neu: `settings/AppVersion.ets`, `ReportText.ets`, `ReportCopy.ets`. Test: `teil38Test` (48 Prüfungen).


### Leertaste ohne Verzögerung, Cursor mit Annahme (Teil 39)

Dein Hinweis nach Teil 38: Komma und Autokorrektur sind besser, aber die Leertaste hat jetzt immer eine Verzögerung, und der Cursor in EasyAbroad hat weiter dasselbe Problem.

**Leertaste.** Der Schalter aus Teil 38 hielt das Leerzeichen hinter jedem Wort 0,24 s zurück, in allen Apps, auch in schnellen. Jetzt gilt:
- Felder, die ihre Eingaben melden und schnell sind (unter 45 ms), halten nichts zurück, auch bei eingeschaltetem Schalter. In normalen Apps merkst du also nichts mehr.
- Felder, die träge melden (ab 45 ms), halten das Leerzeichen zurück wie in Teil 36, auch ohne Schalter.
- Felder, die nichts melden, halten es zurück, wenn der Schalter an ist.
- Die Haltezeit ist von 240 auf **180 ms** gesunken. Ein zweites Leerzeichen innerhalb von 180 ms ergibt „. “ in einem Aufruf; kommt es später (bis 0,65 s), klappt es wie früher in mehreren Schritten (Leerzeichen, Löschen, „. “). Das ist der Preis der kürzeren Wartezeit.

**Cursor.** Der Schalter heißt jetzt „Für träge Apps anpassen (EasyAbroad, Droitong)“ und wirkt auch auf den Cursor: Hat sich gezeigt, dass ein Feld seine Cursorstelle **nicht meldet**, rechnet der Pilot bei eingeschaltetem Schalter mit mindestens 100 ms je Schritt. Dann geht der Finger-Weg weiter (Zahnrad), und der Cursor läuft nach dem Loslassen nicht mehr sekundenlang nach. Grund: Meldet das Feld nichts, sieht der Pilot nur die Antwort, und die kommt in diesen Apps vermutlich sofort, also hielt er das Feld für schnell (so war es in Teil 24 und Teil 33). Im Nachbau eines solchen Feldes (100 ms je Schritt, Antwort nach 3 ms) lief der Cursor ohne die Annahme über 1,5 s nach, mit ihr beim ersten Wischen etwa 1 s und beim zweiten unter 0,7 s. Das erste Wischen in einem Feld ist die Messung und bleibt deshalb ungebremst. Meldet das Feld seine Cursorstelle, ändert sich nichts.

**Offen, ehrlich:** Ob EasyAbroad und Droitong ihre Cursorstelle wirklich nicht melden, weiß ich nicht. Die Zahl 100 ms ist geraten. Der Bericht (Entwickler › Bericht kopieren) zeigt in der Cursor-Zeile „meldet die Cursorstelle nicht“ und „100 ms je Schritt (angenommen …)“, wenn das der Fall war; steht dort „meldet die Cursorstelle“, ist die Annahme nicht der Grund, und ich brauche die Zahlen aus dem Bericht. Die Autokorrektur bleibt unverändert (zwei Aufrufe).

**Geänderte Dateien:** `AppScope/app.json5` (Version 1.0.39), `keyboard/InputEngine.ets`, `CursorPilot.ets`, `KeyboardRuntime.ets`, `resources/base/element/string.json`. Test: `teil39Test` (30 Prüfungen).

### Einstellungen und Bericht kommen an: Verbindung zwischen App und Tastatur (Teil 40)

Dein Hinweis mit den Bildschirmfotos: Einstellungen in der App (zum Beispiel die Tastenanimation) wirken nicht auf die Tastatur, nur Änderungen in der Tastatur selbst; die Uhr der Statusleiste liegt über Titel und Zurück-Pfeil der Seiten; und Entwickler › Bericht ist immer leer („Noch kein Start vermerkt“).

**Ursache der ersten und dritten Beobachtung (mein Irrtum seit Teil 20).** Die Tastatur ist eine `InputMethodExtensionAbility`, und die läuft laut Huawei-Dokumentation in einer eigenen, abgetrennten Sandbox. Ihr Ordner `files` ist ein anderer als der der App. Alles, was ich seit Teil 20 über „geteilte Dateien“ gebaut hatte, hat nie funktioniert: Einstellungen (`settings.json`), Bericht (`lauf.json`, `fehler.json`, `devstats.json`), außerdem Wörterbuch, Tippanpassung, E-Mail-Adressen, fixierte Zwischenablage, Emoji und der Löschvermerk. Die Seite „Bericht“ war also nicht leer, weil nichts passierte, sondern weil die App in ihrem eigenen Ordner nachsah. Ein Kommentar in `IntroAbility` deutete es an, ich habe ihn falsch gelesen.

**Warum keine gemeinsamen Ordner.** Geteilte Ordner gibt es nur über eine Datengruppe (`data-group-ids` im Signaturprofil, `dataGroupIds` in `module.json5`, `getGroupDir`). Die Kennung muss für Eingabemethoden von Huawei ausgestellt werden, und das Profil muss in AppGallery Connect von Hand erzeugt werden. Das automatisch erzeugte Debug-Profil von DevEco Studio trägt sie nicht, und ein falsches Profil kann die Installation mit Fehlern wie 9568289 verhindern. Das ist für diese private Version nicht machbar.

**Was jetzt geht: Nachrichten über ein eigenes System-Ereignis** (`commonEventManager`, keine Berechtigung nötig). Beide Seiten senden sich kleine Nachrichten unter dem Namen `de.privat.tasta.event.PEER`, nur zwischen Prozessen desselben Pakets (`bundleName` beim Senden, `publisherBundleName` beim Abonnieren). „Klebrige“ Ereignisse dürfen nur Systemanwendungen senden; eine Nachricht erreicht deshalb nur, wer in dem Moment läuft. Der Ablauf (Code in `common/PeerLink.ets`):
- Die **Tastatur** ist die Quelle der Wahrheit. Sie meldet sich beim Start und bei jedem Eingabefeld mit „hello“ (höchstens alle 4 s) und sendet auf Anfrage ihren ganzen Stand („state“); ändert sie selbst etwas, folgt nach 0,4 s eine Meldung.
- Die **App** sendet jede Änderung als „push“ und merkt sie, bis die Tastatur mit der Nummer des Pushs bestätigt. Kommt keine Antwort (die Tastatur läuft nicht), bleibt die Änderung vorgemerkt und geht beim nächsten „hello“ hinaus, höchstens 10 Minuten lang.
- Ein Stand der Tastatur gilt in der App; darüber liegen die noch nicht bestätigten Änderungen, damit schnelles Umschalten nicht zurückspringt.
- „Zurücksetzen“ und „Alle Daten löschen“ gehen ebenfalls als Nachricht an die Tastatur (der Löschvermerk wirkt dort nur einmal).
- Den **Bericht** (Lebenslauf, letzter Fehler, Messwerte) holt die Entwickler-Seite per Nachricht ab und legt ihn im Ordner der App ab, wo sie ihn wie bisher liest. „Fehlervermerk löschen“ und „Messwerte löschen“ löschen auch auf der Tastatur.
- Nachrichten sind höchstens 60 000 Byte groß (das System erlaubt 64 KB); ein zu großer Bericht verliert zuerst die Messwerte, dann den Lebenslauf.

**Neue Statuszeile** auf den Seiten Tastatur, Eingabe, Erscheinungsbild, Sprachen und Entwickler (`settings/ui/LinkNote.ets`): „Mit der Tastatur verbunden, zuletzt gemeldet um …“, „Änderungen warten auf die Tastatur (n)“ oder „Die Tastatur hat sich noch nicht gemeldet. Tippe unter „Start“ ins Testfeld …“. So siehst du sofort, warum etwas noch nicht wirkt. Der Satz „Änderungen gelten sofort“ aus der Zeit mit geteilten Dateien ist entfernt.

**Statusleiste (zweite Beobachtung).** Das Fenster läuft im Vollbild-Layout; die HDS-Titelleisten setzen dann Titel und Zurück-Pfeil unter die Statusleiste. Beide Titelleisten (`SettingsFrame` in `Chrome.ets`, `HdsShell` in `SettingsPage.ets`) haben jetzt `avoidLayoutSafeArea: true` (Standard laut Dokumentation: false, ab API 20). Die klassische Navigation (Schalter „Klassische Navigation“) blieb unverändert.

**Nicht am Gerät geprüft (ehrlich):**
- Ob das System-Ereignis zwischen App und Tastatur zugestellt wird. Die Dokumentation schließt es nicht aus, ich habe es aber nicht auf einem Gerät gesehen; unbekannt ist auch, ob die strenge Sandbox der Eingabemethoden (Modus ohne „Vollzugriff“) das Abonnieren zulässt. Die Statuszeile zeigt es dir: Bleibt sie bei „noch nicht gemeldet“, obwohl du im Testfeld getippt hast, geht es so nicht, und es steht ein Fehlercode darunter.
- Die Verbindung wirkt nur, solange beide Prozesse leben. Wird die App beendet, bevor die Tastatur eine Änderung bekommen hat, ist sie weg (der Stand der Tastatur gilt dann). Die Tastatur läuft in der Regel, solange sie die aktive ist; bei Speicherknappheit beendet das System sie.
- **Diese Seiten der App sind weiter nicht mit der Tastatur verbunden:** persönliches Wörterbuch (Verwaltung, Import), Tippgenauigkeit und Übung, E-Mail-Adressen, fixierte Zwischenablage, Emoji, Sicherung und Wiederherstellung. Sie lesen und schreiben Dateien im Ordner der App, die die Tastatur nie sieht. Das ist eine eigene Entscheidung: entweder diese Daten in Teilen über dieselbe Verbindung übertragen oder die Verwaltung in die Tastatur verlegen.
- Die Titelleiste ist am Rechner nur am Quelltext geprüft; ob `avoidLayoutSafeArea` auch bei `HdsNavDestination` greift, steht in der Referenz nicht ausdrücklich, nur im Leitfaden (gleiche Optionen). Falls der Titel weiter unter der Statusleiste liegt, schalte „Klassische Navigation“ ein.

**Geänderte Dateien:** `AppScope/app.json5` (Version 1.0.40), `keyboard/KeyboardSettings.ets`, `SettingsStore.ets`, `KeyActions.ets`, `KeyboardRuntime.ets`, `ImeController.ets`, `settings/SettingsModel.ets`, `DisplayText.ets`, `settings/ui/Chrome.ets`, `KeyboardTab.ets`, `InputPage.ets`, `AppearancePage.ets`, `LanguagePage.ets`, `DeveloperPage.ets`, `PrivacyTab.ets`, `pages/SettingsPage.ets`, `resources/base/element/string.json`; neu: `common/PeerLink.ets`, `keyboard/PeerBridge.ets`, `settings/ui/LinkNote.ets`. Test: `teil40Test` (189 Prüfungen: Nachrichtenformat, Ablauf mit Bestätigung, Wiederholung, Verfall und Drosselung, Einstellungen, `KeyActions`, Ende zu Ende über eine Attrappe des System-Ereignisses, Titelleiste und Texte am Quelltext).

### Cursor in EasyAbroad und Droitong: erste Messung, Stelle direkt setzen (Teil 41)

Dein Bericht aus EasyAbroad (Version 1.0.40) in Zahlen: „2500 ms je Schritt, meldet die Cursorstelle nicht, direktes Setzen geht nicht, 2 Schritte, 12 verworfen, längste Gruppe 2503 ms“. Das heißt: Auf einen einzelnen Cursorschritt kam in diesem Feld 2,5 s lang keine Antwort, das Feld meldete keine neue Stelle, und das Auslesen der Stelle über `getTextIndexAtCursor` hat nie geklappt. Der Pilot hielt deshalb die Wartezeit des ersten Schritts für die Zeit „je Schritt“ (2500 ms), verwarf von 14 Schritten zwölf und schickte zwei. Das direkte Setzen (`selectByRange`) hat er gar nicht erst versucht, weil er dazu die Stelle lesen muss.

**Was Teil 41 ändert** (`keyboard/CursorPilot.ets`):
- **Erste Messung kürzer.** Die erste Gruppe wartet nur noch 1 s auf eine Antwort (vorher 2,5 s). Die Zeit je Schritt ist danach höchstens 1000 ms und nicht mehr 2500 ms; der Rückstand wird nicht mehr auf zwei Schritte zusammengestrichen.
- **Stelle über den Text lesen.** Geht `getTextIndexAtCursor` nicht, liest der Pilot den Text vor dem Cursor (`getForward`, was die Tastatur dort für Vorschläge ohnehin tut) und nimmt dessen Länge als Stelle. Ist der Text länger als 20 000 Zeichen, gilt der Weg als unmöglich (die Länge wäre abgeschnitten). Es wird nur die Länge benutzt; der Text selbst kommt nirgends hin, auch nicht in den Bericht.
- **Direktes Setzen schon für einen Schritt**, sobald ein Schritt 400 ms oder länger dauert (vorher erst ab vier Schritten). In so einem Feld ist ein Setzen (ein Aufruf) schneller als jeder Einzelschritt.
- **Verspätete Schritte machen die gelesene Stelle ungültig.** Kommt die Antwort auf einen Schritt erst nach der Wartezeit, hat sich die Stelle noch einmal bewegt; der Pilot liest sie vor dem nächsten Setzen neu. (Das hat mein neuer Test aufgedeckt: Sonst setzte er einmal auf die alte Stelle, und der Cursor blieb stehen.)
- **Zähler des Berichts beginnen mit jeder Sitzung neu.** Vorher konnte ein Feld, in dem du den Cursor nicht bewegt hast, die gute Zeile des zuletzt bewegten Feldes mit alten Zählern und „unbekannt“-Wörtern überschreiben.

**Neue Cursor-Zeile im Bericht:** „… direktes Setzen geht nicht (Grund), Stelle lesen über die Schnittstelle / über den Text vor dem Cursor / nicht möglich / offen, n Schritte, n verworfen, längste Gruppe n ms, Antwort auf n Schritte nach n ms“ (oder „Antwort auf Schritte bisher keine“). Daran sehe ich, ob die Verzögerung je Schritt entsteht oder fest ist, und welcher Weg des Setzens am Feld scheitert.

**Nicht am Gerät geprüft (ehrlich):**
- Ob `selectByRange` mit gleichem Anfang und Ende in EasyAbroad den Cursor wirklich dorthin setzt, ist offen. Sagt das Feld „nein“, steht der Grund in der Zeile, und es bleibt bei Einzelschritten wie bisher.
- Ob die 2,5 s je Schritt feste Verzögerung (gleichzeitig laufende Schritte) oder je Schritt sind, weiß ich noch nicht; die Zeile „Antwort auf n Schritte nach n ms“ klärt es. Sind es je Schritt, hilft nur das Setzen.
- Die Länge des Textes vor dem Cursor wird als Stelle in UTF-16-Einheiten genommen; bei Emoji oder ungewöhnlichen Zeichen kann sie um eins daneben liegen.
- Das erste Wischen in so einem Feld kostet weiter etwa eine Sekunde (Messung und Lesen), danach folgt der Cursor.

**Geänderte Dateien:** `AppScope/app.json5` (Version 1.0.41), `keyboard/CursorPilot.ets`. Test: `teil41Test` (30 Prüfungen: Feld wie im Bericht, weiter wischen, einzelner Schritt, Text nicht lesbar, Setzen abgelehnt, Setzen ohne Wirkung, Schnittstelle liest, zu langer Text, neue Sitzung, Quelltext); `teil24Test` und `teil33Test` angepasst.

### Cursor in EasyAbroad, zweiter Anlauf: jeder Pfeilklick zählt, ein Schritt nach dem anderen (Teil 42)

Dein Hinweis nach Teil 41: Der Cursor geht in EasyAbroad weiter nicht, und auch die Pfeiltasten der Bearbeitungsfläche (HType › Bearbeiten) bewegen ihn dort nur um einen Klick nach etwa 5 Sekunden, viele Klicks kommen gar nicht an.

**Was ich daraus lese.** Ein einzelner Cursorschritt (`moveCursor`) braucht in EasyAbroad rund 5 Sekunden, bis das Feld ihn anwendet. Das kann die Tastatur nicht schneller machen; schneller wird es nur, wenn die Stelle direkt gesetzt werden kann (`selectByRange`, siehe Teil 41). Dass viele Klicks verloren gingen, lag zum Teil an mir: Die Pfeiltasten liefen über denselben Weg wie das Wischen auf der Leertaste, und der wirft in trägen Feldern Schritte weg, damit der Cursor nach dem Loslassen nicht lange nachläuft. Für einzelne Klicks ist das falsch.

**Was Teil 42 ändert** (`keyboard/CursorPilot.ets`, `InputEngine.ets`, `KeyActions.ets`):
- **Jeder Pfeilklick zählt.** Klicks sind jetzt „genau“ (`exact`) und verfallen nicht mehr (bis 60 stehen aus). Nur das Wischen auf der Leertaste darf in trägen Feldern Schritte verwerfen.
- **Ein Schritt nach dem anderen.** Hat sich gezeigt, dass ein Feld Schritte erst nach Sekunden beantwortet, schickt der Pilot einen neuen Schritt erst, wenn der vorige beantwortet ist (höchstens 8 s Wartezeit; ein Feld, das nie antwortet, hält nichts auf). Vorher konnten sich Schritte im Feld stapeln.
- **Schnellere Erkennung.** Die erste Gruppe wartet nur 0,4 s (vorher 1 s) und besteht aus höchstens zwei Schritten (vorher sechs). In einem Feld mit 5 s je Schritt gingen sonst gleich mehrere Schritte hinaus, die erst nach Sekunden ankommen.
- **Lesen scheitert nur, solange ein Schritt unterwegs ist?** Dann gilt das Feld nicht als unbrauchbar: Die Tastatur wartet die Antwort des Schrittes ab, liest danach die Stelle und setzt sie direkt (höchstens dreimal, dann gilt es als Urteil).
- **Mehr Messwerte im Bericht.** Die Cursor-Zeile nennt jetzt zusätzlich „Lesen n ms“, „Setzen n ms“ und, falls das Lesen bei ausstehenden Schritten scheiterte, „Lesen scheiterte n mal bei ausstehenden Schritten“.

**Was ich nicht weiß (ehrlich):**
- Ob `selectByRange` mit gleichem Anfang und Ende in EasyAbroad die Stelle setzt, und ob das Feld auf `getForward` schnell antwortet. Ist beides so, laufen Pfeilklicks und Wischen ab dem zweiten Klick fast sofort. Wenn nicht, bleibt es bei einem Klick pro Antwortzeit des Feldes, aber alle Klicks kommen an.
- Der erste Klick in einem Feld geht weiter als Einzelschritt hinaus (er misst) und kommt erst nach der Antwortzeit des Feldes an.
- Ich habe keinen Weg gefunden, den Cursor mit einer Tastenfolge zu bewegen (die Schnittstelle der Eingabemethode kennt keine Pfeiltasten-Ereignisse zum Senden).

**Geänderte Dateien:** `AppScope/app.json5` (Version 1.0.42), `keyboard/CursorPilot.ets`, `InputEngine.ets`, `KeyActions.ets`. Test: `teil42Test` (27 Prüfungen: sechs Klicks im Feld mit langsamen Schritten, Feld, das beim Lesen blockiert, nichts lesbar, Feld ohne Antworten, Wischen verfällt weiter, Quelltext); `teil22Test`, `teil24Test`, `teil41Test` angepasst.

### Cursor in EasyAbroad, dritter Anlauf: mehr Geduld beim direkten Setzen (Teil 43)

Dein Hinweis nach Teil 42: Beim Wischen auf der Leertaste (und bei den Pfeiltasten) wird in EasyAbroad nur alle 5 Sekunden ein Schritt angewandt, also ein Zeichen je 5 s.

**Was ich daraus lese.** Wenn schon ein einzelner Schritt (`moveCursor`) etwa 5 s braucht, bis das Feld antwortet, antwortet vermutlich auch das direkte Setzen der Stelle (`selectByRange`) spät. Mein Pilot gab aber nach 1,2 s Wartezeit auf das Setzen auf („Das Feld antwortet auf das Setzen der Stelle nicht“) und fiel auf Einzelschritte zurück, also genau auf den langsamsten Weg. Das ist eine Vermutung; der Bericht der Version 1.0.40 und deine Beschreibung passen dazu, bewiesen ist es nicht.

**Was Teil 43 ändert** (`keyboard/CursorPilot.ets`):
- **Geduld in trägen Feldern.** Blieb eine Gruppe von Schritten in der Wartezeit ohne Antwort oder braucht ein Schritt 400 ms und mehr, wartet der Pilot bis zu 8 s auf das Setzen und bis zu 4 s auf das Lesen der Stelle (sonst wie bisher 1,2 s und 1,2 s). Das Setzen geht dann in einem Satz zur Fingerposition; was du währenddessen wischst oder tippst, sammelt der Pilot und setzt es im nächsten Satz. Der Cursor folgt also in Sprüngen alle paar Sekunden, nicht mehr Zeichen für Zeichen.
- **Schon ein Klick darf direkt setzen,** sobald das Feld als träge gilt (auch dann, wenn die errechnete Zeit je Schritt klein war, weil die Messgruppe aus zwei Schritten bestand).
- **Kein Sprung zum Textanfang.** Liefert ein Feld den Text vor dem Cursor leer (nicht umgesetzt), sah das aus wie „Cursor ganz links“, und ein Setzen auf 0 hätte den Cursor an den Anfang springen lassen. Steht die gelesene Stelle auf 0, gehen die Schritte jetzt einzeln hinaus.
- **Bericht:** „Setzen n ms“ und „Lesen n ms“ nennen jetzt auch späte Antworten (nach der Wartezeit).

**Nicht am Gerät geprüft (ehrlich):**
- Ob `selectByRange` in EasyAbroad die Stelle überhaupt setzt, und ob die Länge des Textes vor dem Cursor die Stelle trifft (bei Feldern, die nur einen Ausschnitt liefern, nicht). Das zeigt der Bericht: Die Cursor-Zeile nennt dann den Grund.
- Sind Schritt und Setzen im Feld gemeinsam gedrosselt (ein Aufruf je 5 s), kann die Stelle nach dem ersten Sprung um einen Schritt abweichen (der Messschritt landet vor oder nach dem Setzen).
- Der erste Sprung braucht wohl 6 bis 15 Sekunden (Messen, Lesen, Setzen); die folgenden Sprünge nur noch die Antwortzeit des Setzens.

**Geänderte Dateien:** `AppScope/app.json5` (Version 1.0.43), `keyboard/CursorPilot.ets`. Test: `teil43Test` (19 Prüfungen: Schritt und Setzen mit langsamer Antwort, Klicks, langsames Lesen, Setzen ohne Antwort, Text leer, schnelles Feld unverändert, Quelltext); `teil42Test` angepasst.


### Tablet-Tastatur im Stil der iPad-Tastatur, volle Breite (Teil 44)

Dein Hinweis: Auf dem MatePad Pro 12.2 (quer) belegten die Tasten nur etwa zwei Drittel der Breite und sahen aus wie eine gestreckte Handytastatur. Du wolltest die ganze Breite und die Anordnung der iPad-Tastatur, im Hoch- und im Querformat.

**Was Teil 44 ändert** (`layout/Board.ets`, `layout/LayoutProvider.ets`, `layout/KeyModel.ets`, `KeyboardState.ets`, `KeyActions.ets`, `TouchRouter.ets`, `ui/KeyCap.ets`, `ui/KeyGlyph.ets`):
- **Volle Breite.** Auf dem Tablet (kurze Seite ab 600 vp) füllen die Buchstaben- und Symbolebenen die Breite bis auf einen schmalen Rand (10 vp quer, 8 vp hoch). Die frühere Obergrenze (820 vp quer, 760 vp hoch) gilt nur noch für den Ziffern- und den Telefonblock; vier Spalten über 1600 vp wären unbrauchbar breit. Das Handy ist unverändert.
- **Anordnung wie beim iPad.** Reihe 1: Buchstaben und rechts die breite Löschtaste. Reihe 2: links die neue Feststelltaste (Pfeil mit Strich), Buchstaben, rechts die Eingabetaste. Reihe 3: Umschalttaste, sieben Buchstaben, Komma und Punkt, Umschalttaste. Unten: `?123` links und rechts um eine lange Leertaste. Die Reihen sind zwölf Tasteneinheiten breit (statt zehn). **Zahlenreihe** (wenn eingeschaltet): Die zehn Ziffern sind genau so breit wie die Buchstaben darunter (eine Einheit; die „1“ steht über dem Q, die „0“ über dem P). Die Löschtaste rückt dafür an das Ende der Zahlenreihe, die Eingabetaste ans Ende der Q-Reihe, und die A-Reihe endet mit einer zweiten Umschalttaste. Bei „QWERTZ erweitert“ ist die Löschtaste in der Zahlenreihe 4 Einheiten breit; im Arabischen sind die Ziffern so breit wie die Buchstaben der obersten Reihe (0,95), und die Buchstaben der mittleren Reihe füllen die ganze Breite.
- **Deutsche Tasten „erweitert“** (Ü, Ö, Ä, ß auf eigenen Tasten) sind auf dem Tablet vierzehn Einheiten breit: Löschtaste 3, Feststell- und Eingabetaste je 1,5, Umschalttasten je 2.
- **Arabisch** hat auf dem Tablet elf, elf und acht Buchstaben, Löschtaste oben rechts, Eingabetaste in der Mitte rechts, unten links die Harakat-Taste und rechts neben den acht Buchstaben das arabische Komma und den Punkt. Es gibt dort weder Feststell- noch Umschalttaste (wie bisher).
- **E-Mail- und Adressfelder:** unten `@` bzw. `/` und `.com` neben der Leertaste; der Punkt in Reihe 3 bietet bei langem Druck die Endungen (.de, .org …).
- **Symbolebenen** haben dieselben Zeichen wie auf dem Handy, nur anders verteilt: Löschtaste oben rechts, Eingabetaste in Reihe 2, in Reihe 3 der Wechsel zur anderen Ebene auf beiden Seiten und rechts neben den Zeichen Komma und Punkt, unten `ABC` links und rechts.
- **Feststelltaste.** Ein Tipp schaltet die Großschreibung fest ein, der nächste aus. Die Umschalttaste verhält sich wie bisher (einmal: ein Großbuchstabe; zweimal schnell: fest). Ist die Sperre an, leuchtet nur die Feststelltaste in der Akzentfarbe; die beiden Umschalttasten zeigen dann das helle „Großbuchstabe“-Aussehen.
- **Maße.** Tablet quer: Tasten 46 vp hoch, Reihenabstand 10 vp (vorher 50 und 12), damit die breite Tastatur nicht höher wird; Tablet hoch unverändert 56 und 12. Die Tastenhöhe in den Einstellungen wirkt wie bisher.
- **Nachbesserung am selben Tag:** In deinem Screenshot waren die Ziffern größer als die Buchstaben (1,2 statt 1 Einheit breit); jetzt sind sie gleich groß (siehe „Zahlenreihe“ oben).
- **Technik.** `KeyboardLayout` kennt seine Breite in Tasteneinheiten (`units`, 10 auf dem Handy); `Board.build` rechnet damit. Tablet-Layouts tragen `|T` in der Kennung, damit die persönliche Tippanpassung des Tablets nicht auf die neu verteilten Tasten des alten Layouts trifft (sie beginnt für Tablets neu).

**Nicht am Gerät geprüft (ehrlich):**
- Die iPad-Anordnung ist aus dem Gedächtnis nachgebaut, nicht mit deiner iPad-Tastatur verglichen. Was ich bewusst weggelassen habe: die Doppelbeschriftung von Komma und Punkt (`!` und `?` oben auf der Taste, Wischen nach unten), eine eigene Emoji- oder Globus-Taste (die Sprache wechselt weiter ein langer Druck auf die Leertaste, die Emoji-Ebene ein langer Druck auf das Komma) und eine Taste zum Ausblenden der Tastatur.
- Ü, Ö, Ä stehen nur mit der Einstellung „QWERTZ erweitert“ auf eigenen Tasten; in der Standardbelegung bleiben sie wie auf dem Handy unter langem Druck auf U, O, A.
- Wie breit die Tasten auf dem MatePad wirken (rund 130 vp breit bei 46 vp Höhe quer), ist eine Rechnung, kein Gesehenes. Die Form der Tasten, die Beschriftungsgröße (26 vp) und das Gefühl beim Tippen mit zwei Daumen zeigt nur das Gerät.
- Die Vorschau-Blase über der Taste und die Alternativenleiste sind nicht auf die größere Breite angepasst; sie sollten sich am Rand wie bisher einklemmen.

**Geänderte Dateien:** `AppScope/app.json5` (Version 1.0.44), `layout/Board.ets`, `layout/KeyModel.ets`, `layout/LayoutProvider.ets`, `KeyboardState.ets`, `KeyActions.ets`, `TouchRouter.ets`, `ui/KeyCap.ets`, `ui/KeyGlyph.ets`. Test: `teil44Test` (135 Prüfungen: Maße von Handy und Tablet in beiden Ausrichtungen, alle Reihenbreiten über Sprachen, Belegungen, Feldarten und Ebenen, Kennungen, Trefferflächen an den Rändern, Zustand beim Drehen und beim Wechsel von Ziffernblock zu Buchstaben, Feststelltaste, Quelltextregeln).


### Cursor-Test: messen, warum der Cursor in EasyAbroad nur alle 5 s ein Zeichen läuft (Teil 45)

Dein Hinweis nach Teil 44: Mit eingeschalteter Vibration spürst du beim Wischen auf der Leertaste die einzelnen Vibrationen im Takt des Fingers, aber die Anzeige im Feld (WhatsApp in EasyAbroad) springt nur etwa alle 5 Sekunden um ein Zeichen.

**Was daraus folgt.** Die Vibration kommt, sobald der Finger die Strecke für ein Zeichen gewandert ist; sie sagt nichts darüber, ob das Feld den Schritt angewandt hat. Die Wischgeste wird also richtig erkannt. Warum das Feld so langsam ist, weiß ich nicht: Die Teile 41 bis 43 waren Vermutungen (jeder Aufruf an das Feld braucht dort Sekunden; vielleicht auch Lesen und Setzen), und keiner hat geholfen. Statt weiter zu raten, misst Teil 45.

**Was Teil 45 ändert** (neu `keyboard/CursorProbe.ets`; geändert `InputEngine.ets`, `KeyActions.ets`, `KeyboardState.ets`, `ui/EditPanel.ets`, `guard/RunLog.ets`, `ImeController.ets`, `settings/ReportText.ets`, `settings/ui/DeveloperPage.ets`, Texte):
- **Neue Taste „Cursor-Test“** in der Bearbeitungsfläche (Pfeilfläche): nur sichtbar, wenn in Mehr › Entwickleranzeige an ist; dann teilen sich ABC und Cursor-Test die letzte Zeile. Beim Test leuchtet die Taste („Läuft …“), danach steht „Fertig“.
- **Was der Test misst** (nacheinander, jeder Schritt mit Frist von 10 s, der Dreierstoß 20 s): Stelle lesen (`getTextIndexAtCursor`), Text vor dem Cursor lesen (`getForward`), die Stelle auf die gleiche Stelle setzen (`selectByRange`), eine Stelle nach links setzen, einen Schritt (`moveCursor`) und drei Schritte auf einmal. Bei jedem Schritt steht im Bericht: die Zeit bis zur Antwort des Feldes, die Zeit bis zur **Meldung der Cursorstelle** durch das Feld (das ist der Moment, in dem das Feld den Aufruf wirklich ausgeführt hat) und die Stelle danach (mit „wie erwartet“ oder „erwartet N“). Beim Dreierstoß stehen alle drei Zeitpunkte, daran sieht man, ob das Feld die Schritte einzeln nacheinander (zum Beispiel 5 s, 10 s, 15 s) oder zusammen abarbeitet.
- **Der Test schreibt und löscht nichts.** Er bewegt den Cursor um bis zu fünf Zeichen nach links. Vorher wartet er, bis die Tastatur nichts mehr schreibt; danach gilt die Mitschrift der Tastatur als ungültig (der Cursor steht woanders). Wechselt das Feld mitten im Test, bricht er ab (kein Bericht).
- **Ablesen.** Der Bericht steht auf der Entwickler-Seite (Zeile „Cursor-Test (Zeit): …“) und im Bericht, den „Bericht kopieren“ erzeugt. Nur Zahlen und feste Wörter, nie Text aus dem Feld, höchstens 700 Zeichen. Die Zeile wird beim Feldende nicht überschrieben (anders als die Cursor-Zeile).
- **So testest du:** In WhatsApp (EasyAbroad) ein Feld öffnen und zum Beispiel „abcdefghij“ tippen (der Cursor steht dann am Ende), Tastatur › Bearbeiten (Pfeilfläche) › **Cursor-Test** tippen und warten, bis „Fertig“ steht (in EasyAbroad bis zu etwa einer Minute; währenddessen nichts tippen). Dann Mehr › Entwickler › Bericht kopieren und die Zeile „Cursor-Test“ schicken. Du siehst beim Test auch im Feld, wann der Cursor springt.
- Ist die Stelle nicht lesbar (Lesen abgelehnt oder ohne Antwort), entfällt das Setzen; Schritt und Dreierstoß werden dann trotzdem gemessen (ohne „Stelle danach“).

**Wie man den Bericht liest:**
- Antwort sofort (wenige ms), Meldung erst nach Sekunden: Das Feld nimmt Aufrufe sofort an und wendet sie langsam an. Kommen die drei Meldungen des Dreierstoßes im Abstand von etwa 5 s, arbeitet es Schritt für Schritt ab; kommen sie zusammen, geht ein größerer Stoß in einem Zug.
- Setzen und Lesen schnell, nur Schritte langsam: Dann kann die Tastatur direkt setzen (Teil 43 sollte das tun; der Bericht der Cursor-Zeile zeigt, warum nicht).
- Setzen und Lesen auch langsam (zum Beispiel alle gleich spät): Die Brücke von EasyAbroad bremst jeden Aufruf; dann kann die Tastatur das Wischen dort nicht beschleunigen (übrig bleibt ein Tippen an die Stelle im Text).
- „abgelehnt“ oder „keine Antwort“: Das Feld unterstützt den Aufruf nicht.

**Nicht am Gerät geprüft (ehrlich):**
- Alles an nachgebauten Feldern geprüft (schnell, Brücke mit langsamem Anwenden, ablehnend, stumm); wie sich EasyAbroad wirklich verhält, zeigt erst dein Bericht.
- Ein Aufruf, der länger als die Frist nicht antwortet, bleibt im Feld hängen und kann den nächsten Messschritt verfälschen (Nachzügler). Der Test macht deshalb zwischen den Schritten 300 ms Pause, kann aber nicht verhindern, dass ein Feld, das erst nach über 10 s antwortet, die Zeiten der folgenden Schritte verschiebt.
- Der Test behebt das Problem nicht. Er ist die Grundlage dafür, den richtigen Weg zu wählen.

**Geänderte Dateien:** `AppScope/app.json5` (Version 1.0.45), neu `keyboard/CursorProbe.ets`; geändert `keyboard/InputEngine.ets`, `KeyActions.ets`, `KeyboardState.ets`, `ImeController.ets`, `guard/RunLog.ets`, `ui/EditPanel.ets`, `settings/ReportText.ets`, `settings/ui/DeveloperPage.ets`, `resources/base/element/string.json`. Test: `teil45Test` (82 Prüfungen: schnelles Feld, Brücke mit langsamem Anwenden, ablehnendes Feld, Feld ohne Meldungen, Cursor am Textanfang, zu wenig Text, stummes Lesen, Abbruch beim Feldwechsel, Warten auf Stille, Verhalten der Mitschrift nach dem Test, Lebenslauf und Bericht, Quelltextregeln).


### Cursor-Test überarbeitet: Schritte zuerst, späte Antworten mitschreiben (Teil 46)

**Was der erste Test ergab.** Dein Bericht der Version 1.0.45 (HUAWEI Pura 90 Pro Max): Auf keinen der Aufrufe des Tests kam innerhalb von 10 s eine Antwort, weder auf das Lesen der Stelle noch auf das Lesen des Textes, auch nicht auf einen einzelnen Schritt (`moveCursor`) und nicht auf drei Schritte auf einmal; das Feld meldete auch keine Cursorstelle (`selectionChange`). „Cursor im zuletzt bewegten Feld“ und „Eingaben im zuletzt benutzten Feld“ blieben leer.

**Was daraus (nicht) folgt.** Das passt nicht ohne Weiteres zu deiner Beobachtung, dass der Cursor beim Wischen alle paar Sekunden ein Zeichen weiterspringt; also antwortet das Feld offenbar später als 10 s oder der Test lief in einem anderen Zustand (anderes Feld, kein Text, Feld gerade nicht aktiv). Aus dem Bericht allein lässt sich das nicht entscheiden. Eine Möglichkeit: Das Feld (oder die Brücke dahinter) arbeitet Aufrufe nacheinander ab, und das Lesen am Anfang des Tests blockierte die Warteschlange länger als 10 s, sodass alles dahinter ebenfalls ohne Antwort blieb. Das ist eine Vermutung. Der alte Ablauf konnte sie nicht prüfen, weil er mit dem Lesen begann und jeden Aufruf nach 10 s als „keine Antwort“ wertete.

**Was Teil 46 ändert** (`keyboard/CursorProbe.ets`, `InputEngine.ets`, `guard/RunLog.ets`):
- **Neue Reihenfolge.** Erst ein Schritt nach links (`moveCursor`), dann drei Schritte auf einmal, dann das Setzen der Stelle eine Stelle weiter links (`selectByRange`; die Stelle kennt der Test aus den Meldungen des Feldes), zuletzt das Lesen der Stelle (`getTextIndexAtCursor`) und des Textes vor dem Cursor (`getForward`). Hängt das Lesen, verdeckt es die Messung der Schritte nicht mehr. Ist die Stelle erst nach dem Lesen bekannt (das Feld meldet nichts), wird das Setzen nachgeholt.
- **Späte Antworten werden vermerkt.** Der Test bricht keinen Aufruf ab. Er wartet je Schritt eine Frist (Schritt 15 s, Dreierstoß 20 s, Setzen 15 s, Lesen je 10 s), schickt dann den nächsten und schreibt jede Antwort mit, auch wenn sie später kommt. Zum Schluss wartet er noch 15 s auf Nachzügler. Der Test dauert im schlimmsten Fall etwa anderthalb Minuten; währenddessen nichts tippen.
- **Neuer Bericht** („Ablauf 2: …“ in der Zeile „Cursor-Test“): je Aufruf, wann er hinausging (ms seit Beginn) und nach wie vielen Millisekunden das Feld antwortete („abgelehnt“ oder „bis zum Ende keine Antwort“, wenn nicht), dazu alle Meldungen der Cursorstelle des Feldes als Zeitleiste („ms seit Beginn: Stelle“) und die Dauer der Beobachtung. Aus der Zeitleiste liest man, ob das Feld die Schritte einzeln nacheinander ausführt (zum Beispiel im Abstand von 5 s) oder zusammen.
- Der Bericht darf jetzt 1000 Zeichen lang sein (vorher 700).

**So testest du:** wie bei Teil 45 (Feld mit Text füllen, zum Beispiel „abcdefghij“; Bearbeitungsfläche; Cursor-Test; warten bis „Fertig“; Mehr › Entwickler › Bericht kopieren). Bitte dazu sagen: in welcher App du getestet hast und ob du den Cursor im Feld während des Tests springen gesehen hast. Das hilft zu unterscheiden, ob das Feld die Aufrufe nicht ausführt oder nur später meldet.

**Nicht am Gerät geprüft (ehrlich):** Der neue Ablauf ist an nachgebauten Feldern geprüft (schnell, Brücke mit langsamem Anwenden, hängendes Lesen, hängende Schritte, späte Antworten, ablehnend, Cursor am Textanfang). Wie sich dein Feld verhält, zeigt erst der nächste Bericht. Ein Aufruf, der erst nach der Beobachtungszeit antwortet, bleibt unsichtbar („bis zum Ende keine Antwort“).

**Geänderte Dateien:** `AppScope/app.json5` (Version 1.0.46), `keyboard/CursorProbe.ets` (neu geschrieben), `keyboard/InputEngine.ets`, `keyboard/guard/RunLog.ets`. Test: `teil45Test` (in Teil 46 angepasst, 93 Prüfungen: schnelles Feld, Brücke, hängendes Lesen, gar keine Antwort, späte Antworten, ablehnendes Feld, Cursor am Textanfang, Abbruch beim Feldwechsel, Warten auf Stille, Lebenslauf, Bericht, Quelltextregeln).


### Cursor-Test: Zwischenstände und Spur beim Abbruch (Teil 47)

**Was dein Bericht der Version 1.0.46 ergab.** Die Zeile „Cursor-Test“ fehlte. Der Bericht schreibt sie erst am Ende des Tests (der Test kann bis zu anderthalb Minuten dauern), und bei einem Abbruch (Feldwechsel) schrieb er gar nichts. Dazu schreibst du: Auf „Cursor-Test“ sprang der Cursor sofort zwischen i und j (ein Schritt von „abcdefghij“), und etwa 7 bis 8 Sekunden später zwischen f und g (drei Schritte weiter links).

**Was ich daraus lese (Vermutung, noch nicht belegt).**
- Der einzelne Schritt am Anfang kam sofort an, der Dreierstoß danach erst nach etwa 7 bis 8 s. Der erste Test (1.0.45) begann mit dem Lesen, und danach kam gar nichts an: Das passt dazu, dass das Lesen im Feld hängt und die Aufrufe dahinter aufhält, ist aber nicht bewiesen.
- Ob die drei Schritte zusammen oder einzeln innerhalb der 7 bis 8 s angewandt wurden, ist aus deiner Beschreibung nicht sicher zu erkennen; die Zeitleiste der Meldungen im Bericht zeigt es.
- Wenn das Feld gesammelte Schritte gemeinsam anwendet, wäre die Lösung, die Schritte zu sammeln und in einem Stoß zu schicken, statt wie bisher bei trägen Feldern wenige Schritte zu schicken und den Rest verfallen zu lassen. Ob das so ist, entscheidet erst der vollständige Bericht. Ich ändere den Cursorweg deshalb nicht auf Verdacht.

**Was Teil 47 ändert** (`keyboard/CursorProbe.ets`, `InputEngine.ets`):
- **Zwischenstände.** Nach jedem Messschritt (Schritt, Dreierstoß, Setzen, Lesen der Stelle, Lesen des Textes) schreibt der Test den Stand in den Bericht: „Ablauf 2 (läuft noch): …“. Wer den Bericht zu früh kopiert, sieht so wenigstens den Stand bis dahin. Der endgültige Bericht heißt wie bisher „Ablauf 2: …“.
- **Spur beim Abbruch.** Wechselt das Feld oder endet es mitten im Test, schreibt die Tastatur den Stand bis dahin: „Ablauf 2 (abgebrochen, das Feld wechselte oder endete): …“. Vorher blieb dabei alles leer, obwohl die Taste „Fertig“ zeigte.

**So testest du:** wie bei 1.0.46 (Feld mit „abcdefghij“; Bearbeitungsfläche; Cursor-Test). Warte, bis die Taste „Fertig“ zeigt (bis zu anderthalb Minuten), dann Mehr › Entwickler › Bericht kopieren. Steht in der Zeile „(läuft noch …)“ oder „(abgebrochen …)“, schick sie trotzdem. Und bitte dazu: in welcher App, und ob der Cursor zwischendurch einzeln gesprungen ist oder die drei Schritte zusammen kamen.

**Geänderte Dateien:** `AppScope/app.json5` (Version 1.0.47), `keyboard/CursorProbe.ets`, `keyboard/InputEngine.ets`. Test: `teil45Test` (98 Prüfungen; neu: Zwischenstände, Stand beim Abbruch).


### Cursor-Modus zum Umschalten (Teil 48)

**Ausgangslage.** In EasyAbroad und Droitong läuft der Cursor beim Wischen nur etwa ein Zeichen alle 5 Sekunden. Die Änderungen der Teile 41 bis 43 waren Vermutungen und haben dort nichts bewirkt. Die Messungen der Teile 45 bis 47 zeigten nur: Der erste einzelne Schritt kommt sofort an, ein Dreierstoß danach erst nach etwa 7 bis 8 s. Der bisherige Cursorweg (Messgruppen, Warten auf Antworten bis zu 8 s, Verwerfen von Schritten, Lesen der Stelle, direktes Setzen) ist für ein solches Feld ungeeignet: Im Nachbau eines trägen Feldes schickte er von 20 Schritten nur 4 hinaus und verwarf 16. Genau das entspricht deiner Beobachtung („ein Zeichen alle paar Sekunden“, der Rest fehlt).

**Was Teil 48 ändert** (`keyboard/CursorPilot.ets`, `InputEngine.ets`, `KeyActions.ets`, `KeyboardState.ets`, `ui/EditPanel.ets`, Texte): Statt weiter an einem Weg zu raten, gibt es drei Arbeitsweisen, zwischen denen du im selben Feld umschalten kannst. Die Taste dafür ist die **dritte Taste in der letzten Zeile der Bearbeitungsfläche** (nur mit Entwickleranzeige: Zurück, Cursor-Test, Cursor-Modus). Jeder Druck wechselt reihum, die Beschriftung zeigt den Stand; die Wahl gilt in allen Feldern, bis die Tastatur neu startet (danach wieder „Alt“).
- **Cursor: Alt.** Wie bisher.
- **Ohne Lesen.** Wie bisher, aber die Tastatur fragt das Feld weder nach der Cursorstelle noch nach dem Text vor dem Cursor (weder der Cursorweg noch das Nachlesen des Textendes). Das prüft die Vermutung, dass hängende Lese-Aufrufe die Cursor-Schritte im Feld aufhalten.
- **Gebündelt.** Jeder Schritt geht sofort hinaus: ohne Messgruppe, ohne Warten auf Antworten, ohne Verwerfen (bis auf eine Obergrenze von 30 Schritten je Aufruf), ohne Lesen, ohne Verzögerung der Tasten dahinter, ohne die größere Wischstrecke. Wendet das Feld gesammelte Schritte gemeinsam an, kommt der Cursor so nach jedem Anwendungsfenster genau dort an, wo der Finger ihn hingeführt hat.

Jede Arbeitsweise schreibt ihren Stand in die Zeile „Cursor“ des Berichts („Modus Gebündelt: … Schritte in … Mengen, …: n beantwortet, m abgelehnt, erste Antwort nach … ms, letzte nach … ms“; „Modus Ohne Lesen: …“).

**So testest du.** Bearbeitungsfläche öffnen (Entwickleranzeige an), Modus wählen, dann in WhatsApp oder einer anderen App in EasyAbroad oder Droitong auf der Leertaste wischen. Bitte nacheinander „Ohne Lesen“ und „Gebündelt“ probieren und schreiben, welcher Modus besser wirkt: kommt der Cursor schneller, kommt er an der richtigen Stelle an, springt er mehrere Zeichen auf einmal? Nach dem Wischen den Bericht kopieren (Mehr › Entwickler › Bericht kopieren), damit die Zeile „Cursor“ mit den Zeiten dabei ist.

**Wichtig bei „Gebündelt“.** Die Schritte gehen sofort hinaus und lassen sich nicht zurückholen. Braucht das Feld für jeden einzelnen Schritt mehrere Sekunden, läuft der Cursor nach dem Wischen noch lange weiter (höchstens 30 Schritte je Aufruf). Dann „Alt“ oder „Ohne Lesen“ wählen und nichts dahinter tippen, bis er ruht.

**Nicht am Gerät geprüft (ehrlich):** Die Arbeitsweisen sind an nachgebauten Feldern geprüft (schnell, nacheinander mit langsamem Anwenden, ein Feld mit Fenster: erster Schritt sofort, der Rest gemeinsam, ablehnend, ohne Antwort). Wie sich EasyAbroad und Droitong wirklich verhalten, zeigt erst dein Test. Mit „Gebündelt“ wird auch das Mitlesen des Textes ausgeschaltet; Vorschläge der Leiste beruhen dann nur auf dem, was du dort getippt hast.

**Geänderte Dateien:** `AppScope/app.json5` (Version 1.0.48), `keyboard/CursorPilot.ets`, `keyboard/InputEngine.ets`, `keyboard/KeyActions.ets`, `keyboard/KeyboardState.ets`, `keyboard/ui/EditPanel.ets`, `resources/base/element/string.json`. Test: `teil48Test` (46 Prüfungen).


### Cursor: „Gebündelt“ wird zum Standard, die Test-Tasten entfallen (Teil 49)

**Was dein Test ergab.** In EasyAbroad lief der Modus „Gebündelt“ einwandfrei. Der Weg war: Jeder Schritt geht sofort hinaus, ohne Messgruppe, ohne Warten auf Antworten, ohne Verwerfen, ohne Lesen.

**Was Teil 49 ändert** (`keyboard/CursorPilot.ets`, `InputEngine.ets`, `KeyboardRuntime.ets`, `KeyActions.ets`, `KeyboardState.ets`, `ui/EditPanel.ets`, Texte):
- **Standard ist jetzt gebündelt.** Die Tastatur startet mit dem Cursorweg „Standard“: Die Schritte gehen so aus wie im Modus „Gebündelt“ (sofort, höchstens 30 je Aufruf, nichts wird gemessen oder verworfen, keine größere Wischstrecke). Der Unterschied zu deinem getesteten Modus: Die Tastatur liest den Text des Feldes weiter nach (für Vorschläge und die Großschreibung am Satzanfang) und gibt das von selbst auf, wenn das Feld nicht antwortet (wie bisher nach drei Fehlschlägen). Im Modus „Gebündelt, ohne Lesen“ aus Teil 48 lag die Mitschrift dagegen immer nur auf dem, was du dort getippt hattest; das hätte in normalen Feldern mit vorhandenem Text die Großschreibung falsch gesteuert.
- **Keine Test-Tasten mehr.** Die Bearbeitungsfläche hat in der letzten Zeile wieder nur „ABC“ über die ganze Breite, auch mit Entwickleranzeige. Die Taste „Cursor-Test“ und die Modus-Taste sind samt ihrer Texte entfernt. Der alte Weg („Alt“) und „Gebündelt, ohne Lesen“ lassen sich nicht mehr umschalten.

**Wenn der Cursor in EasyAbroad oder Droitong wieder träge ist.** Dann sag es mir. „Standard“ ist nicht genau der Weg, den du getestet hast (er liest weiter nach, bis das Feld nicht mehr antwortet), und ich stelle dann fest den getesteten Weg („Gebündelt, ohne Lesen“) ein.

**Nicht am Gerät geprüft (ehrlich):** Der Standardweg ist an nachgebauten Feldern geprüft (schnell, nacheinander mit langsamem Anwenden, Feld mit Fenster). Dass er in EasyAbroad und Droitong genauso läuft wie dein „Gebündelt“, zeigt erst dein Test. Der Cursor-Test (`CursorProbe`) und seine Anbindung an den Bericht sind noch im Quelltext, nur ohne Taste.

**Geänderte Dateien:** `AppScope/app.json5` (Version 1.0.49), `keyboard/CursorPilot.ets`, `keyboard/InputEngine.ets`, `keyboard/KeyboardRuntime.ets`, `keyboard/KeyActions.ets`, `keyboard/KeyboardState.ets`, `keyboard/ui/EditPanel.ets`, `resources/base/element/string.json`. Tests: `teil48Test` (47 Prüfungen), `teil45Test` angepasst.


### Performance, Schritt 0: Messwerte für die Tippverzögerung (Teil 50)

**Worum es geht.** Du möchtest die Verzögerung nach der Leertaste, bei der Wortkorrektur und beim Tippen insgesamt verringern. Die Analyse am Rechner ergab: Die Rechenzeit der Tipp-Logik ist nicht der Engpass (Leertaste im Mittel unter 0,3 ms, Zeichen 0,1 ms, Korrektursuche 0,5 bis 12,5 ms). Verdächtig sind die Wartezeiten: das Zurückhalten des Leerzeichens in trägen Feldern (180 ms), die Wartezeit zwischen Löschen und Einfügen bei einer Korrektur (bis 60 ms) und die Antwortzeit der Apps selbst. Bevor etwas geändert wird, misst Teil 50 am Gerät, was davon wirklich anfällt. **Das Tippverhalten ändert sich dadurch nicht.**

**Was neu gemessen wird** (`keyboard/Metrics.ets`, `InputEngine.ets`, `KeyActions.ets`, `TouchRouter.ets`; nur Zeiten und Zähler, nie Text):
- **Leertaste im Tastencode** (mit der Korrektur, die dabei läuft).
- **Korrektursuche im Tastendruck:** wie viele Suchen beim Leerzeichen anfielen und bei wie vielen das Ergebnis noch nicht vorlag (sie rechnen dann im Tastendruck selbst); dazu die Dauer dieser Fälle.
- **Taste bis Antwort des Feldes**, je Art: Zeichen, Leerzeichen, Wort ersetzen (Korrektur, gewählter Vorschlag, Rücknahme), Löschen. Die Zeit läuft vom Tastendruck bis das Feld den Aufruf beantwortet hat, mit der Wartezeit in der Warteschlange und dem Zurückhalten des Leerzeichens. Fasst die Tastatur mehrere Tasten zu einem Aufruf zusammen, zählt jede Taste einzeln.
- **Antwortzeit des Feldes** (nur der Aufruf, ohne Wartezeit).
- Alles **getrennt für normale und träge Felder.** Träge heißt: Die Tastatur behandelt das Feld so (Text nicht lesbar, langsame Antworten, oder der Schalter „träge Apps“ ist an).

**Wo du es siehst.** HType › Mehr › Entwickler, Gruppe „Tippverzögerung“ (nach Tippen und „Aktualisieren“). Der Knopf „Bericht kopieren“ enthält jetzt auch die Messwerte, zum Einfügen in den Chat. Die Messwerte werden nur gesichert, solange die Entwickleranzeige an ist (wie bisher).

**So testest du** (etwa fünf Minuten): Entwickleranzeige einschalten, Mehr › Entwickler › Zurücksetzen. Dann in einer normalen App (Notizen) etwa 15 Sätze mit ein paar Tippfehlern schreiben, jeden Satz mit Leertaste beenden, ein paar Wörter löschen und Vorschläge antippen. Dasselbe in EasyAbroad. Dann Bericht kopieren und mir schicken. Gehst du zwischen den Apps hin und her, sind normale und träge Felder in der Auswertung getrennt.

**Dateien:** `AppScope/app.json5` (Version 1.0.50), `keyboard/Metrics.ets`, `keyboard/DevStatsFile.ets` (Dateiformat Version 2, Dateien der Version 1 werden weiter gelesen), `keyboard/InputEngine.ets`, `keyboard/KeyActions.ets`, `keyboard/TouchRouter.ets`, `settings/ReportText.ets`, `settings/ui/DeveloperPage.ets`, `resources/base/element/string.json`. Test: `teil50Test` (54 Prüfungen).

**Grenzen:** Die Zeit bis zum Zeichnen im Feld und die Zeit vom Berühren des Bildschirms bis zum Tastencode sind nicht dabei (der Tastencode wird erst nach dem Loslassen gerufen). Antwortet ein Feld gar nicht, gibt es keine Messung für diese Taste (das Protokoll meldet nur „antwortet langsam“). Die Einordnung „träge“ ist die Einschätzung der Tastatur zum Zeitpunkt der Taste.


### Performance, Schritt 0b: Abschickzeiten und Antwortzähler (Teil 51)

**Ausgangslage.** Dein EasyAbroad-Bericht aus 1.0.50 zeigte alle Reihen „Taste bis Antwort" und „Antwortzeit des Feldes" leer: Bei 74 Leerzeichen und rund 300 Zeichen hat das Feld keinen einzigen Aufruf der Tastatur beantwortet (oder nur mit Fehler). Die Messreihen aus Teil 50 tragen aber erst bei der Antwort ein und sehen deshalb in EasyAbroad nichts. Nativ zeigte der Bericht: Zeichen, Löschen und Wort ersetzen liegen bei etwa 1 ms; das Leerzeichen braucht in Feldern, die die Tastatur als träge einstuft, im Mittel 133 ms (das Zurückhalten von 180 ms). Der Schalter „träge Apps" war aus, das Zurückhalten kommt also von der eigenen Messung der Tastatur.

**Was Teil 51 ergänzt** (`keyboard/Metrics.ets`, `InputEngine.ets`, `DevStatsFile.ets`, `settings/ReportText.ets`, `settings/ui/DeveloperPage.ets`, Texte; nur Zeiten und Zähler, nie Text; **das Tippverhalten ändert sich nicht**):
- **Taste bis Abschicken**, je Art (Zeichen, Leerzeichen, Wort ersetzen, Löschen) und getrennt für normale und träge Felder. Das ist die Zeit vom Tastendruck, bis die Tastatur den Auftrag an das Feld hinausgibt (Warteschlange und Zurückhalten des Leerzeichens). Sie braucht **keine Antwort des Feldes** und funktioniert deshalb auch in EasyAbroad.
- **Zähler der Aufträge ans Feld:** wie viele Aufträge hinausgingen, wie viele das Feld beantwortet hat (davon abgelehnt), wie viele mit Fehler endeten, wie viele ohne Antwort blieben, und wie oft die Warteschlange nach der Wartezeit (60 ms) ohne Antwort weiterging. Ein Auftrag kann mehrere Tasten enthalten.

**Wo du es siehst.** Mehr › Entwickler › Tippverzögerung (neue Zeile mit den Zählern, vier neue Zeilen je Feldtyp) und im Bericht (Zeile „Aufträge ans Feld", Zeilen „Taste bis Abschicken"). Dateiformat `devstats.json` Version 3; Dateien der Versionen 1 und 2 werden weiter gelesen.

**So testest du** (wie bei 1.0.50, einzeln je App): Entwickleranzeige an, Mehr › Entwickler › Zurücksetzen, etwa 15 Sätze mit ein paar Tippfehlern und Löschen in **nur einer** App, dann Aktualisieren und Bericht kopieren. Danach Zurücksetzen und dasselbe in der anderen App. Für EasyAbroad sind vor allem die Zeile „Aufträge ans Feld" und die Reihen „Leerzeichen / Wort ersetzen: Taste bis Abschicken" wichtig.

**Dateien:** `AppScope/app.json5` (Version 1.0.51), `keyboard/Metrics.ets`, `keyboard/InputEngine.ets`, `keyboard/DevStatsFile.ets`, `settings/ReportText.ets`, `settings/ui/DeveloperPage.ets`, `resources/base/element/string.json`. Tests: `teil51Test` (39 Prüfungen), `teil50Test` angepasst.

**Grenzen:** Wie bei Teil 50 sind Zeichnen im Feld und die Zeit bis zum Tastencode nicht gemessen. „Ohne Antwort" zählt Aufträge, auf die bis zum Speichern der Werte keine Antwort kam; ob sie später oder nie kommt, lässt sich daraus nicht trennen.


### Performance, Schritt 0c: Fehlercodes und Zeit bis zum Fehler (Teil 52)

**Ausgangslage.** Dein EasyAbroad-Bericht aus 1.0.51 zeigte: Alle 514 Aufträge der Tastatur ans Feld endeten mit einem Fehler, kein einziger wurde beantwortet, und die Warteschlange ging jedes Mal nach den 60 ms ohne Antwort weiter (der Fehler kommt also später als 60 ms). Der Text kommt in EasyAbroad trotzdem an. Dazu: Das Leerzeichen wird dort nicht zurückgehalten (Ø 4,5 ms bis zum Abschicken). Eine Korrektur geht im Mittel erst nach 50,6 ms hinaus, weil das Einfügen die Pause von 60 ms nach dem Löschen abwartet.

**Was Teil 52 ergänzt** (`keyboard/Metrics.ets`, `InputEngine.ets`, `DevStatsFile.ets`, `settings/DisplayText.ets`, `settings/ReportText.ets`, `settings/ui/DeveloperPage.ets`, Texte; **das Tippverhalten ändert sich nicht**):
- **Fehlercode und Meldung** jedes fehlgeschlagenen Auftrags: die Zahl, die das System liefert (-1, wenn der Fehler keine hat), und seine Meldung, auf Buchstaben, Ziffern und einfache Satzzeichen bereinigt und auf 80 Zeichen gekürzt. Bis zu fünf verschiedene Codes werden einzeln gezählt (mit der ersten Meldung), weitere zusammen. Es kommt nie Text aus dem Feld hinein.
- **Zeit vom Abschicken bis zum Fehler**: Mittel, 95-%-Wert und Maximum.

**Wo du es siehst.** Mehr › Entwickler › Tippverzögerung (Zeilen „Fehler der Aufrufe" und „Zeit vom Abschicken bis zum Fehler") und im Bericht. Dateiformat `devstats.json` Version 4; Dateien der Versionen 1 bis 3 werden weiter gelesen.

**So testest du:** nur in EasyAbroad: Entwickleranzeige an, Mehr › Entwickler › Zurücksetzen, etwa 15 Sätze mit ein paar Tippfehlern und Löschen, Aktualisieren, Bericht kopieren.

**Dateien:** `AppScope/app.json5` (Version 1.0.52), `keyboard/Metrics.ets`, `keyboard/InputEngine.ets`, `keyboard/DevStatsFile.ets`, `settings/DisplayText.ets`, `settings/ReportText.ets`, `settings/ui/DeveloperPage.ets`, `resources/base/element/string.json`. Tests: `teil52Test` (34 Prüfungen), `teil50Test` und `teil51Test` angepasst (Dateiversion 5 wird abgelehnt).

**Grenzen:** Auch jetzt ist nicht zu sehen, wie lange es vom Abschicken bis zum Text im Feld von EasyAbroad dauert. Der Fehlercode zeigt nur, was das System der Tastatur meldet.


### Performance, Schritt 1: Stumme Felder und Gründe fürs Zurückhalten (Teil 53)

**Ausgangslage.** Dein EasyAbroad-Bericht aus 1.0.52 zeigte: Alle 512 Aufträge enden mit dem Fehler 12800003 („edit box is not focused“), im Mittel nach 40 s (bis zu zwei Minuten), der Text kommt trotzdem an. Die Tastatur hat bei jedem Auftrag 60 ms auf eine Antwort gewartet, die nie kam. Das kostet bei jeder Korrektur (Löschen, Pause, Einfügen) rund 50 ms und bei „. “ weitere 150 ms für den Zwischenschritt. Nativ blieb offen, warum Leerzeichen in „trägen“ Feldern zurückgehalten werden (Ø 133 ms), obwohl der Schalter „träge Apps“ aus ist.

**Was Teil 53 ändert** (`keyboard/InputEngine.ets`, `Metrics.ets`, `DevStatsFile.ets`, `settings/ReportText.ets`, `settings/ui/DeveloperPage.ets`, Texte):
- **Stumme Felder (ändert das Verhalten).** Bleiben drei Einfüge- oder Löschaufträge hintereinander innerhalb der Wartezeit ohne Antwort, gilt das Feld als **stumm**. Aufträge warten dann nur noch **12 ms** statt 60 ms auf die Antwort; beim „. “ ist der Zwischenschritt ebenfalls 12 ms statt 150 ms. Fehler heben das nicht auf (sie kommen in EasyAbroad erst nach Sekunden), **jede Antwort** (auch eine späte) schon. Bei jedem neuen Feld beginnt die Tastatur wieder normal. Felder, die antworten, bleiben unverändert (60 ms, 150 ms). Die Reihenfolge der Aufrufe bleibt die gleiche, sie gehen nur früher hinaus.
- **Gründe fürs Zurückhalten (nur Messung).** Die Entscheidung, ein Leerzeichen 180 ms zurückzuhalten, ist unverändert, aber jetzt steht dabei, **warum**: wegen der Verzögerung des Feldes (ab 45 ms), wegen der Cursor-Schrittzeit (ab 45 ms) oder wegen des Schalters „träge Apps“.
- **Verzögerung des Feldes (nur Messung).** Jede Meldung der Cursorstelle wird mit der Zeit seit dem Abschicken eingetragen (Mittel, 95-%-Wert, Maximum), dazu der gleitende Wert, nach dem entschieden wird.

**Wo du es siehst.** Mehr › Entwickler › Tippverzögerung (zwei Textzeilen und zwei Messreihen) und im Bericht („Stumme Felder …“, „Leerzeichen zurückgehalten: …“, „Verzögerung des Feldes bis zur gemeldeten Cursorstelle“, „Gleitender Wert …“). Dateiformat `devstats.json` Version 5; Version 1 bis 4 werden weiter gelesen.

**So testest du.** In **EasyAbroad:** ein paar Sätze mit Tippfehlern schreiben, Wörter korrigieren lassen, zweimal Leertaste für „. “, schnell tippen und löschen. Es muss alles in der richtigen Reihenfolge ankommen (nichts vertauscht, nichts doppelt, kein „ . “). Dann Bericht kopieren: „Stumme Felder“ sollte erkannt sein und viele Aufträge mit kurzer Wartezeit zeigen. Wenn etwas durcheinander kommt, bitte genau beschreiben (Tippfolge und Ergebnis); der Schritt lässt sich mit einer Konstante (`SILENT_WAIT_MS`) abschwächen. **Nativ:** Entwickleranzeige an, Zurücksetzen, etwa 15 Sätze tippen, Bericht kopieren; die Zeile „Leerzeichen zurückgehalten“ zeigt den Grund.

**Dateien:** `AppScope/app.json5` (Version 1.0.53), `keyboard/InputEngine.ets`, `keyboard/Metrics.ets`, `keyboard/DevStatsFile.ets`, `settings/ReportText.ets`, `settings/ui/DeveloperPage.ets`, `resources/base/element/string.json`. Tests: `teil53Test` (54 Prüfungen), `teil36Test`, `teil38Test`, `teil50Test` bis `teil52Test` angepasst.

**Grenzen:** Ob die kürzeren Pausen in EasyAbroad die Reihenfolge der Zeichen sicher wahren, lässt sich am Rechner nur mit einem Nachbau prüfen (der Test mit 12 ms bestand); die Brücke zu den Android-Containern ist nicht nachgebildet. Die Zeit, die EasyAbroad selbst bis zum Zeichnen braucht, ist weiter unsichtbar. Ein Feld, das nur sehr langsam antwortet (hunderte ms), kann kurz als stumm gelten, bis seine erste Antwort kommt.


### Performance, Schritt 2: Feldverzögerung als Median (Teil 54)

**Ausgangslage.** Nativ hielt die Tastatur Leerzeichen in etwa der Hälfte aller Fälle 180 ms zurück (Ø 133 ms), obwohl der Schalter „träge Apps“ aus war. Der Grund kann nur die eigene Messung der Tastatur sein: Sie vergleicht, wann eine Eingabe hinausging und wann das Feld die neue Cursorstelle meldet, und hält zurück, sobald das im Mittel 45 ms oder mehr sind. Dieser Wert war ein gleitender Mittelwert. Meldet ein Feld einmal weniger Cursorstellen, als die Tastatur Eingaben schickte, wird die nächste Meldung der falschen (älteren) Eingabe zugeordnet; ein solcher Ausreißer von einigen hundert Millisekunden hob den Wert für mehrere Tasten über 45 ms. Ob das bei dir die Ursache war, zeigt der Bericht aus 1.0.53/1.0.54 (Zeile „Verzögerung des Feldes bis zur gemeldeten Cursorstelle“: Maximum weit über dem Mittel).

**Was Teil 54 ändert** (`keyboard/InputEngine.ets`; sonst nichts):
- Die Verzögerung des Feldes ist jetzt der **Median der letzten 5 Meldungen** (`LAG_WINDOW`). Ein einzelner Ausreißer ändert den Median nicht. Ein Feld, das dauernd langsam meldet (etwa 80 ms), bleibt über der Schwelle und wird wie bisher behandelt (Zurückhalten, 180 ms). Bei jedem neuen Feld beginnt das Fenster leer. Die Schwelle (45 ms), die Haltezeit (180 ms) und alle übrigen Wartezeiten sind unverändert.
- Der Bericht zeigt weiter beide Reihen: jede einzelne Meldung („Verzögerung des Feldes bis zur gemeldeten Cursorstelle“) und den Wert, nach dem entschieden wird („Gleitender Wert dieser Verzögerung“, jetzt der Median).

**So testest du** (nur diese eine Version, je ein Bericht): Entwickleranzeige an, Mehr › Entwickler › Zurücksetzen, in einer nativen App etwa 15 Sätze tippen, Bericht kopieren; dann dasselbe in EasyAbroad (vorher wieder Zurücksetzen). In EasyAbroad außerdem prüfen, dass Tippen, Löschen, Korrekturen und „. “ in der richtigen Reihenfolge ankommen (Teil 53).

**Dateien:** `AppScope/app.json5` (Version 1.0.54), `keyboard/InputEngine.ets`. Test: `teil54Test` (13 Prüfungen).

**Grenzen:** Ob die falsche Zuordnung bei dir wirklich die Ursache war, ist eine Annahme, bis der Bericht vorliegt. Meldet ein Feld dauernd weniger Cursorstellen als Eingaben, bleibt jede Zuordnung um eine Eingabe versetzt und der Wert zu hoch; das zeigt sich im Bericht als dauerhaft hohe Reihe.


### Performance, Schritt 3: Nur eindeutige Cursormeldungen zählen (Teil 55)

**Ausgangslage.** Dein nativer Bericht aus 1.0.54 zeigte: Das Feld beantwortet jede Eingabe in 1,2 ms (Zeichen, Löschen, Wort ersetzen). Die „Verzögerung bis zur gemeldeten Cursorstelle“ lag aber bei Ø 710 ms, 95 % bei 1349 ms, Maximum 1489 ms (also knapp unter der Grenze von 1500 ms, nach der die Tastatur Meldungen verwirft), quer verteilt. Eine echte Anwendezeit kann das nicht sein: Das Feld hat den Text ja schon übernommen, als es antwortete. Die Tastatur hat Meldungen den falschen Eingaben zugeordnet (sie ordnet sie der ältesten offenen Eingabe zu; kommen weniger Meldungen als Eingaben, verschiebt sich alles). Folge: 42 von 80 Leerzeichen wurden wegen der „Verzögerung des Feldes“ 180 ms zurückgehalten, im Mittel 143 ms. Der Median aus 1.0.54 half nicht, weil fast alle Werte falsch waren.

**Was Teil 55 ändert** (`keyboard/InputEngine.ets`, `Metrics.ets`, `DevStatsFile.ets`, `settings/ReportText.ets`, `settings/ui/DeveloperPage.ets`, Texte):
- Als Verzögerung des Feldes zählt nur noch eine Meldung, die sich **eindeutig** zuordnen lässt (genau eine Eingabe war offen) und höchstens **500 ms** (`LAG_MAX_MS`) nach dem Abschicken kam. Alles andere wird nur gezählt (bei mehreren offenen Eingaben, über 500 ms, ohne offene Eingabe) und beeinflusst das Zurückhalten nicht.
- Ein Feld, das seine Eingaben wirklich erst nach 45 bis 500 ms anwendet, wird weiter erkannt (Zurückhalten wie bisher, 180 ms). Schwelle, Median über 5 Werte und alle Wartezeiten sind unverändert.
- Bericht und Entwicklerseite zeigen die rohe Reihe weiter (jede Meldung), dazu eine Zeile mit den vier Zählern „Meldungen der Cursorstelle: gewertet …, bei mehreren offenen Eingaben übergangen …, über 500 ms übergangen …, ohne offene Eingabe …“ und den Wert für die Entscheidung. Dateiformat `devstats.json` Version 6; Version 1 bis 5 werden weiter gelesen.

**So testest du** (nativ, wie bisher): Entwickleranzeige an, Zurücksetzen, etwa 15 Sätze mit Leerzeichen und „. “ tippen, Bericht kopieren. Erwartet: „Leerzeichen zurückgehalten“ nahe 0, „Träge Felder, Leerzeichen, Taste bis Antwort“ nur noch wenige ms.

**Dateien:** `AppScope/app.json5` (1.0.55), `keyboard/InputEngine.ets`, `keyboard/Metrics.ets`, `keyboard/DevStatsFile.ets`, `settings/ReportText.ets`, `settings/ui/DeveloperPage.ets`, `resources/base/element/string.json`. Test: `teil55Test` (21 Prüfungen), `teil50Test` bis `teil53Test` angepasst (Dateiversion 7 wird abgelehnt).

**Grenzen:** Ein langsames Feld, bei dem immer mehrere Eingaben gleichzeitig offen sind (Tippen schneller, als es anwendet), liefert keine eindeutigen Meldungen und wird dann nicht als langsam erkannt; der Schalter „träge Apps“ bleibt dafür da. Warum das Feld seine Cursorstelle so spät oder nicht eins zu eins meldet, ist weiter ungeklärt; die Zähler im Bericht zeigen es.


### Performance, Schritt 4: Späte Cursormeldungen sind keine Bewegung von außen (Teil 56)

**Ausgangslage.** Du schreibst: Buchstaben sind sofort im Feld, aber das Leerzeichen kommt manchmal erst nach etwa einer halben Sekunde in der Browser-Suche an, und mittendrin wird alles „unclean“. Dein Bericht aus 1.0.55 zeigt: Die Tastatur gibt das Leerzeichen in 0,04 ms ab, nichts wird mehr zurückgehalten. Die Verzögerung entsteht also im Feld. Auffällig war: Der Browser meldet die neue Cursorstelle oft erst nach Hunderten Millisekunden (191 Meldungen, Ø 380 ms, bis 1,5 s; keine einzige ohne zugehörige Eingabe).

**Was die Tastatur daraus machte.** Eine Cursormeldung, die später als 300 ms nach der letzten eigenen Änderung kam, galt als „Cursor von außen bewegt“. Das verwirft die Mitschrift, liest das Textende des Feldes neu (`getForward`) und berechnet die Vorschläge neu. In einem Nachbau mit Meldungen nach 450 ms und Tipppausen von 0,7 s zwischen den Wörtern passierte das bei jedem Wort: 5 Deutungen und 5 Lesungen bei 4 Wörtern. Das Lesen belastet das Feld genau dann, wenn danach das Leerzeichen kommt, und während der Mitschrift unbekannt ist, arbeiten Doppel-Leertaste und Korrektur mit weniger Wissen. Das erklärt „manchmal, nicht immer“. Der Befund ist ein Verdacht, bis der Bericht aus 1.0.56 vorliegt.

**Was Teil 56 ändert** (`keyboard/InputEngine.ets`, `Metrics.ets`, `DevStatsFile.ets`, `settings/ReportText.ets`, `settings/ui/DeveloperPage.ets`, Texte):
- Eine Cursormeldung, die zur **ältesten offenen eigenen Eingabe** gehört (diese war noch nicht gemeldet und ist höchstens 1,5 s alt) **und deren Stelle genau passt** (zuvor gemeldete Stelle plus Verschiebung dieser Eingabe, Einfügen +Länge, Löschen −Anzahl, „. “ −1 und +2), gilt als deren Folge, auch wenn sie spät kommt. Sie löst weder Verwerfen der Mitschrift noch Neulesen aus. Passt die Stelle nicht (ein Tipp ins Feld), kommt sie ohne offene Eingabe oder nach über 1,5 s, gilt sie weiter als „von außen bewegt“. Im Nachbau: 0 Deutungen und 0 Lesungen statt 5 und 5; ein Tipp an eine andere Stelle wird weiter erkannt. Die erste Meldung in einem Feld kann noch nicht bestätigt werden (keine Stelle bekannt) und gilt wie bisher nur innerhalb von 300 ms nach der letzten eigenen Änderung als eigen; das kostet höchstens eine Neulesung je Feld.
- **Neue Messwerte:** wie oft das Textende gelesen wurde, wie lange das Feld dafür brauchte (Mittel, 95 %, Maximum) und wie oft eine Meldung als „von außen bewegt“ gedeutet wurde. Anzeige unter Mehr › Entwickler › Tippverzögerung und im Bericht („Textende lesen: …“). Dateiformat `devstats.json` Version 7; Version 1 bis 6 werden weiter gelesen.

**So testest du** (nur nativ, in der Browser-Suche, die dich gestört hat): Entwickleranzeige an, Zurücksetzen, etwa 15 Sätze tippen, Bericht kopieren. Erwartet: „Cursormeldung als ‚von außen bewegt‘ gedeutet“ nahe 0, „Textende lesen“ klein. Sag mir bitte auch, ob das Leerzeichen noch verzögert ankommt.

**Dateien:** `AppScope/app.json5` (1.0.56), `keyboard/InputEngine.ets`, `keyboard/Metrics.ets`, `keyboard/DevStatsFile.ets`, `settings/ReportText.ets`, `settings/ui/DeveloperPage.ets`, `resources/base/element/string.json`. Tests: `teil56Test` (25 Prüfungen), `teil20Test` und `teil50Test` bis `teil55Test` angepasst (Dateiversion 8 wird abgelehnt).

**Grenzen:** Kommt die Verzögerung des Leerzeichens aus dem Browser selbst (Suchvorschläge, Web-Ansicht), kann die Tastatur sie nicht beseitigen; der Bericht zeigt dann, dass sie selbst nichts mehr liest. Die Tastatur-Oberfläche ist seit Version 44 unverändert; seit Teil 45 hat sich an der Tipplogik nur die Messung geändert (und in 1.0.53 bis 1.0.56 die oben beschriebenen Punkte).

### Arabisch transkribiert: Worterkennung (Teil 58)

**Ausgangslage.** Im Modus „Arabisch transkribiert“ wurde jeder Buchstabe einzeln umgesetzt: „shukran“ ergab شوكران, nicht شكرا. Die Tastatur kannte keine Wörter.

**Was Teil 58 ändert** (neu: `keyboard/lang/ArabiziWords.ets`, `ArabiziLexicon.ets`, `Arabizi.ets`; geändert: `keyboard/lang/Arabic.ets`, `keyboard/KeyActions.ets`):
- **Wortliste** (`ArabiziWords.ets`): ca. 700 häufige Wörter, Grußformeln, Dialektwörter, Zahlen und Namen mit mehreren Schreibweisen (shukran, schukran, shokran …). Normalform und Suche in `ArabiziLexicon.ets`.
- **Wörterbuchsuche** (`Arabizi.ets`): Index über das Konsonantengerüst des arabischen Wörterbuchs (baut sich beim ersten arabischen Wort in Stücken im Hintergrund auf), Ausrichtung der getippten Buchstaben an den Wörtern mit Kosten je Buchstabenpaar, Bewertung nach Abstand und Häufigkeit.
- **Entscheidung:** Wortliste → ersetzt sicher. Wörterbuch → nur bei klarem Abstand zum zweitbesten Kandidaten und wenn das Getippte selbst kein häufiges Wort ist (nur Autokorrektur „Normal“ oder „Stark“). Sonst bleibt das Wort, und die Alternativen stehen in der Leiste.
- **Ablauf in `KeyActions`:** Die Mitschrift behält jetzt die Tasten des ganzen Wortes. Beim Leerzeichen oder Satzzeichen wird ersetzt (`convertArabizi`), der Rückschritt stellt das Getippte wieder her und schützt es. In der Leiste erscheint der erkannte Kandidat schon mitten im Wort.

**So testest du** (nur im Modus „Arabisch transkribiert“): shukran, habibi, marhaba, inshallah, yalla, kifak, jeweils mit Leerzeichen; dann einen Satz wie „ana min almania “.

**Dateien:** `AppScope/app.json5` (1.0.58), `keyboard/lang/ArabiziWords.ets`, `ArabiziLexicon.ets`, `Arabizi.ets`, `Arabic.ets`, `keyboard/KeyActions.ets`. Tests: `teil58Test` (48 Prüfungen), `teil26Test` angepasst (shukran mit Leerzeichen ergibt jetzt شكرا).

**Grenzen:** Siehe Abschluss, Teil 58. Nicht auf einem Gerät geprüft; Wortliste und Prüfwörter stammen von mir.

### Tablet: Tastatur nach dem Vorbild der iPad-Tastatur (Teil 59)

**Ausgangslage.** Auf dem MatePad (Kurzseite ab 600 vp) hatte die Tastatur seit Teil 44 ein breites Layout, aber ohne Tab-Taste, ohne Zweitzeichen auf den Buchstaben und mit einer anderen unteren Reihe. Das Handy-Layout bleibt in Teil 59 unverändert.

**Was Teil 59 ändert** (geändert: `keyboard/layout/KeyModel.ets`, `Board.ets`, `LayoutProvider.ets`, `keyboard/ui/KeyGlyph.ets`, `KeyCap.ets`, `keyboard/TouchRouter.ets`, `keyboard/KeyActions.ets`):
- **Oberste Reihe:** links Tab, dann die Buchstaben, rechts Löschen. Mit Zahlenreihe steht darüber eine Ziffernreihe über die volle Breite.
- **Zweitzeichen** (kleines graues Zeichen oben auf der Taste): Ziffern 1 bis 0 über der obersten Reihe (entfallen, wenn die Zahlenreihe an ist), `@ # € & * ( ) ' "` über der mittleren, `% - + = / ; :` über der untersten; Komma trägt „!“, Punkt trägt „?“. Ein kurzer Wisch nach unten schreibt das Zweitzeichen, Tippen den Buchstaben. Tippen, Wischtippen und langer Druck laufen wie vorher.
- **Mittlere Reihe:** links Feststelltaste, rechts Eingabetaste (bleibt in der Akzentfarbe von HType). **Untere Buchstabenreihe:** Umschalttaste links und rechts.
- **Untere Reihe:** Emoji, `.?123`, Sprache (Kürzel wie DE, EN, AR), lange Leertaste, `.?123`, Ausblenden. In E-Mail-Feldern steht statt Emoji „@“, in Adressfeldern „/“ und „.com“. Auf den Symbolebenen heißt die Taste „ABC“.
- **Arabisch** (Tablet): Buchstabenreihen unverändert, aber dieselbe untere Reihe, keine Zweitzeichen und keine Tab-Taste.

**So testest du** (nur auf dem Tablet, in einem Textfeld): Anordnung mit dem iPad-Bild vergleichen; auf q kurz nach unten wischen (1), auf dem Punkt nach unten wischen (?); Tab, Sprache, Emoji und Ausblenden antippen.

**Dateien:** `AppScope/app.json5` (1.0.59). Tests: `teil59Test` (53 Prüfungen), `teil44Test` an das neue Layout angepasst.

**Grenzen:** Siehe Abschluss, Teil 59. Nicht auf einem Gerät geprüft; die Tastenbreiten sind nach dem Bild geschätzt.

### Eingabetaste: Zeilenumbruch in Mehrzeilenfeldern (Teil 60)

**Ausgangslage.** In nativen Apps wie den Huawei-Notizen schrieb die Eingabetaste keine neue Zeile. Die Suche im Browser und EasyAbroad funktionierten. Ursache: Die Tastatur schrieb einen Zeilenumbruch nur in Feldern, die als Feldtyp „Text“ oder „Mehrzeilig“ melden. Felder ohne Feldtyp bekamen immer die Aktion des Feldes (Funktionstaste „Bestätigen“), die ein Mehrzeilenfeld nicht in eine neue Zeile umsetzt. Die Mehrzeilenfelder von ArkUI (TextArea, RichEditor) haben laut Huawei-Dokumentation als Typ der Eingabetaste „Zeilenumbruch“ (8) als Standard.

**Was Teil 60 ändert** (geändert: `keyboard/EditorProfile.ets`):
- Meldet ein Feld „Zeilenumbruch“ (8) als Typ der Eingabetaste, schreibt die Taste eine neue Zeile, in jedem Buchstabenfeld, auch ohne Feldtyp oder mit unbekanntem Feldtyp. Passwort-, Zahlen- und Telefonfelder sind ausgenommen.
- Alles andere bleibt: Text und Mehrzeilig ohne Aktionstyp schreiben eine neue Zeile; Aktionstypen (Los, Suchen, Senden, Weiter, Fertig, Zurück) senden den Typ als Funktionstaste; Felder ohne Feldtyp und ohne Typ senden „Bestätigen“ (so bleiben Suchleisten und Web-Felder, wie sie waren).

**So testest du:** In den Notizen in eine Notiz tippen und die Eingabetaste drücken: neue Zeile. Danach im Browser etwas suchen: Suche läuft wie bisher.

**Dateien:** `AppScope/app.json5` (1.0.60), `keyboard/EditorProfile.ets`. Tests: `teil60Test` (25 Prüfungen).

**Grenzen:** Siehe Abschluss, Teil 60. Nicht auf einem Gerät geprüft; ich habe nicht gesehen, welche Werte die Notizen wirklich melden.

### Tablet: höhere Tasten im Querformat (Teil 61)

**Ausgangslage.** Auf dem MatePad Pro 12.2 quer waren die Tasten zu flach: Selbst bei der höchsten Einstellung (120 %) kam die Tastatur nur auf etwa 39 % der Bildschirmhöhe, die Tasten waren dabei nur etwa 0,54-mal so hoch wie breit. Ursache: In Teil 44 hatte ich die Tastenhöhe im Querformat auf dem Tablet von 50 auf 46 vp gesenkt („damit die breite Tastatur nicht höher wird“), und die Einstellung endete bei 120 %.

**Was Teil 61 ändert** (geändert: `keyboard/layout/Board.ets`, `keyboard/KeyboardSettings.ets`, `keyboard/touch/TouchAdaptation.ets`):
- **Tablet quer:** Tasten bei 100 % 58 vp hoch (vorher 46), Reihenabstand 10 vp. Bei 120 % sind es 70 vp (vorher 55), die Tastatur belegt dann etwa 46 % der Bildschirmhöhe.
- **Einstellung:** Tastenhöhe 85 bis 140 % (vorher 120 %), Fünferschritte; gilt auf allen Geräten, der Standard bleibt 100 %. Die Obergrenze für die Gesamthöhe (55 % der Bildschirmhöhe) bleibt; mit Zahlenreihe werden die Tasten bei hohen Stufen dadurch etwas niedriger.
- **Unverändert:** Handy hoch und quer, Tablet hoch (56 vp).

**So testest du:** Tastatur auf dem Tablet quer öffnen: Die Tasten sind höher. Wenn dir die Höhe nicht reicht, in HType › Tastatur › Sprachen und Layout (oder in den Schnelleinstellungen der Tastatur) die Tastenhöhe bis 140 % erhöhen.

**Dateien:** `AppScope/app.json5` (1.0.61). Tests: `teil61Test` (20 Prüfungen), `teil44Test` angepasst (58 statt 46 vp).

**Grenzen:** Siehe Abschluss, Teil 61. Die Bildschirmmaße (etwa 1250 mal 820 vp) habe ich aus deinem Screenshot geschätzt. Nicht auf einem Gerät geprüft.

### Wörter ersetzen: vier Arten zum Ausprobieren (Teil 62)

**Ausgangslage.** Nur im Live-Chat von Autodoc (in EasyAbroad) ging beim Autokorrigieren und beim Tippen auf einen Vorschlag Text verloren: „gehz“ plus Leertaste ergab „geh“ statt „geht“. Die Tastatur Celia hat das Problem nicht, eine zweite AppGallery-Tastatur hat es auch. Vermutung: Das Löschen kommt an, das Einfügen kurz danach geht verloren, weil sich das Feld nach jeder Änderung neu zeichnet.

**Was Teil 62 ändert** (neu: `keyboard/ReplaceMode.ets`; geändert: `keyboard/InputEngine.ets`, `keyboard/KeyboardSettings.ets`, `keyboard/KeyboardState.ets`, `keyboard/KeyboardRuntime.ets`, `settings/SettingsModel.ets`, `settings/ui/InputPage.ets`, `resources/base/element/string.json`):
- **Einstellung** „Wörter ersetzen“ unter HType › Eingabe › Schreiben: Wie bisher (Voreinstellung), Mit Pause, Markieren und überschreiben, Vorschautext. Sie gilt sofort und steht wie die anderen Einstellungen in der Datei der Tastatur.
- **Engine:** Ein Ersetzen in den drei neuen Arten ist ein Auftrag der Warteschlange (`JobKind.REPLACE`); folgende Eingaben warten, bis er fertig ist (höchstens 1,5 s). Auf jeden Schritt wartet er höchstens 0,3 s.
- **Rückfall:** Geht eine Art im Feld nicht (Fehler, kein Text, Text passt nicht), ersetzt die Tastatur das Wort auf dem bisherigen Weg; nach einem Fehler des Feldes oder drei solchen Wörtern in Folge gilt die Art bis zum nächsten Feld als nicht möglich.
- **Unverändert:** Voreinstellung, das Tippen, die Leertaste, das Löschen und alles Ersetzen bei Auswahl im Feld.

**So testest du:** Im Autodoc-Live-Chat „gehz“ und die Leertaste tippen (soll „geht “ ergeben); danach in HType › Eingabe › Schreiben › Wörter ersetzen die Art wechseln und es wiederholen, bis eine trägt. Schreib mir, welche; sie wird dann zur Voreinstellung für solche Apps.

**Dateien:** `AppScope/app.json5` (1.0.62). Tests: `teil62Test` (59 Prüfungen, mit nachgebautem Feld, das ein Einfügen kurz nach einem Löschen verliert), `teil40Test` angepasst (28 statt 27 Zahlen in der Verbindung).

**Grenzen:** Siehe Abschluss, Teil 62. Nicht auf einem Gerät geprüft; ob eine der Arten im Autodoc-Chat trägt, ist offen.

### Knopf „L“ und schnelleres Markieren (Teil 63)

**Ausgangslage.** „Markieren und überschreiben“ behebt den Fehler im Autodoc-Live-Chat, war aber langsamer und unruhiger als „Wie bisher“, und der Wechsel lag tief in den Einstellungen.

**Was Teil 63 ändert** (geändert: `keyboard/InputEngine.ets`, `keyboard/KeyActions.ets`, `keyboard/ui/SuggestionBar.ets`, `keyboard/ui/KeyGlyph.ets`, `resources/base/element/string.json`):
- **Knopf „L“** in der Werkzeugleiste (Pfeil „>“ links oben): blau heißt Markieren und überschreiben, aus heißt Wie bisher. Er schaltet nur die Einstellung „Wörter ersetzen“ um und speichert sie.
- **Schneller Weg:** Ist die Cursorstelle sicher bekannt (Mitschrift, gemeldete Stelle, keine offene Meldung, 0,4 s Ruhe nach nicht zuordenbaren Aufträgen), entfällt das Lesen des Textes vor dem Cursor; Markieren und Einfügen gehen sofort hinaus. Sonst wie in Teil 62.
- **Unverändert:** „Wie bisher“, alle anderen Arten, Tippen, Leertaste, Löschen.

**So testest du:** Pfeil „>“ drücken, L antippen (blau). Im Autodoc-Chat „gehz“ plus Leertaste tippen. Zum Vergleich L ausschalten.

**Dateien:** `AppScope/app.json5` (1.0.63). Tests: `teil63Test` (30 Prüfungen), `teil62Test` angepasst (Version ab 1.0.62).

**Grenzen:** Siehe Abschluss, Teil 63. Nicht auf einem Gerät geprüft.

### Knopf „L“ wird sofort blau (Teil 64)

**Ausgangslage.** In 1.0.63 wurde der Knopf „L“ erst beim erneuten Öffnen der Werkzeugleiste blau.

**Was Teil 64 ändert** (geändert: `keyboard/ui/SuggestionBar.ets`): Der Knopf hat einen eigenen Builder (`MarkReplaceButton`) und liest den Zustand im Rumpf, statt ihn als Wert an `ToolButton` zu übergeben; so läuft die Farbe sofort mit. Sonst unverändert.

**Dateien:** `AppScope/app.json5` (1.0.64). Tests: `teil64Test` (8 Prüfungen), `teil63Test` angepasst (Aufbau des Knopfes, Version ab 1.0.63).

**Grenzen:** Siehe Abschluss, Teil 64. Nicht auf einem Gerät geprüft.


### Doppel-Leertaste mit blauem L (Teil 65)

**Ausgangslage.** Im Live-Chat von Autodoc landete das „. “ der Doppel-Leertaste am Textende, wenn man mitten im Text tippte (das Feld setzt nach dem Löschen den Cursor ans Ende).

**Was Teil 65 ändert** (geändert: `keyboard/InputEngine.ets`): Nur bei blauem L wird das Leerzeichen vor dem Cursor markiert und mit „. “ überschrieben, ohne Löschen. Die Stelle kommt ohne Lesen aus der gemeldeten Cursorstelle, wenn sie sicher ist, sonst aus dem gelesenen Text. Bei Fehlern folgt der bisherige Weg. **L aus: genau wie vorher.**

**So testest du:** Autodoc-Chat, L blau, mitten im Text die Leertaste zweimal. Zum Vergleich L ausschalten.

**Dateien:** `AppScope/app.json5` (1.0.65). Tests: `teil65Test` (19 Prüfungen), `teil64Test` angepasst (Version ab 1.0.64).

**Grenzen:** Siehe Abschluss, Teil 65. Nicht auf einem Gerät geprüft.

### Knopf „Passwort-Tresor“ (Teil 66)

**Was neu ist** (neu: `keyboard/SystemLauncher.ets`; geändert: `keyboard/ImeController.ets`, `keyboard/KeyActions.ets`, `keyboard/ui/SuggestionBar.ets`, `keyboard/ui/KeyGlyph.ets`, `resources/base/element/string.json`): In der Werkzeugleiste (Pfeil „>“) steht zwischen „L“ und „Tastatur wechseln“ ein Schlüssel. Er öffnet den Passwort-Tresor des Systems über `InputMethodExtensionContext.startAbility`. Nimmt das System die Seite der Tresor-App nicht an, öffnen sich die Systemeinstellungen („Datenschutz und Sicherheit“, zuletzt die Startseite). Die Tastatur liest keine Passwörter und füllt nichts aus.

**So testest du:** Pfeil „>“, Schlüssel antippen. Bei einem Fehlschlag steht im Protokoll (Stichwort `Passwort-Tresor`), welcher Versuch ging.

**Dateien:** `AppScope/app.json5` (1.0.66). Tests: `teil66Test` (27 Prüfungen), `teil65Test` angepasst (Version ab 1.0.65).

**Grenzen:** Siehe Abschluss, Teil 66. Nicht auf einem Gerät geprüft; der Name der Seite der Tresor-App ist nicht bestätigt.

### Umbenennung in HType, neues App-Symbol (Teil 67)

Die Tastatur heißt jetzt **HType**. Nur sichtbare Namen und Texte wurden geändert; Paketname, Dateiformat-Kennungen und Dateinamen bleiben, ein Update behält also alle Daten (Einzelheiten und Regressionspunkte: Abschluss, Teil 67). Das Bild mit dem Schriftzug „HType“ ist das neue Symbol: `AppScope/resources/base/media/background.png` (Hintergrundebene), `foreground.png` (durchsichtig) und `entry/src/main/resources/base/media/ic_subtype.png` (192 × 192, Tastaturauswahl).

**So testest du:** Projekt bereinigen, installieren, in den Systemeinstellungen den Namen „HType“ in der Liste der Tastaturen und das neue Symbol auf dem Startbildschirm prüfen; Wörterbuch und Einstellungen müssen noch da sein.

**Dateien:** `AppScope/app.json5` (1.0.67), Texte in beiden `string.json`, `common/Log.ets`, `settings/ReportText.ets`, Paketbeschreibungen, die drei Symbole. Tests: `teil67Test` (44 Prüfungen).

**Grenzen:** Siehe Abschluss, Teil 67. Nicht auf einem Gerät geprüft.

### Absturz bei „Arabisch transkribiert“ (Teil 68)

Der Index der Worterkennung für die Umschrift wird jetzt in Zeitscheiben (10 ms, danach 8 ms Pause) gebaut statt in Stücken zu 6000 Wörtern, am Ende ohne Vergleichsfunktion sortiert, die Suche im Wörterbuch hat eine Zeitgrenze (40 ms), und Fehler in der Erkennung werden abgefangen (nach drei Fehlern schreibt die Umschrift ohne Erkennung weiter und meldet den Fehler unter Mehr › Entwickler). Die Ursache am Telefon ist eine Vermutung (Blockade durch den Indexaufbau); am Rechner ließ sich der Absturz nicht nachstellen. Einzelheiten und Regressionspunkte: Abschluss, Teil 68.

**So testest du:** „Arabisch transkribiert“ wählen, „shukran“ und Leertaste tippen, einige Wörter weiterschreiben. Die Tastatur muss bedienbar bleiben.

**Dateien:** `AppScope/app.json5` (1.0.68), `keyboard/lang/Arabizi.ets`, `keyboard/KeyActions.ets`. Tests: `teil68Test` (19 Prüfungen), `teil67Test` angepasst (Version ab 1.0.67).

**Grenzen:** Siehe Abschluss, Teil 68. Nicht auf einem Gerät geprüft.

### Zahlenansicht des Tablets nach dem iPad-Foto, Tasten unten links getauscht (Teil 69)

**Was neu ist** (geändert: `keyboard/layout/LayoutProvider.ets`, `keyboard/layout/KeyModel.ets`, `keyboard/ui/KeyCap.ets`, `keyboard/ui/KeyGlyph.ets`): Auf dem Tablet hat die Zahlenansicht („.?123“) jetzt die Anordnung deines iPad-Fotos. Reihe 1: Tab, 1 bis 0, „+“ (Zweitzeichen „*“), Löschtaste. Reihe 2: Rückgängig, " § € % & / ( ) = ' #, Eingabetaste. Reihe 3: „#+=“, — ` ´ … @ ; : , . -, „#+=“. Über den Zeichen stehen klein die Zweitzeichen ($ £ ¥ ¿ – \ [ ] { } | ¡ < > ≠ • ^ ~ ! ? –), die ein kurzer Wisch nach unten schreibt. Die Reihen sind 13,6 Einheiten breit, die Tasten also etwas schmaler als auf den Buchstaben (nach dem Foto). In allen Tablet-Ebenen steht unten jetzt der Ebenenwechsel („.?123“ oder „ABC“) ganz links und die Emoji-Taste rechts daneben (in E-Mail- und Adressfeldern „@“ beziehungsweise „/“). Handy und zweite Symbolebene („#+=“) bleiben wie sie waren.

**So testest du:** Auf dem MatePad „.?123“ (links unten) antippen: Die Ansicht entspricht dem Foto. Auf „€“ nach unten wischen schreibt „¥“, auf „(“ schreibt „[“. „#+=“ öffnet die zweite Ebene, dort bringt „123“ zurück, „ABC“ die Buchstaben.

**Dateien:** `AppScope/app.json5` (1.0.69), die vier Dateien oben. Tests: `teil69Test` (88 Prüfungen), `teil44Test` und `teil59Test` angepasst (Reihenfolge unten links, Breite der Zahlenansicht).

**Grenzen:** Siehe Abschluss, Teil 69. Die Rückgängig-Taste hat keine Funktion. Nicht auf einem Gerät geprüft.


### Arabisches Handy-Layout nach dem iPhone-Bild (Teil 70)

**Was neu ist** (geändert: `keyboard/lang/Arabic.ets`, `keyboard/layout/LayoutProvider.ets`, `keyboard/layout/KeyModel.ets`, `keyboard/layout/Board.ets`): Das arabische Handy-Layout entspricht jetzt deinem Bild. Reihe 1: ض ص ث ق ف غ ع ه خ ح ج. Reihe 2: ش س ي ب ل ا ت ن م ك ة. Reihe 3: ء ظ ط ذ د ز ر و ى, dann eine Lücke und die Löschtaste. Untere Reihe: „١٢٣“, Emoji, Leertaste, die Harakat-Taste (gepunkteter Kreis mit Fathatan) und die Eingabetaste. Die Harakat-Taste öffnet wie bisher die zweite Ebene mit den Harakat. Komma und Punkt stehen in normalen Textfeldern nicht mehr auf der arabischen Buchstabenseite (sie bleiben auf der Zahlenseite und in E-Mail-, Adress- und privaten Feldern). Auf dem Tablet ändern sich nur die Buchstaben, der Aufbau bleibt.

**So testest du:** Sprache auf Arabisch stellen: Die drei Reihen und die untere Reihe stimmen mit dem Bild überein. Ein Tipp in die Lücke vor der Löschtaste schreibt „ى“, die Löschtaste löscht. „١٢٣“ öffnet die Zahlen, die Taste mit dem Kreis die Harakat, die Emoji-Taste die Emoji-Fläche.

**Dateien:** `AppScope/app.json5` (1.0.70), die vier Dateien oben. Tests: `teil70Test` (46 Prüfungen), `teil26Test` und `teil44Test` angepasst (neue Buchstaben, Breiten mit Lücke).

**Grenzen:** Siehe Abschluss, Teil 70. Nicht auf einem Gerät geprüft.


### Breite arabische Buchstaben passen in die Taste (Teil 71)

**Was neu ist** (geändert: `keyboard/ui/KeyCap.ets`): Die breiten Buchstaben oben links im arabischen Layout („ض“ und „ص“) ragten über den Tastenrand und waren zu groß. Die Beschriftung arabischer Buchstabentasten hat jetzt die Tastenbreite (minus 4 vp Rand) als Grenze und verkleinert sich selbst, bis der Buchstabe hineinpasst; schmale Buchstaben behalten ihre bisherige Größe. Alle anderen Beschriftungen (Deutsch, Englisch, Umschrift, Zahlen) sind unverändert.

**So testest du:** Arabisch einstellen und die obere Reihe ansehen: „ض“ und „ص“ liegen innerhalb ihrer Tasten und sind nur so viel kleiner wie nötig. Die übrigen Buchstaben sehen aus wie zuvor.

**Dateien:** `AppScope/app.json5` (1.0.71), `keyboard/ui/KeyCap.ets`. Test: `teil71Test` (17 Prüfungen, Quelltext).

**Grenzen:** Siehe Abschluss, Teil 71. Nicht auf einem Gerät geprüft.


### Tastenwahl mit Wörterbuchwissen (Teil 72)

**Was neu ist** (neu: `keyboard/predict/KeyChoice.ets`; geändert: `keyboard/KeyActions.ets`, `keyboard/predict/NextLetters.ets`, `keyboard/touch/TouchEvidence.ets`, `keyboard/KeyboardSettings.ets`, `keyboard/KeyboardState.ets`, `settings/SettingsModel.ets`, `settings/ui/InputPage.ets`, `string.json`): Trifft dein Finger die Grenze zwischen zwei Tasten, wählt die Tastatur den Buchstaben, mit dem ein Wort weitergeht, statt rein nach der Berührungsstelle. Sie rechnet Berührungsanteil mal Erwartung aus dem Wörterbuch, dem Vorgängerwort, deinen gelernten Wörtern und (bei zwei Sprachen) dem zweiten Wörterbuch. Mitten auf der Taste ändert sich nichts. Neuer Schalter „Intelligente Tastenwahl“ in den Eingabe-Einstellungen (an).

**So testest du:** Nach „w“ knapp neben „e“ auf „r“ tippen: „we“ statt „wr“. „hallo“ mit Tippen in die Tastenmitte bleibt „hallo“. Gleich nach dem Löschen (1,5 s) gilt wieder die getroffene Taste. Passwortfelder und Zahlenfelder sind nicht betroffen. Schalter aus: wie vor Teil 72.

**Messung** (Simulation): falsche Wörter bei ungenauem Tippen 13,3 → 7,3 %, normal 2,7 → 0,8 %, genau 0,5 → 0,5 %.

**Dateien:** `AppScope/app.json5` (1.0.72), die oben genannten. Tests: `teil72Test` (45 Prüfungen), `teil9Test` und `teil40Test` angepasst.

**Grenzen:** Siehe Abschluss, Teil 72. Nicht auf einem Gerät geprüft; simulierte Finger.


### Entscheidungslogik der Autokorrektur (Teil 73)

**Was neu ist** (neu: `keyboard/predict/Spelling.ets`; geändert: `keyboard/predict/Corrector.ets`, `keyboard/KeyActions.ets`): Drei Verbesserungen der Autokorrektur.
1. **Ersatzschreibungen:** „fuer“, „moechte“, „gruesse“, „Koeln“, „strasse“ werden zu „für“, „möchte“, „grüße“, „Köln“, „straße“ (Deutsch). Bisher kam bei „koennte“ „konnte“ heraus.
2. **Bekannte Wörter:** Ein Wort, das im Wörterbuch steht, aber im Zusammenhang sehr unwahrscheinlich ist, wird ersetzt, wenn ein einziger billiger Tippfehler (Nachbartaste, Dreher, doppelter Buchstabe, Umlaut) daraus ein viel wahrscheinlicheres Wort macht („Dre“ → „Der“). Die Leiste zeigt das Ersatzwort in der Mitte und das Getippte in Anführungszeichen daneben.
3. **Lange Wörter:** Ab sieben Buchstaben wird die Schwelle gelockert, damit auch seltene lange Wörter mit einem Tippfehler korrigiert werden. Wörter, die sich nur in der Endung unterscheiden, bleiben geschützt.

**So testest du:** „fuer“, „moechte“, „Koeln“ tippen und Leerzeichen: „für“, „möchte“, „Köln“. Nach einem Punkt „dre“ tippen: „Der“ in der Leiste, Leertaste ersetzt, Rückschritt bringt „Dre“ zurück. „Entscheidumgen“ und „unterschiedlicgen“ werden korrigiert. „wer“, „die“, „dir“ bleiben.

**Messung** (Simulation): falsche Wörter beim ungenauen Tippen 12,9 → 6,9 %, normal 2,1 → 1,1 %, genau 0,30 → 0,21 %; fälschlich ersetzte richtige Wörter etwa 0,1 je 1000 Wörter. Wörter mit ü/ö/ä/ß, getippt als ue/oe/ae/ss: 87 % → 22 % falsch.

**Dateien:** `AppScope/app.json5` (1.0.73), die oben genannten. Tests: `teil73Test` (50 Prüfungen).

**Grenzen:** Siehe Abschluss, Teil 73. Nicht auf einem Gerät geprüft; simulierte Finger. Altlasten im Wörterbuch („Dre“, „fuer“) räumt Teil 74 auf.


### Wörterbuch bereinigt (Teil 74)

**Was neu ist** (geändert: `entry/src/main/resources/rawfile/dict_de.tdb`, `tools/paket/bauen.mjs`): Das deutsche Wörterbuch hat 19 echte Wörter zurück, die der Tippfehler-Filter beim Bauen fälschlich entfernt hatte, weil ein viel häufigeres Wort einen Buchstaben entfernt liegt: schone, bieder, tauch, lebern, sauen, bahren, besehen, wahrte, genas, jein, fetzt, wallen, Kurde, Jahwe, Parte, Sire, pst, öden, wirr. Sie sind jetzt bekannt und werden nicht mehr in ein Nachbarwort geändert („tauch“ wurde zu „auch“, „sauen“ zu „sagen“, „genas“ zu „genau“, „Jahwe“ zu „Jahre“).

**Bewusst nicht gemacht:** keine Sperrliste für „Altlasten“. Die Prüfung der 336 verdächtigen Einträge ergab: Die meisten sind echte Wörter, Namen oder Abkürzungen (BND, Sindh, Peine, nickt, Gicht, Din, Hauben); 240 davon korrigiert Teil 73 ohnehin, wenn man sich vertippt („dre“ → „der“, „haast“ → „hast“). Eine Sperrliste hätte mehr kaputt gemacht als repariert.

**So testest du:** „schone“, „tauch“, „sauen“, „genas“ tippen und Leerzeichen: das Wort bleibt stehen. „haast“ wird weiter zu „hast“, „sindh“ zu „sind“.

**Dateien:** `AppScope/app.json5` (1.0.74), die oben genannten; dazu im Bauwerkzeug die neuen Optionen `--typo-log-only` und `--probe` zum Prüfen des Filters. Tests: `teil74Test` (39 Prüfungen).

**Grenzen:** Siehe Abschluss, Teil 74. Nicht auf einem Gerät geprüft. Damit endet die empfohlene Reihenfolge (Teil 72 bis 74).

### Cursor springt beim Wischen auf der Leertaste ans Textende (Teil 75)

**Anlass:** Beim Bewegen des Cursors über die Leertaste sprang er manchmal plötzlich ans Textende (Bildschirmaufnahme eines einzeiligen Feldes mit „Senden“).

**Ursache:** `TouchRouter.cursorMove` zählte den senkrechten Weg des Fingers ab dem Start des Wischens und setzte ihn nur zurück, wenn eine Zeile gezählt wurde. Bei Zeichenschritten blieb die Bezugsstelle stehen. Rutschte der Finger beim Wischen oder Loslassen insgesamt etwa 26 vp (gut 4 mm) nach unten, kam „Zeile runter“, und der hatte Vorrang vor den Zeichenschritten. In einer einzeiligen Zeile bedeutet „Zeile runter“: Textende („Zeile hoch“: Textanfang). Mit dem Stand von Teil 74 ergibt in meinem Nachbau schon ein Abrutschen von 28 vp nach unten eine Zeile, auch wenn der Finger sonst waagerecht wischt.

**Was neu ist** (geändert: `entry/src/main/ets/keyboard/TouchRouter.ets`):
- Die Bezugsstelle für Zeilen folgt dem Finger bei jedem Zeichenschritt (`p.cursorY = y`). Abrutschen summiert sich nicht mehr auf.
- Die erste Zeile eines senkrechten Weges braucht 40 vp (`CURSOR_LINE_START_VP`), die weiteren Zeilen danach je 26 vp wie bisher. Nach einem Zeichenschritt beginnt der senkrechte Weg von vorn.
- Der Finger muss mindestens doppelt so weit senkrecht wie waagerecht wandern (`CURSOR_VERTICAL_DOMINANCE`, seit dem letzten Schritt gerechnet). Ein schräger Zug zählt als waagerecht.
- In langsamen Feldern (Zahnrad) wächst die Anfangsstrecke wie bisher mit dem Zahnrad mit.

**So testest du:** Text mit ein paar Wörtern in eine einzeilige Zeile schreiben, den Finger auf der Leertaste nach links und rechts wischen und dabei absichtlich leicht nach unten driften lassen, zuletzt ruhig loslassen: Der Cursor bleibt an der Stelle, wohin du ihn gewischt hast. Zum Prüfen, dass der senkrechte Weg noch geht: in einem mehrzeiligen Feld (Notizen) die Leertaste halten und gut 1,5 cm nach unten oder oben ziehen; der Cursor wechselt die Zeile.

**Dateien:** `AppScope/app.json5` (1.0.75), `TouchRouter.ets`; Test `teil75Test` (19 Prüfungen; gegen den Stand von Teil 74 schlagen 7 davon an).

**Grenzen:** Auf einem Gerät nicht geprüft; gemessen mit simulierten Fingern. Wer in einer einzeiligen Zeile mit „Zeile runter“ bewusst ans Textende will, braucht jetzt einen deutlichen senkrechten Zug (gut 6 mm, überwiegend senkrecht). Die Schwellen (40 vp, Faktor 2) sind Schätzwerte; springt der Cursor trotzdem, ist 40 vp der Wert zum Erhöhen. Ob das Abrutschen auf deinem Gerät die Ursache war, bestätigt nur ein Gerätetest: Die Aufnahme zeigt die Fingerbewegung nicht.

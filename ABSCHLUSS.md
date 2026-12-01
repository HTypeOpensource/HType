# HType – Abschluss von Phase 5

Stand: Ende von Teil 75 (Regressionsliste und Grenzen gelten bis Teil 20, Nachträge bis Teil 75 stehen am Ende). Dieses Dokument enthält die Regressionsliste über alle Phasen, die bekannten Grenzen, die Wartungshinweise und eine kurze Anleitung zur Fehlersuche.

**Wichtig vorweg:** Nichts davon wurde in DevEco Studio gebaut oder auf einem Gerät gestartet. Die Logik (Eingabe, Wörterbuch, Korrektur, Tippmodell, Wischen, Zwischenablage, Emoji, Einstellungen, Sicherung) ist am Rechner mit 40 Testsuiten und 3104 Prüfungen geprüft, alle bestanden, und mit dem strengen TypeScript-Compiler gegen Nachbildungen der Kit-Schnittstellen. Die Oberfläche (ArkUI) und alle Aufrufe des Systems sind nur am Quelltext durchgesehen. Jeder Punkt unten, der auf dem Gerät stimmen muss, ist deshalb mit ☐ markiert, bis du ihn gesehen hast.

Die Rechnertests liegen nicht im Projekt, sie liefen in meiner Arbeitsumgebung. Auf deinem Rechner kannst du sie nicht ausführen.

---

## 1. Regressionsliste

So benutzt du die Liste: Nach jeder größeren Änderung (neues Wörterbuch, geänderte Parameter, neue SDK-Version) gehst du sie von oben nach unten durch. Das Testfeld im Start-Reiter der App hat Felder für Text, Suche, Zahl, Telefon, Passwort, E-Mail und Adresse; damit lassen sich die meisten Punkte prüfen. „Rechnertest“ nennt die Suite, die die Logik dahinter absichert.

### Phase 1 – Grundgerüst

| Nr. | Punkt | Prüfung auf dem Gerät | Rechnertest | Gerät |
|---|---|---|---|---|
| 1.1 | Aktivieren, erscheint in Notizen, Browser-Suchfeld, Nachrichten | Start-Reiter: Schritt 1 und 2, dann die drei Apps öffnen | engineTest, screenTest | ☐ |
| 1.2 | Buchstaben, Umlaute per Langdruck, Shift, Feststelltaste, Löschen mit Wiederholung, Leertaste, Enter | Im Textfeld jeweils ausprobieren; Doppeltipp auf Shift; Löschen gedrückt halten | engineTest (Eingabe, Löschen); Shift und Langdruck nur am Gerät | ☐ |
| 1.3 | Enter-Taste passt sich an, Zahlenfeld zeigt Zahlenlayout | Suchfeld: „Suchen“; Zahlen- und Telefonfeld: Zahlenlayout | engineTest, screenTest | ☐ |
| 1.4 | Hell und Dunkel, Hoch- und Querformat, MatePad | Systemdarstellung umschalten, Gerät drehen, am Tablet wiederholen | (nur Gerät) | ☐ |
| 1.5 | Keine Abstürze beim schnellen Tippen und beim App-Wechsel | Schnell tippen, mitten im Wort die App wechseln, zurückkehren | slowAckTest, engineTest | ☐ |

### Phase 2 – Wörterbuch, Vorhersage, Autokorrektur

| Nr. | Punkt | Prüfung auf dem Gerät | Rechnertest | Gerät |
|---|---|---|---|---|
| 2.1 | „Mor“ → „Morgen“; nach „Guten “ → „Morgen“ | Im Textfeld tippen | phase2Test, predictTest | ☐ |
| 2.2 | „dsa“ → „das“, „teh“ → „the“, Rückschritt stellt das Original her | Wort tippen, Leerzeichen; dann Rückschritt | correctTest | ☐ |
| 2.3 | Keine Vorschläge in Passwort- und E-Mail-Feldern | Passwort- und E-Mail-Feld des Testfelds | phase2Test | ☐ |
| 2.4 | Ein neues Wort, mehrfach getippt, wird vorgeschlagen und nicht mehr korrigiert | Erfundenes Wort dreimal tippen, dann ein vierter Versuch | phase2Test, correctTest | ☐ |
| 2.5 | Keine spürbare Verzögerung, Messwerte sichtbar | Einstellungen → Mehr → Entwickler: Entwickleranzeige an, tippen, Feld verlassen, Werte lesen | teil6Test | ☐ |

### Phase 3 – Tippmodell

| Nr. | Punkt | Prüfung auf dem Gerät | Rechnertest | Gerät |
|---|---|---|---|---|
| 3.1 | Overlay zeigt plausible Prozente; Treffer zwischen „e“ und „r“ im Wort „wer“ ergibt das richtige Wort | Entwickleranzeige an; „wer“ tippen, dabei die Grenze zwischen e und r treffen | touchTest, touch8Test | ☐ |
| 3.2 | Simulation zeigt niedrigere Fehlerrate mit Tippmodell | Einstellungen der Tastatur (Reglersymbol im Feld) → „Simulation: Tippmodell“ | teil10Test | ☐ |
| 3.3 | Kalibrierübung verschiebt die Versätze, Zurücksetzen funktioniert | Tastatur-Reiter → Tippgenauigkeit: Übung, Ergebnis ansehen, zurücksetzen | teil9Test | ☐ |
| 3.4 | Tastenreaktion unter dem Zielwert | Messwert „Tastenreaktion (Tastencode, ohne Zeichnen)“ unter 16 ms (misst den Code, nicht das Zeichnen) | teil6Test | ☐ |

### Phase 4 – Wischen

| Nr. | Punkt | Prüfung auf dem Gerät | Rechnertest | Gerät |
|---|---|---|---|---|
| 4.1 | „heute“, „danke“, „morgen“ werden erkannt | Jeweils wischen | teil12Test, teil13Test | ☐ |
| 4.2 | Tippen und Wischen werden nicht verwechselt | Schnell mit zwei Daumen tippen; kurze Wischer | teil11Test | ☐ |
| 4.3 | Antwortzeit unter dem Ziel, keine Ruckler | Messwerte „Wischen: Kandidatensuche“ und „Wischen: Loslassen bis Wort übergeben“ (Ziel 50 ms) | teil12Test, teil13Test | ☐ |
| 4.4 | Passwort- und Zahlenfelder ohne Wischen | Passwort-, Zahl-, Telefonfeld des Testfelds | teil11Test | ☐ |

### Phase 5 – Komfort und Einstellungen

| Nr. | Punkt | Prüfung auf dem Gerät | Rechnertest | Gerät |
|---|---|---|---|---|
| 5.1 | Cursor per Wischen auf der Leertaste, Bearbeitungsleiste (Pfeile, Alles auswählen, Ausschneiden, Kopieren, Einfügen), Auswahl-Modus | Im mehrzeiligen Feld ausprobieren | teil14Test | ☐ |
| 5.2 | Zwischenablage: aus, einschaltbar, Einfügen-Knopf, fixieren, löschen, Leeren nach einer Stunde | Schnelleinstellungen → Verlauf an; Text kopieren; Klemmbrett-Symbol | teil15Test | ☐ |
| 5.3 | Emoji: Kategorien, Zuletzt benutzt, Suche nach deutschen Namen, Hautton | Komma lange drücken; „Herz“ suchen; Hautton wählen | teil16Test | ☐ |
| 5.4 | Zwei Sprachen: Sprachwechsel mit dem Kürzel in der Leiste und langem Druck auf die Leertaste, Vorschläge folgen dem Satz | Deutsch/Englisch mischen | teil17Test | ☐ |
| 5.5 | Spracheingabe: nicht gebaut, dokumentiert (siehe Grenzen) | Es gibt keine Mikrofon-Taste | teil18Test | ☑ (bewusst nicht vorhanden) |
| 5.6 | Erscheinungsbild: Hell, Dunkel, Automatisch, Glas, Akzent, Tastenhöhe, Tastenrand, Einhandmodus, Vibration, Ton | Tastatur-Reiter → Erscheinungsbild und Sprachen und Layout | teil19Test | ☐ |
| 5.7 | Einstellungs-App: alle Seiten, Änderungen wirken sofort in der Tastatur | Wert ändern, Feld öffnen; am MatePad im geteilten Bildschirm auch bei offener Tastatur (etwa 1 s) | teil20Test | ☐ |
| 5.8 | Daten vollständig sichern und löschen | Datenschutz-Reiter: sichern, alles löschen, Feld öffnen (Wörter weg), einlesen (Wörter zurück) | teil20Test | ☐ |
| 5.9 | Keine Netzwerkberechtigung, kein Text im Protokoll | module.json5 enthält nur die Vibration; Protokoll beim Tippen ansehen | teil18Test, teil19Test, teil20Test | ☐ (Protokoll) |

---

## 2. Bekannte Grenzen

**Nicht vorhanden**
- **Spracheingabe:** keine Mikrofon-Taste. Das Core Speech Kit erkennt offline nach der Dokumentation, die ich einsehen konnte, nur Mandarin; Deutsch und Englisch gehen nur online. Das Mikrofon ist im Basismodus einer Tastatur nach Angaben aus der Entwickler-Community gesperrt. Beides zusammen: keine brauchbare Taste. Teil 18 erklärt das ausführlich.
- **Weitere Sprachen** außer Deutsch und Englisch, Hautton-Paare, Emoji ab Unicode 15.1.
- **Zwei-Spalten-Layout** der Einstellungs-App am Tablet: Der Inhalt ist einspaltig und auf 640 Breite begrenzt.
- **Sicherung mit Passwort:** Die Sicherungsdatei ist unverschlüsselt.

**Nur das Gerät klärt es** (bitte melden, wenn eines nicht stimmt)
- Ob der Einfügen-Knopf (`PasteButton`) in einem Tastaturfenster freigegeben wird. Ohne ihn funktioniert der Zwischenablage-Verlauf nicht; die Bearbeitungsfläche („Einfügen“) bleibt.
- Ob App und Tastatur im selben `filesDir` arbeiten. Davon hängen Wörterbuch-Seite, Tippgenauigkeit, Sicherung und die Sofort-Übernahme der Einstellungen ab.
- Die HDS-Bausteine der Einstellungs-App (`HdsNavigation`, `HdsNavDestination`, `HdsTabs`, Material) gegen dein installiertes SDK. Mit dem Schalter „Klassische Navigation“ (Mehr → Info und Lizenzen) gibt es einen Rückfall.
- Systemsymbole (`sys.symbol.*`), Systemfarben (`sys.color.*`), Lage und Größe des Tastaturpanels, ob der Weichzeichner und die Farbschichten im Panel so aussehen wie geplant, Theme-Wechsel im Panel.
- Tastenton (`SoundPool` mit selbst erzeugter WAV-Datei) und Vibration im Tastaturprozess.
- Aussehen nach iOS 26 (README.de.md, „zweite und dritte Runde“, auch Linienstärke der Symbole, Tastenvorschau-Blase und Kante zur Systemleiste): Farbe der Systemleiste im hellen Modus (geschätzt), abgerundete obere Ecken, Größe der Tastensymbole, Sitz der Leertaste nach dem Kaltstart, Verhalten des Pfeils „>“ und der Werkzeugleiste.
- Alle Zeiten (Tastenreaktion unter 16 ms, Vorschläge unter 30 ms, Wischen unter 50 ms): gemessen wird der Code, nicht das Zeichnen. Auf dem Telefon ist alles Mehrfache der Rechnerwerte möglich; erst dann zeigt sich, ob C++/NAPI nötig ist.

**Daten und Schätzwerte**
- Die mitgelieferten Wörterbücher sind seit Teil 27 echt (208 000 / 129 000 / 108 000 Einträge). Die Schwellen der Autokorrektur und des Wischens wurden an Rechnermessungen mit selbst erzeugten Tippfehlern geprüft, nicht mit echtem Tippen auf dem Gerät; sie müssen dort nachgestellt werden (siehe 3.3).
- Alle Parameter von Autokorrektur, Tippmodell, Wischen und Spracherkennung sind begründete Schätzwerte, am Rechner mit simulierten Fingern eingestellt. Echte Finger streuen anders.
- Zusammengesetzte Wörter lassen sich nur wischen, wenn sie im Wörterbuch stehen. Doppelte Buchstaben („Mann“/„Man“) und Umlaute („schon“/„schön“) kann der Pfad nicht unterscheiden; es entscheidet das Sprachmodell.
- Das persönliche Wörterbuch kennt keine Sprache; Gelerntes erscheint in beiden.

**Bedienung**
- Nicht fixierte Zwischenablage-Einträge sind nach dem Beenden des Tastaturprozesses weg (Absicht).
- Die Tastatur liest die Einstellungsdatei einmal pro Sekunde, solange ein Feld offen ist.
- „Alle Daten löschen“ setzt auch die Wahl der klassischen Navigation zurück.

---

## 3. Wartungshinweise

### 3.1 Wörterbuch aktualisieren

Die Wörterbücher liegen als `dict_de.tdb`, `dict_en.tdb` und `dict_ar.tdb` in `entry/src/main/resources/rawfile/` und sind fertig gebaut (Teil 27). Neu bauen musst du nur, wenn du die Daten ändern willst. Das Werkzeug `tools/paket/bauen.mjs` braucht Node.js ab Version 18 und die Quelldaten (öffentliche Git-Projekte: FrequencyWords, Common Voice, Universal Dependencies); Quellen, Lizenzen, Gewichte und der Aufruf aller drei Sprachen (`bash tools/paket/bauen_alle.sh <Datenordner>`) stehen in `tools/README.md` und im Kopf der Skripte.

1. Quelldaten klonen und nebeneinander legen (Namen siehe Kopf von `bauen_alle.sh`).
2. Bauen: `bash tools/paket/bauen_alle.sh <Datenordner>`. Deutsch dauert einige Minuten und braucht gut 3 GB freien Arbeitsspeicher.
3. Prüfen: `node tools/build_dict.mjs info <Datei>.tdb` und `lookup <Datei>.tdb Mor --prev guten`.
4. App neu bauen und installieren. Persönliche Daten bleiben erhalten.
5. Danach neu messen: Ladezeit und Speicher des Tastaturprozesses, Messwerte „Rechenzeit der Vorschläge“, „Vorschläge nach dem Tastendruck“ und „Wischen: Kandidatensuche“, die Simulation im Entwicklerpanel, und die Regressionsliste.
6. Die Quellenangabe im Info-Bereich muss zu den verwendeten Daten passen (Text `about_license_dict` in `string.json`).

Der ältere Weg über `tools\woerterbuch-bauen.cmd` (Leipzig-Korpora, ohne Dreiwort-Block und ohne die Filter) überschreibt die mitgelieferten Dateien mit schlechteren; nicht mehr ausführen.

Emoji-Datei: `tools/build_emoji.py` (Python 3 mit PyGObject, GTK-3-Ressourcen), Aufruf siehe `tools/README.md`. Die Tastatur lehnt Dateien mit falscher Kennung in der Kopfzeile ab. Fehlt auf deinem Gerät ein Emoji (Quadrat), die Zeile in `emoji_de.txt` löschen.

### 3.2 Persönliche Daten (privater Bereich der App)

| Datei | Inhalt | Geschrieben von |
|---|---|---|
| `personal.json` | gelernte Wörter, Wortpaare, ausgeblendete Wörter | Tastatur, Wörterbuch-Seite |
| `touch.json` | Tippgenauigkeit (Versätze je Taste und Profil) | Tastatur, Seite Tippgenauigkeit |
| `clips.json` | fixierte Zwischenablage-Einträge | Tastatur |
| `emoji.json` | zuletzt benutzte Emoji, Hautton | Tastatur |
| `settings.json` | alle Einstellungen der Tastatur | Einstellungs-App und Tastatur |
| `devstats.json` | Messwerte der Entwickleranzeige | Tastatur |
| `app.json` | Ansicht der App (klassische Navigation) | Einstellungs-App |
| `tasta_click.wav` | erzeugter Tastenton (liegt im Cache-Ordner der Tastatur, nicht im Datenordner; die Sicherung und „Alle Daten löschen“ betreffen ihn nicht) | Tastatur |

Formate: `personal.json` und `touch.json` tragen eine Kennung und Version; Dateien mit fremder Kennung werden nicht eingelesen. Die Sicherung („Alles sichern“) ist eine JSON-Datei mit Kennung `tasta-backup`, Version 1. Ändert sich ein Format, muss die Version erhöht und das Einlesen alter Dateien erhalten bleiben.

### 3.3 Modellparameter

Alle Werte stehen als Konstanten im Quelltext. Nach jeder Änderung: Rechnertests (falls du sie hast) oder Regressionsliste, und die Simulation im Entwicklerpanel (Phase 3) wiederholen.

| Parameter | Datei | Wert | Wirkung, wann ändern |
|---|---|---|---|
| Autokorrektur-Stufen (`lambda`, Schwelle, `maxCost`, Mindestlänge) | `keyboard/predict/Corrector.ets`, `Corrector.params` | mild 5,0 / −11 / 0,7 / 3; normal 4,0 / −13,5 / 1,4 / 2; stark 3,0 / −16 / 2,0 / 2 | Wie leicht ein Wort ersetzt wird. Korrigiert die Tastatur mit großem Wörterbuch zu viel, die Schwelle (negativer) senken oder `lambda` erhöhen. |
| Editierkosten | `keyboard/predict/EditCosts.ets` | Umlaut 0,3; Nachbartaste 0,6; sonst 1,0; Dreher 0,7; doppelt 0,6 | Gewichte der Fehlerarten |
| Gewicht der Folgewörter | `keyboard/predict/Scoring.ets`, `BIGRAM_WEIGHT` | 0,65 | Kontext gegen Häufigkeit des Wortes allein |
| Lernschwelle | `keyboard/predict/PersonalDictionary.ets`, `LEARN_THRESHOLD` | 3 | Wie oft ein Wort getippt sein muss, bis es „eigen“ ist |
| Streuung des Fingers | `keyboard/touch/TouchModel.ets`, `SIGMA_FACTOR`, `SIGMA_MIN`, `SIGMA_MAX` | 0,3; 5 vp; 13 vp | Startwert der Normalverteilung je Taste |
| Umrechnung der Berührung in Kosten | `keyboard/predict/TouchCosts.ets`, `TOUCH_COST_SCALE` | 10 | Wie stark eine Berührung nahe der Tastengrenze die Nachbartaste verbilligt |
| Dekodierung | `keyboard/predict/TouchDecoder.ets`, `TOUCH_WEIGHT`, `BEAM_WIDTH`, `MAX_HYPOTHESES` | 1,0; 8; 4 | Gewicht der Berührung gegen das Sprachmodell, Breite der Suche |
| Anpassung an die Finger | `keyboard/touch/TouchAdaptation.ets` | `KEY_PRIOR` 16, `GLOBAL_PRIOR` 40, `DECAY` 0,995, `MAX_SHIFT_VP` 12, `ACCEPT_FACTOR` 0,75, `CALIBRATION_WEIGHT` 3, `PASSIVE_WEIGHT` 0,5 | Wie schnell und wie weit sich die Versätze verschieben |
| Tippen oder Wischen | `keyboard/swipe/SwipeGate.ets` | `ARM_DISTANCE` 14 vp, `MIN_PATH` 36 vp, `MIN_KEYS` 3, `DECIDE_WINDOW_MS` 800, `MAX_SWIPE_MS` 6000 | Löst Wischen beim Tippen aus oder zu spät, hier drehen |
| Wisch-Bewertung | `keyboard/swipe/SwipeMatcher.ets`, `DEFAULT_WEIGHTS` | Form 80, Abdeckung 8, Enden 40, Sprachmodell 1 | Wie stark Pfadform, Tastenabdeckung, Anfang/Ende und Sprachmodell zählen |
| Wisch-Filter | `keyboard/swipe/SwipeQuery.ets` | `END_RADIUS` 1,4; `COVER_MAX` 1,5; `RATIO_MIN`/`RATIO_MAX` 0,55/1,9; `WARP_BAND` 6 | Welche Wörter überhaupt in Frage kommen |
| Sprache des Satzes | `keyboard/predict/LanguageDetector.ets`, `BilingualSuggester.ets` | Fenster 8 Wörter, Abklingen 0,75, `SWITCH_MARGIN` 1,2, `SECOND_WEIGHT` 0,5 | Wann die Vorschläge die Sprache wechseln, wie stark die zweite mitzählt |
| Langer Druck auf die Leertaste | `keyboard/TouchRouter.ets`, `SPACE_LONG_PRESS_MS` | 520 ms | Sprachwechsel |

---

## 4. Fehlersuche

**Protokoll lesen:** In DevEco Studio unten im Log-Fenster nach „HType“ filtern (Tag `HType`, Domäne 0x5A57), oder im Terminal `hdc shell hilog` und die Ausgabe nach „HType“ filtern. Das Protokoll enthält nie getippten Text, nur Orte (`Panel`, `Wörterbuch`, `Eingabe`, `Feld`, `Zwischenablage`, `Ton`, `Haptik`, `Einstellungen`, `Export`, `Import`, `Emoji`, `Datei`) und Fehlertexte.

| Beobachtung | Mögliche Ursache | Was ich prüfen würde |
|---|---|---|
| Tastatur fehlt in der Systemliste | nicht installiert oder nicht debug-signiert; Erweiterung nicht registriert | Start-Reiter: Status „aktiv/nicht aktiv“, Knopf „Aktualisieren“; Systemeinstellungen → Tastatur; App neu installieren |
| Tastatur erscheint, aber leer oder ohne Glas | Panelgröße oder Transparenz | Protokoll „Panel“; Glas in „Erscheinungsbild“ auf die niedrigste Stufe stellen; Berichte mit Gerät und Ausrichtung schicken |
| Keine Vorschläge | Feld ist Passwort/Zahl/E-Mail/Adresse; „Vorschläge“ aus; Wörterbuch nicht geladen | Textfeld im Testfeld; Schnelleinstellungen; Protokoll „Wörterbuch“; liegen `dict_de.tdb`, `dict_en.tdb` und `dict_ar.tdb` im Ordner `rawfile` (Größe 23, 19 und 5 MB)? |
| Vorschläge langsam oder verspätet | großes Wörterbuch, Ladevorgang läuft noch | Messwerte (Entwickleranzeige); direkt nach Feldwechsel wird erst geladen |
| Autokorrektur zu streng oder zu zahm | Stufe, Wörterbuch | Stufe in der Eingabe-Seite; Parameter in 3.3 |
| Randtreffer landen auf der falschen Taste | Einheit der Berührungskoordinaten (vp gegen px), Tippmodell | Overlay: liegen die Punkte auf den Tasten? Liegen sie versetzt oder skaliert, ist es ein Fehler der Einheit: bitte melden. Danach Tippgenauigkeit zurücksetzen. |
| Wischen löst beim Tippen aus oder gar nicht | Schwellen | Parameter `SwipeGate` (3.3); Messwerte „Wischen“ |
| „Einfügen nicht freigegeben“ in der Leiste | System gibt den `PasteButton` nicht frei | Protokoll „Zwischenablage“: Fehlercode 1 (intern) oder 2 (Darstellung). Ausweichen: Einfügen in der Bearbeitungsfläche |
| Quadrate statt Emoji | Gerät zeichnet das Emoji nicht | Zeile in `emoji_de.txt` löschen, neu bauen |
| Einstellung wirkt nicht in der Tastatur | App und Tastatur sehen verschiedene Ordner; Feld war nicht offen | Tippgenauigkeit/Wörterbuch-Seite: stimmen die Daten mit der Tastatur überein? Protokoll „Einstellungen“; Feld neu öffnen. Wenn nein: Annahme „gleicher `filesDir`“ ist falsch, bitte melden |
| Alles gelöscht, Tastatur kennt noch Wörter | Feld noch nicht neu geöffnet | Die Tastatur vergisst beim nächsten Eingabefeld |
| Kein Ton, keine Vibration | Ton schaltet sich nach einem Fehler still ab; Vibration ohne Berechtigung | Protokoll „Ton“ und „Haptik“; Stufe in Erscheinungsbild; Vibration braucht `ohos.permission.VIBRATE` (steht in `module.json5`) |
| Build bricht in `SettingsPage.ets`, `Chrome.ets` oder `Material.ets` ab | HDS-Schnittstelle weicht von deinem SDK ab | Die HDS-Namen stehen nur in diesen drei Dateien; Fehlermeldung schicken, ich passe genau diese an |
| ArkTSCheck meldet Verstoß in einer Oberflächendatei | Oberfläche nie kompiliert | Meldung mit Datei und Zeile schicken |
| Daten im Zweifel zurücksetzen | | Datenschutz-Reiter: erst sichern, dann „Alle Daten löschen“; oder App-Daten über die Systemeinstellungen löschen |

## Nachtrag: vierte Runde nach dem Gerätetest (Teil 22)

Am Gerät zu prüfen (☐ bis gesehen):

- ☐ Leertaste ca. 0,4 s halten: Haptik, Buchstaben bleiben, Finger nach links/rechts bewegt den Cursor, nach oben/unten die Zeile; Sprache bleibt Deutsch. In EasyAbroad-Apps: bewegt sich der Cursor? Wenn nicht, unterstützt das Feld `moveCursor` nicht; dann bitte die hilog-Zeilen mit Stichwort `Eingabe` schicken.
- ☐ Doppel-Leertaste („Wort“ + zwei Leerzeichen innerhalb von 0,65 s → „Wort. “) in EasyAbroad und in einer normalen App. Bleibt es bei zwei Leerzeichen, steht im Protokoll „Doppel-Leertaste nicht ausgeführt“ oder „Das Feld hat das Löschen … abgelehnt“.
- ☐ Zahlenebene: Ziffern tippen, Leertaste → Buchstaben.
- ☐ Schnell „hallo“, „se“, unten→Mitte tippen: kein Buchstabe geht mehr verloren (Vorschau-Blase blockierte die Taste darüber).
- ☐ Tasten ganz oben und am Rand: Tippen auf die obere Kante der obersten Reihe und auf den äußersten Rand löst die Taste aus.
- ☐ Huawei-Browser, blaue Taste „Suchen“: löst die Suche aus (Typ 3 als Funktionstaste, Rückfall 1). Löst sie nichts aus, hilog-Zeilen `Eingabetaste:` schicken.
- ☐ Wörterbuch: die drei `.tdb`-Dateien aus diesem ZIP wurden übernommen (Teil 27).

## Nachtrag: fünfte Runde nach dem Gerätetest (Teil 23)

Am Gerät zu prüfen (☐ bis gesehen):

- ☐ Dunkler Modus, Huawei-Browser (Suchfeld): Tastatur und Leiste unten sind eine durchgehende Fläche (#242424), eckig oben, keine Dreiecke in den oberen Ecken, keine helle Linie an der Oberkante.
- ☐ Tasten: Aufsetzen färbt die Taste sofort, Loslassen setzt sie sofort zurück; die Vorschau-Blase erscheint und verschwindet ohne Ein- oder Ausblenden.
- ☐ Leiste unten (Weltkugel, Einstellungen): Farbe jetzt? Sie wird vom System gezeichnet. Bitte einen Screenshot schicken, falls sie weiter abweicht.
- ☐ Einstellungen › Erscheinungsbild: Glas steht auf „Aus“, darunter der Schalter „Farbe der App übernehmen“ (aus). Einschalten und ein neues Feld öffnen: Die Tastatur wird durchsichtig wie vorher.
- ☐ Heller Modus: Fläche (#E2E3E8) und Tasten ohne Linie an der Oberkante; ein Screenshot hilft, die Farben mit iOS hell abzugleichen.

## Nachtrag: sechste Runde nach dem Gerätetest (Teil 24)

Am Gerät zu prüfen (☐ bis gesehen):

- ☐ EasyAbroad: Leertaste halten und waagerecht wischen. Der Cursor folgt dem Finger und steht kurz nach dem Loslassen still (kein Nachlaufen über Sekunden).
- ☐ EasyAbroad: Weit wischen (30 Zeichen und mehr). Im Protokoll (hilog, Stichwort `Cursor`) steht entweder „Die Stelle wird direkt gesetzt, Stelle a → b“ (das Feld versteht `selectByRange`), oder eine Zeile „… es bleibt bei einzelnen Schritten“ mit dem Grund. Bitte die Zeilen schicken, falls der Cursor weiter hängt.
- ☐ EasyAbroad: Nach dem Wischen sofort tippen. Der Buchstabe steht an der neuen Stelle.
- ☐ Normale App (Browser, Notizen): Wischen auf der Leertaste fühlt sich unverändert an (alle Schritte gehen auf einmal hinaus).
- ☐ Wischen nach rechts und sofort zurück: Der Cursor bleibt nahe der Ausgangsstelle (heben sich auf).

## Nachtrag: Tastenanimation zur Wahl (Teil 25)

Am Gerät zu prüfen (☐ bis gesehen):

- ☐ Einstellungen › Erscheinungsbild › Rückmeldung: „Tastenanimation“ mit iOS, Sanft, Gboard. Nach der Wahl ein Feld öffnen oder in der Tastatur die Schnelleinstellungen (Zahnrad) benutzen: Die Wahl gilt sofort.
- ☐ iOS: wie bisher (alles sofort).
- ☐ Sanft: Die Taste blendet beim Loslassen weich zurück, die Vorschau-Blase wächst kurz auf und blendet aus, ohne dass sie beim Wachsen zur Seite wandert.
- ☐ Gboard: Beim Tippen läuft eine Welle von der Berührungsstelle über die Taste (auch auf Umschalt, Löschen, Leertaste, Eingabetaste), die Blase schwebt über der Taste, ohne sie zu verdecken, und bleibt nach dem Loslassen einen Augenblick stehen. Schnelles Tippen: keine Buchstaben gehen verloren (die Blase darf keine Berührung abfangen).
- ☐ Gboard: Sieht die Welle an den Ecken der Tasten sauber aus (bleibt sie in der Rundung)? Bleibt eine Welle hängen, wenn der Finger auf die nächste Taste gleitet?


## Nachtrag: Arabisch, Umschrift, aktive Sprachen und QWERTZ erweitert (Teil 26)

Meine Lesart deiner Bitte (sag Bescheid, wenn etwas anders gemeint war): „Arabisch“ ist eine Sprache mit arabischer Belegung. „Arabisch transkribiert“ ist eine zweite Sprache mit den deutschen Tasten, die aber arabische Schrift schreibt. In den Einstellungen wählst du, welche der vier Sprachen aktiv sind; zwischen den aktiven schaltest du mit dem Sprachfeld rechts in der Leiste. Unter Deutsch wählst du „Wie bisher“ oder „QWERTZ erweitert“ (ü, ö, ä, ß als eigene Tasten). Die Umschrift (welcher Buchstabe welcher arabische wird) habe ich selbst festgelegt; sie steht im README, Abschnitt Teil 26.

Am Gerät zu prüfen (☐ bis gesehen):

- ☐ Einstellungen › Sprachen: vier Schalter, der letzte aktive ist ausgegraut. Nur Deutsch aktiv: die Tastatur sieht aus wie vorher, das Sprachfeld „DE“ steht seit Teil 28 aber immer in der Leiste (siehe Nachtrag Teil 28).
- ☐ Arabisch einschalten: Das Sprachfeld rechts in der Leiste zeigt das Kürzel, Tippen wechselt (DE → AR → DE). Die arabische Belegung hat drei Reihen und keine Umschalttaste; die Buchstaben sind lesbar und treffbar.
- ☐ Arabisch tippen: Die Buchstaben verbinden sich im Textfeld, die Schreibrichtung geht nach rechts. Falls der Cursor oder die Reihenfolge falsch wirkt, bitte ein Beispiel schicken (Text im Feld und was getippt wurde).
- ☐ Arabisch, langer Druck auf ا, و, ي, ه, ل: Popups mit Hamza-Formen, ؤ, ئ ى, ة, لا. Langer Druck auf ‚،‘: weitere Satzzeichen.
- ☐ Arabisch, Taste links unten (Harakat): zweite Symbolebene mit den Vokalzeichen. Ein Vokalzeichen setzt sich über den Buchstaben davor (kein eigener Platz, kein Leerraum davor).
- ☐ Arabisch transkribiert: „salam“ ergibt سالام, „sch“ ش, „th“ ث. Rückschritt direkt nach ث ergibt wieder ته, der nächste Rückschritt löscht. Umschalttaste + S ergibt ص.
- ☐ Arabisch transkribiert in EasyAbroad: Zusammenziehen (ch, sch, th) ersetzt den Buchstaben sauber, ohne Reste oder doppelte Zeichen. Wenn nicht: im hilog das Stichwort `Eingabe` und ein Beispiel.
- ☐ Deutsch › Tastenanordnung „QWERTZ erweitert“: Ü, Ö, Ä stehen am Reihenende, ß hinter dem M. Tasten sind schmaler: Trefferquote prüfen. Wechsel zurück auf „Wie bisher“ stellt die alte Anordnung her, auch im Tastaturfeld (Zahnrad).
- ☐ Alt-Einstellung: Wer vorher Englisch oder zweisprachige Vorschläge hatte, findet Deutsch und Englisch beide aktiv.
- ☐ Vorschläge, Korrektur und Wischen funktionieren in Deutsch und Englisch wie vorher; in beiden arabischen Sprachen bleibt die Leiste leer (kein Wörterbuch).

Offene Punkte: kein arabisches Wörterbuch (keine Vorschläge oder Korrektur), kein eigener System-Untermodus für Arabisch, die Übungsansicht in der App benutzt die bisherige Anordnung, die Zuordnung der Umschrift ist ungeprüft.


## Nachtrag: Wörterbuch-Paket für Deutsch, Englisch und Arabisch (Teil 27)

Meine Lesart deiner Bitte (sag Bescheid, wenn etwas anders gemeint war): „Wörterbuch-Paket für Deutsch, Englisch und Arabisch, Deutsch am wichtigsten, Autokorrektur, Buchstaben-/Wortvorhersage und Rechtschreibung auf Gboard-Niveau“. Umgesetzt: echte Wörterbücher (208 000 deutsche, 129 000 englische, 108 000 arabische Einträge) mit Wortpaaren und Dreiwort-Zusammenhängen, bereinigt um Rauschen und Tippfehler der Datenquellen, und eine Engine, die sie nutzt (Dreiwort-Gewichtung, arabische Korrektur einschließlich Umschrift). Gboard-Niveau im Sinn eines neuronalen Modells ist damit nicht erreicht; was ich messen konnte und was nicht, steht in README.de.md (Abschnitt Teil 27) und in `tools/README.md`.

**Wichtig beim Einspielen:** die drei `.tdb`-Dateien aus diesem ZIP übernehmen (sie ersetzen Platzhalter oder selbst gebaute Dateien). `tools\woerterbuch-bauen.cmd` fragt jetzt nach, bevor es etwas überschreibt.

**Messung am Rechner:** Deutsch 17,8 % Treffer unter den drei Wortvorschlägen, 51 % gesparte Buchstaben, 59 % der selbst erzeugten Tippfehler richtig korrigiert (7 % falsch); Englisch 25 % / 53 % / 61 % (7 %); Arabisch 26 % / 47 % / 53 % (9 %). Das sind Annäherungen mit erzeugten Tippfehlern, keine Gerätewerte.

**Neue Regressionspunkte** (Phase 5, Teil 27):
- ☐ Wörterbücher laden (Protokoll „Wörterbuch“ zeigt drei Dateien mit Einträgen), Tippen bleibt während des Ladens flüssig.
- ☐ Deutsch: Vorschläge und Korrektur wie in README.de.md (Teil 27) beschrieben; „Straße“ bleibt, „daß“ wird „dass“.
- ☐ Englisch und Arabisch (einschließlich Umschrift) wie in README.de.md.
- ☐ Zweisprachiger Modus: ein deutscher Tippfehler, der ein englisches Wort ergibt, wird bei „nur Deutsch“ korrigiert, bei „Deutsch und Englisch zusammen“ nicht.
- ☐ Tastaturprozess: Speicher nach dem Laden aller drei Sprachen, keine Abstürze.

**Bekannte Grenzen dieses Teils:** siehe README.de.md, „Grenzen, ehrlich“ (keine Satzbedeutung, Chatsprache dünn, Englisch ersetzt unbekannte richtige Wörter zu oft, Arabisch nur Hocharabisch, Lizenzen nur für privaten Gebrauch, Ladezeit und Speicher ungemessen).


## Nachtrag: Sprachfeld und Sprachauswahl (Teil 28)

Meine Lesart deiner Bitte (sag Bescheid, wenn etwas anders gemeint war): „Oben rechts, links neben dem Pfeil, soll man die Sprachen wechseln können.“ Das Sprachfeld stand dort schon, war aber nur bei mehr als einer aktiven Sprache sichtbar; mit der Voreinstellung „nur Deutsch“ sah die Leiste deshalb so aus, als gäbe es keinen Wechsel. Jetzt ist das Feld immer da, und es gibt eine Auswahl aller vier Sprachen.

**Neue Regressionspunkte** (Phase 5, Teil 28):
- ☐ Nur Deutsch aktiv: Rechts in der Leiste steht „DE“ links neben dem Pfeil nach unten. Tippen öffnet die Sprachauswahl mit DE, EN, AR, a→ع anstelle der Vorschläge.
- ☐ In der Auswahl auf „EN“ tippen: Die Tastatur wechselt zu Englisch, die Auswahl schließt, und Englisch ist danach aktiv (Einstellungen › Sprachen zeigt es eingeschaltet).
- ☐ Zwei Sprachen aktiv: Tippen auf das Sprachfeld wechselt direkt zur nächsten; langer Druck (rund eine halbe Sekunde, mit Impuls) öffnet die Auswahl.
- ☐ Auswahl offen: Taste tippen, Pfeil „>“, Bearbeiten, Zwischenablage, Emoji oder Schnelleinstellungen öffnen schließt sie wieder. Tippen auf das Sprachfeld schließt sie ohne Wechsel.
- ☐ Passen die vier Felder in die Leiste, auch bei schmalem Handy-Hochformat und mit großer Systemschrift? Sind „a→ع“ und „AR“ unterscheidbar genug?
- ☐ Die Auswahl über das Sprachfeld und die Leertaste beschriften beide dieselbe Sprache (Kürzel rechts unten auf der Leertaste).

## Nachtrag: Kopierter Text in der Leiste (Teil 29, Punkt 1)

Meine Lesart deiner Bitte: „Gboard-Verhalten: Nach dem Kopieren und Öffnen der Tastatur steht ‚Einfügen: [Text]‘ in der Vorschlagsleiste, ein Tippen fügt ein. Wird das vom System blockiert, soll der Text nur in den Puffer der Tastatur geladen werden und nichts abstürzen.“ Details stehen in README.de.md („Kopierter Text in der Vorschlagsleiste“).

**Neue Regressionspunkte** (Phase 5, Teil 29; Tests: `teil29Test`):
- ☐ Installation: DevEco › Signing Configs › „Automatically generate signature“ an. Schlägt die Installation mit Fehler 9568289 fehl: Block `ohos.permission.READ_PASTEBOARD` aus `module.json5` löschen (Rückfall über den Knopf des Systems).
- ☐ HType-App › Eingabe › „Zugriff auf die Zwischenablage erlauben“: Das System fragt; nach „Erlauben“ steht „Zugriff auf die Zwischenablage erlaubt“.
- ☐ Mit Zugriff: In einer anderen App Text kopieren, Textfeld mit HType öffnen: Die Leiste zeigt „Einfügen: …“; Tippen fügt ein; Angebot weg.
- ☐ Ohne Zugriff (Berechtigung zurückgenommen): Die Leiste zeigt den Einfügen-Knopf des Systems; Tippen fügt ein oder meldet „Einfügen nicht freigegeben“ (kein Absturz, keine Leerstelle).
- ☐ Passwortfeld: nie ein Angebot. Taste tippen: Angebot verschwindet. Nach fünf Minuten: weg.
- ☐ Tastaturprozess beendet (Tastatur wechseln und zurück), vorher in einer App kopiert: Im ersten Feld erscheint das Angebot.
- ☐ Zwischenablage-Menü › „Einfügen“: Text landet nur im Verlauf („Übernommen – Eintrag antippen zum Einfügen“), erst das Tippen auf den Eintrag fügt ihn ein.
- ☐ Schalter „Kopierten Text anbieten“ aus: kein Angebot, der Verlauf bleibt wie eingestellt.
- ☐ Beim Antippen von Tasten bei offenem Einfügen-Knopf: keine Verzögerung, die Vorschau der Taste erscheint (die Ebenen liegen sonst über dem Knopf).

**Grenzen:** `on('update')`, `getChangeCount` und `hasDataType` im Tastaturprozess sowie das Lesen nach dem Knopf aus dem Tastaturprozess sind am Gerät ungeprüft. Der Ordner enthält auch ungeprüfte Vorarbeiten für Punkt 5 der großen Anfrage (siehe README.de.md, Teil 29; Punkt 2 ist seit Teil 30, Punkt 3 seit Teil 31, Punkt 4 seit Teil 32 geprüft).

## Nachtrag: E-Mail-Gedächtnis und Domain-Vorschläge (Teil 30, Punkt 2)

Meine Lesart deiner Bitte: „Die Tastatur merkt sich eingegebene E-Mail-Adressen lokal und bietet sie in der Leiste an, sobald man eine Adresse beginnt. Nach einem ‚@‘ in einem E-Mail-Feld schlägt die Leiste sofort die gängigen Domains vor.“ Das Gedächtnis liegt nicht nur im Arbeitsspeicher, sondern auch als kleine Datei im App-Speicher (sonst wäre es nach jedem Beenden des Tastaturprozesses leer); es lässt sich ausschalten und löschen. Details: README.de.md, „E-Mail-Gedächtnis und Domain-Vorschläge“.

**Neue Regressionspunkte** (Phase 5, Teil 30; Tests: `teil30Test`):
- ☐ E-Mail-Feld, „max@“ tippen: Leiste zeigt sofort drei Domains (Mitte gmail.com). Mit „g“ wird gefiltert. Tippen auf die Mitte setzt „max@gmail.com“ ohne Leerzeichen danach.
- ☐ Neues E-Mail-Feld (auch nach Neustart der Tastatur): Die zuletzt benutzte Adresse steht in der Mitte; Anfangsbuchstaben tippen, Tippen auf die Adresse setzt sie ganz ein.
- ☐ Lang auf eine Adresse in der Leiste drücken: Sie ist vergessen. Lang auf eine Domain: nichts passiert.
- ☐ Normales Textfeld: „Schreib an max@“ zeigt Domains, Tippen setzt sie samt Leerzeichen ein. „Hallo @“ zeigt keine Domains. Vor dem „@“ keine Adressen in der Leiste.
- ☐ Passwortfeld: nach „a@“ bleibt die Leiste leer, nichts wird gemerkt (auch nicht nach Verlassen des Feldes).
- ☐ Schnelleinstellungen › „E-Mail-Adressen merken“ aus: keine gemerkten Adressen in der Leiste, Domains nach „@“ weiter da. Wieder an: die Liste ist noch da.
- ☐ Einstellungen › Datenschutz › „Gemerkte E-Mail-Adressen löschen“: danach keine Adressen mehr; „Alle Daten löschen“ ebenso.
- ☐ Schnelles Tippen: Bei „@“ gleich weitertippen und die Leiste antippen, bevor sie nachgekommen ist: Es wird nichts Falsches eingesetzt.
- ☐ Meldet das Feld einer deiner Apps keinen E-Mail-Typ (Browser, Apps mit eigenem Eingabefeld), erscheinen dort keine Adressen vor dem „@“; Domains nach „@“ schon.

**Grenzen:** Am Gerät ungeprüft. Es erscheinen nur drei Domains gleichzeitig (Rest über Buchstabenfilter). Adressen mit Umlauten werden nicht erkannt (die Erkennung kennt nur ASCII); die Adresse bis 80 Zeichen, der Teil vor dem „@“ bis 64.

## Nachtrag: Tastenanimationen (Teil 31, Punkt 3)

Meine Lesart deiner Bitte: „Die Animationen beim Tippen auf die Tasten verbessern, vor allem die von iOS und Gboard.“ Ich habe keine konkrete Beschwerde gekannt; daher habe ich die zwei sichtbaren Schwächen angegangen (kurzes Tippen war kaum zu sehen; die Blase des zweiten Daumens verschwand mit dem ersten) und die Zeiten feiner gemacht. Sag mir am Gerät, was dir noch nicht passt, dann stelle ich es gezielt nach. Details und Tabelle: README.de.md, „Tastenanimationen überarbeitet“.

**Neue Regressionspunkte** (Phase 5, Teil 31; Tests: `teil31Test`):
- ☐ iOS: sehr schnell tippen („hallo welt“): Jede Taste und jede Blase ist kurz zu sehen, nichts flackert; die Buchstaben kommen ohne Verzögerung.
- ☐ iOS: langsam tippen: Beim Loslassen verschwinden Taste und Blase ohne Nachlauf und ohne Ruck.
- ☐ Gboard: Beim Aufsetzen läuft eine Welle von der Berührungsstelle über die Taste, die Blase schwebt über der Taste; beim Loslassen blasen beide kurz aus. Bei Tasten am Rand bleibt die Welle in der Rundung der Taste.
- ☐ Sanft: wie bisher, aber auch ein sehr kurzes Tippen ist zu sehen.
- ☐ Tippen mit zwei Daumen (zum Beispiel „al“ ganz schnell): Beim Loslassen des ersten Fingers bleibt die Blase des zweiten stehen.
- ☐ Doppelte Buchstaben („ll“, „ee“): Die Taste bleibt gedrückt, ohne zu flackern, beide Zeichen kommen.
- ☐ Auf eine Taste gleiten, lang drücken (Alternativen) oder über die Leertaste wischen: Taste und Blase verschwinden sofort.
- ☐ Layoutwechsel (Zahlen, Emoji, Sprache) während eines Tippens: Keine Taste bleibt gedrückt gezeichnet.
- ☐ Tippt es sich flüssig, auch bei dauerhaft schnellem Tippen (keine Ruckler, Bildrate hält)?
- ☐ Alle drei Animationen auf dem Handy (60 oder 120 Hz) und auf dem MatePad: Gefällt dir das Tempo? Welche Zeit soll kürzer oder länger sein?

**Grenzen:** Die Zeiten sind meine Wahl, nicht gemessen und nicht am Gerät gesehen. Die Gboard-Zeiten weichen bewusst von den Werten der Android-Tastatur ab (50/60 statt 35/40 ms, 80 statt 70 %). Beim schnellen Tippen derselben Taste („ee“) bleibt die Blase stehen, statt neu aufzugehen.

## Nachtrag: Tastatur schließt und öffnet sich von selbst (Teil 32, Punkt 4)

Meine Lesart deines Hinweises („manchmal, aber selten“): Die Tastatur verschwindet und erscheint wieder, ohne dass du etwas tust. Ich kenne weder die App noch den Zeitpunkt und konnte es nicht nachstellen; darum habe ich alle Stellen behoben, an denen HType so etwas auslösen kann, und die Entwickler-Seite um eine Anzeige ergänzt, die beim nächsten Mal zeigt, ob der Prozess neu gestartet wurde. Gründe, Wirkung und Grenzen: README.de.md, „Die Tastatur schließt und öffnet sich von selbst“.

**Neue Regressionspunkte** (Phase 5, Teil 32; Tests: `teil32Test`):
- ☐ App HType › Mehr › Entwickler: Die Gruppe „Fehler und Neustarts“ zeigt Starts, „ohne sauberes Ende“ und den letzten Start; „Vermerke löschen“ setzt alles auf null.
- ☐ Tastatur normal benutzen, App wechseln, Feld wechseln, Gerät drehen, Sprache wechseln: Es wird nichts ohne dein Zutun neu aufgebaut (die Tasten bleiben stehen, wenn das nächste Feld dieselben braucht).
- ☐ Sprache über die Tastatur wechseln (Deutsch, Englisch) und über die Sprachwahl des Systems wechseln: Die Tastatur folgt, die Auswahl springt nicht zurück.
- ☐ Sehr schnell tippen, mit zwei Daumen tippen, lange drücken, wischen: Nichts hängt, nichts schließt sich.
- ☐ Nach dem Tippen eines Tages: die Seite Mehr › Entwickler lesen. Steigt „Starts“ ohne dein Zutun, steht dort der Fehlertext oder eine Blockade? Beides mir melden.
- ☐ Beim Wechsel zwischen Apps und nach dem Sperren des Bildschirms: Das Feld funktioniert danach wieder (Tippen, Vorschläge, Leiste).

**Grenzen:** Ob das System die Tastatur aus anderen Gründen neu startet oder die App den Fokus neu setzt, kann HType nicht beeinflussen. Fehler in Rückrufen der Oberfläche laufen nicht über `Safe`. Offen: kurzer Sprung der Panelhöhe beim Start nach einem Neustart des Prozesses.

## Nachtrag: Cursor in EasyAbroad und Droitong (Teil 33)

Dein Hinweis: In EasyAbroad und Droitong folgt der Cursor nach dem Halten der Leertaste mit riesiger Verzögerung. Der Pilot aus Teil 24 hielt diese Apps für schnell, weil sie die Aufrufe sofort quittieren; angewandt werden sie vermutlich erst später. Der Pilot wurde neu gebaut: Er misst an den Meldungen des Feldes über die Cursorstelle, hält den Rückstand unter etwa 0,3 s, und die Strecke je Zeichen wächst in langsamen Feldern (Zahnrad). Gründe, Wirkung und Grenzen: README.de.md, „Cursor in EasyAbroad und Droitong (Teil 33)“.

**Neue Regressionspunkte** (Phase 5, Teil 33; Tests: `teil33Test`, `teil24Test`):
- ☐ EasyAbroad und Droitong: Leertaste halten, waagerecht wischen. Der Cursor folgt dem Finger ohne spürbare Verzögerung und steht kurz nach dem Loslassen still (höchstens etwa eine halbe Sekunde).
- ☐ Dort: Der Finger muss weiter wandern als in anderen Apps, bis der Cursor um ein Zeichen springt. Ist das zu viel (oder zu wenig), sag mir, wie viele Zeichen du auf einem Wisch über die ganze Breite erreichst.
- ☐ Dort nach dem Wischen sofort tippen: Der Buchstabe steht an der neuen Stelle.
- ☐ Dort senkrecht wandern (mehrzeiliges Feld): Der Cursor wechselt die Zeile, läuft nicht nach.
- ☐ App HType › Mehr › Entwickler: Nach dem Wischen und dem Verlassen des Feldes steht in „Fehler und Neustarts“ die Zeile „Cursor im zuletzt bewegten Feld“. Bitte die Zeile für EasyAbroad und für Droitong schicken (Zeit je Schritt, „meldet die Cursorstelle“ oder „nicht“, „direktes Setzen“).
- ☐ Normale Apps (Browser, Notizen): Wischen auf der Leertaste fühlt sich unverändert an; die Strecke je Zeichen ist dieselbe wie zuvor.
- ☐ Wischen nach rechts und sofort zurück: Der Cursor bleibt nahe der Ausgangsstelle (heben sich auf).
- ☐ Bearbeitungsfläche (Pfeiltasten) in einem langsamen Feld: Einzelne Pfeiltasten wirken, schnelles Hämmern läuft nicht lange nach.

**Grenzen:** Alles ist an Nachbauten geprüft. Meldet ein Feld seine Cursorstelle nicht, sieht der Pilot dessen Verzögerung nicht (dann wie vor Teil 33). Die Zeiten (0,3 s, 0,3 s, Zahnrad ab 40 ms bis Faktor 4) sind meine Wahl. Die Zeile auf der Entwickler-Seite zeigt, was der Pilot am Gerät erfuhr.


## Nachtrag: SMS-Bestätigungscodes in der Leiste (Teil 34)

Dein Wunsch: Der Code einer Bestätigungs-SMS soll automatisch in der Leiste stehen. SMS lesen darf die Tastatur nicht von sich aus (Systemberechtigung der Stufe `system_basic`; ob dein Debug-Zertifikat sie trägt, wie bei der Zwischenablage, ist offen und nur am Gerät zu klären). Stattdessen erkennt die Leiste einen Code in der Zwischenablage: Du kopierst den Code oder die SMS, die Leiste zeigt nur den Code, ein Tippen fügt ihn ein. Der Code kommt nicht in den Verlauf. Gründe, Regeln der Erkennung und Grenzen: README.de.md, „SMS-Bestätigungscodes in der Leiste (Teil 34)“.

**Neue Regressionspunkte** (Phase 5, Teil 34; Test: `teil34Test`):
- ☐ Eine Bestätigungs-SMS kommt an; kopiere den Code (Knopf in der Benachrichtigung oder SMS lang drücken). In einem offenen Feld steht in der Leiste „Code 123456“; Tippen fügt nur die Ziffern ein.
- ☐ Dasselbe mit der ganzen SMS kopiert (nicht nur dem Code): Die Leiste zeigt trotzdem nur den Code, eingefügt werden nur die Ziffern.
- ☐ Der Code steht danach nicht im Verlauf der Zwischenablage (Klemmbrett-Symbol in der Leiste).
- ☐ Nach etwa fünf Minuten, nach dem Tippen einer Taste oder dem Wegwischen ist das Feld weg; im Passwortfeld erscheint nie ein Code.
- ☐ Gewöhnlich kopierter Text (ohne Code) erscheint wie vorher als Kurzfassung; Tippen fügt den ganzen Text ein.
- ☐ Ohne Zugriff auf die Zwischenablage (Einstellungen › Eingabe) zeigt die Leiste weiter den Einfügen-Knopf des Systems, kein Code.
- ☐ Eine SMS von Bank, Paket-Dienst und Anmeldung bei einem Konto: Wird die richtige Ziffernfolge erkannt? Falsche Treffer (Rechnungsnummer, Datum) bitte mit der SMS-Form melden (ohne den echten Code).
- ☐ Feld für Bestätigungscodes einer App (Feldtyp „Einmalcode“): Es erscheint der Zahlenblock. Zeigt eine App dort weiter die Buchstaben, meldet sie den Feldtyp anders.

**Grenzen:** Ohne das Kopieren kennt die Tastatur den Code nicht; automatisch aus der SMS ist erst mit dem Versuch aus Teil 35 eingebaut (siehe dort); ob es per ACL-Berechtigung geht, ist offen. Die Erkennung ist eine Schätzung an Stichwörtern und Zahlenform und kann daneben liegen (Rechnungsnummer neben „bestätigen“); Buchstaben-Zahlen-Codes werden nicht erkannt. Alles ist an Nachbauten geprüft; am Gerät sind der Feldtyp 13 und der Weg über die Zwischenablage ungesehen.


## Nachtrag: SMS-Code direkt aus dem Systemereignis, ein Versuch (Teil 35)

Dein Hinweis: Die Zwischenablage läuft bei dir ohne Antrag, also vielleicht auch die SMS-Berechtigung. Teil 35 probiert es: Die Tastatur hört mit `ohos.permission.RECEIVE_SMS` auf das Systemereignis „SMS empfangen“, holt den Code und zeigt ihn in der Leiste wie den kopierten Code (Teil 34). Der Weg über die Zwischenablage bleibt als Rückfall. Gründe, Ablauf und alle Unbekannten: README.de.md, „SMS-Code direkt aus dem Systemereignis (Teil 35, Versuch)“.

**Neue Regressionspunkte** (Phase 5, Teil 35; Test: `teil35Test`):
- ☐ **Installation.** Die App lässt sich mit dem neuen Block `RECEIVE_SMS` installieren. Wenn nicht („Berechtigung nicht signiert“ o. ä.): den ganzen Block `ohos.permission.RECEIVE_SMS` in `entry/src/main/module.json5` löschen und neu installieren; alles andere läuft wie in Teil 34. Bitte den genauen Fehlertext melden.
- ☐ Einstellungen › Eingabe zeigt die Gruppe „Bestätigungscodes aus SMS (Versuch)“. Antippen von „SMS-Codes automatisch zeigen“ öffnet den Systemdialog oder, nach früherer Ablehnung, den Schalter in den Systemeinstellungen. Danach steht dort „SMS-Codes werden gezeigt“.
- ☐ Nach der Freigabe: Tastatur in einem Feld öffnen, dann eine echte Bestätigungs-SMS an das Handy schicken lassen (zum Beispiel eine Anmeldung irgendwo auslösen). Erscheint „Code 123456“ in der Leiste, ohne dass du kopierst?
- ☐ **Wichtig, auch wenn kein Code erscheint:** HType › Mehr › Entwickler öffnen und die Zeile **„SMS-Ereignis (Zeit): …“** wortgetreu an mich schicken (sie enthält nie den Code oder SMS-Text). Sie sagt, ob abonniert wurde, ob überhaupt ein Ereignis ankam, wie es aufgebaut war und ob ein Code erkannt wurde. Daran sehe ich, ob nur der Name, das Format oder das System selbst fehlt.
- ☐ Die SMS kommt an, während die Tastatur in einem anderen Feld offen war oder lange nicht benutzt wurde: Erscheint der Code trotzdem im nächsten Feld (innerhalb von fünf Minuten)? Wenn nicht, hört die Tastatur im Hintergrund nicht zu (bekannte Grenze).
- ☐ Der Code steht nicht im Verlauf der Zwischenablage, verschwindet nach fünf Minuten oder beim Tippen, und im Passwortfeld erscheint nie einer.
- ☐ Berechtigung in den Systemeinstellungen zurücknehmen: Die Entwickler-Zeile meldet beim nächsten Feld „Berechtigung SMS empfangen fehlt“; die Tastatur arbeitet normal weiter.

**Grenzen:** Auf dem Gerät ist nichts davon gelaufen. Offen sind: ob dein Zertifikat die Berechtigung trägt, ob Ereignisname und -parameter stimmen, ob das System das Ereignis an die Tastatur liefert und ob die Tastatur im Hintergrund zuhört. Das Abonnement lebt nur, solange der Tastaturprozess lebt; einen Hintergrunddienst gibt es nicht. Die Typen von `commonEventManager` und `sms` sind aus der Dokumentation, nicht gegen dein SDK geprüft.


## Nachtrag: „. “ nach zwei Leerzeichen in trägen Feldern (Teil 36)

Dein Hinweis: In EasyAbroad und Droitong springt der Text und der Cursor ruckelt nach zwei Leerzeichen (Punkt) und bei automatischer Korrektur. Ursache: Löschen und Einfügen sind zwei Aufrufe, die diese Apps einzeln anzeigen. Teil 36 schickt „. “ in trägen Feldern als einen Aufruf: Das erste Leerzeichen wird bis zu 240 ms zurückgehalten, ein zweites macht daraus direkt „. “. Die Autokorrektur ist unverändert (zwei Aufrufe sind dort nötig). Gründe und Grenzen: README.de.md, „‚. ‘ nach zwei Leerzeichen in trägen Feldern (Teil 36)“.

**Neue Regressionspunkte** (Phase 5, Teil 36; Test: `teil36Test`):
- ☐ EasyAbroad oder Droitong: ein paar Wörter tippen, dann hinter einem Wort zwei Leerzeichen schnell nacheinander. Das Leerzeichen verschwindet nicht mehr kurz, der Punkt erscheint ohne Springen, der Cursor geht nur nach vorn. (Die ersten Wörter im Feld brauchen die Tastatur zum Messen; ab dem zweiten Wort gilt es.)
- ☐ Ein Leerzeichen, dann sofort weiterschreiben: nichts geht verloren, die Wörter stehen richtig.
- ☐ Ein Leerzeichen, dann sofort Rückschritt oder Eingabetaste: Reihenfolge stimmt, kein Leerzeichen fehlt oder steht doppelt.
- ☐ Normale Apps (Notizen, Nachrichten): Die Doppel-Leertaste verhält sich wie bisher.
- ☐ **Wichtig:** HType › Mehr › Entwickler öffnen und die Zeile **„Eingaben im zuletzt benutzten Feld (Zeit): …“** wortgetreu an mich schicken, nachdem du in EasyAbroad oder Droitong getippt hast (sie enthält nie Text). Sie zeigt, wie träge das Feld ist und ob „. “ als ein Schritt ging. Fehlt die Zeile oder steht „Feld meldet seine Eingaben nicht“, meldet das Feld seine Cursorstelle nicht, und es bleibt beim alten Weg.
- ☐ Autokorrektur in EasyAbroad oder Droitong: Das Wort schrumpft weiterhin kurz und wächst wieder (bekannte Grenze). Sag mir, wie sehr es stört; dann überlege ich, was sich dort noch machen lässt.

**Grenzen:** Alles ist an einem nachgebauten Feld geprüft; wie sich die beiden Apps wirklich verhalten, zeigt nur das Gerät. Zwei Leerzeichen im Abstand über 240 ms gehen weiter in zwei Schritten. Die Schwelle (45 ms) und die Haltezeit (240 ms) sind meine Wahl. Die Autokorrektur zeigt in trägen Feldern weiterhin den Zwischenstand.


## Nachtrag: Installationsfehler 9568289, SMS-Versuch abgeschaltet (Teil 37)

Nach Teil 35 scheiterte die Installation mit „install failed due to grant request permissions failed“ (9568289). Ursache: `ohos.permission.RECEIVE_SMS` ist ein ACL-Recht, das das automatisch erzeugte Debug-Zertifikat nicht trägt (`READ_PASTEBOARD` trägt es). Teil 37 nimmt das Recht aus `module.json5` und schaltet den SMS-Versuch mit `SMS_TRIAL = false` ab; der Weg über die Zwischenablage (Teil 34) bleibt.

**Neue Regressionspunkte** (Phase 5, Teil 37; Test: `teil37Test`):
- ☐ **Installation.** Die App lässt sich wieder mit „Run“ auf dem Handy installieren. Der Fehler 9568289 erscheint nicht mehr. Falls doch: den vollständigen Fehlertext schicken, ab API 18 steht der Name der Berechtigung dahinter.
- ☐ Einstellungen › Eingabe zeigt keine Gruppe „Bestätigungscodes aus SMS (Versuch)“ mehr.
- ☐ HType › Mehr › Entwickler zeigt keine Zeile „SMS-Ereignis“ mehr mit Inhalt (ohne Abonnement gibt es keinen Bericht).
- ☐ Zwischenablage-Angebot (Teil 34): Code aus einer SMS kopieren, dann ein Feld öffnen: „Code 123456“ erscheint weiter in der Leiste.
- ☐ Alles andere (Tippen, Korrektur, Wischen, Emoji, Teil 36) verhält sich wie vor Teil 35.

**Grenzen:** Automatisches Übernehmen des Codes ohne Kopieren geht mit einem rein privaten Debug-Zertifikat nicht. Der Code bleibt im Projekt, und `SMS_TRIAL` lässt sich wieder einschalten, falls du später ein Zertifikat mit dem Recht hast (siehe README.de.md, Teil 37). Auch diese Änderung ist nur am Rechner getestet.


## Nachtrag: fester Schalter, Versionsnummer und Bericht (Teil 38)

Dein Hinweis: In EasyAbroad sind Cursor, Autokorrektur und „. “ weiter unsauber. Teil 36 war vermutlich nie installiert (Installationsfehler seit Teil 35), und es greift nur in Feldern, die ihre Cursorstelle melden. Teil 38 macht den Stand sichtbar (Version 1.0.38), bringt einen festen Schalter und einen Knopf, der einen Bericht kopiert.

**Neue Regressionspunkte** (Phase 5, Teil 38; Test: `teil38Test`):
- ☐ **Version.** HType › Mehr › Info zeigt bei „Version“ **1.0.38**. Sonst läuft ein alter Stand: Projekt bereinigen (Clean Project) und neu installieren.
- ☐ Einstellungen › Eingabe zeigt „Leerzeichen in trägen Apps zurückhalten“, ab Werk aus.
- ☐ **Schalter an.** EasyAbroad oder Droitong: Wort tippen, zwei Leerzeichen schnell nacheinander. Der Punkt erscheint ohne dass das Leerzeichen kurz verschwindet und der Cursor zurückspringt. Wenn doch: Bericht kopieren (siehe unten) und schicken.
- ☐ Schalter an, ein Leerzeichen, dann sofort weiterschreiben, Rückschritt oder Eingabetaste: nichts geht verloren, Reihenfolge stimmt.
- ☐ Schalter an in einer normalen App (Notizen, Nachrichten): Tippen fühlt sich unverändert an; die Doppel-Leertaste verhält sich wie vorher.
- ☐ **Bericht.** In EasyAbroad tippen und den Cursor über die Leertaste bewegen, dann HType › Mehr › Entwickler › „Bericht kopieren“. Die Meldung „Bericht kopiert“ erscheint; der Text lässt sich einfügen und enthält Version 1.0.38, Gerät, Cursor- und Eingabe-Zeile (kein Feldtext).
- ☐ Autokorrektur in EasyAbroad: unverändert (kurzes Schrumpfen); der Bericht zeigt, wie das Feld Eingaben anwendet.

**Grenzen:** Alles am Rechner mit nachgebauten Feldern geprüft. Der Cursor und die Autokorrektur sind in Teil 38 nicht angefasst; dafür fehlen noch Zahlen vom Gerät. Der Schalter gilt für alle Apps, nicht nur für EasyAbroad und Droitong, weil die Tastatur die Apps nicht beim Namen erkennt. Die Haltezeit von 240 ms ist meine Wahl.


## Nachtrag: Leertaste ohne Verzögerung, Cursor mit Annahme (Teil 39)

Dein Hinweis: Nach Teil 38 ist die Animation bei Komma und Autokorrektur besser, die Leertaste hat aber immer eine Verzögerung, und der Cursor in EasyAbroad macht dasselbe wie vorher. Teil 39 hält das Leerzeichen nur noch in Feldern zurück, die nicht als schnell erwiesen sind, und kürzt die Haltezeit auf 180 ms. Der Schalter „Für träge Apps anpassen“ wirkt zusätzlich auf den Cursor.

**Neue Regressionspunkte** (Phase 5, Teil 39; Test: `teil39Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.39**.
- ☐ **Normale App** (Notizen, Nachrichten) mit eingeschaltetem Schalter: Die Leertaste reagiert ohne spürbare Verzögerung (der Cursor rückt sofort vor); die Doppel-Leertaste ergibt wie früher „. “.
- ☐ **EasyAbroad oder Droitong**, Schalter an: Leertaste einmal drücken. Wie lang ist die Verzögerung jetzt? Zwei Leerzeichen schnell nacheinander (unter 0,18 s): „. “ ohne Springen. Etwas langsamer (0,2 bis 0,6 s): geht wie früher in mehreren Schritten, muss aber richtig enden („Wort. “).
- ☐ Leerzeichen, dann sofort Buchstabe, Rückschritt oder Eingabetaste: nichts geht verloren, Reihenfolge stimmt.
- ☐ **Cursor in EasyAbroad oder Droitong**, Schalter an: Leertaste halten und wischen. Das erste Wischen im Feld ist noch das alte (die Messung); ab dem zweiten Wischen im selben Feld läuft der Cursor nach dem Loslassen nicht mehr lange nach und bleibt dem Finger nahe. Der Finger muss dafür etwas weiter wandern.
- ☐ Cursor in einer normalen App mit Schalter an: unverändert (kein längerer Weg des Fingers).
- ☐ **Bericht.** Nach dem Wischen und einem Leerzeichen in EasyAbroad: Entwickler › „Bericht kopieren“. Die Cursor-Zeile sagt, ob das Feld die Cursorstelle meldet und ob „angenommen“ dasteht; die Eingaben-Zeile sagt, ob Leerzeichen zurückgehalten werden.

**Grenzen:** Alles an nachgebauten Feldern geprüft. Ob EasyAbroad und Droitong ihre Cursorstelle melden, ist offen; die 100 ms je Schritt sind geraten. Zweites Leerzeichen später als 180 ms: weiter in mehreren Schritten. Autokorrektur: unverändert, zwei Aufrufe. Der Schalter gilt in allen Apps, wirkt aber nur in Feldern, die nicht als schnell erwiesen sind.

## Nachtrag: Verbindung zwischen App und Tastatur, Titelleiste (Teil 40)

Dein Hinweis: Einstellungen der App wirken nicht auf die Tastatur, die Uhr der Statusleiste liegt über Titel und Zurück-Pfeil, und Entwickler › Bericht ist immer leer. Die Tastatur läuft in einer eigenen Sandbox; geteilte Dateien gab es nie. Teil 40 überträgt Einstellungen, Löschvermerk und Bericht als Nachrichten über ein System-Ereignis und rückt die Titelleisten unter die Statusleiste.

**Neue Regressionspunkte** (Phase 5, Teil 40; Test: `teil40Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.40**.
- ☐ **Statuszeile.** HType › Start › Testfeld antippen (HType ist die aktive Tastatur), dann HType › Tastatur: oben steht „Mit der Tastatur verbunden, zuletzt gemeldet um …“. Steht dort „noch nicht gemeldet“ (und evtl. ein Fehlercode), funktioniert die Verbindung auf diesem Gerät nicht; bitte den Text der Zeile melden.
- ☐ **Einstellung wirkt.** Tastatur › Erscheinungsbild: Tastenanimation von „iOS“ auf „Sanft“ oder „Gboard“ stellen, im Testfeld tippen: die Animation ist sofort die neue, ohne die Tastatur neu zu öffnen. Ebenso: Zahlenreihe an/aus, Tastenhöhe, Sprache, Haptik.
- ☐ **Tastatur ändert, App folgt.** In den Schnelleinstellungen der Tastatur einen Schalter umlegen; in der App (Seite neu öffnen oder zurückwechseln) steht derselbe Wert.
- ☐ **Tastatur nicht aktiv.** Eine Einstellung ändern, bevor du ein Eingabefeld geöffnet hast: Die Statuszeile zeigt „Änderungen warten auf die Tastatur (1)“. Danach in ein Eingabefeld tippen: Die Änderung gilt, die Zeile zeigt „verbunden“.
- ☐ **Zurücksetzen** (Datenschutz › Einstellungen zurücksetzen): Die Tastatur hat danach die Standardwerte (Animation iOS, keine Zahlenreihe, Höhe 100).
- ☐ **Alle Daten löschen**: Die Tastatur vergisst ebenfalls; ihre Einstellungen sind die Standardwerte.
- ☐ **Bericht.** Im Testfeld ein paar Wörter tippen, dann Mehr › Entwickler: „Starts“ und „Neustarts“ stehen da (nicht mehr „Noch kein Start vermerkt“), nach einem Wisch mit der Leertaste auch die Cursor-Zeile. „Bericht kopieren“ liefert Zahlen.
- ☐ **Löschen im Bericht.** „Fehlervermerk löschen“ und „Messwerte löschen“ leeren die Zeilen, und sie kommen beim nächsten Öffnen nicht wieder.
- ☐ **Titelleiste.** Auf jeder Seite der App (Start, Tastatur, Datenschutz, Mehr und alle Unterseiten) liegen Titel und Zurück-Pfeil unterhalb der Uhr, im Hoch- und Querformat und auf dem MatePad. Falls nicht: „Klassische Navigation“ einschalten und melden.

**Grenzen:** Alles am Rechner mit einer Attrappe des System-Ereignisses geprüft; ob das echte Ereignis zwischen App und Tastatur zugestellt wird, ist offen. Nachrichten erreichen nur laufende Prozesse; eine nicht bestätigte Änderung geht beim nächsten Eingabefeld hinaus, aber nur, solange die App nicht beendet ist (und höchstens 10 Minuten). **Nicht verbunden:** persönliches Wörterbuch, Tippgenauigkeit, E-Mail-Adressen, fixierte Zwischenablage, Emoji, Sicherung und Wiederherstellung (die Seiten der App sehen die Dateien der Tastatur nicht). Das Cursorproblem in EasyAbroad und Droitong: siehe Teil 41.

## Nachtrag: Cursor in EasyAbroad und Droitong (Teil 41)

Dein Bericht aus EasyAbroad zeigte: Auf einen Cursorschritt kommt dort 2,5 s lang keine Antwort, das Feld meldet keine Stelle, und `getTextIndexAtCursor` liefert nichts. Der Pilot hielt die Wartezeit für die Zeit je Schritt und verwarf fast alle Schritte. Teil 41: erste Messung nur 1 s, Stelle über die Länge des Textes vor dem Cursor lesen, direktes Setzen schon für einen Schritt ab 400 ms je Schritt, gelesene Stelle nach verspäteten Antworten neu lesen, neue Cursor-Zeile im Bericht.

**Neue Regressionspunkte** (Phase 5, Teil 41; Test: `teil41Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.41**.
- ☐ **EasyAbroad, Cursor.** Ins Feld tippen (Text mit einigen Wörtern), Leertaste halten und nach links wischen. Das erste Wischen kann etwa eine Sekunde zögern; danach folgt der Cursor dem Finger deutlich schneller als vorher (nicht erst nach Sekunden). Zweites und drittes Wischen: Cursor folgt fast sofort. Ein einzelnes Antippen der Cursorstelle durch kurzes Wischen: ein Zeichen.
- ☐ **Richtung.** Nach rechts wischen und am Textende anhalten: Der Cursor läuft nicht über das Ende, kein Fehler.
- ☐ **Normale App** (Notizen): Cursor unverändert flott, Text unverändert.
- ☐ **Bericht.** Nach dem Wischen in EasyAbroad: Mehr › Entwickler › „Bericht kopieren“. Die Cursor-Zeile enthält „Stelle lesen über …“, „direktes Setzen geht (nicht)“ mit Grund und „Antwort auf … Schritte nach … ms“. **Bitte diese Zeile schicken**, auch wenn der Cursor jetzt gut läuft.
- ☐ **Bericht ohne Cursor.** Ein Feld öffnen, ohne den Cursor zu bewegen: Die Cursor-Zeile des Berichts bleibt die des zuletzt bewegten Feldes (wird nicht durch eine leere oder halbe Zeile ersetzt).

**Grenzen:** Alles an nachgebauten Feldern geprüft. Ob `selectByRange` mit gleichem Anfang und Ende in EasyAbroad den Cursor setzt und ob die Länge des Textes vor dem Cursor die Stelle trifft, ist offen. Ist die Verzögerung je Schritt statt fest, hilft nur das Setzen. Das erste Wischen kostet weiter etwa eine Sekunde. Die Autokorrektur (Löschen und Einfügen) ist nicht angefasst.

## Nachtrag: Pfeilklicks und Cursor in EasyAbroad, zweiter Anlauf (Teil 42)

Dein Hinweis: In EasyAbroad kommt ein Pfeilklick (Bearbeiten) erst nach etwa 5 Sekunden an, viele Klicks gehen verloren, der Cursor beim Wischen geht weiter nicht. Teil 42: Pfeilklicks verfallen nie; in Feldern, die Schritte erst nach Sekunden beantworten, schickt der Pilot einen Schritt erst, wenn der vorige beantwortet ist; die erste Messung dauert 0,4 s und besteht aus höchstens zwei Schritten; scheitert das Lesen nur bei ausstehenden Schritten, wird nach deren Antwort gelesen und gesetzt; der Bericht nennt Lese- und Setzdauer.

**Neue Regressionspunkte** (Phase 5, Teil 42; Test: `teil42Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.42**.
- ☐ **EasyAbroad, Pfeiltasten.** HType › Bearbeiten (Stift) öffnen, in einem Text sechsmal die Pfeiltaste „links“ antippen. Der erste Klick wirkt nach der Antwortzeit des Feldes (bis etwa 5 s). Danach: Entweder springt der Cursor beim zweiten Klick um alle bis dahin getippten Zeichen (das Setzen geht), oder die Klicks kommen nacheinander an, **aber alle sechs**. Dass Klicks verschwinden, darf nicht mehr vorkommen.
- ☐ **Normale App.** Pfeiltasten und Wischen unverändert flott; Wischen auf der Leertaste läuft dem Finger nach wie bisher nicht lange nach.
- ☐ **Bericht.** Nach den Klicks Mehr › Entwickler › „Bericht kopieren“: Die Cursor-Zeile enthält „Lesen n ms“, „Setzen n ms“ (oder den Grund, warum es nicht geht), „Antwort auf n Schritte nach n ms“. **Bitte die Zeile schicken.**

**Grenzen:** Alles an nachgebauten Feldern geprüft. Die 5 Sekunden je Schritt in EasyAbroad kann die Tastatur nicht verkürzen; schneller wird es nur über das direkte Setzen (`selectByRange` plus Lesen über `getForward`), und ob EasyAbroad das kann, steht erst im Bericht. Der erste Klick in einem Feld geht weiter als Einzelschritt hinaus. Die Autokorrektur ist nicht angefasst.

## Nachtrag: Cursor in EasyAbroad, mehr Geduld beim Setzen (Teil 43)

Dein Hinweis: In EasyAbroad wird beim Wischen (und bei den Pfeiltasten) nur alle 5 Sekunden ein Schritt angewandt. Teil 43: In einem trägen Feld wartet der Pilot bis 8 s auf das direkte Setzen der Stelle und bis 4 s aufs Lesen (statt 1,2 s), setzt die ganze Strecke in einem Satz und sammelt Wischen und Klicks bis zum nächsten Satz; Setzen auf die Stelle 0 wird nicht mehr als Sprung zum Textanfang ausgeführt; der Bericht nennt auch späte Antworten.

**Neue Regressionspunkte** (Phase 5, Teil 43; Test: `teil43Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.43**.
- ☐ **EasyAbroad, Wischen.** Text mit mehreren Wörtern tippen, Leertaste halten und etwa 15 Zeichen nach links wischen, dann 20 Sekunden warten. Der erste Sprung kann bis etwa 15 s dauern. Erwartet: Der Cursor steht danach ungefähr 15 Zeichen links (nicht nur eines). Ein zweites Wischen wirkt nach einer Antwortzeit des Feldes (etwa 5 s) in einem Sprung.
- ☐ **EasyAbroad, Pfeiltasten.** HType › Bearbeiten, sechsmal „links“ tippen und warten: Cursor sechs Zeichen links, kein Klick fehlt.
- ☐ **Kein Sprung zum Anfang.** Cursor mitten im Text, nach links wischen: Er läuft nie ans Textanfang, wenn du nur wenige Zeichen gewischt hast.
- ☐ **Normale App.** Cursor und Pfeiltasten unverändert flott.
- ☐ **Bericht.** Nach dem Wischen: Mehr › Entwickler › „Bericht kopieren“. Die Cursor-Zeile nennt „direktes Setzen geht (nicht)“ mit Grund, „Lesen n ms“, „Setzen n ms“ und „Antwort auf n Schritte nach n ms“. **Bitte die Zeile schicken**, auch wenn der Cursor weiter nicht geht: Ohne sie rate ich nur.

**Grenzen:** Alles an nachgebauten Feldern geprüft. Dass Setzen und Lesen in EasyAbroad so spät antworten wie die Schritte, ist eine Vermutung. Die Stelle kann nach dem ersten Sprung um einen Schritt abweichen (Messschritt). Die Autokorrektur ist nicht angefasst.

## Nachtrag: Tablet-Tastatur im iPad-Stil, volle Breite (Teil 44)

Dein Hinweis: Auf dem MatePad Pro 12.2 quer belegten die Tasten nur einen Teil der Breite. Teil 44: Auf dem Tablet füllen Buchstaben- und Symbolebenen die ganze Breite; die Anordnung folgt der iPad-Tastatur (Löschtaste oben rechts, Feststelltaste links und Eingabetaste rechts in der mittleren Reihe, Umschalttasten beidseits, Komma und Punkt neben den Buchstaben, `?123` links und rechts der Leertaste). Ziffern- und Telefonblock bleiben begrenzt. Das Handy ist unverändert.

**Neue Regressionspunkte** (Phase 5, Teil 44; Test: `teil44Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.44**.
- ☐ **MatePad quer.** Tastatur öffnen: Die Tasten reichen fast bis zu den Bildschirmrändern (etwa 10 vp Rand). Reihe 1 endet mit der breiten Löschtaste, Reihe 2 beginnt mit der Feststelltaste und endet mit der blauen Eingabetaste, Reihe 3 hat links und rechts eine Umschalttaste und rechts neben dem M Komma und Punkt, unten `?123` links und rechts der Leertaste.
- ☐ **MatePad hoch.** Dasselbe im Hochformat; Drehen im laufenden Betrieb baut die Tastatur neu auf, ohne Reste.
- ☐ **Feststelltaste.** Einmal tippen: Nur diese Taste leuchtet in der Akzentfarbe, alle Buchstaben sind groß und bleiben es. Nochmal tippen: wieder klein. Umschalttaste einmal: ein Großbuchstabe; zweimal schnell: fest (Feststelltaste leuchtet).
- ☐ **Symbole.** `?123`: Löschtaste oben rechts, Eingabetaste in Reihe 2, Wechsel zur zweiten Ebene (`=\<`) links und rechts in Reihe 3, `ABC` unten links und rechts. Alle Zeichen wie auf dem Handy vorhanden.
- ☐ **Zahlenreihe.** In den Tastatureinstellungen einschalten: fünf Reihen. Die Ziffern sind genau so breit wie die Buchstaben (die „1“ über dem Q, die „0“ über dem P). Ganz rechts oben die Löschtaste, am Ende der Q-Reihe die Eingabetaste, am Ende der A-Reihe eine zweite Umschalttaste. Die Tastatur bleibt bei rund einem Drittel der Bildschirmhöhe (quer).
- ☐ **Ziffernblock** (Feld für Zahlen): wie bisher begrenzt in der Breite, in der Mitte.
- ☐ **Arabisch und Umschrift.** Arabisch: Löschtaste oben rechts, Eingabetaste in der Mitte rechts, unten links die Harakat-Taste, kein Pfeil für Groß/Klein. Umschrift: deutsche Tasten mit Feststelltaste.
- ☐ **„QWERTZ erweitert“.** Ü auf Reihe 1, Ö und Ä auf Reihe 2, ß neben dem M; Tasten etwas schmaler.
- ☐ **E-Mail- und Adressfeld.** `@` bzw. `/` und `.com` neben der Leertaste.
- ☐ **Handy.** Aussehen und Anordnung unverändert (zehn Einheiten breit, keine Feststelltaste).
- ☐ **Tippanpassung.** Die Tablet-Schätzung der Tippgenauigkeit beginnt neu (andere Tastenkennungen); auf dem Handy bleibt sie.

**Grenzen:** Die zweite Umschalttaste am Ende der A-Reihe (nur mit Zahlenreihe) füllt den Platz, den die Eingabetaste frei lässt; bei „QWERTZ erweitert“ ist die Löschtaste in der Zahlenreihe 4 Einheiten breit, im Arabischen sind die Buchstaben der mittleren Reihe mit Zahlenreihe etwas breiter. Die iPad-Anordnung ist aus dem Gedächtnis nachgebaut. Nicht enthalten: Doppelbeschriftung von Komma und Punkt, Globus- oder Emoji-Taste, Taste zum Ausblenden. Ü, Ö, Ä auf eigenen Tasten nur mit „QWERTZ erweitert“. Maße, Beschriftungsgröße und das Tippgefühl auf dem MatePad sind nicht am Gerät geprüft.


## Nachtrag: Cursor-Test (Teil 45)

Dein Hinweis: In WhatsApp (EasyAbroad) spürst du beim Wischen auf der Leertaste die einzelnen Vibrationen, aber die Anzeige springt nur etwa alle 5 Sekunden um ein Zeichen. Die Wischgeste wird also erkannt; die Vibration sagt nichts darüber, ob das Feld die Schritte anwendet. Teil 45 rät nicht weiter, sondern misst: In der Bearbeitungsfläche (nur mit Entwickleranzeige) gibt es die Taste **Cursor-Test**. Sie misst im verbundenen Feld nacheinander Stelle lesen, Text lesen, Stelle setzen (gleich und eine Stelle links), einen Schritt und drei Schritte auf einmal, jeweils die Zeit bis zur Antwort, die Zeit bis zur Meldung der Cursorstelle durch das Feld und die Stelle danach. Das Ergebnis steht auf der Entwickler-Seite und im Bericht.

**Neue Regressionspunkte** (Phase 5, Teil 45; Test: `teil45Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.45**.
- ☐ **Taste nur mit Entwickleranzeige.** Aus: Die Bearbeitungsfläche zeigt unten wie bisher ABC über die ganze Breite. An: ABC und **Cursor-Test** teilen sich die Zeile.
- ☐ **Ablauf.** In einem Textfeld „abcdefghij“ tippen, Bearbeitungsfläche öffnen, Cursor-Test tippen: Die Taste leuchtet („Läuft …“); nach dem Durchlauf steht „Fertig“. Im Feld springt der Cursor um insgesamt fünf Zeichen nach links; es wird nichts geschrieben oder gelöscht.
- ☐ **Bericht.** Mehr › Entwickler: Zeile „Cursor-Test (Zeit): Cursor-Test: Stelle lesen …“; „Bericht kopieren“ enthält dieselbe Zeile. Die Zeile bleibt beim Feldwechsel stehen und wird erst vom nächsten Test ersetzt.
- ☐ **Normale Felder.** In einem schnellen Feld (zum Beispiel Notizen) stehen überall wenige Millisekunden, „wie erwartet“ bei allen drei Stellen, und der Test ist in unter einer Sekunde durch.
- ☐ **Cursor am Textanfang.** Der Bericht sagt, dass zuerst Text einzugeben ist, der Cursor bleibt.
- ☐ **Feldwechsel im Test.** Tastatur schließen oder Feld wechseln: Der Test bricht ab, die Taste steht wieder auf „Cursor-Test“.
- ☐ **Wischen und Pfeile** danach wie vorher.

**Grenzen:** Alles an nachgebauten Feldern geprüft; wie sich EasyAbroad verhält, zeigt erst dein Bericht. Der Test behebt das Problem nicht, er liefert die Grundlage. In EasyAbroad kann er bis zu etwa einer Minute dauern; währenddessen nicht tippen. Antwortet ein Aufruf erst nach der Frist (10 s), kann er die Zeiten der folgenden Schritte verfälschen.


## Nachtrag: Cursor-Test überarbeitet (Teil 46)

Der erste Bericht des Cursor-Tests (1.0.45) zeigte: Auf keinen Aufruf kam innerhalb von 10 s eine Antwort oder Meldung (Lesen, Text, Schritt, drei Schritte). Weil der Test mit dem Lesen begann und jeden Aufruf nach 10 s abschrieb, ließ sich nicht trennen, ob alle Aufrufe hängen oder nur das Lesen die übrigen blockierte. Teil 46 ändert den Ablauf: Schritte zuerst, Lesen zuletzt, keine Aufrufe werden abgebrochen, späte Antworten werden mitgeschrieben, die Meldungen des Feldes stehen als Zeitleiste im Bericht („Ablauf 2: …“).

**Neue Regressionspunkte** (Phase 5, Teil 46; Test: `teil45Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.46**.
- ☐ **Schnelles Feld (Notizen).** Test: Wenige ms je Aufruf, fünf Meldungen in der Zeitleiste (29, 28, 27, 26, 25 bei Cursor auf 30), Dauer unter 2 s.
- ☐ **Ablauf in EasyAbroad.** Test dauert bis zu etwa anderthalb Minuten; der Bericht nennt je Aufruf Absendezeit und Antwortzeit oder „bis zum Ende keine Antwort“.
- ☐ **Feldwechsel im Test.** Tastatur schließen oder Feld wechseln bricht ab; die Taste steht wieder auf „Cursor-Test“.
- ☐ **Bericht.** „Cursor-Test (Zeit): Ablauf 2: …“ steht auf der Entwickler-Seite und im kopierten Bericht (bis 1000 Zeichen).

**Grenzen:** Alles an nachgebauten Feldern geprüft. Ein Aufruf, der erst nach der Beobachtungszeit (je nach Verlauf bis zu etwa 90 s) antwortet, bleibt unsichtbar. Der Test behebt das Problem nicht.


## Nachtrag: Cursor-Test, Zwischenstände (Teil 47)

Dein Bericht der Version 1.0.46 enthielt keine Zeile „Cursor-Test“, weil sie erst am Ende des Tests geschrieben wurde. Teil 47: Nach jedem Messschritt wird ein Zwischenstand geschrieben („Ablauf 2 (läuft noch): …“), und ein Abbruch durch Feldwechsel hinterlässt den Stand bis dahin („Ablauf 2 (abgebrochen, …): …“).

**Neue Regressionspunkte** (Phase 5, Teil 47; Test: `teil45Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.47**.
- ☐ **Zwischenstand.** Cursor-Test starten und nach einigen Sekunden den Bericht kopieren: Die Zeile enthält „(läuft noch)“ mit dem Stand bis dahin.
- ☐ **Ende.** Nach „Fertig“ steht die Zeile ohne Klammer („Ablauf 2: …“).
- ☐ **Abbruch.** Während des Tests das Feld wechseln: Die Zeile zeigt „(abgebrochen, das Feld wechselte oder endete)“.

**Grenzen:** Zwischenstände kommen nur nach Messschritten, nicht bei jeder späten Antwort. Alles an nachgebauten Feldern geprüft; der Cursorweg ist nicht geändert.



## Nachtrag: Cursor-Modus zum Umschalten (Teil 48)

Die bisherigen Änderungen am Cursorweg (Teil 41 bis 43) haben in EasyAbroad und Droitong nichts gebracht. Teil 48 baut keinen weiteren Verdacht ein, sondern macht die Arbeitsweise umschaltbar: **Alt** (wie bisher), **Ohne Lesen** (kein Lesen von Stelle und Text) und **Gebündelt** (alle Schritte sofort, ohne Messen, Warten, Verwerfen und Lesen; höchstens 30 je Aufruf). Die Umschalttaste ist die dritte Taste der letzten Zeile in der Bearbeitungsfläche (nur mit Entwickleranzeige).

**Neue Regressionspunkte** (Phase 5, Teil 48; Test: `teil48Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.48**.
- ☐ **Taste.** Bearbeitungsfläche öffnen (Entwickleranzeige an): Die letzte Zeile zeigt drei Tasten (Zurück, Cursor-Test, „Cursor: Alt“). Ein Druck wechselt auf „Ohne Lesen“, der nächste auf „Gebündelt“, der dritte zurück auf „Cursor: Alt“.
- ☐ **Ohne Entwickleranzeige.** Die Bearbeitungsfläche zeigt wie bisher nur die Taste „Zurück“ über die ganze Breite; der Modus ist „Alt“.
- ☐ **Alt.** In einem normalen Feld (Notizen) läuft das Wischen auf der Leertaste wie bisher.
- ☐ **Gebündelt.** In einem normalen Feld kommt der Cursor beim Wischen genauso flüssig an wie in „Alt“; in EasyAbroad/Droitong: siehe README.de.md, Teil 48.
- ☐ **Bericht.** Nach dem Wischen zeigt die Zeile „Cursor“ den Modus („Modus Gebündelt: …“ oder „Modus Ohne Lesen: …“).

**Grenzen:** Alles an nachgebauten Feldern geprüft; ob eine der Arbeitsweisen in EasyAbroad oder Droitong hilft, zeigt erst der Test am Gerät. Die Wahl des Modus wird nicht gespeichert (nach einem Neustart der Tastatur gilt wieder „Alt“). In „Ohne Lesen“ und „Gebündelt“ liest die Tastatur den Text des Feldes nicht mehr nach; Vorschläge beruhen dann auf dem Getippten.



## Nachtrag: Gebündelter Cursor als Standard, Test-Tasten entfernt (Teil 49)

In EasyAbroad lief der Modus „Gebündelt“ aus Teil 48 einwandfrei. Teil 49 macht den gebündelten Weg zum Standard (Schritte sofort, höchstens 30 je Aufruf, ohne Messen, Warten und Verwerfen; die Tastatur liest das Feld weiter nach und gibt es auf, wenn es nicht antwortet) und entfernt die Tasten „Cursor-Test“ und Modus aus der Bearbeitungsfläche.

**Neue Regressionspunkte** (Phase 5, Teil 49; Tests: `teil48Test`, `teil45Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.49**.
- ☐ **Bearbeitungsfläche.** Die letzte Zeile zeigt nur „ABC“ über die ganze Breite, auch mit Entwickleranzeige.
- ☐ **Cursor in EasyAbroad/Droitong.** Wischen auf der Leertaste und die Pfeiltasten bewegen den Cursor zügig und an die richtige Stelle (wie im getesteten Modus „Gebündelt“).
- ☐ **Normale Felder.** In einer Notiz-App läuft das Wischen auf der Leertaste wie bisher; nach dem Wechsel in ein Feld mit vorhandenem Text beginnt das nächste Wort nicht fälschlich groß.

**Grenzen:** Der Standardweg ist nicht genau der getestete (er liest den Text des Feldes weiter nach). Ist der Cursor in EasyAbroad/Droitong wieder träge, wird fest der Weg „Gebündelt, ohne Lesen“ eingestellt. Der Cursor-Test (`CursorProbe`) bleibt im Quelltext, hat aber keine Taste mehr.


## Nachtrag: Messwerte für die Tippverzögerung (Teil 50)

Schritt 0 des Performance-Plans: Die Tastatur misst zusätzlich die Leertaste im Tastencode, Korrektursuchen im Tastendruck und die Zeit von der Taste bis zur Antwort des Feldes (Zeichen, Leerzeichen, Wort ersetzen, Löschen; normale und träge Felder getrennt) sowie die Antwortzeit des Feldes. Anzeige unter Mehr › Entwickler › Tippverzögerung, im Bericht, Dateiformat `devstats.json` Version 2 (Version 1 wird weiter gelesen). Das Tippverhalten ist unverändert.

**Neue Regressionspunkte** (Phase 5, Teil 50; Test: `teil50Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.50**.
- ☐ **Entwickler-Seite.** Mit eingeschalteter Entwickleranzeige und nach etwas Tippen zeigt die Gruppe „Tippverzögerung“ Zeilen für normale und träge Felder; „Zurücksetzen“ leert sie.
- ☐ **Bericht.** „Bericht kopieren“ enthält die Zeilen „Leertaste im Tastencode“, „Korrektursuche im Tastendruck“ und je Feldtyp die Reihen für Zeichen, Leerzeichen, Wort ersetzen, Löschen und Antwortzeit.
- ☐ **Tippen unverändert.** Leertaste, Korrektur, Doppel-Leertaste („. “) und Löschen verhalten sich wie in 1.0.49.

**Grenzen:** Zeichnen im Feld und Zeit bis zum Tastencode sind nicht gemessen; ein Feld, das nicht antwortet, liefert keine Messung. „Träge“ ist die Einschätzung der Tastatur zum Zeitpunkt der Taste.


## Nachtrag: Abschickzeiten und Antwortzähler (Teil 51)

In EasyAbroad blieben die Antwortzeiten aus Teil 50 leer, weil das Feld keinen Aufruf beantwortet. Teil 51 misst deshalb zusätzlich die Zeit von der Taste bis zum Abschicken (je Art, normale und träge Felder getrennt) und zählt die Aufträge ans Feld: hinausgegangen, beantwortet, abgelehnt, fehlgeschlagen, ohne Antwort, Warteschlange ohne Antwort weitergegangen. Anzeige unter Mehr › Entwickler › Tippverzögerung und im Bericht; `devstats.json` Version 3 (Versionen 1 und 2 werden weiter gelesen). Das Tippverhalten ist unverändert.

**Neue Regressionspunkte** (Phase 5, Teil 51; Tests: `teil51Test`, `teil50Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.51**.
- ☐ **Entwickler-Seite.** Nach etwas Tippen zeigt die Gruppe „Tippverzögerung“ die Zeile „Aufträge ans Feld …“ und je Feldtyp die Reihen „Taste bis Abschicken“.
- ☐ **Bericht.** „Bericht kopieren“ enthält „Aufträge ans Feld: …“ und die Zeilen „Taste bis Abschicken“ für Normale und Träge Felder.
- ☐ **Tippen unverändert.** Leertaste, Korrektur, Doppel-Leertaste („. “) und Löschen verhalten sich wie in 1.0.50.

**Grenzen:** „Ohne Antwort“ trennt nicht zwischen später und nie; Zeichnen und die Zeit bis zum Tastencode sind nicht gemessen.


## Nachtrag: Fehlercodes und Zeit bis zum Fehler (Teil 52)

In EasyAbroad enden alle Aufträge der Tastatur ans Feld mit einem Fehler (514 von 514 in 1.0.51), der Text kommt trotzdem an. Teil 52 hält deshalb Fehlercode und eine bereinigte Systemmeldung fest (bis zu fünf Codes einzeln, weitere zusammen) und misst die Zeit vom Abschicken bis zum Fehler. Anzeige unter Mehr › Entwickler › Tippverzögerung und im Bericht; `devstats.json` Version 4 (Versionen 1 bis 3 werden weiter gelesen). Das Tippverhalten ist unverändert.

**Neue Regressionspunkte** (Phase 5, Teil 52; Tests: `teil52Test`, `teil51Test`, `teil50Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.52**.
- ☐ **Entwickler-Seite.** Nach etwas Tippen in einem Feld, das Fehler liefert, zeigt die Gruppe „Tippverzögerung" die Zeilen „Fehler der Aufrufe" (Code, Anzahl, Meldung) und „Zeit vom Abschicken bis zum Fehler".
- ☐ **Bericht.** „Bericht kopieren" enthält „Fehler der Aufrufe: …" und „Zeit vom Abschicken bis zum Fehler: …".
- ☐ **Tippen unverändert.** Leertaste, Korrektur, Doppel-Leertaste („. ") und Löschen verhalten sich wie in 1.0.51.

**Grenzen:** Die Meldung ist die des Systems und kann leer sein. Wie lange es bis zum Text im Feld dauert, bleibt unsichtbar.


## Nachtrag: Stumme Felder und Gründe fürs Zurückhalten (Teil 53)

In EasyAbroad endet jeder Auftrag der Tastatur nach Sekunden mit dem Fehler 12800003, der Text kommt trotzdem an; die Wartezeit von 60 ms auf eine Antwort war dort verloren. Teil 53 erkennt solche **stummen Felder** (drei Einfüge- oder Löschaufträge hintereinander ohne Antwort innerhalb der Wartezeit) und wartet dort nur noch 12 ms; auch der Zwischenschritt von „. “ ist dort 12 ms statt 150 ms. Jede Antwort hebt das auf, Fehler nicht; ein neues Feld beginnt wieder normal. Dazu misst die Tastatur, **warum** nativ ein Leerzeichen zurückgehalten wird (Verzögerung des Feldes, Cursor-Schrittzeit oder Schalter) und wie groß die Verzögerung des Feldes je Meldung ist. Anzeige unter Mehr › Entwickler › Tippverzögerung und im Bericht; `devstats.json` Version 5 (Versionen 1 bis 4 werden weiter gelesen).

**Neue Regressionspunkte** (Phase 5, Teil 53; Tests: `teil53Test`, `teil52Test`, `teil51Test`, `teil50Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.53**.
- ☐ **EasyAbroad: Reihenfolge.** Tippen, Löschen, Wörter korrigieren lassen und „. “ (zweimal Leertaste) liefern denselben Text wie in 1.0.52 – nichts vertauscht, nichts doppelt, kein „ . “.
- ☐ **EasyAbroad: Bericht.** „Stumme Felder …: n Mal erkannt, m Aufträge mit kurzer Wartezeit“ ist größer als 0; „Korrektur: Taste bis Abschicken“ ist deutlich kürzer als 50 ms.
- ☐ **Nativ unverändert.** Zeichen, Löschen, Korrektur und „. “ verhalten sich wie in 1.0.52; „Stumme Felder“ steht auf 0 Mal.
- ☐ **Nativ: Gründe.** Der Bericht zeigt in „Leerzeichen zurückgehalten: …“, welcher der drei Gründe zutrifft.

**Grenzen:** Die Brücke zu den Android-Containern ist am Rechner nicht nachgebildet; ob 12 ms Pause dort immer die Reihenfolge wahren, zeigt nur der Test auf dem Gerät. Ein extrem langsam antwortendes Feld kann kurz als stumm gelten, bis seine erste Antwort kommt.


## Nachtrag: Feldverzögerung als Median (Teil 54)

Nativ wurden Leerzeichen in „trägen“ Feldern 180 ms zurückgehalten (Ø 133 ms), obwohl der Schalter „träge Apps“ aus war. Die Tastatur entscheidet nach der Zeit zwischen Abschicken und Cursormeldung des Feldes (ab 45 ms); ein falsch zugeordneter Messwert konnte diesen gleitenden Mittelwert für mehrere Tasten über die Schwelle heben. Teil 54 nimmt den **Median der letzten 5 Meldungen**. Dauernd langsame Felder bleiben über der Schwelle. Schwelle, Haltezeit und übrige Wartezeiten sind unverändert.

**Neue Regressionspunkte** (Phase 5, Teil 54; Tests: `teil54Test`, `teil53Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.54**.
- ☐ **Nativ.** Im Bericht ist „Leerzeichen zurückgehalten: …“ deutlich kleiner als in 1.0.50 (dort etwa die Hälfte aller Leerzeichen in trägen Feldern); die Zeile „Taste bis Antwort“ für Leerzeichen in trägen Feldern liegt entsprechend unter 133 ms.
- ☐ **Nativ, wirklich langsame App.** Meldet eine App ihre Cursorstelle dauernd erst nach 45 ms oder mehr, werden Leerzeichen wie bisher kurz zurückgehalten, „. “ funktioniert.
- ☐ **EasyAbroad.** Wie Teil 53: Reihenfolge von Tippen, Löschen, Korrektur und „. “ stimmt.

**Grenzen:** Dass falsch zugeordnete Messwerte die Ursache waren, ist eine Annahme, bis ein Bericht vorliegt.


## Nachtrag: Nur eindeutige Cursormeldungen zählen (Teil 55)

Nativ antwortete das Feld in 1,2 ms auf jede Eingabe, die gemessene „Verzögerung bis zur Cursormeldung“ lag aber bei Ø 710 ms (bis 1,5 s): falsch zugeordnete Meldungen. 42 von 80 Leerzeichen wurden deshalb grundlos 180 ms zurückgehalten. Teil 55 wertet nur noch Meldungen, die genau einer offenen Eingabe zuzuordnen sind und höchstens 500 ms nach dem Abschicken kommen. Alle anderen werden gezählt, ändern aber nichts am Zurückhalten. `devstats.json` Version 6.

**Neue Regressionspunkte** (Phase 5, Teil 55; Tests: `teil55Test`, `teil54Test`, `teil53Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.55**.
- ☐ **Nativ.** Im Bericht ist „Leerzeichen zurückgehalten: wegen Verzögerung des Feldes …“ nahe 0, „Träge Felder, Leerzeichen, Taste bis Antwort“ liegt bei wenigen ms; die Zeile „Meldungen der Cursorstelle: gewertet …“ zeigt, wie viele Meldungen übergangen wurden.
- ☐ **Nativ, „. “.** Zweimal Leertaste hinter einem Wort ergibt weiter „. “ (ohne Zurückhalten als zwei Schritte, es entsteht nie „ . “).
- ☐ **EasyAbroad unverändert.** Wie Teil 53/54.

**Grenzen:** Warum die Meldungen des Feldes so spät oder nicht eins zu eins kommen, ist ungeklärt. Ein langsames Feld, bei dem dauernd mehrere Eingaben offen sind, wird nicht als langsam erkannt.


## Nachtrag: Späte Cursormeldungen sind keine Bewegung von außen (Teil 56)

Nativ (Browser-Suche) kam das Leerzeichen manchmal erst nach etwa 0,5 s an, und mittendrin wurde es „unclean“. Der Bericht aus 1.0.55 zeigte, dass die Tastatur das Leerzeichen sofort abgibt, der Browser aber seine Cursorstelle oft erst nach Hunderten Millisekunden meldet. Solche Meldungen galten nach 300 ms als „Cursor von außen bewegt“ und lösten Verwerfen der Mitschrift, Neulesen des Textendes und neue Vorschläge aus (im Nachbau bei jedem Wort). Teil 56 ordnet eine Meldung der ältesten offenen eigenen Eingabe zu und lässt sie nicht mehr als Bewegung von außen gelten, wenn auch die gemeldete Stelle genau passt (vorherige Stelle plus Verschiebung dieser Eingabe). Ein Tipp an eine andere Stelle wird weiter erkannt; nur die erste Meldung in einem Feld (Stelle noch unbekannt) gilt wie bisher nur innerhalb von 300 ms als eigen. Neu im Bericht: Zahl der Lesungen, ihre Antwortzeit und wie oft eine Meldung als „von außen“ gedeutet wurde. `devstats.json` Version 7.

**Neue Regressionspunkte** (Phase 5, Teil 56; Tests: `teil56Test`, `teil55Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.56**.
- ☐ **Nativ, Browser-Suche.** Leerzeichen kommt ohne spürbare Verzögerung an; Buchstaben, Löschen, Korrektur und „. “ wie bisher.
- ☐ **Bericht.** „Cursormeldung als ‚von außen bewegt‘ gedeutet“ nahe 0, „Textende lesen“ klein.
- ☐ **Cursor von Hand setzen.** Ein Tipp ins Feld an eine andere Stelle wird erkannt: Danach passen Vorschläge und Korrektur zum Wort an der neuen Stelle.
- ☐ **EasyAbroad.** Wie Teil 53 bis 55.

**Grenzen:** Der Befund ist ein Verdacht, bis der Bericht aus 1.0.56 vorliegt. Eine Verzögerung, die der Browser selbst verursacht, kann die Tastatur nicht beheben.

## Nachtrag: Worterkennung in „Arabisch transkribiert“ (Teil 58)

Der Modus „Arabisch transkribiert“ setzte bisher Buchstabe für Buchstabe um: aus „shukran“ wurde شوكران statt شكرا. Teil 58 erkennt Wörter. Beim Leerzeichen oder Satzzeichen (und mitten im Wort in der Vorschlagsleiste) wird das getippte Wort mit einer eingebauten Wortliste (ca. 700 häufige Wörter, Höflichkeitsformeln, Dialekt, Zahlen, Namen, mit je mehreren Schreibweisen) und dem arabischen Wörterbuch verglichen. Das Wörterbuch wird dabei über das Konsonantengerüst durchsucht (Vokale und Hamza sind in der Umschrift unsicher), die Kandidaten werden nach Abstand der Schreibweise und Häufigkeit bewertet. Ein Satz wird Wort für Wort umgesetzt („ana min almania“ → أنا من ألمانيا). Wörter in der Wortliste werden sicher ersetzt; Wörter nur aus dem Wörterbuch nur bei klarem Abstand zum zweitbesten Kandidaten und wenn das Getippte selbst kein häufiges Wort ist. Alles andere bleibt, wie getippt, und steht als Alternative in der Leiste. Rückschritt nach einer Ersetzung bringt das Getippte zurück und schützt es vor erneuter Ersetzung. Autokorrektur „Aus“ schaltet die Erkennung ab, „Mild“ ersetzt nur Wörter der Wortliste. Deutsch, Englisch, Arabisch und die übrigen Layouts sind unverändert. Die Version 1.0.57 wurde verworfen; 1.0.58 baut auf 1.0.56 auf.

**Neue Regressionspunkte** (Teil 58; Test: `teil58Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.58**.
- ☐ **Wörter.** Nur im Modus „Arabisch transkribiert“: shukran, habibi, marhaba, inshallah, yalla, kifak, khalas, bukra, madrasa jeweils mit Leerzeichen ergeben شكرا, حبيبي, مرحبا, إن شاء الله, يلا, كيفك, خلاص, بكرة, مدرسة.
- ☐ **Satz.** „ana min almania “ ergibt أنا من ألمانيا.
- ☐ **Rückschritt.** Direkt nach der Ersetzung bringt der Rückschritt das Getippte zurück; ein weiteres Leerzeichen ersetzt nicht erneut.
- ☐ **Andere Modi.** Deutsch, Englisch, Arabisch, QWERTZ erweitert und EasyAbroad-Tippverhalten wie in 1.0.56.

**Grenzen:** Die Wortliste und die Prüfwörter habe ich selbst zusammengestellt; auf einem Gerät ist es nicht geprüft. Beim Wörterbuch ersetzt die Erkennung bei etwa 84 % der Wörter außerhalb der Wortliste richtig und bei einem kleinen Teil falsch; der Rest bleibt unverändert und steht in der Leiste. Mehrdeutige Wörter (z. B. طريق/طارق, عمل/أمل) entscheidet die Reihenfolge der Wortliste. Dialekt ist nur so weit abgedeckt, wie er in der Wortliste und im Wörterbuch steht. Es gibt keinen Satzzusammenhang (zwei Wörter hintereinander werden nicht gemeinsam bewertet) und kein Lernen eigener Schreibweisen über das persönliche Wörterbuch hinaus.

## Nachtrag: Tablet-Tastatur nach dem iPad-Vorbild (Teil 59)

Auf dem Tablet (Kurzseite ab 600 vp, zum Beispiel MatePad Pro 12.2, hoch und quer) entspricht die Buchstabenebene jetzt der iPad-Tastatur: Tab links oben, Löschen rechts oben, Feststell- und Eingabetaste in der mittleren Reihe, Umschalttasten beidseits unten, Komma und Punkt neben den Buchstaben. Über den Buchstaben steht ein kleines Zweitzeichen (Ziffern, `@ # € & * ( ) ' "`, `% - + = / ; :`, auf Komma „!“ und auf Punkt „?“), das ein kurzer Wisch nach unten schreibt. Die untere Reihe hat Emoji, `.?123`, Sprache, Leertaste, `.?123` und Ausblenden. Das Aussehen (Farben, Rundungen, Schrift, Eingabetaste in der Akzentfarbe) bleibt das von HType. Handy-Layout, Ziffern- und Telefonblock, Vorschlagsleiste und Tippverhalten sind unverändert. Neue Tastenarten: `TAB`, `EMOJI`, `LANGUAGE`, `HIDE`; neue Symbole `TAB` und `KEYBOARD_HIDE` sind als Pfade gezeichnet.

**Neue Regressionspunkte** (Teil 59; Tests: `teil59Test`, `teil44Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.59**.
- ☐ **Anordnung.** Auf dem Tablet stimmt die Buchstabenebene mit dem iPad-Bild überein (Tab links oben, Löschen rechts oben, Feststell- und Eingabetaste in der mittleren Reihe, Umschalttasten unten, Komma und Punkt neben dem m).
- ☐ **Zweitzeichen.** Kurzer Wisch nach unten auf q schreibt 1, auf h „(“, auf m „:“, auf dem Komma „!“, auf dem Punkt „?“. Tippen schreibt den Buchstaben. Wischtippen über mehrere Tasten und der Alternativen-Dialog bei langem Druck funktionieren wie vorher.
- ☐ **Untere Reihe.** Emoji öffnet die Emoji-Fläche; `.?123` wechselt zu den Symbolen (dort „ABC“ zurück); die Sprachtaste wechselt die Sprache (bei nur einer aktiven Sprache öffnet sie die Auswahl); Ausblenden schließt die Tastatur; Tab schreibt einen Tabulator.
- ☐ **Zahlenreihe.** Mit eingeschalteter Zahlenreihe steht darüber eine volle Ziffernreihe, die Buchstaben tragen dann keine Ziffern als Zweitzeichen.
- ☐ **Feldarten.** E-Mail-Feld: „@“ statt Emoji; Adressfeld: „/“ und „.com“; Passwortfeld ohne Emoji-Taste.
- ☐ **Handy.** Ohne Zweitzeichen und ohne die neuen Tasten wie in 1.0.58.

**Grenzen:** Auf einem Gerät nicht geprüft; die Tastenbreiten sind nach dem Bild geschätzt und können um einige Pixel abweichen. Das Mikrofon der iPad-Tastatur fehlt, weil HType keine Spracheingabe hat; an seiner Stelle steht die Sprachtaste. Rückgängig und Wiederholen oben links der iPad-Tastatur gibt es nicht; die Leiste bleibt, wie sie ist. Die Ausblenden-Taste doppelt den Pfeil in der Leiste. Der Tabulator wird als Zeichen eingefügt; ob das Feld ihn als Tab oder als Fokuswechsel behandelt, entscheidet die App. Das Wischen nach unten ersetzt nicht das Tippen: Wer beim Tippen mehr als etwa 18 vp nach unten rutscht (und weniger als 0,45 s braucht), schreibt das Zweitzeichen. Bei Arabisch hat das Tablet keine Zweitzeichen und keine Tab-Taste.

## Nachtrag: Eingabetaste in Mehrzeilenfeldern (Teil 60)

In den Huawei-Notizen und anderen nativen Apps schrieb die Eingabetaste keine neue Zeile. Die Tastatur schrieb einen Zeilenumbruch nur in Feldern, die den Feldtyp „Text“ oder „Mehrzeilig“ melden; Felder ohne Feldtyp (Wert −1) bekamen immer die Funktionstaste „Bestätigen“. Teil 60: Meldet ein Feld „Zeilenumbruch“ (8) als Typ seiner Eingabetaste, schreibt die Taste eine neue Zeile, auch ohne Feldtyp. Das ist der Standardtyp der Mehrzeilenfelder von ArkUI (TextArea, RichEditor). Aktionstypen, Passwort-, Zahlen- und Telefonfelder sowie Felder ohne Feldtyp und ohne Zeilenumbruch-Typ verhalten sich wie vorher.

**Neue Regressionspunkte** (Teil 60; Test: `teil60Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.60**.
- ☐ **Notizen.** In den Huawei-Notizen schreibt die Eingabetaste eine neue Zeile (auch mehrmals hintereinander und mitten im Text).
- ☐ **Andere Apps.** In weiteren Apps mit Mehrzeilenfeld (Nachricht, Kommentar) schreibt die Eingabetaste eine neue Zeile; EasyAbroad wie bisher.
- ☐ **Browser.** Suchleiste: Die blaue Taste „Suchen“ löst die Suche aus. Suchfelder auf Webseiten lösen die Suche aus.
- ☐ **Chat-Felder.** Felder mit Typ „Senden“ senden weiterhin, statt eine Zeile zu schreiben.

**Grenzen:** Auf einem Gerät nicht geprüft; welche Werte (Feldtyp, Typ der Eingabetaste) die Notizen melden, habe ich nicht gesehen. Meldet ein Mehrzeilenfeld weder Feldtyp noch Typ (−1 und 0 oder 1), bleibt es bei „Bestätigen“, damit Web-Felder und Suchleisten weiter auslösen. Fehlt in einer App weiterhin die neue Zeile, steht im Protokoll (hilog, Stichwort `Feld`) die Zeile „Feld verbunden: Muster …, Eingabetaste …“; mit diesen zwei Werten lässt sich die Regel gezielt anpassen.

## Nachtrag: Tastenhöhe auf dem Tablet (Teil 61)

Die Tasten waren auf dem MatePad Pro 12.2 im Querformat zu flach, auch bei 120 %. Teil 61 hebt die Tastenhöhe im Querformat auf dem Tablet von 46 auf 58 vp bei 100 % (70 vp bei 120 %) und erweitert die Einstellung auf 85 bis 140 % (vorher 85 bis 120 %). Handy und Tablet hoch bleiben, wie sie waren.

**Neue Regressionspunkte** (Teil 61; Test: `teil61Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.61**.
- ☐ **Tablet quer, 100 %.** Die Tasten sind deutlich höher als vorher; die Tastatur belegt gut ein Drittel bis 40 % der Bildschirmhöhe.
- ☐ **Tablet quer, 120 %.** Noch höher (etwa 46 % der Bildschirmhöhe); keine Taste ist abgeschnitten, die Tastatur verdeckt nicht mehr vom Feld als nötig.
- ☐ **Einstellung bis 140 %.** Tastatur › Sprachen und Layout: Tastenhöhe bis 140 % einstellbar; der Schieber in den Schnelleinstellungen der Tastatur reicht ebenfalls bis 140 %. Ein vorher gespeicherter Wert (bis 120 %) bleibt erhalten.
- ☐ **Zahlenreihe.** Tablet quer mit Zahlenreihe bei 120 % und mehr: Die Tastatur bleibt unter etwa der Hälfte der Bildschirmhöhe, die Tasten werden dafür etwas niedriger.
- ☐ **Handy und Tablet hoch.** Maße wie in 1.0.60.

**Grenzen:** Die Bildschirmmaße des MatePad (etwa 1250 mal 820 vp) habe ich aus dem Screenshot geschätzt; welche Höhe dir passt, ist Geschmackssache, deshalb die Stufen bis 140 %. Mit Zahlenreihe begrenzt die Obergrenze von 55 % der Bildschirmhöhe die Tasten bei hohen Stufen. Die Einstellung gilt für alle Geräte gleich: 140 % macht auch auf dem Handy höhere Tasten (dort ebenfalls durch 55 % begrenzt). Das Berührungsprofil (Tippübung) bleibt gültig; die gelernten Abweichungen sind in vp gespeichert.

## Nachtrag: Wörter ersetzen, vier Arten zum Ausprobieren (Teil 62)

Im Live-Chat von Autodoc (in EasyAbroad) ging beim Autokorrigieren und beim Tippen auf einen Vorschlag Text verloren: aus „gehz“ plus Leertaste wurde „geh“ statt „geht“. Dieselbe Eigenheit zeigt eine zweite Tastatur aus der AppGallery, Celia nicht. Vermutung: HType ersetzt ein Wort mit zwei Aufrufen kurz nacheinander (das Ende des Wortes löschen, den neuen Text einfügen); das Eingabefeld des Chats zeichnet sich nach dem Löschen neu und verliert das Einfügen, das darauf folgt. Teil 62 baut dafür keine feste Lösung, weil sich von hier aus nicht prüfen lässt, welcher Weg im Chat trägt, sondern eine Einstellung mit vier Arten (HType › Eingabe › Schreiben › Wörter ersetzen):
- **Wie bisher** (Voreinstellung): unverändert, auch in allen anderen Apps.
- **Mit Pause:** löschen, etwa 0,12 s warten (auf die Antwort des Feldes höchstens 0,3 s), einfügen.
- **Markieren und überschreiben:** Das Wort wird mit selectByRange markiert und mit dem neuen Text überschrieben; es gibt kein Löschen. Vorher liest die Tastatur den Text vor dem Cursor, prüft, dass er mit dem Wort endet, das ersetzt werden soll, und nimmt daraus die Stelle des Cursors.
- **Vorschautext:** Das Wort wird mit setPreviewText durch den neuen Text ersetzt und mit finishTextPreview übernommen (derselbe Weg wie bei der Markierung eines Wortes in anderen Eingabemethoden).

Geht eine Art in einem Feld nicht (das Feld meldet einen Fehler, liefert den Text nicht, der Text passt nicht zum Wort), ersetzt die Tastatur dieses Wort auf dem bisherigen Weg; bei einem Fehler des Feldes oder nach drei solchen Wörtern in Folge gilt die Art für den Rest des Feldes als nicht möglich und es folgt wieder Löschen und Einfügen (im nächsten Feld wird sie neu versucht). Bei einer Auswahl im Feld und beim reinen Löschen bleibt es immer beim bisherigen Weg.

**Neue Regressionspunkte** (Teil 62; Test: `teil62Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.62**.
- ☐ **Voreinstellung.** „Wie bisher“ ist gewählt; Autokorrektur und Vorschläge verhalten sich überall wie in 1.0.61.
- ☐ **Autodoc-Live-Chat.** „gehz“ plus Leertaste: bei jeder Art prüfen, ob „geht “ stehen bleibt; ebenso ein Tipp auf einen Vorschlag.
- ☐ **Andere Apps.** Mit der gewählten Art in Notizen, Nachrichten und Browser: Autokorrektur und Vorschläge ersetzen richtig, kein Text fehlt oder steht doppelt.
- ☐ **Rückfall.** Wird eine Art von einer App nicht angenommen, steht trotzdem das richtige Wort im Feld.

**Grenzen:** Auf einem Gerät nicht geprüft. Ich weiß nicht, welche der drei Arten im Autodoc-Chat trägt, und auch nicht, ob die Eingabemethoden-Schnittstelle in EasyAbroad Markieren und Vorschautext überhaupt weiterreicht; deshalb ist es ein Schalter zum Ausprobieren. Hilft keine Art, liegt es im Feld oder in der Übersetzungsschicht und ist von der Tastatur aus nicht zu beheben. „Markieren“ und „Vorschautext“ lesen den Text vor dem Cursor (bis 20 000 Zeichen); bei längerem Text geht dieses Wort den bisherigen Weg. Die Arten ändern nur das Ersetzen eines Wortes, nicht das Tippen, die Leertaste („. “) oder das Löschen. Welche Art in der Praxis wirkt, steht im Protokoll (hilog, Stichwort `Eingabe`: „Ersetzen (…): fertig nach … ms“ oder der Grund des Rückfalls).

## Nachtrag: Knopf „L“ und schnelleres Markieren (Teil 63)

Im Autodoc-Live-Chat behob „Markieren und überschreiben“ (Teil 62) den Fehler, war aber langsamer und unruhiger als „Wie bisher“. Teil 63 macht daraus einen Schalter in der Werkzeugleiste und beschleunigt den Weg:
- **Knopf „L“** in der Werkzeugleiste (Pfeil „>“ links oben, zwischen Emoji und Tastaturwechsel). Blau: Wörter werden durch Markieren und Überschreiben ersetzt. Aus: wie bisher. Ein Tipp wechselt; die Wahl steht in der Einstellung „Wörter ersetzen“ (HType › Eingabe) und bleibt erhalten. War dort „Mit Pause“ oder „Vorschautext“ gewählt, ist der Knopf ebenfalls blau; ein Tipp schaltet dann auf „Wie bisher“.
- **Schneller Weg:** Wenn die Tastatur die Cursorstelle sicher kennt, liest sie den Text vor dem Cursor nicht mehr, sondern markiert sofort und fügt ein. Sicher heißt: Die Mitschrift kennt das Wort, das Feld hat die Cursorstelle gemeldet, keine eigene Eingabe wartet noch auf ihre Meldung, und die letzten 0,4 s ging kein Auftrag hinaus, dessen Meldung sich nicht zuordnen lässt (Eingabetaste, Bearbeiten, Cursorwege, ein früheres Ersetzen). Fehlt etwas davon, liest die Tastatur wie in 1.0.62.

**Neue Regressionspunkte** (Teil 63; Test: `teil63Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.63**.
- ☐ **Knopf.** Pfeil „>“ in der Leiste: Es erscheint ein Knopf mit dem Buchstaben L. Tippen färbt ihn blau, nochmal tippen schaltet ihn aus; die Wahl bleibt nach dem Schließen der Tastatur erhalten und steht auch in HType › Eingabe.
- ☐ **Aus (wie bisher).** Autokorrektur und Vorschläge verhalten sich überall wie in 1.0.61.
- ☐ **Autodoc-Live-Chat mit L.** „gehz“ plus Leertaste ergibt „geht “; Tipp auf einen Vorschlag ersetzt das Wort richtig; es ist deutlich schneller als in 1.0.62.
- ☐ **Andere Apps mit L.** Notizen, Nachrichten, Browser: Das richtige Wort steht im Feld, nichts fehlt oder steht doppelt.

**Grenzen:** Auf einem Gerät nicht geprüft. Das kurze Aufleuchten der Markierung vor dem Überschreiben bleibt möglich; es lässt sich verkleinern, nicht ganz vermeiden. Ob der schnelle Weg im Autodoc-Chat greift, hängt davon ab, ob das Feld die Cursorstelle zeitnah meldet; in trägen Feldern liest die Tastatur weiter wie in 1.0.62 (dann ohne Geschwindigkeitsgewinn, aber richtig). Im Protokoll (hilog, Stichwort `Eingabe`) steht je Wort „Ersetzen (Markieren und überschreiben): fertig nach … ms, ohne Lesen“ oder „mit Lesen des Textes“. Der Knopf zeigt den Zustand nur durch die Farbe; eine Meldung beim Umschalten gibt es nicht.

## Nachtrag: Knopf „L“ wird sofort blau (Teil 64)

In 1.0.63 wurde der Knopf „L“ beim Antippen nicht sofort blau; erst nach Schließen und erneutem Öffnen der Werkzeugleiste (Pfeil „>“) zeigte er den Zustand. Der Zustand ging als einzelner Wert an den allgemeinen Werkzeugknopf, und so übergebene Werte ziehen die Anzeige nicht nach. Teil 64 gibt dem Knopf einen eigenen Builder (`MarkReplaceButton` in `keyboard/ui/SuggestionBar.ets`), der `state.replaceMode` im Rumpf liest, wie die Vorschlagsfelder und die Sprachfelder der Leiste. Funktion und Wirkung des Knopfes (blau: Markieren und überschreiben, aus: wie bisher) sind unverändert.

**Neue Regressionspunkte** (Teil 64; Test: `teil64Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.64**.
- ☐ **Knopf sofort.** Pfeil „>“, L antippen: Er wird sofort blau; nochmal antippen: sofort wieder normal, ohne die Werkzeugleiste zu schließen.
- ☐ **Zustand bleibt.** Nach Schließen der Tastatur und im nächsten Feld hat der Knopf die zuletzt gewählte Farbe; sie stimmt mit HType › Eingabe › Wörter ersetzen überein.

**Grenzen:** Auf einem Gerät nicht geprüft; die Oberfläche läuft nicht in meiner Testumgebung, der Test prüft den Aufbau im Quelltext.

## Nachtrag: Doppel-Leertaste „. “ mit blauem L (Teil 65)

Im Live-Chat von Autodoc setzt das Feld nach dem Löschen des Leerzeichens den Cursor ans Textende; drückt man mitten im Text die Leertaste doppelt, landete das „. “ am Ende des Textes. Bei **blauem L** (Wörter ersetzen nicht „Wie bisher“) wird das Leerzeichen jetzt markiert und mit „. “ überschrieben (`doubleSpaceInPlace` in `keyboard/InputEngine.ets`); es gibt kein Löschen, nach dem der Cursor springen könnte. Die Stelle kommt ohne Lesen aus der gemeldeten Cursorstelle, wenn sie sicher ist (eigene Meldungen des laufenden Auftrags zählen dabei nicht als offen), sonst aus dem gelesenen Text, der auf ein Leerzeichen enden muss. Scheitert das Markieren oder passt der Text nicht, folgt der bisherige Weg (Löschen, dann „. “). **Mit L aus ist alles genau wie in 1.0.64:** Löschen, dann Einfügen, keine neuen Aufrufe, kein Lesen.

**Neue Regressionspunkte** (Teil 65; Test: `teil65Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.65**.
- ☐ **L aus, alle Apps.** Doppel-Leertaste am Satzende und mitten im Text verhält sich wie in 1.0.64 (auch im Autodoc-Chat: „. “ am Textende ist dort der bekannte Fehler und bleibt bei L aus).
- ☐ **L blau, Autodoc-Chat.** Mitten im Text zweimal die Leertaste: Der Punkt steht an der Cursorstelle, der Text danach bleibt.
- ☐ **L blau, andere Apps.** Doppel-Leertaste am Ende und mitten im Text ergibt wie sonst „. “ ohne Leerzeichen davor.
- ☐ **Zeichen danach.** Direkt nach „. “ getippte Zeichen stehen hinter dem Punkt.

**Grenzen:** Auf einem Gerät nicht geprüft. Die Markierung kann kurz aufleuchten. Das Markieren teilt sich mit dem Ersetzen von Wörtern die Zählung der Fehlversuche (nach drei in Folge oder einem Fehler des Feldes gilt Markieren in diesem Feld als nicht möglich, dann gilt der bisherige Weg). Auch die Arten „Mit Pause“ und „Vorschautext“ nehmen für die Doppel-Leertaste den Weg über Markieren. Im Protokoll (Stichwort `Eingabe`) steht „Ersetzen (Doppel-Leertaste markieren): fertig nach … ms, ohne Lesen“ oder „mit Lesen des Textes“.

## Nachtrag: Knopf „Passwort-Tresor“ in der Werkzeugleiste (Teil 66)

Die Werkzeugleiste (Pfeil „>“ links oben) hat einen neuen Knopf mit Schlüssel-Symbol zwischen „L“ und „Tastatur wechseln“. Er öffnet die System-App Passwort-Tresor. Die Tastatur liest dabei keine Passwörter und füllt nichts aus; für Fremd-Apps gibt es dazu keine Schnittstelle (die Schnittstelle für Auto-Fill-Anbieter ist Systemanwendungen vorbehalten). Das Ausfüllen-Fenster beim Anmelden kommt weiter vom System selbst.

**Wie es geht** (`keyboard/SystemLauncher.ets`, `keyboard/ImeController.ets`, `keyboard/KeyActions.ets`): Der Controller ruft `InputMethodExtensionContext.startAbility` (ab API 12) auf. Der Name der Seite der Tresor-App (Paket `com.huawei.hmos.passwordvault`) steht in keiner Dokumentation. Deshalb versucht die Tastatur der Reihe nach: 1. Tresor-App, Seite `com.huawei.hmos.passwordvault.MainAbility`; 2. Tresor-App, Seite `EntryAbility`; 3. Systemeinstellungen, Seite „Datenschutz und Sicherheit“ (`privacy_settings`; dort liegt laut Huawei der Eintrag „Passwort-Tresor“); 4. Startseite der Systemeinstellungen. Der erste Versuch, den das System annimmt, gilt; ein abgelehnter Versuch öffnet nichts. Ein zweiter Tipp, während noch versucht wird, startet nichts doppelt. Neue Berechtigungen braucht es nicht.

**Neue Regressionspunkte** (Teil 66; Test: `teil66Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.66**.
- ☐ **Knopf da.** Pfeil „>“: In der Werkzeugleiste steht zwischen „L“ und dem Globus ein Schlüssel; die anderen Knöpfe sind wie vorher.
- ☐ **Tresor öffnet.** Schlüssel antippen: Der Passwort-Tresor oder, wenn das nicht geht, die Systemeinstellungen („Datenschutz und Sicherheit“ oder Startseite) öffnen sich; die Tastatur geht zu.
- ☐ **Rückkehr.** Nach dem Zurückwechseln in die vorige App tippt die Tastatur normal weiter.
- ☐ **L und Tippen unverändert.** Knopf „L“, Doppel-Leertaste und Wörter ersetzen verhalten sich wie in 1.0.65.

**Grenzen:** Auf einem Gerät nicht geprüft. Offen ist, ob die Tresor-App den Aufruf einer fremden App annimmt und wie ihre Seite heißt: Die Namen der Versuche 1 und 2 sind nicht bestätigt. Die Wirkung steht im Protokoll (hilog, Stichwort `Passwort-Tresor`): „Geöffnet: …“ nennt den Versuch, der ging; „… nicht startbar (Code …)“ zeigt, was das System ablehnte. Geht auch Versuch 4 nicht, passiert beim Tippen nichts sichtbar (es gibt keine Meldung in der Tastatur). Mit `hdc shell bm dump -n com.huawei.hmos.passwordvault` lässt sich der echte Name der Seite ermitteln; er kommt dann als erster Versuch in `passwordVaultTargets()`.

## Nachtrag: Umbenennung in HType und neues App-Symbol (Teil 67)

Die Tastatur heißt jetzt **HType** (vorher „Tasta“). Geändert sind nur Namen, die du siehst: App-Name, Bezeichnung in der Liste der Tastaturen und im Auswahlfenster, Texte der Oberfläche, Kennung im Protokoll (`hilog`-Tag `HType`), Kopfzeile des Berichts, Beschreibungen der Pakete und die Dokumentation. **Unverändert** bleiben der Paketname `de.privat.tasta`, der Name des System-Ereignisses der Verbindung zwischen den Teilen, die Kennungen aller Dateiformate (`tasta-personal`, `tasta-touch`, `tasta-backup` und die übrigen), alle Dateinamen (auch `tasta-sicherung.json` und `tasta-woerterbuch.json`) und der Name der alten Einstellungsdatei. Darum ist die neue Fassung ein normales Update: Einstellungen, gelerntes Wörterbuch, Tippanpassung, Zwischenablage und Sicherungen bleiben erhalten, und alte Sicherungen lassen sich weiter einlesen. Der Ordnername des Projekts muss nicht geändert werden.

**App-Symbol:** Das Bild mit dem Schriftzug „HType“ ist als Hintergrundebene des geschichteten Symbols eingebaut (`AppScope/resources/base/media/background.png`, 1024 × 1024); die Vordergrundebene ist durchsichtig, damit sich das Bild als Ganzes zeigt. Die Ecken außerhalb des Bildes sind abgedunkelt aufgefüllt, damit die Form des Systems keine schwarzen Ecken sichtbar macht. Das Symbol in der Tastaturauswahl (`ic_subtype.png`, 192 × 192) und das Startfenster nutzen dasselbe Bild mit abgerundeten Ecken.

**Neue Regressionspunkte** (Teil 67; Test: `teil67Test`):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.67**.
- ☐ **Update statt Neuinstallation.** Das Projekt wie bisher installieren (ohne vorher zu deinstallieren): Einstellungen, eigenes Wörterbuch und Tippanpassung sind noch da.
- ☐ **Name.** Systemeinstellungen › Tastaturen und das Auswahlfenster zeigen „HType“; die App auf dem Startbildschirm heißt „HType“; keine Stelle zeigt noch „Tasta“.
- ☐ **Symbol.** Das neue Symbol erscheint auf dem Startbildschirm (Handy und Tablet, hell und dunkel) und neben dem Eintrag in der Tastaturauswahl.
- ☐ **Start-Reiter.** HType › Start meldet „HType ist die aktive Tastatur“, wenn sie gewählt ist.
- ☐ **Alte Sicherung.** Eine mit Teil 66 oder früher erstellte `tasta-sicherung.json` lässt sich einlesen.

**Grenzen:** Auf einem Gerät nicht geprüft. Zeigt das Startfenster oder die Liste noch das alte Symbol oder den alten Namen, hat das System den Zwischenspeicher nicht erneuert: Projekt bereinigen (Clean Project), neu installieren, notfalls das Gerät kurz neu starten. Die Ecken des Symbols hängen von der Maske des Systems ab; die Randlinie des Bildes kann dort leicht abweichen. Die Vordergrundebene ist leer; ein einfarbiges Symbol für Designs mit Themenfarbe gibt es nicht.

## Nachtrag: Absturz bei „Arabisch transkribiert“ (Teil 68)

**Dein Hinweis:** Wer „Arabisch transkribiert“ wählt und tippt, dem stürzt die Tastatur ab und reagiert nicht mehr.

**Was ich weiß und was nicht:** Am Rechner lässt sich der Absturz nicht nachstellen: Die Umschrift läuft mit dem echten arabischen Wörterbuch fehlerfrei (Zufallstest mit 44 000 Eingaben und 120 Wörtern durch die ganze Tastenlogik, ohne Fehler und ohne Hänger). Auf dem Telefon läuft derselbe Code ein Vielfaches langsamer. Meine Annahme: Beim ersten Tippen baut die Worterkennung (seit Teil 58) einen Suchindex über das ganze arabische Wörterbuch. Das geschah in Stücken zu je 6000 Wörtern, und am Ende wurden etwa 90 000 Einträge mit einer Vergleichsfunktion sortiert. Auf dem Telefon kann jedes dieser Stücke und vor allem das Sortieren lange genug dauern, dass das System die Tastatur als „hängt“ beendet. **Das ist eine Vermutung, am Gerät nicht bestätigt.**

**Was geändert ist** (`keyboard/lang/Arabizi.ets`, `keyboard/KeyActions.ets`):
- Der Index wird in Zeitscheiben gebaut: höchstens 10 ms Arbeit, dann 8 ms Pause für die Eingabe. Wie schnell das Telefon ist, spielt keine Rolle mehr; es dauert dann nur länger, bis die Erkennung bereit ist (bis dahin schreibt die Umschrift Buchstabe für Buchstabe und nutzt die eingebaute Wortliste).
- Das Sortieren am Ende läuft ohne Vergleichsfunktion (die Standardordnung der Zahlenfelder, im System ausgeführt). Das Ergebnis ist dasselbe.
- Die Suche im Wörterbuch für ein getipptes Wort darf höchstens etwa 40 ms dauern; danach zählt, was bis dahin gefunden ist.
- Absicherung: Wirft die Worterkennung einen Fehler, schreibt die Umschrift weiter (ohne Erkennung, die Korrektur des Wörterbuchs wirkt wie vor Teil 58). Nach drei Fehlern ruft sie die Erkennung bis zum nächsten Start der Tastatur nicht mehr auf. Jeder Fehler steht unter HType › Mehr › Entwickler in der Gruppe „Fehler und Neustarts“ (Stelle „Umschrift: Index“ oder „Umschrift: Erkennung“).
- Andere Sprachen und das Tippen mit Umschrift ohne Fehler sind unverändert; Test: `teil68Test` (19 Prüfungen), darin ein Vergleich von Index in Scheiben und am Stück (400 Stichproben).

**Neue Regressionspunkte** (Teil 68):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.68**.
- ☐ **Tippen.** „Arabisch transkribiert“ wählen und sofort tippen (zum Beispiel „shukran“ und Leertaste): Die Tastatur bleibt bedienbar, es entsteht ein arabisches Wort (kurz nach dem Start der Tastatur zunächst vielleicht Buchstabe für Buchstabe, später شكرا).
- ☐ **Dauer.** Nach etwa einer halben Minute Tippen erkennt die Leiste Wörter wie sonst (Vorschläge in arabischer Schrift).
- ☐ **Andere Sprachen.** Deutsch, Englisch und Arabisch (Buchstaben) verhalten sich wie in 1.0.67.

**Grenzen:** Auf einem Gerät nicht geprüft; ob die Vermutung stimmt, zeigt sich erst beim Tippen. Passiert es weiter, brauche ich HType › Mehr › Entwickler › „Bericht kopieren“ direkt danach (die Zeilen „Fehler und Neustarts“ und der letzte Fehler sind darin) und am besten die Angabe, ob es beim ersten Buchstaben oder erst nach einigen Wörtern geschah. Die Zeitgrenzen sind geschätzt (10 ms, 8 ms, 40 ms) und nicht am Gerät abgestimmt.

## Nachtrag: Zahlenansicht des Tablets nach dem iPad-Foto (Teil 69)

**Dein Wunsch:** Die Zahlenansicht der Tablet-Tastatur soll genau so aussehen wie auf deinem iPad-Foto, nur dass unten links der Wechsel zu den Zahlen steht und die Emoji-Taste rechts daneben (vorher umgekehrt).

**Was geändert ist** (`keyboard/layout/LayoutProvider.ets`, `keyboard/layout/KeyModel.ets`, `keyboard/ui/KeyCap.ets`, `keyboard/ui/KeyGlyph.ets`):
- Neue Zahlenansicht nur für das Tablet: Tab, Ziffern, „+“ mit „*“, Löschtaste; Rückgängig, elf Zeichen, Eingabetaste; „#+=“, zehn Zeichen mit Komma und Punkt, „#+=“. Die Zweitzeichen über den Tasten schreibt ein Wisch nach unten (wie auf den Buchstaben seit Teil 59). Die Breiten sind nach dem Foto geschätzt (Reihen zu je 13,6 Einheiten).
- Alle Zeichen, die die alte Zahlenansicht schreiben konnte, sind weiter erreichbar (als Taste, Zweitzeichen oder Alternative bei langem Druck; geprüft für Deutsch, Englisch, Arabisch und Umschrift). Im Arabischen liegt der Unterstrich beim Bindestrich.
- Neue Taste `KeyKind.UNDO` (Rückgängig, blasses Linienzeichen): **ohne Funktion.** Eine Rückgängig-Aktion für Tastaturen ist mir in der Eingabemethoden-Schnittstelle von HarmonyOS nicht bekannt (HType nutzt dort nur Alles auswählen, Ausschneiden, Kopieren, Einfügen; eine kurze Websuche brachte keinen Hinweis, im SDK selbst habe ich nicht nachgesehen). Eine echte Rückgängig-Funktion bräuchte vermutlich einen eigenen Verlauf in HType.
- Untere Reihe aller Tablet-Ebenen (Buchstaben, Zahlen, „#+=“): Ebenenwechsel, Emoji (oder „@“, „/“), Sprache, Leertaste, Ebenenwechsel, Ausblenden. Nur die Reihenfolge der beiden ersten Tasten hat sich geändert.
- Handy, zweite Symbolebene und alle Funktionen sind unverändert. Test: `teil69Test` (88 Prüfungen); `teil44Test` und `teil59Test` angepasst.

**Neue Regressionspunkte** (Teil 69):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.69**.
- ☐ **Zahlenansicht.** MatePad, „.?123“ links unten: Tab, „+“ mit „*“, blasse Rückgängig-Taste, „#+=“ links und rechts; die Zeichen und Zweitzeichen stimmen mit dem Foto überein.
- ☐ **Wischen.** Nach unten auf „€“ schreibt „¥“, auf „&“ schreibt „–“, auf „,“ schreibt „!“.
- ☐ **Unten links.** In Buchstaben, Zahlen und „#+=“ steht ganz links der Wechsel, rechts daneben Emoji; im E-Mail-Feld statt Emoji das „@“.
- ☐ **Wechsel.** „#+=“ öffnet die zweite Ebene, „123“ bringt die Zahlen zurück, „ABC“ die Buchstaben. Emoji öffnet die Emoji-Fläche.
- ☐ **Handy.** Zahlenebene und Bodenreihe wie zuvor.

**Grenzen:** Auf einem Gerät nicht geprüft. Die Rückgängig-Taste tut nichts. Die Tasten der Zahlenansicht sind schmaler als die der Buchstaben (13,6 statt 12 Einheiten), die der zweiten Ebene „#+=“ bleiben bei 12 Einheiten; beim Wechsel ändert sich die Tastenbreite also sichtbar. Die Zeichen und Symbole stehen wie überall in HType mittig in der Taste, nicht wie bei iPadOS in der unteren Ecke. Die Maße stammen aus einem schräg aufgenommenen Foto und sind Schätzungen.


## Nachtrag: Arabisches Handy-Layout nach dem iPhone-Bild (Teil 70)

**Dein Wunsch:** Das arabische Layout der Tastatur sollte nicht stimmen; es soll genau so aussehen wie auf dem Bild der iPhone-Tastatur.

**Was geändert ist** (`keyboard/lang/Arabic.ets`, `keyboard/layout/LayoutProvider.ets`, `keyboard/layout/KeyModel.ets`, `keyboard/layout/Board.ets`):
- Buchstaben: Reihe 2 endet auf „ة“ (das „ط“ ist nach unten gewandert), Reihe 3 hat neun Buchstaben „ء ظ ط ذ د ز ر و ى“ (die Harakat-Taste links ist weg). Das Tablet bekommt dieselben Buchstaben.
- Neues Feld `trailingGap` an der Taste: leerer Platz rechts neben ihr, gehört zur Trefferfläche der Taste, wird nicht gezeichnet. Damit entsteht die Lücke zwischen „ى“ und der Löschtaste; ein Tipp dort schreibt „ى“ und löscht nichts. Die Reihe misst weiter genau 10 Einheiten.
- Untere Reihe (nur Arabisch, normale Textfelder, Handy): „١٢٣“, Emoji, Leertaste, Harakat-Taste („◌ً“), Eingabetaste, Breiten 1,35 / 1,35 / 4,05 / 1,35 / 2,9 (je mal 10/11). Komma und Punkt entfallen auf dieser Seite. In E-Mail-, Adress- und privaten Feldern bleibt die bisherige Bodenreihe (ohne Emoji), auf der Zahlenseite und der Harakat-Seite ebenso.
- Deutsch, Englisch und „Arabisch transkribiert“ sind unverändert. Test: `teil70Test` (46 Prüfungen); `teil26Test` und `teil44Test` angepasst.

**Neue Regressionspunkte** (Teil 70):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.70**.
- ☐ **Buchstaben.** Arabisch: Reihen wie auf dem Bild; „ة“ am Ende von Reihe 2, „ى“ am Ende von Reihe 3, Lücke, Löschtaste.
- ☐ **Lücke.** Tipp zwischen „ى“ und Löschtaste schreibt „ى“; die Löschtaste löscht.
- ☐ **Untere Reihe.** „١٢٣“ öffnet die Zahlen (dort unten „ABC“), Emoji öffnet die Emoji-Fläche, die Taste mit dem Kreis die Harakat, Eingabe wie gewohnt.
- ☐ **Andere Felder.** Im E-Mail- und Adressfeld hat Arabisch weiter Komma und Punkt unten, kein Emoji.
- ☐ **Andere Sprachen.** Deutsch, Englisch, Umschrift wie zuvor.

**Grenzen:** Auf einem Gerät nicht geprüft. Komma und Punkt fehlen auf der arabischen Buchstabenseite (beim Bild auch), man erreicht sie über „١٢٣“. Die Leertaste zeigt weiter den Sprachnamen; das kleine „ع“ unten rechts auf der Leertaste deines Bildes habe ich nicht nachgebaut. Die Breiten der unteren Reihe sind nach dem Bild geschätzt.


## Nachtrag: Breite arabische Buchstaben in der Taste (Teil 71)

**Dein Hinweis:** Die beiden Buchstaben oben links („ض“, „ص“) passen nicht richtig in die Taste und sind nicht richtig skaliert (Bildschirmfoto der Suche im Launcher).

**Ursache:** Die Beschriftung einer Buchstabentaste hatte keine Breitenbegrenzung. Breite arabische Formen sind bei der Schriftgröße der Tasten breiter als die Taste und ragten darüber hinaus.

**Was geändert ist** (`keyboard/ui/KeyCap.ets`):
- Beschriftungen, deren erstes Zeichen im Unicode-Block „Arabisch“ liegt, bekommen die Breite der Taste minus 4 vp und die automatische Verkleinerung der Schrift (`minFontSize` auf die Hälfte, `maxFontSize` auf die bisherige Größe). Zu breite Buchstaben schrumpfen, bis sie hineinpassen; schmale bleiben unverändert groß.
- Ausrichtung mittig, Abstand für Zweitzeichen und Ausblenden beim Cursorziehen wie bisher. Die Schriftgröße kommt aus der neuen Hilfsmethode `labelSizeOf`.
- Alle anderen Beschriftungen laufen weiter über den bisherigen Zweig ohne Begrenzung. Test: `teil71Test` (17 Prüfungen).

**Neue Regressionspunkte** (Teil 71):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.71**.
- ☐ **Obere Reihe.** Arabisch: „ض“ und „ص“ liegen vollständig in ihren Tasten, mittig.
- ☐ **Übrige Buchstaben.** Wirken wie zuvor, keine zu kleinen Zeichen außer den breitesten.
- ☐ **Tablet und Zweitzeichen.** Auf dem MatePad sieht Arabisch unverändert aus (die Tasten sind breit genug).

**Grenzen:** Auf einem Gerät nicht geprüft; wie stark „ض“ und „ص“ schrumpfen, hängt von der Schrift ab (grob geschätzt etwa ein Fünftel kleiner als die Nachbarn). Wenn dir der Unterschied zu auffällig ist, kann ich stattdessen alle arabischen Buchstaben etwas kleiner machen, dann wirkt die Reihe gleichmäßiger.


## Nachtrag: Tastenwahl mit Wörterbuchwissen (Teil 72)

**Anlass:** Die Tastatur soll beim Schreiben keinen Nachteil gegenüber Gboard haben. Die Analyse zeigte, dass der Buchstabe bisher allein nach der Berührungsstelle gewählt wurde; das Wörterbuch kam erst nach dem Wort ins Spiel (Autokorrektur). Gboard wählt Tasten an Grenzen schon beim Tippen mit Sprachwissen.

**Was geändert ist:**
- Neu `keyboard/predict/KeyChoice.ets`: Für jede Buchstabentaste wird Berührungsanteil × (Erwartung des Wörterbuchs + 0,002) hoch 0,6 gerechnet. Die Erwartung kommt aus dem Wörterbuch (Wortanfang), der Zeile des Vorgängerworts, den gelernten eigenen Wörtern und bei zwei Sprachen aus dem zweiten Wörterbuch (ab zwei Buchstaben, wie bei den Vorschlägen). Ersetzt wird die getroffene Taste nur, wenn die andere Taste mindestens 3 % Berührungsanteil hat und um mehr als 1,0 (nats) besser liegt.
- `keyboard/KeyActions.ets`: `chosenKey` fragt das vor dem Eintragen; die Berührung bleibt dieselbe, gehört aber zur gewählten Taste (die Anpassung lernt so, wohin der Finger wollte). Kein Eingriff im Passwort-, Zahlen- und E-Mail-Feld, ohne Vorschläge, bei arabischer Schrift, beim Wischen und 1,5 s nach dem Löschen (wer löscht, wollte die andere Taste).
- `keyboard/predict/NextLetters.ets`: neue `mass()`, `distribution()` normiert sie (Verhalten gleich). `keyboard/touch/TouchEvidence.ets`: `positionOf` ausgeführt.
- Neuer Schalter „Intelligente Tastenwahl“ (Eingabe-Einstellungen, an) durch die ganze Einstellungskette (Teil 40).
- Tests: `teil72Test` (45 Prüfungen), `teil9Test` (Abschnitte 6e/6f mit ausgeschalteter Tastenwahl), `teil40Test` (29 Zahlen).

**Messung** (Simulation durch die echte Tastatur, 70 Sätze, Wörterbuch ohne diese Sätze; keine echten Nutzer): falsche Wörter bei ungenauem Tippen 13,3 → 7,3 %, bei normalem Tippen 2,7 → 0,8 %, bei genauem Tippen 0,5 → 0,5 %. Rechenzeit je Taste auf dem PC unter 0,2 ms.

**Neue Regressionspunkte** (Teil 72):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.72**.
- ☐ **Schalter.** Eingabe-Einstellungen: „Intelligente Tastenwahl“ ist an; aus schaltet das Verhalten ab.
- ☐ **Grenzfall.** Nach „w“ knapp neben „e“ auf „r“ tippen: es erscheint „e“.
- ☐ **Normales Tippen.** Wörter mit der Mitte der Tasten ändern sich nicht.
- ☐ **Löschen.** „e“ löschen und gleich wieder an der Grenze tippen: die getroffene Taste bleibt.
- ☐ **Eigene Namen.** Ein oft getipptes eigenes Wort (z. B. „Wrobel“) bleibt tippbar.
- ☐ **Passwortfeld.** Keine Ersetzung.

**Grenzen:** Auf einem Gerät nicht geprüft. Die Messung benutzt simulierte Finger (Gauß-Streuung), echtes Tippen kann abweichen. Ein Wort, das das Wörterbuch nicht kennt (Namen, Fachwörter), wird an Tastengrenzen eher in ein bekanntes Wort gezogen; gelernte Wörter und der Schalter sind der Ausweg. Die Tastenvorschau zeigt weiter die berührte Taste, der Buchstabe im Text kann an Grenzen davon abweichen. Ob eine Wahl „gerettet“ oder „verschlechtert“ hat, lässt sich live nicht wissen, die Zähler bleiben im Speicher.


## Nachtrag: Entscheidungslogik der Autokorrektur (Teil 73)

**Anlass:** Die Analyse der Autokorrektur zeigte drei Lücken gegenüber Gboard: Bekannte Wörter wurden nie korrigiert, auch wenn ein einziger Tippfehler (Nachbartaste, Dreher) sie in ein viel wahrscheinlicheres Wort verwandelt hat; lange Wörter mit Tippfehler blieben meist stehen, weil ihre Wahrscheinlichkeit klein ist und die feste Schwelle sie nicht erreicht; wer „fuer“, „moechte“, „strasse“ schreibt, bekam Unsinn wie „konnte“ statt „könnte“.

**Was geändert ist:**
- `keyboard/predict/Corrector.ets`: neue Funktion `Corrector.override`. Das Getippte muss im Wörterbuch stehen (mindestens drei Buchstaben). Ein Kandidat mit Kosten höchstens 0,6 (eine Nachbartaste, ein Dreher, ein doppelter Buchstabe, ein Umlaut, eine Ersatzschreibung) ersetzt es, wenn seine Bewertung (ln Wahrscheinlichkeit − λ · Kosten) die ln-Wahrscheinlichkeit des Getippten im Zusammenhang um `overrideDelta` übertrifft (normal 5, mild 7, stark 4 nats). Ein mitten im Satz groß geschriebenes Wort wird nicht durch ein klein geschriebenes ersetzt („Inn“ → „in“).
- Dieselbe Datei: lockerere Schwelle bei langen Wörtern (`relaxFrom`, `relaxSlope`, `relaxMax`): normal ab 7 Buchstaben je Buchstabe 1 nat, höchstens 6; stark ab 6; mild nie. Keine Lockerung, wenn sich Getipptes und Kandidat nur in der Endung unterscheiden (Buchstaben aus „enrstmd“, höchstens drei, Stamm mindestens vier: „Glauber“ – „Glaube“), denn das ist meist eine gebeugte Form, die dem Wörterbuch fehlt.
- Neu `keyboard/predict/Spelling.ets`: Ersatzschreibungen („ue“, „oe“, „ae“, „ss“ → „ü“, „ö“, „ä“, „ß“; höchstens vier Stellen, „qu“ nie). Für jede Schreibweise läuft eine eigene Suche mit 0,2 Aufschlag je Ersetzung (Deutsch, nicht in der Umschrift). „fuer“ → „für“, „gruesse“ → „grüße“, „Koeln“ → „Köln“.
- `keyboard/KeyActions.ets`: `isOverridable`, `overrideFor` (mit Zwischenspeicher), `withOverride`. Das Leerzeichen prüft erst unbekannte Wörter (wie bisher), dann bekannte. Die Vorschlagsleiste zeigt nach einer kurzen Pause (70 ms) das Ersatzwort in der Mitte und das Getippte in Anführungszeichen daneben; Tippen darauf behält es. Rückschritt direkt nach dem Ersetzen bringt das Original zurück und schützt es. Kein Ersetzen bei eigenen Wörtern, bei Wörtern der zweiten Sprache, im Passwort-/Zahlen-/E-Mail-Feld, bei Arabisch und mit Stufe „aus“.
- Tests: `teil73Test` (50 Prüfungen). Alle anderen Suiten laufen unverändert durch.

**Messung** (Simulation: simulierte Finger tippen 120 000 Wörter aus Sätzen, die nicht im Wörterbuch stehen; Kontext aus dem richtigen Text; keine echten Nutzer):

| Tippgenauigkeit | falsche Wörter vorher → nachher | fälschlich ersetzte richtige Wörter |
|---|---|---|
| ungenau (σ 0,30) | 12,9 → 6,9 % | 0,09 je 1000 Wörter |
| normal (σ 0,22) | 2,1 → 1,1 % | 0,12 je 1000 Wörter |
| genau (σ 0,12) | 0,30 → 0,21 % | 0,10 je 1000 Wörter |
| Englisch (σ 0,22) | 1,5 → 0,9 % | 0,18 je 1000 Wörter |

Wörter mit ü/ö/ä/ß, getippt als ue/oe/ae/ss: vorher 87 % falsch, jetzt etwa 22 % falsch. Zeit je Wort auf dem PC im Mittel 0,5 bis 1 ms.

**Neue Regressionspunkte** (Teil 73):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.73**.
- ☐ **Ersatzschreibung.** „fuer“ + Leerzeichen ergibt „für“, „moechte“ ergibt „möchte“, „Koeln“ ergibt „Köln“.
- ☐ **Bekanntes Wort.** Nach „Wie geht es dir. “ „dre“ tippen: in der Leiste steht „Der“ mit „Dre“ in Anführungszeichen; Leertaste ersetzt; Rückschritt bringt „Dre“ zurück, danach bleibt es.
- ☐ **Gewöhnliche Wörter.** „wer“, „die“, „der“, „dir“ bleiben unverändert und bekommen keine Ersatzwörter in der Leiste.
- ☐ **Lange Wörter.** „Entscheidumgen“ oder „unterschiedlicgen“ werden korrigiert.
- ☐ **Eigene Namen.** Ein unbekannter Name mit sieben oder mehr Buchstaben bleibt stehen oder lässt sich mit Rückschritt behalten.
- ☐ **Stufe „aus“ und Passwortfeld.** Nichts wird ersetzt.

**Grenzen:** Auf einem Gerät nicht geprüft; gemessen mit simulierten Fingern. Das Wörterbuch enthält noch Altlasten („Dei“, „Dre“, „fuer“, „schoen“, „strasse“ stehen als Wörter drin); Teil 74 räumt auf. Unbekannte lange Namen und Fachwörter, die sich von einem bekannten Wort nur an einer Stelle mitten im Wort unterscheiden, werden jetzt häufiger ersetzt (in der Messung bei 7 bis 9 Buchstaben rund 2 von 100 solcher Wörter, vorher 0,5); Rückschritt und Lernen sind der Ausweg. Kurze unbekannte Wörter (3 bis 4 Buchstaben, etwa Namen) werden weiter oft in ein bekanntes Wort geändert; das habe ich nicht angefasst. Die Ersatzschreibung nutzt keine Berührungspunkte (feste Kosten).


## Nachtrag: Wörterbuch bereinigt (Teil 74)

**Anlass:** Teil 73 hatte vermerkt, dass das deutsche Wörterbuch Altlasten enthält („Dei“, „Dre“, „fuer“ …). Teil 74 sollte sie beseitigen.

**Was die Untersuchung ergab:** Das Bauwerkzeug protokolliert alle Wörter, die ein mindestens 3000-mal häufigeres Nachbarwort (ein Buchstabe Unterschied) haben. 336 davon stehen noch im Wörterbuch. Von diesen ist die Mehrzahl ein echtes Wort (nickt, Gicht, Hauben, wich, warb, hakt), ein Name oder Ort (Peine, Haast, Sindh, Janke, Heine) oder eine Abkürzung (BND, ISP, DIN, DAX); ein kleiner Teil sind wirklich Fremd- oder Fehlformen (dei, det, deer, has). Nur bei 23 steht mindestens ein Drittel der Belege kleingeschrieben, alle anderen stehen im Wörterbuch fast nur großgeschrieben als Eigenname. 240 der 336 korrigiert die Prüfung bekannter Wörter aus Teil 73, wenn man sich so vertippt. Eine Sperrliste oder eine feste Verhältnis-Regel hätte echte Wörter und Namen getroffen; sie wurde nicht eingebaut.

**Der eigentliche Fehler lag auf der anderen Seite:** Der Tippfehler-Filter beim Bauen hatte 19 echte Wörter fälschlich entfernt. Beim Tippen wurden sie dann als unbekannt behandelt und in ein Nachbarwort geändert. Gemessen mit dem Wörterbuch vor und nach Teil 74 (Wort tippen, Leerzeichen): vorher wurden von 18 getippten Wörtern 9 geändert (tauch → auch, sauen → sagen, genas → genau, besehen → gesehen, lebern → Leben, jein → ein, sire → sie, Jahwe → Jahre, wirr → wir), nachher nur noch „wirr“ → „wir“ (bekanntes Wort mit doppeltem Buchstaben neben einem sehr häufigen Wort; so ist die Prüfung aus Teil 73 gebaut).

**Was geändert ist:**
- `tools/paket/bauen.mjs`: Schutzliste `DE_KEEP` (19 Wörter), die der Tippfehler-Filter nie verwirft. Neue Prüfhilfen: `--typo-log-only` (bricht nach dem Log ab), `--typo-scan-written N` (Suchbereich des Logs), `--probe a,b,c` (zeigt Anteile und Belege), das Log hat jetzt zusätzlich die Spalten Listenanteil, Schreibanteil und Listentreffer.
- `entry/src/main/resources/rawfile/dict_de.tdb` neu gebaut: 200 000 Einträge wie zuvor; 19 Wörter neu, dafür 19 der seltensten Einträge am unteren Rand (Feuilletonchef, Fichtelberg, Fierz …) nicht mehr drin; alle anderen Häufigkeiten unverändert.
- Tests: `teil74Test` (39 Prüfungen). Alle anderen Suiten laufen unverändert durch.

**Neue Regressionspunkte** (Teil 74):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.74**.
- ☐ **Zurückgeholte Wörter.** „tauch“, „sauen“, „genas“, „schone“, „bieder“ + Leerzeichen bleiben unverändert.
- ☐ **Fehleingaben.** „haast“ → „hast“, „sindh“ → „sind“, „dre“ nach Satzanfang → „Der“.
- ☐ **Namen und Abkürzungen.** „BND“, „Peine“, „Gicht“ werden nicht geändert.

**Grenzen:**
- Kleingetippte Namen, die nur großgeschrieben im Wörterbuch stehen („haren“, „welden“), zählen als bekanntes Wort. Ist der Tippfehler dazu teurer als 0,6 (zusätzlicher oder ausgelassener Buchstabe, weit entfernte Taste), bleibt er stehen: bei 95 der 336 Kandidaten. Ein sauberer Weg wäre, Wörter, die nur großgeschrieben vorkommen, mitten im Satz in Kleinschreibung als unbekannt zu behandeln; das ist eine Änderung der Entscheidungslogik, keine Wörterbuchbereinigung, und wurde nicht gemacht.
- „fuer“, „schoen“, „koenig“ und ähnliche Umschriften stehen weiter im Wörterbuch (237 Einträge mit mindestens achtmal häufigerer Umlautform, davon 120 nur mit ß; darunter Namen wie „Mueller“); Teil 73 ersetzt sie beim Tippen. Schweizer Schreibung mit „ss“ („Strasse“, „gross“) bleibt bewusst erhalten.
- Beim Tippfehler-Filter für Englisch und Arabisch habe ich nicht nach falsch verworfenen Wörtern gesucht. Bei Englisch fallen in der Probe ein paar echte, aber seltene Wörter heraus (z. B. „wack“, „snot“).
- Mit dem Wörterbuch-Grenzwert von 200 000 Einträgen ersetzen die 19 neuen Wörter die 19 seltensten.
- Auf einem Gerät nicht geprüft.

## Nachtrag: Cursor auf der Leertaste (Teil 75)

**Anlass:** Der Cursor sprang beim Wischen auf der Leertaste manchmal plötzlich ans Textende.

**Befund:** Der senkrechte Weg des Fingers wurde ab dem Start des Wischens gezählt und nur bei einer gezählten Zeile zurückgesetzt. Ein Abrutschen von etwa 26 vp (Loslassen, schräger Daumen) löste „Zeile runter“ aus; es hatte Vorrang vor den Zeichenschritten und setzte den Cursor in einzeiligen Feldern ans Textende. Der Nachbau mit dem Stand von Teil 74 zeigte das bei 28 vp Abrutschen (Wischen nach links mit 45 vp Abrutschen: eine Zeile; langes Wischen mit 70 vp: zwei Zeilen).

**Änderung:** `TouchRouter.cursorMove` setzt die senkrechte Bezugsstelle bei jedem Zeichenschritt zurück, verlangt für die erste Zeile 40 vp (danach 26 vp) und zählt senkrecht nur, wenn der Weg mindestens doppelt so weit senkrecht wie waagerecht ist. Test: `teil75Test`, 19 Prüfungen, davon 7 gegen den alten Stand fehlschlagend.

**Neue Regressionspunkte** (Teil 75):
- ☐ **Version.** HType › Mehr › Info zeigt **1.0.75**.
- ☐ **Wischen mit Abrutschen.** In einer einzeiligen Zeile (Nachrichtenfeld) nach links und rechts wischen, dabei leicht nach unten driften und loslassen: Der Cursor springt nicht ans Ende.
- ☐ **Senkrecht geht noch.** Im mehrzeiligen Feld (Notizen) Leertaste halten und gut 1,5 cm nach unten ziehen: Cursor wechselt die Zeile.

**Grenzen:** Auf einem Gerät nicht geprüft. Die Schwellen 40 vp und Faktor 2 sind Schätzwerte. Wer bewusst ans Textende will, braucht einen deutlichen senkrechten Zug.

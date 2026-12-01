# Wörterbuch-Werkzeug

`tools/paket/bauen.mjs` baut die Wörterbuchdateien `dict_de.tdb`, `dict_en.tdb` und `dict_ar.tdb` (Format TDB2 mit Dreiwort-Block), die die Tastatur aus `entry/src/main/resources/rawfile/` liest. `fetch_corpus.mjs` und `build_dict.mjs` sind der ältere Weg (TDB1, siehe unten). Alles braucht nur Node.js, keine Zusatzpakete.

## Die mitgelieferten Wörterbücher (Teil 27)

`entry/src/main/resources/rawfile/` enthält jetzt echte Wörterbücher, gebaut mit `tools/paket/bauen.mjs` (Aufruf aller drei Sprachen: `bash tools/paket/bauen_alle.sh <Datenordner>`, siehe Kopf der Datei). Du musst nichts bauen und brauchst dafür kein Node.js: App bauen, installieren, fertig.

| Datei | Einträge | Folgewörter | Dreiwort-Kontexte | Größe |
|---|---|---|---|---|
| `dict_de.tdb` | 208 000 | 485 000 | 248 000 | 23,5 MB |
| `dict_en.tdb` | 129 000 | 465 000 | 249 000 | 19,5 MB |
| `dict_ar.tdb` | 108 000 | 124 000 | 58 000 | 5,6 MB |

Quellen, je Sprache gemischt: Untertitel-Häufigkeiten (FrequencyWords, nur Wortliste mit Anzahl) für die gesprochene Alltagssprache; Sätze des Common-Voice-Projekts (Sammlungen von Nutzern, Wikipedia-Auszüge, Europarl) und Baumbanken der Universal Dependencies (GSD, HDT, EWT, PADT) für Schreibweise (Groß/Klein), Folgewörter und Wortpaare. Lizenzen: FrequencyWords-Inhalt CC BY-SA 4.0; Common-Voice-Daten CC0; GSD und EWT CC BY-SA 4.0; HDT: Annotation CC BY-SA 4.0, der Text nur für wissenschaftliche Zwecke; PADT CC BY-NC-SA 3.0. Die Datei enthält nur Wörter mit Häufigkeiten und Folgewörter, keine Sätze. **Nur für private, nicht-kommerzielle Nutzung; für HDT und PADT gelten zusätzliche Einschränkungen (siehe BUILD.md).** Ob das rechtlich für deinen Fall reicht, kann ich nicht beurteilen. Die App nennt die Quellen unter „Mehr → Info und Lizenzen“.

Was `bauen.mjs` macht: Es mischt die Häufigkeit aus den Untertiteln mit der aus den geschriebenen Quellen, wählt die häufigste Schreibweise je Wort (Haus/haus, I, Paris), lässt Rauschen weg (englische Wörter in deutschen Untertiteln, Bruchstücke wie „don“ + „'t“, Tippfehler wie „teh“ oder „thier“, die in Untertiteln vorkommen und ein hundertfach häufigeres Nachbarwort haben, bekannte Rechtschreibfehler, im Deutschen die Altschreibung „daß“ / „muß“), zählt Folgewörter (Zwei-Wort-Zusammenhänge) und die Folgewörter von Wortpaaren (Drei-Wort-Zusammenhänge, TDB2) und prüft die Datei. Die Tastatur gewichtet das Wortpaar nach seiner Belegmenge (`TRIGRAM_PRIOR`) und begrenzt Wörter, die nicht in der gespeicherten Zeile stehen, auf den Wert des seltensten gespeicherten.

Gemessen (PC, 1500 zurückgehaltene Sätze aus Alltagsquellen, die beim Bauen fehlten; Tippfehler selbst erzeugt, also eine Annäherung, kein Test mit echten Tippfehlern):

| | nächstes Wort unter den 3 | Buchstaben gespart | Tippfehler richtig / falsch / nicht korrigiert |
|---|---|---|---|
| Deutsch | 17,8 % | 51,2 % | 59 % / 7 % / 34 % |
| Englisch | 24,7 % | 53,0 % | 61 % / 7 % / 32 % |
| Arabisch | 25,8 % | 46,5 % | 53 % / 9 % / 38 % |

Das ist eine statistische Wortliste mit Zwei- und Drei-Wort-Zusammenhängen. Gboard arbeitet mit einem trainierten neuronalen Modell, das längeren Satzzusammenhang versteht und sich an den Nutzer anpasst; diesen Stand erreicht diese Lösung nicht. Das persönliche Wörterbuch der Tastatur lernt aber mit. Auf dem Gerät ungemessen: Ladezeit und Speicherbedarf der Wörterbücher (siehe README.md, Abschnitt Teil 27).

## Älterer Weg und Werkzeug im Einzelnen

Das ältere Werkzeug `fetch_corpus.mjs` (Leipzig Corpora Collection) und `build_dict.mjs build` gibt es weiter; es erzeugt Wörterbücher ohne Dreiwort-Block und ohne die Filter von oben. Wer es nutzt, schreibt damit über die mitgelieferten Dateien. Node.js (ab Version 18) braucht nur, wer neu bauen will; die Werkzeuge brauchen keine Zusatzpakete.

## Node.js

Im Terminal `node --version` eingeben. Kommt keine Versionsnummer (ab 18), von nodejs.org die LTS-Version installieren.

## Schnellweg: ein Befehl (empfohlen)

`fetch_corpus.mjs` lädt die Korpora der Leipzig Corpora Collection, holt die Satzdateien aus den Archiven und baut daraus das Wörterbuch. Im Projektordner (`C:\Users\<name>\DevEcoStudioProjects\Tasta`) in der Eingabeaufforderung oder PowerShell:

```
node tools/fetch_corpus.mjs --lang de --build
node tools/fetch_corpus.mjs --lang en --build
```

Das lädt je Sprache ein Nachrichtenkorpus mit einer Million Sätzen (je Archiv grob 50 bis 150 MB, die genaue Größe habe ich hier nicht prüfen können) und ein zweites Korpus mit 300 000 Sätzen aus Web oder Wikipedia, damit auch Alltagssprache vorkommt, nicht nur Zeitungsdeutsch. Die Archive und die zusammengesetzte Satzdatei liegen danach in `tools/corpus/` (kann nach dem Bauen gelöscht werden). Das Wörterbuch wird direkt nach `entry/src/main/resources/rawfile/dict_de.tdb` bzw. `dict_en.tdb` geschrieben. Das Bauen dauert einige Minuten und braucht bis zu 4 GB Arbeitsspeicher. Danach die App in DevEco Studio neu bauen und installieren.

Wichtige Optionen: `--news-size 300K` und `--extra-size none` für kleinere Downloads, `--min-count` und `--max-words` für Größe und Qualität des Wörterbuchs, `--file Archiv.tar.gz` (mehrfach möglich) für Archive, die man von Hand geladen hat. Die Namen der Korpora ändern sich jedes Jahr; das Werkzeug probiert die jüngsten der Reihe nach und meldet, welches es genommen hat. Findet es keines, auf https://wortschatz.uni-leipzig.de/de/download ein Archiv von Hand laden und mit `--file` übergeben. Ohne `--build` gibt es nur die Satzdatei und den fertigen Befehl für den Bau aus.

Was das bringt und was nicht: Mit etwa 150 000 Wörtern, ihren Häufigkeiten und den häufigsten Folgewörtern funktionieren Wortvervollständigung, Autokorrektur und Vorhersage des nächsten Wortes deutlich besser als mit den Platzhaltern. Das ist eine statistische Wortliste mit Zwei-Wort-Zusammenhängen. Gboard arbeitet mit einem trainierten neuronalen Modell, das sich zudem an die Eingaben des Nutzers anpasst; diesen Stand erreicht eine Wortliste nicht. Das persönliche Wörterbuch der Tastatur lernt aber mit.

Zeitverhalten (gemessen auf einem PC; auf dem Handy wird es langsamer sein, nicht am Gerät gemessen): Mit den mitgelieferten Wörterbüchern lädt der PC alle drei zusammen in rund 1,3 s, Vorschläge brauchen 0,04 ms je Anfrage, Autokorrektur im Mittel 1,6 ms (Deutsch) bis 6,6 ms (Arabisch).

## Echte Daten von Hand bauen (Leipzig Corpora Collection)

1. Auf https://wortschatz.uni-leipzig.de/de/download (Deutsch) und die englische Seite gehen und je einen Nachrichten- oder Web-Korpus mit mindestens 300 000 Sätzen laden, zum Beispiel `deu_news_…_1M` und `eng_news_…_1M`. Die Archive enthalten unter anderem eine Satzdatei (der Name endet auf `sentences.txt`, Zeilen `Nummer<Tab>Satz`) und eine Wortliste (`words.txt`).
2. Entpacken, dann je Sprache:

   ```
   node tools/build_dict.mjs build --lang de --sentences <deutsche-Satzdatei>.txt --out entry/src/main/resources/rawfile/dict_de.tdb --min-count 5 --max-words 150000
   node tools/build_dict.mjs build --lang en --sentences <englische-Satzdatei>.txt --out entry/src/main/resources/rawfile/dict_en.tdb --min-count 5 --max-words 100000
   ```

   Aus den Sätzen werden Wörter (mit genauer Groß-/Kleinschreibung), ihre Häufigkeit und die Folgewörter jedes Wortes gezählt, auch die ersten Wörter eines Satzes. Bei einer Million Sätze braucht das etwa eine Minute und einige hundert Megabyte Arbeitsspeicher (bei Bedarf `node --max-old-space-size=4096 tools/build_dict.mjs …`).
3. Prüfen: `node tools/build_dict.mjs info entry/src/main/resources/rawfile/dict_de.tdb` zeigt Größe, häufigste Einträge und die häufigsten Satzanfänge. `lookup dict_de.tdb Mor --prev guten` zeigt, was die Tastatur nach „guten Mor“ vorschlagen würde.
4. Die App neu bauen und installieren.

Lizenz: Die Korpora der Leipzig Corpora Collection stehen laut ihrer Nutzungsbedingungen (https://wortschatz.uni-leipzig.de/en/usage) unter CC BY; die Quelle ist zu nennen: *Leipzig Corpora Collection (Jahr): Beschreibung des Korpus. Dataset. https://corpora.uni-leipzig.de*. Im Info-Bereich der App (Phase 5) gehört dieser Hinweis hinein. Nutzungsbedingungen vor dem Laden selbst lesen; ich kann sie nicht für dich bewerten.

Alternative nur für Wortlisten: Hermit Daves `FrequencyWords` (https://github.com/hermitdave/FrequencyWords, Untertitel-Häufigkeiten, Inhalt unter CC BY-SA 4.0 – das Wörterbuch wäre dann eine Bearbeitung unter derselben Lizenz). Format `Wort Anzahl`, Aufruf mit `--words de_50k.txt`. Folgewörter fehlen dabei; sie kann man mit `--sentences` aus einem Satzkorpus ergänzen (die Wörter kommen dann aus `--words`, die Folgewörter aus den Sätzen).

## Alle Optionen

```
build --lang <de|en> --out <Datei.tdb> [Quellen] [Optionen]
  --ranked <Datei>     Wörter in Rangfolge (häufigstes zuerst), Häufigkeit nach Zipf (Platzhalter)
  --words <Datei>      "Wort Anzahl" oder Leipzig "Nummer Wort Anzahl"
  --sentences <Datei>  ein Satz je Zeile (auch Leipzig "Nummer<Tab>Satz")
  --bigrams <Datei>    "vorher: nachher1 nachher2 …" (Rangfolge) oder "vorher<Tab>nachher<Tab>Gewicht"; "^" = Satzanfang
  --min-count N        seltene Wörter weglassen (Standard 3)
  --max-words N        höchstens so viele Einträge (Standard 200000)
  --row-size N         Folgewörter je Vorgänger (Standard 16), --start-row-size N für den Satzanfang (32)
  --max-rows N         Vorgänger mit Folgewörtern (Standard 40000)
  --keep-single a,i    erlaubte Einbuchstaben-Wörter (Standard: englisch a,i; sonst keine)
info <Datei.tdb>
lookup <Datei.tdb> <Präfix> [--prev <Wort>]
```

Wörter bestehen nur aus Buchstaben und inneren Apostrophen (`don't`); Wörter mit Ziffern, Bindestrich oder Sonderzeichen werden verworfen. Gleiche Wörter in verschiedener Schreibweise (`Morgen`, `morgen`) bleiben getrennte Einträge: So kann die Tastatur nach „Guten“ das großgeschriebene „Morgen“ vorschlagen und nach „bis“ das kleingeschriebene.

## Format TDB1 (Kurzfassung)

Alles in Little Endian, Abschnitte auf vier Byte ausgerichtet. Kopf von 72 Byte: Kennung `TDB1`, Version 1, Zahl der Einträge, Summe der Häufigkeiten, Zahl der Folgewörter, Lage und Länge der Abschnitte, Dateilänge, Sprachkürzel. Abschnitte: Schlüssel (klein geschrieben, UTF-8, mit Zeilenumbruch, sortiert), Schreibweise je Eintrag (0 wie Schlüssel, 1 erster Buchstabe groß, 2 ganz groß, 3 Sonderschreibweise im Abschnitt „Sonderfälle“), Häufigkeiten (u32), Zeilenanfänge der Folgewörter (u32, Eintrag n ist der Satzanfang), Zeilensummen (u32), Folgewörter (u32 Eintragsnummern) und Zählungen (u32). Die Folgewörter jeder Zeile stehen nach Zählung absteigend.

## Emoji-Datei (Teil 16)

`build_emoji.py` erzeugt `entry/src/main/resources/rawfile/emoji_de.txt`. Es braucht Python 3 mit PyGObject (`gi`) und die beiden GTK-3-Ressourcen `de.data` und `en.data`, die man mit `gresource extract` aus der GTK-Bibliothek holt (Beispiel für Linux: `gresource extract /usr/lib/x86_64-linux-gnu/libgtk-3.so.0 /org/gtk/libgtk/emoji/de.data > de.data`, entsprechend für `en.data`). Aufruf:

```
python3 tools/build_emoji.py de.data en.data entry/src/main/resources/rawfile/emoji_de.txt
```

Das Skript schneidet bei Unicode/Emoji 15.0 ab, ergänzt den Variantenselektor U+FE0F bei Emoji, die ohne ihn als Text erscheinen würden, ersetzt Hauttöne durch den Platzhalter `~` und sortiert nach Kategorie. Die Datei hat eine Kopfzeile `#tasta-emoji<Tab>1<Tab>unicode=15.0<Tab>Anzahl`; die Tastatur lehnt Dateien mit anderer Kennung ab.

Lizenz: Die Namen und Stichwörter stammen aus dem Unicode-CLDR-Projekt (Unicode License Agreement, https://www.unicode.org/license.txt) in der Fassung, die GTK mitliefert (LGPL-2.1+ für GTK selbst). Die Lizenzangabe gehört in den Info-Bereich der App.

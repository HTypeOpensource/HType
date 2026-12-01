#!/bin/bash
# Baut die drei Wörterbücher (de, en, ar) so, wie sie in der App liegen.
#
# Aufruf:  bash tools/paket/bauen_alle.sh <Datenordner> [Zielordner]
#
# Der Datenordner enthält Kopien dieser öffentlichen Git-Projekte nebeneinander:
#   frequencywords/   https://github.com/hermitdave/FrequencyWords        (Datei content/2018/<sprache>/<sprache>_full.txt)
#   cv/               https://github.com/common-voice/common-voice        (Sätze unter server/data/<sprache>/)
#   UD_German-GSD, UD_German-HDT, UD_English-EWT, UD_Arabic-PADT          (Universal Dependencies, github.com/UniversalDependencies)
# Weitere Argumente ab der dritten Stelle gehen an jeden Bau. Zielordner: Standard entry/src/main/resources/rawfile. Braucht Node.js 18 oder neuer; Deutsch dauert einige Minuten
# und braucht gut 3 GB freien Arbeitsspeicher (--max-old-space-size unten bei Bedarf anpassen).
#
# Mit "--holdout 30 --holdout-out Datei.txt" als weiteren Argumenten entsteht ein Wörterbuch ohne jeden 30. Satz und die
# zurückgehaltene Satzdatei zur Messung; "--report" und "--typo-log Datei.txt" zeigen Auswahl und verworfene Tippfehler.
set -e
DATA=${1:?Datenordner angeben}
OUT=${2:-entry/src/main/resources/rawfile}
FW=$DATA/frequencywords/content/2018
CV=$DATA/cv/server/data
UD=$DATA
BAUEN="node --max-old-space-size=6500 tools/paket/bauen.mjs"
EXTRA=("${@:3}")

$BAUEN --lang de --out "$OUT/dict_de.tdb" --list "$FW/de/de_full.txt" --list-weight 0.6 --foreign "$FW/en/en_full.txt" \
  --text "alltag:0.30:$CV/de/sentence-collector.txt,$CV/de/jf99.txt,$CV/de/jf99-batch01.txt,$CV/de/jf99-batch02.txt,$CV/de/jf99-batch03.txt,$CV/de/jf99-batch04.txt,$CV/de/est31.txt,$CV/de/DonHege.txt" \
  --text "wiki:0.25:$CV/de/wiki.de.txt,$CV/de/wiki.de.rerun-2022-01.txt,$CV/de/wiki.de.rerun-2022-08.txt" \
  --text "europarl:0.10:$CV/de/europarl-v7-de.txt" \
  --conllu "hdt:0.20:$UD/UD_German-HDT/de_hdt-ud-train-a-1.conllu,$UD/UD_German-HDT/de_hdt-ud-train-a-2.conllu,$UD/UD_German-HDT/de_hdt-ud-train-b-1.conllu,$UD/UD_German-HDT/de_hdt-ud-train-b-2.conllu,$UD/UD_German-HDT/de_hdt-ud-dev.conllu" \
  --conllu "gsd:0.15:$UD/UD_German-GSD/de_gsd-ud-train.conllu,$UD/UD_German-GSD/de_gsd-ud-dev.conllu,$UD/UD_German-GSD/de_gsd-ud-test.conllu" \
  "${EXTRA[@]}"

$BAUEN --lang en --out "$OUT/dict_en.tdb" --list "$FW/en/en_full.txt" --list-weight 0.55 --foreign "$FW/de/de_full.txt" --max-words 150000 \
  --text "alltag:0.30:$CV/en/sentence-collector.txt,$CV/en/jf99.txt,$CV/en/harvsents.txt,$CV/en/ajaydee.txt,$CV/en/DNGros.txt,$CV/en/elleo.txt,$CV/en/est31.txt,$CV/en/pro.gadget.txt,$CV/en/reinhart1010.txt,$CV/en/bavencope.txt,$CV/en/mlennox.txt,$CV/en/james_fortune.txt,$CV/en/thehowl.txt,$CV/en/tlcoles.txt,$CV/en/kieran_drew.txt" \
  --text "wiki:0.30:$CV/en/wiki.en.txt,$CV/en/wiki.en.rerun-2021-11.txt" \
  --conllu "ewt:0.40:$UD/UD_English-EWT/en_ewt-ud-train.conllu,$UD/UD_English-EWT/en_ewt-ud-dev.conllu,$UD/UD_English-EWT/en_ewt-ud-test.conllu" \
  "${EXTRA[@]}"

$BAUEN --lang ar --out "$OUT/dict_ar.tdb" --list "$FW/ar/ar_full.txt" --list-weight 0.7 --max-words 150000 --min-sub 25 --min-sub-alone 60 --tri-contexts 60000 \
  --text "alltag:0.5:$CV/ar/sentence-collector.txt" \
  --conllu "padt:0.5:$UD/UD_Arabic-PADT/ar_padt-ud-train.conllu,$UD/UD_Arabic-PADT/ar_padt-ud-dev.conllu,$UD/UD_Arabic-PADT/ar_padt-ud-test.conllu" \
  "${EXTRA[@]}"

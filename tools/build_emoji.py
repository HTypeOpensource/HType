#!/usr/bin/env python3
"""
Baut emoji_de.txt, die Emoji-Datei der Tastatur (entry/src/main/resources/rawfile/emoji_de.txt).

Quelle sind die Emoji-Tabellen von GTK 3 (deutsch und englisch). Sie enthalten je Emoji die Zeichenfolge, den
Namen und die Suchwörter aus den Annotationen des Unicode CLDR (Unicode License). Die Tabellen liegen als
GResource in der GTK-Bibliothek; auf einem Linux-Rechner mit GTK 3 holt man sie so heraus:

    gresource extract /usr/lib/x86_64-linux-gnu/libgtk-3.so.0 /org/gtk/libgtk/emoji/de.data > de.data
    gresource extract /usr/lib/x86_64-linux-gnu/libgtk-3.so.0 /org/gtk/libgtk/emoji/en.data > en.data

Aufruf (Python 3 mit PyGObject, das GLib bereitstellt):

    python3 tools/build_emoji.py de.data en.data entry/src/main/resources/rawfile/emoji_de.txt

Die fertige Datei liegt dem Projekt bei; dieses Skript wird nur gebraucht, wenn sie neu entstehen soll.

Was das Skript tut:
- Es behält nur Emoji bis Unicode 15.0 (Emoji 15.0). Welche Emoji-Version der Systemfont des Geräts kennt, ist
  unbekannt; neuere Zeichen würden als Kästchen erscheinen. Dazu fallen alle Zeichen weg, die in Unicode 15.0
  noch nicht vergeben sind, und die Sequenzen aus Emoji 15.1 (Phönix, Limette, Kette, Kopfschütteln, Familien mit
  Erwachsenem und Kind, Gehen/Laufen nach rechts).
- Die Zeichen für Hautfarben (Komponenten) fallen weg. Emoji, die Hauttöne kennen, stehen einmal mit der
  Grundform und einer Vorlage, in der „~“ die Stelle des Hautton-Zeichens ist.
- Die Grundform ist voll qualifiziert: Zeichen, die ohne Variantenselektor als Text erschienen (❤, ☺, ✈ …),
  bekommen U+FE0F. In der Vorlage steht er nicht vor dem Hautton-Zeichen.
- Die Kategorien sind: 0 Smileys, 1 Menschen, 2 Natur, 3 Essen, 4 Reisen, 5 Aktivitäten, 6 Objekte, 7 Symbole,
  8 Flaggen.
- Suchwörter sind klein geschrieben und ohne Umlaute und Akzente (ä wird a, ß wird ss). Die Tastatur macht
  dasselbe mit der Eingabe (siehe EmojiText.ets, fold).

Zeilenformat (Tabulatoren):  Kategorie, Grundform, Vorlage, Name, Namenswörter, weitere Suchwörter
"""
import sys
import unicodedata

import gi

gi.require_version('GLib', '2.0')
from gi.repository import GLib  # noqa: E402

FORMAT_LINE = '#tasta-emoji\t1\tunicode=15.0'
ZWJ = 0x200D
VS16 = 0xFE0F
MODIFIERS = {0x1F3FB, 0x1F3FC, 0x1F3FD, 0x1F3FE, 0x1F3FF}
# GTK-Gruppe -> Kategorie der Tastatur (Gruppe 2 sind die Komponenten und entfällt).
GROUPS = {0: 0, 1: 1, 3: 2, 4: 3, 5: 4, 6: 5, 7: 6, 8: 7, 9: 8}
# Zeichen, die als Emoji gelten, aber ohne Variantenselektor VS16 (U+FE0F) als Text gezeichnet würden
# (Unicode 15.0, emoji-data.txt: Emoji=Yes, Emoji_Presentation=No; ohne die ASCII-Zeichen der Tastenkappen).
# GTK speichert viele davon ohne Selektor; die Tastatur fügt Emoji in der voll qualifizierten Form ein.
TEXT_DEFAULT = {
    0xA9, 0xAE, 0x203C, 0x2049, 0x2122, 0x2139, 0x2194, 0x2195,
    0x2196, 0x2197, 0x2198, 0x2199, 0x21A9, 0x21AA, 0x2328, 0x23CF,
    0x23ED, 0x23EE, 0x23EF, 0x23F1, 0x23F2, 0x23F8, 0x23F9, 0x23FA,
    0x24C2, 0x25AA, 0x25AB, 0x25B6, 0x25C0, 0x25FB, 0x25FC, 0x2600,
    0x2601, 0x2602, 0x2603, 0x2604, 0x260E, 0x2611, 0x2618, 0x261D,
    0x2620, 0x2622, 0x2623, 0x2626, 0x262A, 0x262E, 0x262F, 0x2638,
    0x2639, 0x263A, 0x2640, 0x2642, 0x265F, 0x2660, 0x2663, 0x2665,
    0x2666, 0x2668, 0x267B, 0x267E, 0x2692, 0x2694, 0x2695, 0x2696,
    0x2697, 0x2699, 0x269B, 0x269C, 0x26A0, 0x26A7, 0x26B0, 0x26B1,
    0x26C8, 0x26CF, 0x26D1, 0x26D3, 0x26E9, 0x26F0, 0x26F1, 0x26F4,
    0x26F7, 0x26F8, 0x26F9, 0x2702, 0x2708, 0x2709, 0x270C, 0x270D,
    0x270F, 0x2712, 0x2714, 0x2716, 0x271D, 0x2721, 0x2733, 0x2734,
    0x2744, 0x2747, 0x2763, 0x2764, 0x27A1, 0x2934, 0x2935, 0x2B05,
    0x2B06, 0x2B07, 0x3030, 0x303D, 0x3297, 0x3299, 0x1F170, 0x1F171,
    0x1F17E, 0x1F17F, 0x1F202, 0x1F237, 0x1F321, 0x1F324, 0x1F325, 0x1F326,
    0x1F327, 0x1F328, 0x1F329, 0x1F32A, 0x1F32B, 0x1F32C, 0x1F336, 0x1F37D,
    0x1F396, 0x1F397, 0x1F399, 0x1F39A, 0x1F39B, 0x1F39E, 0x1F39F, 0x1F3CB,
    0x1F3CC, 0x1F3CD, 0x1F3CE, 0x1F3D4, 0x1F3D5, 0x1F3D6, 0x1F3D7, 0x1F3D8,
    0x1F3D9, 0x1F3DA, 0x1F3DB, 0x1F3DC, 0x1F3DD, 0x1F3DE, 0x1F3DF, 0x1F3F3,
    0x1F3F5, 0x1F3F7, 0x1F43F, 0x1F441, 0x1F4FD, 0x1F549, 0x1F54A, 0x1F56F,
    0x1F570, 0x1F573, 0x1F574, 0x1F575, 0x1F576, 0x1F577, 0x1F578, 0x1F579,
    0x1F587, 0x1F58A, 0x1F58B, 0x1F58C, 0x1F58D, 0x1F590, 0x1F5A5, 0x1F5A8,
    0x1F5B1, 0x1F5B2, 0x1F5BC, 0x1F5C2, 0x1F5C3, 0x1F5C4, 0x1F5D1, 0x1F5D2,
    0x1F5D3, 0x1F5DC, 0x1F5DD, 0x1F5DE, 0x1F5E1, 0x1F5E3, 0x1F5E8, 0x1F5EF,
    0x1F5F3, 0x1F5FA, 0x1F6CB, 0x1F6CD, 0x1F6CE, 0x1F6CF, 0x1F6E0, 0x1F6E1,
    0x1F6E2, 0x1F6E3, 0x1F6E4, 0x1F6E5, 0x1F6E9, 0x1F6F0, 0x1F6F3
}
SPECIAL = {'ß': 'ss', 'æ': 'ae', 'œ': 'oe', 'ø': 'o', 'ł': 'l', 'đ': 'd', 'ð': 'd', 'þ': 'th'}


def load(path):
    with open(path, 'rb') as handle:
        data = handle.read()
    value = GLib.Variant.new_from_bytes(GLib.VariantType.new('a(ausasu)'), GLib.Bytes.new(data), False)
    return [value.get_child_value(i).unpack() for i in range(value.n_children())]


def fold(text):
    text = text.lower()
    out = []
    for ch in text:
        if ch in SPECIAL:
            out.append(SPECIAL[ch])
            continue
        for part in unicodedata.normalize('NFD', ch):
            if unicodedata.category(part) != 'Mn':
                out.append(part)
    return ''.join(out)


def words(text):
    result = []
    current = []
    for ch in fold(text):
        if ('a' <= ch <= 'z') or ('0' <= ch <= '9'):
            current.append(ch)
        elif current:
            result.append(''.join(current))
            current = []
    if current:
        result.append(''.join(current))
    return result


def unique(items, seen):
    out = []
    for item in items:
        if item not in seen:
            seen.add(item)
            out.append(item)
    return out


def contains(seq, part):
    n = len(part)
    return any(seq[i:i + n] == part for i in range(len(seq) - n + 1))


def qualify(cps):
    """Grundform (voll qualifiziert) und Vorlage („~“ = Platz des Hautton-Zeichens) einer Zeichenfolge."""
    base = []
    template = []
    for i, c in enumerate(cps):
        following = cps[i + 1] if i + 1 < len(cps) else None
        if c == 0:
            template.append('~')
            continue
        base.append(c)
        template.append(chr(c))
        if c in TEXT_DEFAULT and following != VS16:
            base.append(VS16)
            if following != 0:
                # Vor einem Hautton-Zeichen steht kein Selektor; nur die Grundform bekommt ihn.
                template.append(chr(VS16))
    return base, ''.join(template)


def newer_than_15_0(cps):
    if any(c != 0 and unicodedata.category(chr(c)) == 'Cn' for c in cps):
        return True
    if len(cps) >= 3 and cps[-3:] == [ZWJ, 0x27A1, VS16]:
        return True
    parts = (
        [0x1F426, ZWJ, 0x1F525], [0x1F34B, ZWJ, 0x1F7E9], [0x1F344, ZWJ, 0x1F7EB], [0x26D3, VS16, ZWJ, 0x1F4A5],
        [0x1F642, ZWJ, 0x2194, VS16], [0x1F642, ZWJ, 0x2195, VS16])
    if any(contains(cps, part) for part in parts):
        return True
    return 0x1F9D1 in cps and 0x1F9D2 in cps


def main():
    if len(sys.argv) != 4:
        print(__doc__)
        return 2
    german = load(sys.argv[1])
    english = {tuple(row[0]): row for row in load(sys.argv[2])}
    lines = []
    dropped = []
    seen_bases = set()
    for cps, name, keywords, group in german:
        cps = list(cps)
        if group not in GROUPS or cps == [0]:
            continue
        if newer_than_15_0(cps):
            dropped.append(name)
            continue
        tonable = 0 in cps
        base, template = qualify(cps)
        base_text = ''.join(chr(c) for c in base)
        if base_text in seen_bases:
            continue
        seen_bases.add(base_text)
        english_row = english.get(tuple(cps))
        seen = set()
        name_words = unique(words(name), seen)
        if english_row is not None:
            name_words += unique(words(english_row[1]), seen)
        extra = []
        for word_list in (keywords, english_row[2] if english_row is not None else []):
            for keyword in word_list:
                extra += unique(words(keyword), seen)
        lines.append('\t'.join([
            str(GROUPS[group]), base_text, template if tonable else '', name.replace('\t', ' '),
            ' '.join(name_words), ' '.join(extra)]))
    with open(sys.argv[3], 'w', encoding='utf-8', newline='\n') as handle:
        handle.write(FORMAT_LINE + '\t' + str(len(lines)) + '\n')
        handle.write('\n'.join(lines) + '\n')
    print('Einträge:', len(lines), ' ausgelassen (neuer als Unicode 15.0):', len(dropped))
    print('Ausgelassen:', ', '.join(dropped))
    return 0


if __name__ == '__main__':
    sys.exit(main())

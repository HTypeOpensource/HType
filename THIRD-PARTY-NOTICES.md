# Third-party notices

The HType source code is under the MIT License (see `LICENSE`). The following parts are not covered by it.

## Emoji names and keywords (included)

`entry/src/main/resources/rawfile/emoji_de.txt` contains German and English emoji names and search keywords. They come from the
annotations of the Unicode CLDR project, taken from the GTK 3 resources (see `tools/build_emoji.py`). They are distributed under
the Unicode License v3:

```
UNICODE LICENSE V3

COPYRIGHT AND PERMISSION NOTICE

Copyright © 2004-2025 Unicode, Inc.

NOTICE TO USER: Carefully read the following legal agreement. BY
DOWNLOADING, INSTALLING, COPYING OR OTHERWISE USING DATA FILES, AND/OR
SOFTWARE, YOU UNEQUIVOCALLY ACCEPT, AND AGREE TO BE BOUND BY, ALL OF THE
TERMS AND CONDITIONS OF THIS AGREEMENT. IF YOU DO NOT AGREE, DO NOT
DOWNLOAD, INSTALL, COPY, DISTRIBUTE OR USE THE DATA FILES OR SOFTWARE.

Permission is hereby granted, free of charge, to any person obtaining a
copy of data files and any associated documentation (the "Data Files") or
software and any associated documentation (the "Software") to deal in the
Data Files or Software without restriction, including without limitation
the rights to use, copy, modify, merge, publish, distribute, and/or sell
copies of the Data Files or Software, and to permit persons to whom the
Data Files or Software are furnished to do so, provided that either (a)
this copyright and permission notice appear with all copies of the Data
Files or Software, or (b) this copyright and permission notice appear in
associated Documentation.

THE DATA FILES AND SOFTWARE ARE PROVIDED "AS IS", WITHOUT WARRANTY OF ANY
KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT OF
THIRD PARTY RIGHTS.

IN NO EVENT SHALL THE COPYRIGHT HOLDER OR HOLDERS INCLUDED IN THIS NOTICE
BE LIABLE FOR ANY CLAIM, OR ANY SPECIAL INDIRECT OR CONSEQUENTIAL DAMAGES,
OR ANY DAMAGES WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS,
WHETHER IN AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION,
ARISING OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THE DATA
FILES OR SOFTWARE.

Except as contained in this notice, the name of a copyright holder shall
not be used in advertising or otherwise to promote the sale, use or other
dealings in these Data Files or Software without prior written
authorization of the copyright holder.

SPDX-License-Identifier: Unicode-3.0
```

## Dictionary data (not included)

The prebuilt dictionaries (`dict_de.tdb`, `dict_en.tdb`, `dict_ar.tdb`) are not part of this repository. You build them yourself
from public data, see `BUILD.md`. The MIT License of this repository does not apply to the source data or to the dictionaries
you build from it. Their licenses are:

| Data | License |
| --- | --- |
| FrequencyWords (Hermit Dave), subtitle word frequencies | CC BY-SA 4.0 |
| Common Voice (Mozilla), sentences | CC0 |
| Universal Dependencies German-GSD, English-EWT | CC BY-SA 4.0 |
| Universal Dependencies German-HDT | annotation CC BY-SA 4.0, text for scientific use only |
| Universal Dependencies Arabic-PADT | CC BY-NC-SA 3.0 |

Read the licenses yourself before you use or share dictionaries you have built. The maintainer cannot judge your case.

## System fonts and symbols (not included)

The app uses the fonts and symbols of the system (HarmonyOS Sans, HarmonyOS Symbol). HType ships no font of its own.

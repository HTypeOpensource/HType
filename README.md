# HType

A hobby on-screen keyboard (input method) for HarmonyOS, written in ArkTS (strict mode, State Management V2, stage model).
Phone and tablet layouts. Minimum API 23 (HarmonyOS 6.1.0).

**Status:** hobby project, no warranty, no support promise. I tested it only on one Huawei phone (HarmonyOS 7) and a MatePad
Pro 12.2, with debug builds. It is not on AppGallery. Much of the code was written with an AI assistant (Claude) and tested on my own devices.

<!--
Add screenshots and the demo video here, for example:
![HType on the tablet](docs/screenshot-tablet.png)
![HType on the phone](docs/screenshot-phone.png)
Put the files in a folder `docs/` and commit them.
-->

## Features

- **Languages:** German (QWERTZ), English (QWERTY), Arabic, and an Arabic transliteration mode (Latin keys, Arabic output).
  Suggestions, autocorrect and swipe typing follow the language of the last words you wrote.
- **Prediction and correction:** three suggestions in the bar, next-word prediction, autocorrect (off, mild, normal, strong),
  German compound words, a personal dictionary you can manage in the app.
- **Touch model:** HType learns where your finger hits each key and uses that for correction and suggestions.
- **Swipe typing** with a trail and the best word inserted with a space, undo with backspace.
- **Text editing:** move the cursor by swiping or holding the space bar, edit panel with arrows, selection, select all, cut,
  copy, paste.
- **Clipboard history** (20 entries, pin, auto-delete after one hour) and an **emoji panel** with search (German and English
  names), skin tones and recent emoji.
- **Appearance:** automatic, light or dark, glass strength, accent color, one-handed mode (phone), haptics and key sound in
  three levels.
- **Settings app** in the style of HarmonyOS 6 (Harmony Design System: `HdsNavigation`, floating `HdsTabs`), with backup,
  restore and deletion of all personal data.

## Privacy

Everything stays on the device. HType declares only two permissions, `ohos.permission.VIBRATE` and
`ohos.permission.READ_PASTEBOARD`; there is no network permission, and typed text is never written to the log. In password,
number, e-mail and web address fields there are no word suggestions, no correction and no learning.

## Build

See [BUILD.md](BUILD.md). Short version: open the folder in DevEco Studio (HarmonyOS SDK API 23 or newer), sign the project with
your own debug signature, run the `entry` module on a device, then switch HType on in the system input method settings.

**The dictionaries are not part of this repository.** Without them the keyboard starts and types normally, but there is no
word prediction, no autocorrect, no swipe typing and no smart key choice. A script builds them from public data, step by step
in [BUILD.md](BUILD.md) (about 10 minutes, Git and Node.js needed). The source data has mixed licenses, so please read
[THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) first.

If you use an AI coding assistant, you can give it `BUILD.md` and this folder and ask it to walk you through the dictionary
build.

## Signing and installing

An unsigned HAP cannot be installed. A debug signature is bound to your device, so a HAP signed by someone else will not
install on your phone: build it yourself. Details and caveats (certificate validity, package name) are in
[BUILD.md](BUILD.md), section 3.

## Documentation

Most of the documentation is in German: [README.de.md](README.de.md) (design, parts 1 to 75, limits),
[ABSCHLUSS.md](ABSCHLUSS.md) (regression checklist, known limits, maintenance) and `tools/README.md` (dictionary build).
`BUILD.md` is in English.

## License

The source code is under the [MIT License](LICENSE). Third-party data (emoji names, source data for the dictionaries) has its
own licenses, see [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).

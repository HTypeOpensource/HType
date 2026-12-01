# HType – build notes

HType is a private hobby keyboard (input method) for HarmonyOS, written in ArkTS (strict mode, State Management V2, stage model).
Minimum API 23 (HarmonyOS 6.1.0). Tested only on one Huawei phone (HarmonyOS 7) and a MatePad Pro 12.2, in debug builds.
Most documentation in this repository (README.de.md, ABSCHLUSS.md, tools/README.md) is in German; README.md is a short English overview.

## 1. Open and build

1. Install DevEco Studio with the HarmonyOS SDK for API 23 (6.1.0) or newer.
2. Open this folder as a project. If DevEco complains about `modelVersion`, hvigor or the SDK version, adjust
   `build-profile.json5`, `oh-package.json5` and `hvigor/hvigor-config.json5` to your installation.
3. Sign the project (see section 3), then run the `entry` module on a device.
4. After installing, switch the keyboard on in the system settings under the input methods and select HType.

## 2. Dictionaries (build them yourself)

The prebuilt dictionaries (`dict_de.tdb`, `dict_en.tdb`, `dict_ar.tdb`) are not part of this repository, because the source
data is under mixed licenses (see below). Without them the keyboard still starts and types normally, but there is no word
prediction, no autocorrect, no swipe typing and no smart key choice. A script builds them from public data.

You need: Git, Node.js 18 or newer, about 1 GB of disk space for the data, at least 3 GB of free RAM (the script allows up to
6.5 GB) and roughly 10 minutes. The script is a bash script; on Windows run it in Git Bash or WSL (not tested on Windows).

Put the data next to the project, not inside it:

```
mkdir ../hype-data && cd ../hype-data
git clone --depth 1 --filter=blob:none --sparse https://github.com/hermitdave/FrequencyWords frequencywords
git -C frequencywords sparse-checkout set content/2018/de content/2018/en content/2018/ar
git clone --depth 1 --filter=blob:none --sparse https://github.com/common-voice/common-voice cv
git -C cv sparse-checkout set server/data/de server/data/en server/data/ar
git clone --depth 1 https://github.com/UniversalDependencies/UD_German-GSD
git clone --depth 1 https://github.com/UniversalDependencies/UD_German-HDT
git clone --depth 1 https://github.com/UniversalDependencies/UD_English-EWT
git clone --depth 1 https://github.com/UniversalDependencies/UD_Arabic-PADT
cd ../<project-folder>
bash tools/paket/bauen_alle.sh ../hype-data
```

The script writes the three `.tdb` files into `entry/src/main/resources/rawfile/`. Build the project afterwards.
The upstream data changes over time, so your dictionaries will differ slightly from mine. Details, options and measurements
are in `tools/README.md` (German).

Data licenses (please read them yourself, I cannot judge them for you): FrequencyWords CC BY-SA 4.0, Common Voice CC0,
German-GSD and English-EWT CC BY-SA 4.0, German-HDT annotation CC BY-SA 4.0 with text for scientific use only,
Arabic-PADT CC BY-NC-SA 3.0. Dictionaries you build from this data are for your own private, non-commercial use. The emoji
names come from Unicode CLDR (`emoji_de.txt` is included).

## 3. Signing

An unsigned HAP cannot be installed. In DevEco Studio use File > Project Structure > Signing Configs > "Automatically
generate signature" and sign in with a Huawei account.

- The debug signature is bound to your device, so a signed HAP from someone else will not install on your phone.
  Build it yourself.
- According to Huawei's AppGallery Connect FAQ, a debug certificate is valid for 14 days for developers without
  completed identity verification and for one year with it. If your keyboard stops installing or updating after about two
  weeks, that is the likely reason. Check the current rules on the Huawei developer site, they may change.
- The package name `de.privat.tasta` may already be registered to another account. If signing complains about it, change
  it in `AppScope/app.json5` and in the three source files that contain it:
  `entry/src/main/ets/common/PeerLink.ets` (two places), `entry/src/main/ets/settings/ui/AboutPage.ets` and
  `entry/src/main/ets/settings/ui/StartTab.ets`.

## 4. Permissions

Only `ohos.permission.VIBRATE` and `ohos.permission.READ_PASTEBOARD` are declared. There is no internet permission.
`READ_PASTEBOARD` is a restricted permission; your device may not grant it.

## 5. State

Hobby project, no warranty, no support promise. Bug reports are welcome.

The source code is under the MIT License (see `LICENSE`). The MIT License does not cover third-party data: the emoji names in
`emoji_de.txt` come from Unicode CLDR (Unicode License v3), and the source data for the dictionaries has its own licenses. Both are
listed in `THIRD-PARTY-NOTICES.md`.

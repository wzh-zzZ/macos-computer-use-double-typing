<img src="docs/assets/hero-en.png" alt="KeyOnce · Duplicate Input Repair for Mac" width="100%">

**Press `7` once and get `77`?** During Codex or ChatGPT Work desktop control, a single physical keystroke can type two characters or delete twice. KeyOnce helps reduce double typing on macOS while the control session stays connected.

**[Download KeyOnce 1.1.0 · Universal ZIP](https://github.com/wzh-zzZ/macos-computer-use-double-typing/releases/download/v1.1.0/KeyOnce-1.1.0-universal.zip)** · [Release notes and SHA-256](https://github.com/wzh-zzZ/macos-computer-use-double-typing/releases/tag/v1.1.0) · [简体中文](README.md)

macOS 13 or later · Apple silicon and Intel · 583 KiB · [MIT license](LICENSE)

## One sequence, three trials

In an empty Feishu search field, press <kbd>7</kbd> <kbd>8</kbd> <kbd>9</kbd> <kbd>←</kbd> <kbd>Backspace</kbd> once each. Moving left and deleting should remove only the middle digit.

| Protection on | Paused | Resumed |
| :---: | :---: | :---: |
| `79` | `7799` | `79` |

These results come from physical keyboard tests of the Feishu prototype on one Mac. Feishu and the control service stayed running throughout. The current version supports multiple apps. Results depend on the app, permissions and macOS version. [Test notes in Chinese](docs/guard.md) · [Investigation in Chinese](docs/investigation.md)

## Installation

1. Unzip the download, move `KeyOnce.app` to Applications and open it. If upgrading from Keyboard Guard, quit it first.
2. Leave **Automatic protection** on. KeyOnce connects when Computer Use has multiple keyboard registrations for an app. If a connection fails, see **Permissions**, allow access only to the affected apps and click **Retry**.
3. Close Settings to keep KeyOnce running. You can enable **Open at login** or hide the menu bar icon. Open KeyOnce again to return to Settings.

> This build is ad hoc signed and has not been notarized by Apple. macOS may block the first launch. Verify the source and checksum, review [Apple’s guidance](https://support.apple.com/en-us/102445) or build locally. Do not grant full device control.

<img src="docs/assets/settings-en.png" width="470" alt="KeyOnce settings for automatic protection, login and menu bar visibility">

## Privacy and compatibility

KeyOnce checks registration metadata and process information. The [callback](src/GuardPolicy.h) returns events unchanged. KeyOnce does not read key codes, save input or use the network. Pause or quit to disconnect.

If typing also doubles with a single registration, enable **Include apps with a single registration**. If the problem occurs independently of Computer Use, KeyOnce may not help.

## Build from source

Install Apple Command Line Tools and run these commands in the repository.

```sh
./keyboard test
./keyboard guard
open "build/release/KeyOnce.app"
```

[Report compatibility](https://github.com/wzh-zzZ/macos-computer-use-double-typing/issues/new) with macOS and app versions and the results with protection on and paused. Omit private messages, complete logs and sensitive input.

[English poster](docs/assets/share-en.png) · [中文分享海报](docs/assets/share-zh.png) · Independent project. No affiliation with OpenAI or Apple.

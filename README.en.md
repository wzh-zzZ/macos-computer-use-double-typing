<img src="docs/assets/keyonce.png" width="84" alt="KeyOnce">

# KeyOnce · Duplicate Input Repair

A native macOS utility for repeated physical keystrokes during Codex or ChatGPT Work desktop control. KeyOnce connects to multiple affected apps without restarting the control service.

**[Download for Mac](https://github.com/wzh-zzZ/macos-computer-use-double-typing/releases/download/v1.1.0/KeyOnce-1.1.0-universal.zip)** · [Release notes and checksum](https://github.com/wzh-zzZ/macos-computer-use-double-typing/releases/tag/v1.1.0) · [简体中文](README.md)

macOS 13 or later · Apple silicon and Intel · [MIT](LICENSE)

<img src="docs/assets/settings-en.png" width="470" alt="Automatic protection, scope, login and menu bar settings">

## Installation

1. Quit any previous version of Keyboard Guard. Unzip the download, move `KeyOnce.app` to Applications and open it.
2. Leave automatic protection on. If prompted, allow access only to the affected apps and click Retry. Do not grant full device control.
3. Optionally enable Open at Login and hide the menu bar icon. Open KeyOnce again to return to settings.

This build is ad hoc signed and has not been notarized by Apple. macOS may block the first launch. Verify the source and checksum, review [Apple’s guidance](https://support.apple.com/en-us/102445) or build locally.

## Scope

By default, KeyOnce connects when Computer Use has multiple keyboard registrations for an app. Include single registrations only if those apps also exhibit the issue. Closing Settings leaves protection running. Pause or quit to disconnect.

KeyOnce does not read key codes, store input or use the network. Results depend on macOS permissions and app behavior. The original prototype was tested with physical input in Feishu. Other apps remain unverified. [Technical notes in Chinese](docs/guard.md)

## Build

Install Apple Command Line Tools and run the following commands in the repository.

```sh
./keyboard test
./keyboard guard
open "build/release/KeyOnce.app"
```

Independent project. No affiliation with OpenAI or Apple.

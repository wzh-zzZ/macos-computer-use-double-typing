# macOS Computer Use | Keyboard Input Diagnostics and Recovery

[简体中文](README.md) · [MIT](LICENSE)

When Codex or ChatGPT Work controls a Mac app, a single physical tap on `7` may produce `77`. Backspace may also delete twice. This independent tool checks for multiple per-app keyboard event taps owned by the Computer Use helper. Keyboard Guard can be used during an active Feishu session. A separate tool offers a manual helper reset. Recurrence is possible.

## Scope and preliminary checks

Tap `7` once in an empty search field in the affected app. Release the key and press Backspace once. If you need to keep controlling Feishu, try Keyboard Guard below. Otherwise end desktop control and repeat in the same field. If typing is normal, stop here. Avoid testing in a terminal, a password field or a message composer.

## Requirements and diagnostics

Requires macOS and Apple Command Line Tools (`xcode-select --install`). Run as a normal user.

```sh
git clone https://github.com/wzh-zzZ/macos-computer-use-double-typing.git
cd macos-computer-use-double-typing
./keyboard check
```

The default command performs a read-only check. The following example illustrates two matching registrations.

```text
helpers=1 repeated=yes
Feishu  × 2
```

`helpers` counts helpers with matching taps. `repeated=yes` means at least two distinct taps from one helper target the same app. It cannot measure how many characters a physical key produced. A single registration can occur during normal control. Zero matches do not rule out other causes.

## Keyboard Guard for Feishu

Open Feishu first. Build and launch the menu bar utility from the project directory.

```sh
./keyboard guard
open "build/Keyboard Guard.app"
```

Open the keyboard icon in the menu bar. After three stable checks of the matching registrations, the status changes to **Attached to Feishu**. If required, allow Keyboard Guard to access Feishu only. On the tested macOS 27.3 system this setting was under **Privacy & Security → System & App Protection Override**. If per-app access is unavailable, stop here. Do not grant full device access. See [Apple’s guidance](https://support.apple.com/en-us/149699).

In the same empty Feishu search field, tap `7`, `8`, `9`, Left Arrow and Backspace once each. The observed results on one Mac were `79` while attached, `7799` while paused, and `79` after resuming. Both Feishu and the original helper kept running. The menu offers Pause, Resume, Restart 30-Minute Timer and Quit. **The symptom may return when paused or after the utility exits.** The utility exits after 30 minutes or when the original Feishu process exits.

The [default callback](src/Feishu.h) returns each event unchanged without reading key codes. No helper reset is involved. The mechanism behind the observed improvement is unknown. This test does not establish compatibility with other applications or versions. An older experimental comparator remains available via `--choose`. It did not resolve the Feishu case. See the [technical notes in Chinese](docs/guard.md).

## Manual helper reset

> [!WARNING]
> Save your work. A reset interrupts **all desktop control tasks** sharing that helper and may pause Computer History.

```sh
./keyboard reset
```

Only an interactive terminal accepts the exact confirmation `RESET`. Return cancels. The tool requires one matching helper and multiple taps for the same target. It checks the executable path and registration IDs again before sending SIGTERM. If they change, it stops. It never force-kills the service.

Retest the original field with one tap on `7` and one Backspace. Start another desktop task when needed. Desktop control reconnected in the reported case. If Computer History remains paused, reopen ChatGPT after finishing other tasks.

## Manual reset application

The following commands build and open an ad hoc signed application with an English or Chinese confirmation dialog.

```sh
./keyboard build
open "build/Keyboard Recovery.app"
```

No background agent is installed. Delete the project directory to remove the build. Run `./keyboard test` for 14 recovery cases, 5 tap checks, 27 filter cases and 12 Feishu session transitions using simulated process operations.

## Validation and limitations

On macOS 27.3 with ChatGPT 26.1209.22210 and Computer Use 26.1209.1002408, the diagnostic procedure identified two enabled keyboard taps from the same helper targeting Feishu. After resetting only the helper, both disappeared. In the same search field, one physical press changed from `77` to `7` and Backspace returned to normal. Feishu and ChatGPT kept their original processes. A separate synthetic input test verified that desktop control could reconnect.

The observations are consistent with a control session or helper state issue. A reset releases multiple resources simultaneously. The exact event delivery mechanism remains unproven. The public tool adds stricter checks than the manual intervention used in this incident. See [the investigation in Chinese](docs/investigation.md), [a similar Feishu report](https://github.com/openai/codex/issues/58228) and [a cross-app report](https://github.com/openai/codex/issues/53861).

The read-only diagnostic command queries registration metadata and process information. It does not install a keyboard listener, read keystrokes, change keyboard settings or send data over the network. Application names appear in local output. Review screenshots before sharing them.

Independent project. No affiliation with OpenAI or Apple.

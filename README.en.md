# Double typing during Computer Use on macOS

[简体中文](README.md) · [MIT](LICENSE)

When Codex or ChatGPT Work controls a Mac app, a single physical tap on `7` may produce `77`. Backspace may also delete twice. This independent tool checks for multiple per-app keyboard event taps owned by the Computer Use helper. It offers a one-time reset for a matching case. Recurrence is possible.

## Try this first

Tap `7` once in an empty search field in the affected app. Release the key and press Backspace once. End desktop control and repeat in the same field. If typing is normal, stop here. Avoid testing in a terminal, a password field or a message composer.

## Inspect

Requires macOS and Apple Command Line Tools (`xcode-select --install`). Run as a normal user.

```sh
git clone https://github.com/wzh-zzZ/macos-computer-use-double-typing.git
cd macos-computer-use-double-typing
./keyboard check
```

The default command is read-only. Example output from a matching situation:

```text
helpers=1 repeated=yes
Feishu  × 2
```

`helpers` counts helpers with matching taps. `repeated=yes` means at least two distinct taps from one helper target the same app. It cannot measure how many characters a physical key produced. A single registration can occur during normal control. Zero matches do not rule out other causes.

## Recover only if typing is still doubled

> [!WARNING]
> Save your work. A reset interrupts **all desktop control tasks** sharing that helper and may pause Computer History.

```sh
./keyboard reset
```

Only an interactive terminal accepts the exact confirmation `RESET`. Return cancels. The tool requires one matching helper and multiple taps for the same target. It checks the executable path and registration IDs again before sending SIGTERM. If they change, it stops. It never force-kills the service.

Retest the original field with one tap on `7` and one Backspace. Start another desktop task when needed. Desktop control reconnected in the reported case. If Computer History remains paused, reopen ChatGPT after finishing other tasks.

For a locally built, ad-hoc signed Mac app with an English or Chinese confirmation dialog:

```sh
./keyboard build
open "build/Keyboard Recovery.app"
```

No background agent is installed. Delete the project directory to remove the build. Run `./keyboard test` for 14 recovery cases and 5 tap filter checks using simulated process operations.

## Evidence and limits

On macOS 27.3 with ChatGPT 26.1209.22210 and Computer Use 26.1209.1002408, we observed two enabled keyboard taps from the same helper targeting Feishu. After resetting only the helper, both disappeared. In the same search field, one physical press changed from `77` to `7` and Backspace returned to normal. Feishu and ChatGPT kept their original processes. A separate synthetic input test verified that desktop control could reconnect.

This points to the control session or helper state. Resetting it changes several things at once. The exact event delivery mechanism remains unproven. The public tool adds stricter checks than the manual intervention used in this incident. See [the investigation in Chinese](docs/investigation.md), [a similar Feishu report](https://github.com/openai/codex/issues/58228) and [a cross-app report](https://github.com/openai/codex/issues/53861).

The program queries registration metadata and process information. It does not install a keyboard listener, read keystrokes, change keyboard settings or send data over the network. Application names appear in local output. Review screenshots before sharing them.

Independent project. No affiliation with OpenAI or Apple.

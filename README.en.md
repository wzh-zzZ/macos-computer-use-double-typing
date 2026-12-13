# macOS Computer Use | Keyboard Input Diagnostics and Recovery

[简体中文](README.md) · [MIT](LICENSE)

When Codex or ChatGPT Work controls a Mac app, a single physical tap on `7` may produce `77`. Backspace may also delete twice. This independent tool checks for multiple per-app keyboard event taps owned by the Computer Use helper. It offers a one-time reset for a matching case. Recurrence is possible.

## Scope and preliminary checks

Tap `7` once in an empty search field in the affected app. Release the key and press Backspace once. End desktop control and repeat in the same field. If typing is normal, stop here. Avoid testing in a terminal, a password field or a message composer.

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

## Experimental per-application filter

Keyboard Guard is an optional, separate application for use during an active control session. It does not request helper termination or session cleanup.

```sh
./keyboard guard
open "build/Keyboard Guard.app"
```

Select **Self-Test** to evaluate the filter in its own input field. This requires no additional permission. Filtering another application is subject to macOS access controls. On macOS 27.3, review **Privacy & Security → System & App Protection Override**. Allow only the selected application if available. Do not grant full device control for this experiment. See [Apple’s guidance](https://support.apple.com/en-us/149699) and the [implementation](src/Guard.m).

Select a target application and choose **Start**. The filter attaches only after three consecutive observations of multiple registrations from one matching helper for that process. It compares adjacent physical key-down events in memory and suppresses only copies with identical system timestamps, key codes, flags and keyboard types received within 20 ms. It does not convert key codes to text or persist input. Avoid sensitive fields. Choose **Stop and Quit** to exit. Each run is limited to 30 minutes.

**The original Feishu incident has not been resolved experimentally with this filter.** Events duplicated inside an application or delivered with different timestamps are outside its scope. The self-test compares in-memory copies separately from events received by the window. See [technical notes in Chinese](docs/guard.md).

## Manual helper reset

> [!WARNING]
> Save your work. A reset interrupts **all desktop control tasks** sharing that helper and may pause Computer History.

```sh
./keyboard reset
```

Only an interactive terminal accepts the exact confirmation `RESET`. Return cancels. The tool requires one matching helper and multiple taps for the same target. It checks the executable path and registration IDs again before sending SIGTERM. If they change, it stops. It never force-kills the service.

Retest the original field with one tap on `7` and one Backspace. Start another desktop task when needed. Desktop control reconnected in the reported case. If Computer History remains paused, reopen ChatGPT after finishing other tasks.

## Local application build

The following commands build and open an ad hoc signed application with an English or Chinese confirmation dialog.

```sh
./keyboard build
open "build/Keyboard Recovery.app"
```

No background agent is installed. Delete the project directory to remove the build. Run `./keyboard test` for 14 recovery cases, 5 tap checks and 27 filter cases using simulated process operations.

## Validation and limitations

On macOS 27.3 with ChatGPT 26.1209.22210 and Computer Use 26.1209.1002408, the diagnostic procedure identified two enabled keyboard taps from the same helper targeting Feishu. After resetting only the helper, both disappeared. In the same search field, one physical press changed from `77` to `7` and Backspace returned to normal. Feishu and ChatGPT kept their original processes. A separate synthetic input test verified that desktop control could reconnect.

The observations are consistent with a control session or helper state issue. A reset releases multiple resources simultaneously. The exact event delivery mechanism remains unproven. The public tool adds stricter checks than the manual intervention used in this incident. See [the investigation in Chinese](docs/investigation.md), [a similar Feishu report](https://github.com/openai/codex/issues/58228) and [a cross-app report](https://github.com/openai/codex/issues/53861).

The read-only diagnostic command queries registration metadata and process information. It does not install a keyboard listener, read keystrokes, change keyboard settings or send data over the network. Application names appear in local output. Review screenshots before sharing them.

Independent project. No affiliation with OpenAI or Apple.

### Experimental validation status

In the local self-test, two physical key-down events produced two in-memory comparison matches and zero observed duplicates. The original Feishu issue was absent during this test. A separate unprivileged probe could not attach a keyboard filter to a windowless child process. Per-application access and end-to-end recovery during a live incident remain unverified.

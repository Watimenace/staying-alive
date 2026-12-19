**English** · [Français](README.fr.md)

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/img/logo-dark.svg">
    <img src="docs/assets/img/logo.svg" alt="Staying Alive" width="360">
  </picture>
</p>

<p align="center">
  <strong>A small tray icon that keeps your Windows PC active for the programs you rely on.</strong><br>
  No idle timeout, no sleep, and long jobs keep running, even with the lid closed.
</p>

<p align="center">
  <a href="https://github.com/watimenace/staying-alive/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/watimenace/staying-alive?label=release"></a>
  <a href="https://github.com/watimenace/staying-alive/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/watimenace/staying-alive/actions/workflows/ci.yml/badge.svg"></a>
  <a href="LICENSE"><img alt="MIT license" src="https://img.shields.io/github/license/watimenace/staying-alive"></a>
  <img alt="Windows 10/11 · PowerShell 5.1" src="https://img.shields.io/badge/Windows_10%2F11-PowerShell_5.1-0b2a4a">
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/img/tray-states-dark.svg">
    <img src="docs/assets/img/tray-states.svg" alt="The three tray icons: a grey ring for Off, a green check for Awake, a green check in a gold ring for Awake even with the lid closed." width="720">
  </picture>
</p>

## Why

Two everyday annoyances on a Windows laptop:

- **Windows decides you are idle after a few minutes**, while you are reading, thinking or on the phone: the screen dims, the PC goes to sleep, and programs that follow your activity treat you as away (Teams, for example, shows you as Away).
- **You close the lid and everything stops**: the build, the download, the AI coding agent that still had twenty minutes of work.

Staying Alive fixes both with one click, and puts your settings back when you are done.

## Features

- **Three states, one click.** Left click cycles Off → Awake → Awake with the lid closed. Right click opens a menu.
- **The PC stays active.** In Awake, a zero-pixel mouse move every 60 seconds resets the Windows idle timer, so your favourite programs see an active PC (Teams, for example, keeps showing you as available). The cursor never moves.
- **Keeps working with the lid closed.** In the third state, closing the lid does nothing, sleep is set to Never, and a "system required" power request keeps jobs running with the screen off, even when the session is locked.
- **Your settings come back.** The original lid and sleep values are saved first and restored when you leave the third state, quit, sign out or shut down, and at the next start after a crash.
- **Safe by default.** Organisation policies are detected (the third state is then disabled), and the third state switches itself off at 10 % battery.
- **Light and readable.** One PowerShell script, no admin rights, no service, nothing sent over the network. English and French interface.

## Install

Requires Windows 10 (1809 or later) or Windows 11, with the built-in Windows PowerShell 5.1. No admin rights.

**From the zip (recommended)**

1. Download [`StayingAlive.zip`](https://github.com/watimenace/staying-alive/releases/latest/download/StayingAlive.zip) from the latest release.
2. Extract it and double-click **`install.cmd`**.

The tool is copied to `%LOCALAPPDATA%\Programs\StayingAlive`, gets a Start menu shortcut, starts with Windows, and appears in **Settings > Apps > Installed apps**.

**In one line (PowerShell)**

```powershell
irm https://github.com/watimenace/staying-alive/releases/latest/download/install.ps1 | iex
```

The installer downloads the zip of the same release and checks it against the release's `SHA256SUMS.txt` before installing anything, so a damaged or incomplete download stops there. Releases are immutable, and the attestation below proves where the zip was built. If you prefer to read it first (a good habit with any one-liner):

```powershell
irm https://github.com/watimenace/staying-alive/releases/latest/download/install.ps1 -OutFile install.ps1
notepad install.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
```

Each release also carries a [build provenance attestation](https://docs.github.com/actions/security-for-github-actions/using-artifact-attestations): `gh attestation verify StayingAlive.zip -R watimenace/staying-alive` proves the zip was built from this repository by its release workflow.

## Usage

| Icon | State | What it does |
|:---:|---|---|
| <img src="docs/assets/img/state-1.svg" width="20" alt=""> | **Off** | Nothing. Windows behaves as usual. |
| <img src="docs/assets/img/state-2.svg" width="20" alt=""> | **Awake** | Resets the idle timer every 60 s: the PC stays active for your programs and does not sleep on idle while your session is open. |
| <img src="docs/assets/img/state-3.svg" width="20" alt=""> | **Awake, even with the lid closed** | Same as Awake, plus: closing the lid does nothing, sleep is set to Never and long jobs keep running with the screen off, locked or not. |

Staying Alive always starts in **Off**. Quitting it from the menu puts everything back.

## How it works

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/img/diagram-states-dark.svg">
  <img src="docs/assets/img/diagram-states.svg" alt="Left click cycles through Off, Awake and Awake with the lid closed, then back to Off." width="760">
</picture>

**Closing the lid.** By default Windows goes to sleep: jobs freeze until you open it again. In the third state, the screen turns off but the PC keeps running.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/img/diagram-lid-dark.svg">
  <img src="docs/assets/img/diagram-lid.svg" alt="Timeline. Windows default: lid closed, the PC sleeps and jobs stop. Third state: lid closed, the screen is off, jobs continue, settings are restored afterwards." width="760">
</picture>

**Settings are always put back.** Before changing anything, Staying Alive writes the original values and the power plan they belong to in `%LOCALAPPDATA%\StayingAlive\restore.json`. That file is never overwritten, so a crash cannot lose the originals.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/img/diagram-restore-dark.svg">
  <img src="docs/assets/img/diagram-restore.svg" alt="Save the original values, then change them, then restore them on leaving the third state, on quit or at session end. After a crash, the next start restores them." width="760">
</picture>

Under the hood it uses documented Windows APIs only: `mouse_event` for the zero-pixel move, `PowerWriteACValueIndex` / `PowerWriteDCValueIndex` for the lid action and sleep timeout of the active power plan, and `PowerSetRequest` for the "system required" request.

## FAQ

<details>
<summary><strong>Does it keep me active on Teams, Slack and other apps that follow your activity?</strong></summary>

Yes, while your session is open. These apps rely on the Windows idle timer (Teams, for example, shows you as Away after five minutes without keyboard or mouse input), and the zero-pixel move resets that timer every minute. Staying Alive does not touch the apps themselves.
</details>

<details>
<summary><strong>Why do I show as Away when my PC is locked?</strong></summary>

Chat apps treat a locked session as Away, whatever happens. Staying Alive cannot change that, and does not try to. The third state keeps the PC running while locked; it does not make you look present.
</details>

<details>
<summary><strong>Is it allowed at work?</strong></summary>

That depends on your employer. Some companies forbid tools that keep a computer active. Check your company's rules. Staying Alive does not hide what it does: it is visible in the notification area and listed in Installed apps.
</details>

<details>
<summary><strong>My organisation manages power settings. What happens?</strong></summary>

If a group policy or MDM setting controls the lid action or the sleep timeout, the third state is greyed out in the menu ("managed by your organization") and a left click only switches between Off and Awake.
</details>

<details>
<summary><strong>Heat and battery?</strong></summary>

A closed laptop that keeps working still makes heat. Do not put it in a bag in the third state; Staying Alive reminds you the first time you turn it on after each start. On battery, the third state switches itself off at 10 % and your settings are put back.
</details>

<details>
<summary><strong>Why <code>-ExecutionPolicy Bypass</code> and <code>conhost --headless</code>?</strong></summary>

By default, Windows does not run PowerShell scripts at all. `-ExecutionPolicy Bypass` applies to that single PowerShell process only; it changes no system setting. `conhost.exe --headless` starts PowerShell without flashing a console window. Some corporate security tools flag that pattern; see the next question.
</details>

<details>
<summary><strong>My antivirus complains.</strong></summary>

A script that moves the mouse, changes power settings and runs hidden can look suspicious to heuristics. The whole tool is one readable file, `StayingAlive.ps1`. Each release is built by GitHub Actions with a provenance attestation and a published SHA256. If your company's security tool blocks it, talk to your IT team rather than working around it.
</details>

<details>
<summary><strong>What if it crashes or the PC loses power in the third state?</strong></summary>

The original values stay in `%LOCALAPPDATA%\StayingAlive\restore.json` and are put back at the next start. You can also restore them right away:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:LOCALAPPDATA\Programs\StayingAlive\StayingAlive.ps1" -Restore
```

If the file was damaged, it is renamed `restore.json.bad` and you get a warning. Then set the lid and sleep options again in **Settings > System > Power & battery**, or with `powercfg` (these are the Windows defaults, adjust to taste):

```powershell
powercfg /setacvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 1
powercfg /setdcvalueindex SCHEME_CURRENT SUB_BUTTONS LIDACTION 1
powercfg /setacvalueindex SCHEME_CURRENT SUB_SLEEP STANDBYIDLE 1800
powercfg /setdcvalueindex SCHEME_CURRENT SUB_SLEEP STANDBYIDLE 900
powercfg /setactive SCHEME_CURRENT
```
</details>

<details>
<summary><strong>How do I keep the icon visible on Windows 11?</strong></summary>

Drag it from the overflow menu (the `^` arrow) onto the taskbar. Or open **Settings > Personalization > Taskbar > Other system tray icons** and turn on the entry named **Windows PowerShell**: Staying Alive runs inside it.
</details>

<details>
<summary><strong>How can I check that the third state is active?</strong></summary>

In a terminal opened as administrator, run `powercfg /requests`. While the third state is on, `Staying Alive: lid-closed mode` is listed under `SYSTEM`.
</details>

## Compared with other tools

| | Resets the idle timer | Runs with the lid closed | Puts your settings back | No admin, no installer needed | Open source |
|---|:---:|:---:|:---:|:---:|:---:|
| **Staying Alive** | ✅ | ✅ | ✅ | ✅ | ✅ MIT |
| PowerToys Awake | ❌ prevents sleep only | ❌ | nothing to restore | ❌ part of PowerToys | ✅ MIT |
| Mouse jigglers | ✅ | ❌ | nothing to restore | ✅ | some |
| Lid utilities (NoSleep, LidAwake…) | ❌ | ✅ | varies | varies | ✅ |
| Changing the lid setting by hand | ❌ | ✅ | you have to remember | ✅ | — |

Each of these tools is good at what it was built for. Staying Alive covers both uses in one click and leaves nothing behind. If this table is wrong about a tool, please open an issue.

## Uninstall

**Settings > Apps > Installed apps > Staying Alive > Uninstall**, or run `uninstall.cmd` from the zip. Both stop the tool, put your power settings back, and remove the shortcuts, the program folder and `%LOCALAPPDATA%\StayingAlive`.

## Tested on

Windows 11 with Modern Standby (S0), Windows PowerShell 5.1, including the third state with the lid closed, the session locked and the laptop on battery. The APIs used exist on Windows 10 1809 and later, and the third state should work on laptops with classic S3 sleep, but those are not tested yet. Reports are welcome.

## Contributing

Bug reports, ideas and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md). Please report security issues privately, as explained in [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE) © 2026 Watimenace

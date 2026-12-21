# Screen Control — OpenCode skill for Windows desktop automation

**English** | [Русский](README.ru.md)

![Screen Control banner](docs/images/banner.svg)

[![Version](https://img.shields.io/badge/version-1.0.0-22d3ee?style=flat-square)](../../releases/tag/v1.0.0)
[![License](https://img.shields.io/badge/license-MIT-34d399?style=flat-square)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-Windows%2010%20%7C%2011-60a5fa?style=flat-square)](#requirements)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B%20%7C%207%2B-818cf8?style=flat-square)](#requirements)
[![Dependencies](https://img.shields.io/badge/dependencies-none-fbbf24?style=flat-square)](#requirements)

> **Let your OpenCode agent see your screen and use your PC like a human.**
> Screenshots, mouse, keyboard, windows, programs and clipboard — with a safety-first confirmation model, built on tools that are already in Windows.

**Screen Control** is a skill for [OpenCode](https://opencode.ai). Once installed, your agent can take real screenshots of the desktop, read them, click buttons, type text in any language, press hotkeys, open and switch programs, and verify every step with a fresh screenshot — instead of guessing.

No Python. No Node packages. No browser drivers. Just Windows PowerShell 5.1 and .NET (both ship with Windows 10/11).

---

## Table of contents

- [Why Screen Control](#why-screen-control)
- [Features](#features)
- [How it works](#how-it-works)
- [Safety model](#safety-model)
- [Requirements](#requirements)
- [Installation](#installation)
- [Quick start: what to ask your agent](#quick-start-what-to-ask-your-agent)
- [Scripts reference](#scripts-reference)
- [Example session](#example-session)
- [Repository layout](#repository-layout)
- [Troubleshooting and limitations](#troubleshooting-and-limitations)
- [Releases](#releases)
- [Contributing](#contributing)
- [License](#license)

---

## Why Screen Control

Coding agents can edit files and run commands, but they are blind when the task lives in a GUI: "open OBS", "click Save", "fill this form", "check what is on my screen". Screen Control gives the agent eyes and hands for the Windows desktop, in a controlled way:

- **Sees** — captures any monitor or exact region as an image the model reads directly.
- **Acts** — moves and clicks the mouse, types Unicode text, sends hotkeys, opens windows and apps.
- **Asks first** — read-only actions are free, everything that changes your computer needs your confirmation.
- **Verifies** — the skill enforces a strict *Look → Confirm → Act → Verify* loop, so the agent never fires blind clicks.
- **Zero dependencies** — pure PowerShell + Win32/.NET, works out of the box on Windows 10/11.

## Features

![Feature overview](docs/images/features.svg)

| Area | What the agent can do | Script |
| --- | --- | --- |
| **Screenshots** | Whole virtual desktop, a single monitor, or a `x,y,w,h` region; PNG or JPEG; optional downscale; monitor list with physical coordinates | `screenshot.ps1` |
| **Mouse** | Current position, smooth animated hover, left / right / middle click, double-click, drag, scroll, button down/up | `mouse.ps1` |
| **Keyboard** | Type Unicode text (Cyrillic, emoji, symbols) on any layout; hotkeys such as `CTRL+S`, `ALT+TAB`, `WIN+D`, `F5`; fast clipboard paste with optional clipboard restore | `keyboard.ps1` |
| **Windows** | List visible windows, read the foreground window, find a window by title / process / handle, focus, minimize, maximize, restore, move, close, wait until a window appears | `window.ps1` |
| **Programs** | Launch executables, documents, shell URIs (`ms-settings:…`) and URLs; list windowed processes; stop processes gracefully | `app.ps1` |
| **Clipboard** | Read and write clipboard text | `clipboard.ps1` |

Highlights:

- **Multi-monitor & DPI aware** — all coordinates are physical pixels; monitors left of or above the primary screen use negative coordinates.
- **Unicode typing that just works** — text is sent with `KEYEVENTF_UNICODE`, so Cyrillic and other non-Latin text works regardless of the active keyboard layout.
- **Reliable foreground switching** — uses `AttachThreadInput`, `BringWindowToTop` and an ALT-tap fallback to bring the target window to the front.
- **Token-friendly screenshots** — crop a region instead of sending a full 4K image; `-MaxWidth` downscales when you need an overview.
- **Packaged app aware** — Notepad, Calculator, Paint, Settings, Photos etc. launch through a stub process; the skill explains how to find the real window.
- **Bilingual docs** — skill instructions are in English; the human docs are in English and Russian.

## How it works

![Workflow: Look, Confirm, Act, Verify](docs/images/workflow.svg)

Every task follows the same loop:

1. **Look** — `screenshot.ps1` + `window.ps1 list/active`. The agent views the image with the Read tool; there is no OCR layer.
2. **Confirm** — if the next step changes state (click, typing, launching an app, hotkey, closing a window), the agent asks you in one short message. If your request already describes the whole plan, that is treated as confirmation for those steps.
3. **Act** — one action per call: a click, a typed line, a hotkey, a launch.
4. **Verify** — a fresh screenshot after the action; if it failed, look again instead of clicking blindly.

The model reads screenshots natively; the scripts only capture pixels and synthesize input.

## Safety model

| Without asking (read-only / harmless) | Asks first (changes state) | Never |
| --- | --- | --- |
| Screenshots, listing windows/processes, reading clipboard, cursor position, hover moves, waiting | Mouse clicks, drag, scroll; typing, hotkeys, paste, clipboard writes; focusing / minimizing / moving / closing windows; starting and stopping programs | Typing passwords, PINs or card data; clicking UAC / SmartScreen / security prompts; accepting licenses; sending messages or paying without explicit permission; unlocking the workstation |

- Irreversible or externally visible actions (sending a message, deleting files, `-Force` kill, closing unsaved documents) always need a specific confirmation, even inside a plan.
- If the desktop is locked or a UAC prompt appears, the agent stops and asks you to handle it.
- The agent is instructed never to enter credentials or personal data from your screen into other apps or messages.

> The confirmation model is enforced by the skill prompt. It is a strong behavioral guardrail, not a hard sandbox — review what an agent does, especially on important machines.

## Requirements

| Requirement | Details |
| --- | --- |
| OS | Windows 10 or Windows 11 |
| OpenCode | Any recent V2 version — skills are discovered automatically from `~/.config/opencode/skills` |
| PowerShell | Windows PowerShell 5.1 (built in) or PowerShell 7+ |
| Dependencies | None — no Python, Node, browser automation or third-party modules |
| Permissions | Normal user session. Elevated (admin) windows cannot be controlled unless OpenCode itself runs elevated (Windows UIPI). |

## Installation

Full step-by-step tutorial with verification and uninstall: **[docs/INSTALL.md](docs/INSTALL.md)**.

### Option A — git clone (recommended, easy updates)

```powershell
git clone https://github.com/mousrobys/opencode-screen-control "$HOME\.config\opencode\skills\opencode-screen-control"
```

The skill lives inside the repository at `skills\screen-control\SKILL.md`; OpenCode finds nested skills automatically and registers it with the ID `screen-control`.

> Using XDG paths or macOS/Linux for the config folder? Use `~/.config/opencode/skills/` equivalently. The scripts themselves need Windows.

### Option B — release archive (no git)

Download [`screen-control-v1.0.0.zip`](../../releases/download/v1.0.0/screen-control-v1.0.0.zip) from the [Releases page](../../releases), then:

```powershell
$dest = Join-Path $HOME '.config\opencode\skills'
New-Item -ItemType Directory -Force -Path $dest | Out-Null
Invoke-WebRequest 'https://github.com/mousrobys/opencode-screen-control/releases/download/v1.0.0/screen-control-v1.0.0.zip' -OutFile "$env:TEMP\screen-control.zip"
Expand-Archive "$env:TEMP\screen-control.zip" -DestinationPath $dest -Force
```

You should end up with:

```text
%USERPROFILE%\.config\opencode\skills\screen-control\
├── SKILL.md
└── scripts\
    ├── app.ps1
    ├── clipboard.ps1
    ├── common.ps1
    ├── keyboard.ps1
    ├── mouse.ps1
    ├── screenshot.ps1
    └── window.ps1
```

### Verify

No restart is needed — OpenCode reloads skills on save and picks up new folders at the next step. Ask your agent:

> Look at my screen and tell me which window is in front.

The agent should load the `screen-control` skill (for example by mentioning `@screen-control`) and call `screenshot.ps1` and `window.ps1 active`. If the skill list does not refresh, run `/reload` in OpenCode.

You can also test the scripts directly:

```powershell
$ui = Join-Path $HOME '.config\opencode\skills\screen-control\scripts'
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\screenshot.ps1" -List
```

### Update / uninstall

- **Option A:** `git -C "$HOME\.config\opencode\skills\opencode-screen-control" pull`
- **Option B:** download the newer release archive and repeat the extraction command.
- **Uninstall:** delete the `opencode-screen-control` folder (Option A) or the `screen-control` folder (Option B) and run `/reload`.

## Quick start: what to ask your agent

| Ask (English) | Ask (Русский) |
| --- | --- |
| "Look at my screen and tell me what is open." | «Посмотри, что у меня на экране, и скажи, какие окна открыты.» |
| "Open Notepad, type a draft 'hello' and do not save it." | «Открой Блокнот, напиши черновик „привет“ и не сохраняй.» |
| "Switch to Telegram, open the Saved Messages chat and scroll down." | «Переключись в Telegram, открой „Избранное“ и пролистай вниз.» |
| "Find the OBS icon on the desktop, move the mouse to it and launch it." | «Найди на рабочем столе OBS, наведи мышку и запусти.» |
| "Take a screenshot of the second monitor." | «Сделай скриншот второго монитора.» |
| "Fill the form fields on screen, but don't press Send yet." | «Заполни поля формы на экране, но кнопку „Отправить“ пока не нажимай.» |

The agent translates your goal into skill commands, asks for confirmation before anything that changes state, and shows/verifies the result with screenshots.

## Scripts reference

All scripts print one line of JSON on success and exit non-zero on errors. Run them with:

```powershell
$ui = Join-Path $HOME '.config\opencode\skills\screen-control\scripts'
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\<script>" <args>
```

| Script | Action | Example |
| --- | --- | --- |
| `screenshot.ps1` | List monitors | `screenshot.ps1 -List` |
| | Primary monitor | `screenshot.ps1 -Screen primary` |
| | Whole virtual desktop, downscaled JPEG | `screenshot.ps1 -Screen all -MaxWidth 1280 -Format jpg` |
| | Monitor by index | `screenshot.ps1 -Screen 2` |
| | Region `x,y,w,h` at full resolution | `screenshot.ps1 -Region "100,100,800,500"` |
| `mouse.ps1` | Cursor position | `mouse.ps1 pos` |
| | Smooth hover move | `mouse.ps1 move -X 500 -Y 300 -DurationMs 300` |
| | Click / right click / double click | `mouse.ps1 click -X 500 -Y 300` · `rclick` · `dclick` |
| | Scroll (negative = down) | `mouse.ps1 scroll -X 800 -Y 500 -Amount -3` |
| | Drag from A to B | `mouse.ps1 drag -X 100 -Y 100 -X2 400 -Y2 300` |
| `keyboard.ps1` | Unicode text | `keyboard.ps1 type -Text "Hello, мир!"` |
| | Text from UTF-8 file | `keyboard.ps1 type -TextFile C:\temp\text.txt` |
| | Hotkey | `keyboard.ps1 key -Keys "CTRL+S"` |
| | Paste via clipboard | `keyboard.ps1 paste -Text "long text" -RestoreClipboard` |
| `window.ps1` | List windows / foreground window | `window.ps1 list` · `window.ps1 active` |
| | Focus / minimize / maximize / restore | `window.ps1 focus -Title "*Notepad*"` · `minimize` · `maximize` · `restore` |
| | Move / close / wait | `window.ps1 move -Title "*Notepad*" -X 100 -Y 100 -Width 900 -Height 600` · `close` · `wait -Title "*Notepad*" -TimeoutSec 15` |
| `app.ps1` | Launch program / file / URI / URL | `app.ps1 start -Target notepad` · `app.ps1 start -Target "ms-settings:display"` |
| | List windowed processes / stop a program | `app.ps1 running` · `app.ps1 stop -Name notepad` |
| `clipboard.ps1` | Read / write text | `clipboard.ps1 get` · `clipboard.ps1 set -Text "abc"` |

The complete command reference, argument names, safety rules, recipes and troubleshooting table live in **[skills/screen-control/SKILL.md](skills/screen-control/SKILL.md)**.

## Example session

```text
User: Find the OBS icon on the desktop, hover it with the mouse and launch it.

Agent: [screenshot.ps1 -Screen primary]        -> sees the desktop, windows in the way
       [keyboard.ps1 key -Keys "WIN+D"]         -> shows the desktop
       [screenshot.ps1 -Screen primary]         -> finds "OBS Studio" at ~1322,338
       [mouse.ps1 move -X 1322 -Y 338]          -> hover only (no confirmation needed)
       [window.ps1 active]                      -> confirms the hovered icon / window
       [mouse.ps1 dclick -X 1322 -Y 338]        -> launch (covered by the user's request)
       [window.ps1 wait -Process obs64]         -> "OBS 33.0.1 - Профиль: Безымянный ..."
       [screenshot.ps1 -Screen primary]         -> verifies the OBS window is open
```

## Repository layout

```text
opencode-screen-control/
├── README.md                  # English docs (this file)
├── README.ru.md               # Russian docs
├── CHANGELOG.md               # Version history
├── LICENSE                    # MIT
├── docs/
│   ├── INSTALL.md             # Step-by-step installation tutorial (EN + RU)
│   ├── release-notes-v1.0.0.md
│   └── images/
│       ├── banner.svg
│       ├── features.svg
│       └── workflow.svg
└── skills/
    └── screen-control/        # The skill itself (copy this folder to install manually)
        ├── SKILL.md           # Instructions for the agent
        └── scripts/
            ├── app.ps1
            ├── clipboard.ps1
            ├── common.ps1
            ├── keyboard.ps1
            ├── mouse.ps1
            ├── screenshot.ps1
            └── window.ps1
```

## Troubleshooting and limitations

| Symptom / limitation | Explanation |
| --- | --- |
| Screenshot fails with `The handle is invalid` | The workstation is locked, a secure (UAC) desktop is active, or the session is disconnected. Unlock the PC and keep it awake. |
| `window.ps1 active` returns `"foreground": false` | No active input desktop — the desktop is locked or the display is off. |
| Clicks or keys do nothing in a specific app | The app is elevated (admin) and OpenCode is not; Windows UIPI blocks synthetic input. Run OpenCode elevated or do that step manually. |
| UAC prompt or "Open file — security warning" | The skill never operates secure-desktop prompts. Approve or decline them yourself. |
| Screenshot is black | Display off / locked session; or a protected (DRM) surface. |
| No OCR | The model reads the screenshot directly. Crop a `-Region` if text is too small. |
| Windows only | Scripts rely on `user32.dll`, `System.Windows.Forms` and `System.Drawing`. |
| Packaged Store apps | Launching `notepad` / `calc` / `mspaint` returns a stub that exits immediately; use `window.ps1 wait -Process Notepad` to find the real window. |
| Screenshots in `%TEMP%` | Captures are written to `%TEMP%\opencode\screen\`; they may contain private info, so do not share them and clean them up. |

## Releases

- **[All releases](../../releases)** — every version with source code (zip / tar.gz), download links and install instructions.
- **[v1.0.0 — first release](../../releases/tag/v1.0.0)** — version 1: complete skill, six scripts, bilingual docs, MIT license.
  - Skill archive: `screen-control-v1.0.0.zip` (attached to the release)
  - Source code: GitHub's "Source code (zip)" / "Source code (tar.gz)"
  - Install: see [Installation](#installation) or [docs/INSTALL.md](docs/INSTALL.md)
- **[CHANGELOG.md](CHANGELOG.md)** — what changed in each version.

## Contributing

Issues and pull requests are welcome. Ideas that fit the project:

- additional window actions (resize from edges, snap, always-on-top),
- OCR fallback for tiny text,
- more recipes in `SKILL.md` (browser, Explorer, Office),
- translations of the docs.

Please keep the safety model intact: read-only by default, confirm state-changing actions, never handle credentials or UAC.

If Screen Control saves you time, **star the repository** — it helps other OpenCode users find it.

## License

[MIT](LICENSE) © 2026 mousrobys

You are free to use, modify and redistribute this skill, including commercially, as long as the copyright notice and license text are kept.

# Screen Control — v1.0.0 (Version 1)

**The first public release of the OpenCode skill that lets your agent see the Windows desktop and operate it like a human — safely.**

**Первый публичный релиз навыка OpenCode, который даёт агенту зрение и руки для рабочего стола Windows.**

---

## Downloads / Скачать

| File | What it is |
| --- | --- |
| [`screen-control-v1.0.0.zip`](https://github.com/mousrobys/opencode-screen-control/releases/download/v1.0.0/screen-control-v1.0.0.zip) | **Ready-to-install skill** (SKILL.md + 7 PowerShell scripts), ~30 KB |
| [Source code (zip)](https://github.com/mousrobys/opencode-screen-control/archive/refs/tags/v1.0.0.zip) / [Source code (tar.gz)](https://github.com/mousrobys/opencode-screen-control/archive/refs/tags/v1.0.0.tar.gz) | Complete repository snapshot (GitHub built-in) — docs, artwork, license, skill |
| Full source history | `git clone https://github.com/mousrobys/opencode-screen-control && git checkout v1.0.0` |

---

## What is in version 1 / Что в версии 1

- **`SKILL.md`** — the agent instructions: safety rules, Look → Confirm → Act → Verify loop, coordinate rules (multi-monitor, DPI, negative coordinates), command reference, recipes and a troubleshooting table.
- **6 working scripts** (plus shared library), pure Windows PowerShell 5.1+ / .NET, **zero dependencies**:
  - `screenshot.ps1` — desktop / monitor / region capture (PNG, JPEG, downscale), monitor list
  - `mouse.ps1` — cursor position, smooth hover, left/right/middle clicks, double-click, drag, scroll, button down/up
  - `keyboard.ps1` — Unicode typing (Cyrillic, emoji, symbols), hotkeys (`CTRL+S`, `ALT+TAB`, `WIN+D`, `F5`…), clipboard paste with restore
  - `window.ps1` — list / foreground info / find by title, process or handle / focus / minimize / maximize / restore / move / close / wait
  - `app.ps1` — launch executables, documents, shell URIs and URLs; list windowed processes; stop processes
  - `clipboard.ps1` — read / write text
  - `common.ps1` — DPI-aware Win32/.NET helpers
- **Safety-first confirmation model** — read-only actions run freely; clicks, typing, hotkeys, app launches, window changes and clipboard writes ask the user first; credentials, UAC and license prompts are never handled by the agent.
- **Bilingual docs** — [README.md](https://github.com/mousrobys/opencode-screen-control/blob/main/README.md) (English) and [README.ru.md](https://github.com/mousrobys/opencode-screen-control/blob/main/README.ru.md) (Russian).
- **MIT license**.

---

## Installation / Установка

### Option A — git (recommended) / Вариант A — git (рекомендуется)

```powershell
git clone https://github.com/mousrobys/opencode-screen-control "$HOME\.config\opencode\skills\opencode-screen-control"
```

OpenCode automatically discovers the nested `skills\screen-control\SKILL.md` and registers the skill as **`screen-control`**. No restart needed.

### Option B — release zip (no git) / Вариант B — архив релиза (без git)

```powershell
$dest = Join-Path $HOME '.config\opencode\skills'
New-Item -ItemType Directory -Force -Path $dest | Out-Null
Invoke-WebRequest 'https://github.com/mousrobys/opencode-screen-control/releases/download/v1.0.0/screen-control-v1.0.0.zip' -OutFile "$env:TEMP\screen-control.zip"
Expand-Archive "$env:TEMP\screen-control.zip" -DestinationPath $dest -Force
```

The archive extracts to `...\skills\screen-control\` containing `SKILL.md` and `scripts\`.

### Verify / Проверка

```powershell
$ui = Join-Path $HOME '.config\opencode\skills\screen-control\scripts'
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\screenshot.ps1" -List
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\window.ps1" active
```

Then ask your agent: *"Look at my screen and tell me which window is in front"* / «Посмотри, что у меня на экране, и скажи, какое окно сейчас впереди».

Full tutorial with troubleshooting: **[docs/INSTALL.md](https://github.com/mousrobys/opencode-screen-control/blob/main/docs/INSTALL.md)** (English + Русский).

---

## Requirements / Требования

- Windows 10 or Windows 11
- Windows PowerShell 5.1 (built in) or PowerShell 7+
- OpenCode V2 (recent version)
- No Python, Node, browser drivers or third-party modules

## Notes and limitations / Примечания и ограничения

- Locked workstation / UAC / secure desktop: screenshots fail with `The handle is invalid` or `active` shows `"foreground": false` — the agent stops and asks the user to unlock the PC.
- Elevated (admin) apps cannot receive synthetic input unless OpenCode also runs elevated (Windows UIPI).
- Store/UWP apps (Notepad, Calculator, Paint, Settings…) launch through a stub process; use `window.ps1 wait -Process <Name>` to find the real window.
- There is no OCR layer — the model reads the screenshot image directly.

## Checksums / Контрольные суммы

`screen-control-v1.0.0.zip` — 22 438 bytes

```text
SHA-256  3d2fb51e57817196308d6b3771b658ff4426d8ee047e8c97a4e79b0baf69a8ad
```

Verify in PowerShell:

```powershell
(Get-FileHash "$HOME\Downloads\screen-control-v1.0.0.zip" -Algorithm SHA256).Hash.ToLower()
```

The same checksum is attached to the release as `SHA256SUMS.txt`.

## Repository / Репозиторий

- GitHub: https://github.com/mousrobys/opencode-screen-control
- Releases: https://github.com/mousrobys/opencode-screen-control/releases
- Install tutorial: https://github.com/mousrobys/opencode-screen-control/blob/main/docs/INSTALL.md
- License: MIT © 2026 mousrobys

---

**If Screen Control saves you time, please ⭐ star the repository — it helps other OpenCode users find it.**
**Если Screen Control экономит вам время — поставьте ⭐ репозиторию, это помогает другим пользователям OpenCode найти навык.**

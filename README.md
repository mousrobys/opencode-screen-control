# Screen Control — OpenCode skill for Windows desktop automation, media and publishing

**English** | [Русский](README.ru.md)

![Screen Control banner](docs/images/banner.svg)

[![Version](https://img.shields.io/badge/version-2.0.0-22d3ee?style=flat-square)](../../releases/tag/v2.0.0)
[![License](https://img.shields.io/badge/license-MIT-34d399?style=flat-square)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-Windows%2010%20%7C%2011-60a5fa?style=flat-square)](#requirements)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B%20%7C%207%2B-818cf8?style=flat-square)](#requirements)
[![Core dependencies](https://img.shields.io/badge/core%20dependencies-none-fbbf24?style=flat-square)](#requirements)

> **Let your OpenCode agent see your screen and use your PC like a human — and produce and publish content while it is there.**
> Screenshots, mouse, keyboard, windows, programs and clipboard, plus web research, photo and music downloads, video editing (ffmpeg / CapCut), YouTube thumbnails (Photoshop / GDI+), YouTube uploads with descriptions modelled on a channel's old videos, and Google Drive uploads — with a safety-first confirmation model.

**Screen Control** is a skill for [OpenCode](https://opencode.ai). Once installed, your agent can take real screenshots of the desktop, read them, click buttons, type text in any language, press hotkeys, open and switch programs, and verify every step with a fresh screenshot — instead of guessing. Since **v2.0.0** it also covers the "make and publish" pipeline around the GUI: research on the web, download CC-licensed photos and music, cut and join clips, add music, change speed, grab a frame, build a 1280×720 thumbnail in Adobe Photoshop (or with built-in GDI+), analyse a YouTube channel's description style, upload the video with a matching description, and upload/share files on Google Drive.

The GUI core is pure Windows PowerShell 5.1 and .NET (both ship with Windows 10/11) — no Python, Node packages or browser drivers. The media and upload scripts reuse optional tools already on your PC (`ffmpeg`/`ffprobe`, CapCut, Adobe Photoshop, Google OAuth tokens that you create yourself).

---

## Table of contents

- [Why Screen Control](#why-screen-control)
- [What's new in v2.0.0](#whats-new-in-v200)
- [Features](#features)
- [How it works](#how-it-works)
- [Safety model](#safety-model)
- [Requirements](#requirements)
- [Installation](#installation)
- [Quick start: what to ask your agent](#quick-start-what-to-ask-your-agent)
- [Scripts reference](#scripts-reference)
- [Google API tokens (YouTube, Drive)](#google-api-tokens-youtube-drive)
- [Example session](#example-session)
- [Repository layout](#repository-layout)
- [Troubleshooting and limitations](#troubleshooting-and-limitations)
- [Releases](#releases)
- [Contributing](#contributing)
- [License](#license)

---

## Why Screen Control

Coding agents can edit files and run commands, but they are blind when the task lives in a GUI: "open OBS", "click Save", "fill this form", "check what is on my screen". And even with GUI access, a content task — find material, edit a video, make a cover, upload it — takes a dozen separate tools. Screen Control gives the agent eyes and hands for the Windows desktop **and** a compact toolbox for that content pipeline, in a controlled way:

- **Sees** — captures any monitor or exact region as an image the model reads directly.
- **Acts** — moves and clicks the mouse, types Unicode text, sends hotkeys, opens windows and apps.
- **Asks first** — read-only actions are free, everything that changes your computer or is visible to others needs your confirmation.
- **Verifies** — the skill enforces a strict *Look → Confirm → Act → Verify* loop, so the agent never fires blind clicks.
- **Makes** — searches the web, downloads CC photos and music, edits video with ffmpeg, drives CapCut in the GUI, builds thumbnails in Photoshop (COM) or GDI+.
- **Publishes** — analyses a YouTube channel's old descriptions, uploads the video (resumable, + thumbnail + playlist), uploads and shares files on Google Drive.
- **Zero core dependencies** — pure PowerShell + Win32/.NET for all GUI work; optional tools are detected and a clear fallback is offered.

## What's new in v2.0.0

- **Web research (`web.ps1`)** — DuckDuckGo search with Bing fallback, page text extraction, file download, CC photo search (Openverse) and music search (Internet Archive).
- **Video (`video.ps1`)** — `probe`, `trim`, `concat`, `extract-audio`, `add-music` (replace or `-Mix`, auto-loop), `speed`, `thumbnail` (grab a cover frame), `capcut` (locate the editor).
- **Thumbnails** — `image.ps1 make-thumb` (GDI+, zero deps) and `photoshop.ps1 make-thumb` (Adobe Photoshop COM + JSX, real editable text layers with drop shadow, ~13 s on a warm run).
- **YouTube (`youtube.ps1`)** — `channel`, `template` (description analytics: length, opening lines, repeated footer/lines, links, hashtags, emojis, samples), `upload` (resumable, optional thumbnail + playlist), `update`.
- **Google Drive (`gdrive.ps1`)** — resumable `upload` of one or many files, `-Share anyone`, `share`, `mkdir`, `list`, `folders`, `detect` (Drive for desktop).
- **Faster GUI control** — `keyboard.ps1 type` no longer sleeps between characters, hotkeys/clicks use 1 ms timer precision (`timeBeginPeriod(1)`) and shorter settle delays. Measured on a 470-character mixed English/Cyrillic text: ~0.5 s inside the typing loop vs ~7.4 s in v1 style (about 14×), or ~1.4 s vs ~7.5 s end-to-end including PowerShell start-up.
- **Safety rules extended** to downloads, file outputs, uploads and sharing; tokens/secrets are never printed or stored by the skill.

## Features

![Feature overview](docs/images/features.svg)

| Area | What the agent can do | Script |
| --- | --- | --- |
| **Screenshots** | Whole virtual desktop, a single monitor, or a `x,y,w,h` region; PNG or JPEG; optional downscale; monitor list with physical coordinates | `screenshot.ps1` |
| **Mouse** | Current position, smooth animated hover, left / right / middle click, double-click, drag, scroll, button down/up | `mouse.ps1` |
| **Keyboard** | Type Unicode text (Cyrillic, emoji, symbols) on any layout; hotkeys such as `CTRL+S`, `ALT+TAB`, `WIN+D`, `F5`; fast clipboard paste with optional clipboard restore | `keyboard.ps1` |
| **Windows** | List visible windows, read the foreground window, find a window by title / process / handle, focus, minimize, maximize, restore, move, close, wait until a window appears | `window.ps1` |
| **Programs** | Launch executables, documents, shell URIs (`ms-settings:…`) and URLs; list windowed processes; stop processes | `app.ps1` |
| **Clipboard** | Read and write clipboard text | `clipboard.ps1` |
| **Web** | Search (DuckDuckGo, Bing fallback), read a page as text, download a file, find and download CC photos (Openverse), find and download music (Internet Archive) | `web.ps1` |
| **Video** | Probe, trim, concat, extract audio, add/replace music (with loop and mix), change speed, grab a frame; find CapCut | `video.ps1` |
| **Images** | Info, resize, make a 1280×720 cover with title/subtitle overlay using GDI+ | `image.ps1` |
| **Photoshop** | Same cover built inside Adobe Photoshop with editable text layers, gradient, drop shadow; open an image in Photoshop | `photoshop.ps1` |
| **YouTube** | Read a channel's recent videos, analyse how its descriptions are written, upload a video (resumable, + thumbnail + playlist), update title/description/tags/privacy | `youtube.ps1` |
| **Google Drive** | Resumable upload, link sharing, permissions, folders, listing, detect the Drive desktop client | `gdrive.ps1` |

Highlights:

- **Multi-monitor & DPI aware** — all coordinates are physical pixels; monitors left of or above the primary screen use negative coordinates.
- **Unicode typing that just works** — text is sent with `KEYEVENTF_UNICODE`, so Cyrillic and other non-Latin text works regardless of the active keyboard layout.
- **Reliable foreground switching** — uses `AttachThreadInput`, `BringWindowToTop` and an ALT-tap fallback to bring the target window to the front.
- **Token-friendly screenshots** — crop a region instead of sending a full 4K image; `-MaxWidth` downscales when you need an overview.
- **Packaged app aware** — Notepad, Calculator, Paint, Settings, Photos etc. launch through a stub process; the skill explains how to find the real window.
- **Resumable Google uploads** — large videos and files go up in resumable sessions (HTTP 308 handling at the socket level), with clear Google API error messages.
- **Sensible fallbacks** — no Photoshop? GDI+ `image.ps1` still makes the cover. No full ffmpeg? CapCut's bundled ffmpeg handles probe/trim/extract/thumbnail, and the skill says what is missing. No ffmpeg at all? CapCut's GUI is driven instead.
- **Bilingual docs** — skill instructions are in English; the human docs are in English and Russian.

## How it works

![Workflow: Look, Confirm, Act, Verify](docs/images/workflow.svg)

Every GUI task follows the same loop:

1. **Look** — `screenshot.ps1` + `window.ps1 list/active`. The agent views the image with the Read tool; there is no OCR layer.
2. **Confirm** — if the next step changes state (click, typing, launching an app, hotkey, closing a window, writing or downloading a file, uploading or sharing), the agent asks you in one short message. If your request already describes the whole plan, that is treated as confirmation for those steps.
3. **Act** — one action per call: a click, a typed line, a hotkey, a launch — or one deterministic script call (`web.ps1`, `video.ps1`, `youtube.ps1`…).
4. **Verify** — a fresh screenshot after a GUI action, or the script's JSON output after a media call; if it failed, look again instead of clicking blindly.

The model reads screenshots natively; the scripts only capture pixels, synthesize input, or run the media tool and report JSON.

## Safety model

| Without asking (read-only / harmless) | Asks first (changes state or is externally visible) | Never |
| --- | --- | --- |
| Screenshots, listing windows/processes, reading clipboard, cursor position, hover moves, waiting; web search / fetch / media search without download; `video.ps1 probe`/`capcut`, `image.ps1 info`, `photoshop.ps1 info`, `gdrive.ps1 detect`, `youtube.ps1 channel`/`template` | Mouse clicks, drag, scroll; typing, hotkeys, paste, clipboard writes; focusing / minimizing / moving / closing windows; starting and stopping programs; downloads and any file written by media scripts; `photoshop.ps1 open`; uploading, updating, sharing, creating folders on YouTube / Google Drive | Typing passwords, PINs or card data; clicking UAC / SmartScreen / security prompts; accepting licenses; sending messages or paying without explicit permission; unlocking the workstation; printing, quoting or storing OAuth tokens, client secrets or token files; signing in to Google on the user's behalf; downloading pirated or unlicensed material |

- Irreversible or externally visible actions (sending a message, publishing a video, making a Drive file "anyone with the link", deleting files, `-Force` kill, closing unsaved documents) always need a specific confirmation, even inside a plan.
- Uploads default to the safest option: YouTube `-Privacy private`, Drive files not shared unless `-Share anyone` is passed.
- If the desktop is locked or a UAC prompt appears, the agent stops and asks you to handle it.
- The agent is instructed never to enter credentials or personal data from your screen into other apps or messages.

> The confirmation model is enforced by the skill prompt. It is a strong behavioral guardrail, not a hard sandbox — review what an agent does, especially on important machines.

## Requirements

| Requirement | Details |
| --- | --- |
| OS | Windows 10 or Windows 11 |
| OpenCode | Any recent V2 version — skills are discovered automatically from `~/.config/opencode/skills` |
| PowerShell | Windows PowerShell 5.1 (built in) or PowerShell 7+ |
| Core dependencies | None — no Python, Node, browser automation or third-party modules for GUI, web, GDI+ image, YouTube and Drive scripts |
| Permissions | Normal user session. Elevated (admin) windows cannot be controlled unless OpenCode itself runs elevated (Windows UIPI). |

Optional, only for specific v2 features (each is detected at run time):

| Feature | Needs | If missing |
| --- | --- | --- |
| `video.ps1` (all ffmpeg actions) | `ffmpeg`/`ffprobe` on `PATH`, via `$env:FFMPEG_PATH`, WinGet/Chocolatey links, or CapCut's bundled ffmpeg | Script says what is missing; CapCut GUI can still be driven |
| Full video editing (H.264 output, speed, concat of mixed clips) | A normal ffmpeg build such as `winget install Gyan.FFmpeg` (CapCut's ffmpeg has no `libx264`) | `probe`, `trim`, `extract-audio`, `thumbnail` still work with CapCut's build |
| CapCut editing in the GUI | CapCut installed (`video.ps1 capcut` finds `CapCut.exe`) | Use ffmpeg actions instead |
| `photoshop.ps1 make-thumb` | Adobe Photoshop installed and registered for COM (`Photoshop.Application`) | Falls back to `image.ps1 make-thumb` (GDI+, zero dependencies) |
| `youtube.ps1 upload/update`, `gdrive.ps1` upload/share/folders/list | A Google OAuth token file with YouTube Data API v3 / Drive API scope (see [Google API tokens](#google-api-tokens-youtube-drive)) | Scripts exit with a clear "token required" / Google API error message |

## Installation

Full step-by-step tutorial with verification and uninstall: **[docs/INSTALL.md](docs/INSTALL.md)**.

### Option A — git clone (recommended, easy updates)

```powershell
git clone https://github.com/mousrobys/opencode-screen-control "$HOME\.config\opencode\skills\opencode-screen-control"
```

The skill lives inside the repository at `skills\screen-control\SKILL.md`; OpenCode finds nested skills automatically and registers it with the ID `screen-control`.

> Using XDG paths or macOS/Linux for the config folder? Use `~/.config/opencode/skills/` equivalently. The scripts themselves need Windows.

### Option B — release archive (no git)

Download [`screen-control-v2.0.0.zip`](../../releases/download/v2.0.0/screen-control-v2.0.0.zip) from the [Releases page](../../releases), then:

```powershell
$dest = Join-Path $HOME '.config\opencode\skills'
New-Item -ItemType Directory -Force -Path $dest | Out-Null
Invoke-WebRequest 'https://github.com/mousrobys/opencode-screen-control/releases/download/v2.0.0/screen-control-v2.0.0.zip' -OutFile "$env:TEMP\screen-control.zip"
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
    ├── gdrive.ps1
    ├── image.ps1
    ├── keyboard.ps1
    ├── mouse.ps1
    ├── photoshop.ps1
    ├── screenshot.ps1
    ├── video.ps1
    ├── web.ps1
    ├── window.ps1
    └── youtube.ps1
```

### Verify

No restart is needed — OpenCode reloads skills on save and picks up new folders at the next step. Ask your agent:

> Look at my screen and tell me which window is in front.

The agent should load the `screen-control` skill (for example by mentioning `@screen-control`) and call `screenshot.ps1` and `window.ps1 active`. If the skill list does not refresh, run `/reload` in OpenCode.

You can also test the scripts directly:

```powershell
$ui = Join-Path $HOME '.config\opencode\skills\screen-control\scripts'
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\screenshot.ps1" -List
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\web.ps1" search -Query "opencode skills" -Count 3
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\video.ps1" capcut
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\photoshop.ps1" info
```

### Update / uninstall

- **Option A:** `git -C "$HOME\.config\opencode\skills\opencode-screen-control" pull`
- **Option B:** download the newer release archive and repeat the extraction command.
- **Uninstall:** delete the `opencode-screen-control` folder (Option A) or the `screen-control` folder (Option B) and run `/reload`.
- **Upgrading from v1.0.0:** just update/overwrite — the six original scripts keep their interface (only faster), new scripts are added. Nothing to configure.

## Quick start: what to ask your agent

| Ask (English) | Ask (Русский) |
| --- | --- |
| "Look at my screen and tell me what is open." | «Посмотри, что у меня на экране, и скажи, какие окна открыты.» |
| "Open Notepad, type a draft 'hello' and do not save it." | «Открой Блокнот, напиши черновик „привет“ и не сохраняй.» |
| "Fill the form fields on screen, but don't press Send yet." | «Заполни поля формы на экране, но кнопку „Отправить“ пока не нажимай.» |
| "Search the web for the latest ffmpeg release and summarise it with links." | «Поищи в интернете последний релиз ffmpeg и коротко перескажи со ссылками.» |
| "Find a CC-licensed photo of a red fox in snow and download it." | «Найди фото рыжей лисы в снегу с CC-лицензией и скачай его.» |
| "Find calm lofi music on the Internet Archive and check its licence." | «Найди спокойную lofi-музыку на Internet Archive и проверь лицензию.» |
| "Cut these three clips, join them, add the music at 25% volume, speed up 1.5×, and don't touch the original files." | «Обрежь эти три клипа, склей, добавь музыку на 25% громкости, ускорь в 1,5 раза, оригиналы не трогай.» |
| "I'm editing this in CapCut — open it, import the clip, add auto captions, export 1080p." | «Я монтирую в CapCut — открой его, импортируй клип, добавь автосубтитры, экспортируй 1080p.» |
| "Grab a frame from the final video and make a YouTube thumbnail in Photoshop: title '…', subtitle '…'." | «Возьми кадр из готового видео и сделай обложку для YouTube в Photoshop: заголовок „…“, подзаголовок „…“.» |
| "Look at my last 15 videos on YouTube and write a description for the new one in the same style." | «Посмотри мои последние 15 видео на YouTube и напиши описание для нового в том же стиле.» |
| "Upload the video to YouTube as unlisted with that description and the thumbnail." | «Загрузи видео на YouTube как „доступ по ссылке“ с этим описанием и обложкой.» |
| "Upload the project archive to my Google Drive folder and send me the link." | «Загрузи архив проекта в папку на Google Диске и пришли ссылку.» |

The agent translates your goal into skill commands, asks for confirmation before anything that changes state or is visible to others, and shows/verifies the result with screenshots or JSON output.

## Scripts reference

All scripts print one line of JSON on success and exit non-zero on errors. Run them with:

```powershell
$ui = Join-Path $HOME '.config\opencode\skills\screen-control\scripts'
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\<script>" <args>
```

### GUI core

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
| `keyboard.ps1` | Unicode text (fast, no pauses by default) | `keyboard.ps1 type -Text "Hello, мир!"` · `type -Text "..." -DelayMs 10` for picky apps |
| | Text from UTF-8 file | `keyboard.ps1 type -TextFile C:\temp\text.txt` |
| | Hotkey | `keyboard.ps1 key -Keys "CTRL+S"` |
| | Paste via clipboard | `keyboard.ps1 paste -Text "long text" -RestoreClipboard` |
| `window.ps1` | List windows / foreground window | `window.ps1 list` · `window.ps1 active` |
| | Focus / minimize / maximize / restore | `window.ps1 focus -Title "*Notepad*"` · `minimize` · `maximize` · `restore` |
| | Move / close / wait | `window.ps1 move -Title "*Notepad*" -X 100 -Y 100 -Width 900 -Height 600` · `close` · `wait -Title "*Notepad*" -TimeoutSec 15` |
| `app.ps1` | Launch program / file / URI / URL | `app.ps1 start -Target notepad` · `app.ps1 start -Target "ms-settings:display"` |
| | List windowed processes / stop a program | `app.ps1 running` · `app.ps1 stop -Name notepad` |
| `clipboard.ps1` | Read / write text | `clipboard.ps1 get` · `clipboard.ps1 set -Text "abc"` |

### Research, media and publishing

| Script | Action | Example |
| --- | --- | --- |
| `web.ps1` | Web search (DuckDuckGo, Bing fallback) | `web.ps1 search -Query "opencode skills" -Count 8` |
| | Page as readable text | `web.ps1 fetch -Url "https://example.com/article" -MaxChars 4000` |
| | Download a file | `web.ps1 download -Url "https://site/file.zip" -OutFile "C:\dir\file.zip"` |
| | Search CC photos (Openverse) | `web.ps1 image -Query "red fox in snow" -Count 8` |
| | Download the best JPEG/PNG match | `web.ps1 image -Query "red fox in snow" -Download -Index 2 -OutDir "C:\assets"` |
| | Search music (Internet Archive) | `web.ps1 music -Query "lofi hip hop" -Count 8` |
| | Download a track | `web.ps1 music -Query "lofi hip hop" -Download -Index 1 -OutDir "C:\assets\music"` |
| `video.ps1` | Probe media | `video.ps1 probe -File "C:\clips\raw.mp4"` |
| | Cut a clip | `video.ps1 trim -File raw.mp4 -Start 00:00:02 -End 00:00:08 -OutFile part1.mp4` |
| | Join clips | `video.ps1 concat -Files "a.mp4,b.mp4,c.mp4" -OutFile full.mp4` |
| | Extract audio | `video.ps1 extract-audio -File in.mp4 -OutFile voice.mp3` |
| | Add / replace music (loops, `-Mix`, `-Volume`) | `video.ps1 add-music -File in.mp4 -Audio track.mp3 -Volume 0.25 -OutFile final.mp4` |
| | Change speed | `video.ps1 speed -File in.mp4 -Factor 1.5 -OutFile fast.mp4` |
| | Grab a frame for a cover | `video.ps1 thumbnail -File final.mp4 -Time 00:00:03 -Width 1280 -OutFile bg.jpg` |
| | Locate CapCut | `video.ps1 capcut` |
| `image.ps1` | Image info | `image.ps1 info -Image "C:\assets\photo.jpg"` |
| | Resize | `image.ps1 resize -Image in.jpg -OutFile out.jpg -Width 1280` |
| | 1280×720 cover with title (GDI+) | `image.ps1 make-thumb -Image bg.jpg -Title "My video" -Subtitle "episode 12" -OutFile thumb.jpg` |
| `photoshop.ps1` | Is Photoshop available | `photoshop.ps1 info` |
| | Cover in Photoshop (editable text layers) | `photoshop.ps1 make-thumb -Image bg.jpg -Title "My video" -Subtitle "episode 12" -OutFile thumb.jpg` |
| | Open an image in Photoshop | `photoshop.ps1 open -Image "C:\assets\photo.jpg"` |
| `youtube.ps1` | Channel's recent videos | `youtube.ps1 channel -Channel "@handle" -Count 10` |
| | Description style analysis | `youtube.ps1 template -Channel "@handle" -Count 15` |
| | Upload (resumable) | `youtube.ps1 upload -File final.mp4 -Title "..." -DescriptionFile desc.txt -Tags "a,b" -Privacy private -Thumbnail thumb.jpg -TokenFile token.json` |
| | Update an existing video | `youtube.ps1 update -VideoId "ID" -Title "..." -Description "..." -TokenFile token.json` |
| `gdrive.ps1` | Upload / share / folders | `gdrive.ps1 upload -File "C:\out\final.mp4" -ParentId <id> -Share anyone -TokenFile token.json` |
| | List / find folders | `gdrive.ps1 folders -Name "Project" -TokenFile token.json` · `gdrive.ps1 list -ParentId <id> -TokenFile token.json` |
| | New folder | `gdrive.ps1 mkdir -Name "Project X" -ParentId <id> -TokenFile token.json` |
| | Is Drive for desktop installed? | `gdrive.ps1 detect` |

The complete command reference, argument names, safety rules, recipes and troubleshooting table live in **[skills/screen-control/SKILL.md](skills/screen-control/SKILL.md)**.

## Google API tokens (YouTube, Drive)

`youtube.ps1 upload/update` and the `gdrive.ps1` actions that touch your Drive need a Google OAuth 2.0 **access token** with the right scope. The skill never signs you in and never stores or prints the token — you create it yourself and pass only the path:

```powershell
youtube.ps1 upload ... -TokenFile "C:\path\google-token.json"
```

The JSON file can contain just an `access_token`, or a refreshable set so the scripts renew it automatically:

```json
{
  "access_token": "ya29....",
  "expires_at": 1799999999,
  "refresh_token": "1//...",
  "client_id": "123-abc.apps.googleusercontent.com",
  "client_secret": "GOCSPX-..."
}
```

How to obtain one (one-time, in your own Google Cloud project):

1. Create a project at [console.cloud.google.com](https://console.cloud.google.com), enable **YouTube Data API v3** (for `youtube.ps1`) and/or **Google Drive API** (for `gdrive.ps1`).
2. Configure the OAuth consent screen (External, add yourself as a test user), create an **OAuth client ID** of type *Desktop app*, and note the client ID and client secret.
3. Get a refresh token with the scopes you need — `https://www.googleapis.com/auth/youtube.upload` (or `youtube` / `youtube.force-ssl` for `update`, playlist insertion and thumbnail setting) and `https://www.googleapis.com/auth/drive.file` (or `drive`) — using the OAuth 2.0 Playground (*OAuth 2.0 Playground → gear → Use your own OAuth credentials*) or `gcloud auth application-default login`-style tooling.
4. Save the four values into `google-token.json` as shown above. Keep the file private; do not commit or paste it anywhere.

Notes:

- If the token is expired or revoked, the scripts report `Google API error: Request had invalid authentication credentials ... [authError]` — issue a fresh token or add refresh fields.
- Scopes: `[insufficientPermissions]` means the token lacks the scope.
- **YouTube audit caveat:** in a Google Cloud project that has not passed YouTube's audit, API uploads are locked to `private` even if you ask for `public`/`unlisted`. The script reports the real `privacy` and suggests publishing from YouTube Studio (link included in output).
- Quota: one YouTube upload costs ~1600 units of the default 10 000/day quota.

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

```text
User: Make a video from these clips with calm music, make a cover in Photoshop and upload it
      to my YouTube channel as unlisted, description in the style of my old videos.

Agent: [video.ps1 probe ...]                    -> durations, codecs
       [web.ps1 music -Query "calm ambient"]    -> licence checked, asks to download
       (confirmed) [web.ps1 music -Download ...]
       [video.ps1 trim ...] [video.ps1 concat ...] [video.ps1 add-music -Volume 0.25 ...]
       [video.ps1 thumbnail -File final.mp4 -Time 00:00:03 -OutFile bg.jpg]
       [photoshop.ps1 make-thumb -Image bg.jpg -Title "..." -OutFile thumb.jpg]   -> 13 s
       [youtube.ps1 template -Channel "@mychannel" -Count 15]  -> length/links/footer style
       -> drafts title + description (+ CC credits), shows them, waits for explicit "yes"
       (confirmed) [youtube.ps1 upload -File final.mp4 -Title ... -DescriptionFile desc.txt
                    -Thumbnail thumb.jpg -Privacy unlisted -TokenFile ...]
       -> {"videoId":"...","url":"...","studioUrl":"...","privacy":"unlisted"}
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
│   ├── release-notes-v2.0.0.md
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
            ├── gdrive.ps1
            ├── image.ps1
            ├── keyboard.ps1
            ├── mouse.ps1
            ├── photoshop.ps1
            ├── screenshot.ps1
            ├── video.ps1
            ├── web.ps1
            ├── window.ps1
            └── youtube.ps1
```

## Troubleshooting and limitations

| Symptom / limitation | Explanation |
| --- | --- |
| Screenshot fails with `The handle is invalid` | The workstation is locked, a secure (UAC) desktop is active, or the session is disconnected. Unlock the PC and keep it awake. |
| `window.ps1 active` returns `"foreground": false` | No active input desktop — the desktop is locked or the display is off. |
| Clicks or keys do nothing in a specific app | The app is elevated (admin) and OpenCode is not; Windows UIPI blocks synthetic input. Run OpenCode elevated or do that step manually. |
| Characters dropped or duplicated in Windows 11 Notepad / other WinUI apps | Fast synthetic Unicode input overwhelms the WinUI text stack. Use `keyboard.ps1 paste -Text ... -RestoreClipboard` (atomic) or `type -DelayMs 10`–`15`. Classic Win32 edit fields and browsers are fine. |
| UAC prompt or "Open file — security warning" | The skill never operates secure-desktop prompts. Approve or decline them yourself. |
| Screenshot is black | Display off / locked session; or a protected (DRM) surface. |
| No OCR | The model reads the screenshot directly. Crop a `-Region` if text is too small. |
| Windows only | Scripts rely on `user32.dll`, `System.Windows.Forms` and `System.Drawing`. |
| Packaged Store apps | Launching `notepad` / `calc` / `mspaint` returns a stub that exits immediately; use `window.ps1 wait -Process Notepad` to find the real window. |
| Screenshots in `%TEMP%` | Captures are written to `%TEMP%\opencode\screen\`; media defaults go to `%TEMP%\opencode\media\`. They may contain private info — do not share them and clean them up. |
| `web.ps1 search`: `No results` | Both engines returned nothing (network block or captcha). Try `-Engine bing`, a simpler query, or open the search in the browser GUI. |
| `web.ps1 image`: saved `.webp` or `No images found` | Some CDNs serve WebP regardless of the URL. The script already retries the next results (check `saved.resultIndex`); if it still fails, use simpler English keywords or convert the WebP in Photoshop. GDI+ cannot decode WebP. |
| `web.ps1 music -Download` fails | The archive.org item has no plain audio file or is restricted. Pick another `-Index` or query. Always check `license` before publishing. |
| `ffmpeg not found` / `No usable H.264 encoder` | Only CapCut's stripped ffmpeg was found (no `libx264`). Install a normal build: `winget install Gyan.FFmpeg`, or download from ffmpeg.org and set `$env:FFMPEG_PATH`. `probe`, `trim`, `extract-audio`, `thumbnail` still work with CapCut's build. |
| `photoshop.ps1`: `Adobe Photoshop COM is not available` | Photoshop is not installed or not registered for COM. Fall back to `image.ps1 make-thumb`. |
| `photoshop.ps1 make-thumb` is slow the first time | Cold start of Photoshop can take 10–60 s; a warm run takes ~13 s. Wait for the JSON — do not kill it. |
| `Google access token required ...` | Pass `-TokenFile <path>` (or `-AccessToken`), see [Google API tokens](#google-api-tokens-youtube-drive). Never ask the user to paste a token into chat if a file path works. |
| `Google API error: ... [authError]` | Token expired or revoked and the token file has no refresh data. Issue a fresh token or add `refresh_token`, `client_id`, `client_secret`. |
| `Google API error: ... [insufficientPermissions]` | Token lacks the scope, or the account is not a test user of the OAuth project. |
| YouTube upload says `privacy: private` although `public`/`unlisted` was requested | The API project has not passed YouTube's audit; API uploads are locked private. Publish from YouTube Studio (link in output) or the browser GUI. |
| `Google API error: ... [quotaExceeded]` | Daily API quota is used up (YouTube upload ≈ 1600 units). Retry tomorrow or use the browser GUI. |
| `gdrive.ps1 upload` reports `shareError` | The file was uploaded but link sharing is blocked by the Workspace policy or the token cannot change sharing. Share manually or use a personal Drive. |
| `youtube.ps1 channel/template`: `Cannot read the channel feed` | youtube.com is unreachable, or the handle does not exist. Check `-Channel` (use the `UC...` id or full URL) and the connection. |

## Releases

- **[All releases](../../releases)** — every version with source code (zip / tar.gz), download links and install instructions.
- **[v2.0.0 — media, research and publishing](../../releases/tag/v2.0.0)** — web search and downloads, CC photos and music, ffmpeg video editing, CapCut detection, Photoshop and GDI+ thumbnails, YouTube channel analysis / uploads / updates, Google Drive uploads and sharing, faster typing and input.
  - Skill archive: `screen-control-v2.0.0.zip` (attached to the release, with `SHA256SUMS.txt`)
  - Release notes: [docs/release-notes-v2.0.0.md](docs/release-notes-v2.0.0.md)
- **[v1.0.0 — first release](../../releases/tag/v1.0.0)** — version 1: complete GUI skill, six scripts, bilingual docs, MIT license.
- **[CHANGELOG.md](CHANGELOG.md)** — what changed in each version.

## Contributing

Issues and pull requests are welcome. Ideas that fit the project:

- additional window actions (resize from edges, snap, always-on-top),
- more `web.ps1` sources and better photo search (JPEG-only filters),
- batch video actions (multiple clips → one command) and subtitle burn-in via ffmpeg,
- more recipes in `SKILL.md` (browser, Explorer, Office, CapCut scenes),
- translations of the docs.

Please keep the safety model intact: read-only by default, confirm state-changing and externally visible actions, never handle credentials, tokens or UAC.

If Screen Control saves you time, **star the repository** — it helps other OpenCode users find it.

## License

[MIT](LICENSE) © 2026 mousrobys

You are free to use, modify and redistribute this skill, including commercially, as long as the copyright notice and license text are kept.

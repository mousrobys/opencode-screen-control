# Screen Control — v2.0.0

**The second release of the OpenCode skill that lets your agent see and use the Windows desktop — now also a content pipeline: research the web, download CC photos and music, edit video with ffmpeg or CapCut, build YouTube thumbnails in Photoshop, analyse a channel's old descriptions and upload matching videos, upload and share files on Google Drive. And the GUI part got noticeably faster.**

**Второй релиз навыка OpenCode, который даёт агенту зрение и руки для рабочего стола Windows — теперь ещё и контентный конвейер: поиск в интернете, скачивание CC-фото и музыки, монтаж видео через ffmpeg или CapCut, обложки для YouTube в Photoshop, разбор старых описаний канала и загрузка видео с похожим описанием, загрузка и шаринг файлов на Google Диске. А работа с интерфейсом стала заметно быстрее.**

---

## Downloads / Скачать

| File | What it is |
| --- | --- |
| [`screen-control-v2.0.0.zip`](https://github.com/mousrobys/opencode-screen-control/releases/download/v2.0.0/screen-control-v2.0.0.zip) | **Ready-to-install skill** (SKILL.md + 13 PowerShell scripts), 64 138 bytes (~63 KB) |
| [Source code (zip)](https://github.com/mousrobys/opencode-screen-control/archive/refs/tags/v2.0.0.zip) / [Source code (tar.gz)](https://github.com/mousrobys/opencode-screen-control/archive/refs/tags/v2.0.0.tar.gz) | Complete repository snapshot (GitHub built-in) — docs, artwork, license, skill |
| [Release notes in the repository](https://github.com/mousrobys/opencode-screen-control/blob/main/docs/release-notes-v2.0.0.md) | This file |

---

## What's new in version 2 / Что нового в версии 2

### Faster GUI control / Быстрее управление интерфейсом

- `keyboard.ps1 type` no longer sleeps between characters by default (`-DelayMs 0`), and the native typing loop submits one SendInput batch per character with `KEYEVENTF_UNICODE` (Cyrillic, emoji and symbols work on any layout).
- `keyboard.ps1` / `mouse.ps1`: 1 ms timer resolution (`timeBeginPeriod(1)`), shorter gaps between modifiers and keys, default click settle delay 40 ms (`-SettleMs` on `mouse.ps1`).
- **Measured** on a 470-character mixed English/Cyrillic text: ~0.5 s inside the typing loop vs ~7.4 s in v1 style (~14× faster); ~1.4 s vs ~7.5 s end to end including PowerShell start-up.
- Heads-up: Windows 11 Notepad (WinUI) can still drop characters under very fast synthetic input — use `keyboard.ps1 paste -Text ... -RestoreClipboard` for long text there, or `type -DelayMs 10`.

### Web research and downloads — `web.ps1` / Поиск и скачивание

- `search` — web search via DuckDuckGo HTML, automatic fallback to Bing; returns title, url, snippet and the engine used.
- `fetch` — download a page and strip HTML into readable text (or `-Html` for raw markup).
- `download` — save any URL to a file.
- `image` — CC-licensed photo search via Openverse (`license_type=commercial`), with licence and ready-to-paste attribution; `-Download` tries the next results automatically if a CDN serves WebP/HTML instead of JPEG/PNG, and reports which result was saved.
- `music` — Internet Archive audio search (sorted by downloads) with licence field and list of audio files; `-Download` saves the smallest audio file of the chosen item.

### Video editing — `video.ps1` (ffmpeg) and CapCut / Монтаж видео

- `probe` — duration, size, codecs, resolution, fps, audio presence.
- `trim` — stream copy by default, `-Reencode` for exact cut at the given time (`ss` / `mm:ss` / `hh:mm:ss`).
- `concat` — join clips; copies when compatible, re-encodes automatically when codecs/sizes differ.
- `extract-audio` — pull the soundtrack out (`-Bitrate`).
- `add-music` — replace the audio with a music track (`-Volume`), `-Mix` to blend with the original, automatic looping when the track is shorter than the video (`-NoLoop` to disable).
- `speed` — re-time video and audio together (`setpts` + `atempo`), e.g. 0.5× slow motion, 1.5× fast.
- `thumbnail` — extract a frame at `-Time` for a cover background.
- `capcut` — find the installed CapCut (`exe`, `version`, and its bundled `ffmpeg` path); launch it with `app.ps1 start` and drive the GUI with the core scripts (import, captions, transitions, export).
- **ffmpeg lookup:** `$env:FFMPEG_PATH` → `PATH` → WinGet/Chocolatey links → CapCut's bundled ffmpeg. Stripped builds (CapCut's lacks `libx264`) are detected and reported with a clear hint; `probe`, `trim`, `extract-audio`, `thumbnail` work even with them. A normal build (e.g. `winget install Gyan.FFmpeg`) is recommended for H.264 output, `speed` and `concat`.

### Thumbnails — `image.ps1` (GDI+) and `photoshop.ps1` / Обложки

- `image.ps1`: `info`, `resize` (JPG/PNG/GIF/BMP, JPEG quality control), and `make-thumb` — a YouTube-ready **1280×720** cover: background scaled to cover and centre-cropped, smooth dark gradient, accent bar, bold wrapped title (up to 3 lines) and subtitle. Zero dependencies; clear error for WebP input.
- `photoshop.ps1`: `info`, `open` (opens an image in the Photoshop GUI), and `make-thumb` — the same 1280×720 cover built **inside Adobe Photoshop** via COM + JSX: native 72-dpi document, full-canvas multi-stop gradient layer, accent bar, paragraph text layers for title (with drop shadow layer style) and subtitle, JPEG export (`-Quality` 1–12). Closes only the document it created and quits Photoshop only if it launched it. Measured ~13 s on a warm Photoshop 2021 (first cold start can take 10–60 s). Falls back to a clear message pointing at `image.ps1 make-thumb` when Photoshop COM is unavailable.
- Both `make-thumb` actions accept `-Accent` (hex colour, default `#22d3ee`), `-Width`, `-Height`, `-Quality`.

### YouTube — `youtube.ps1` / YouTube

- `channel -Channel "@handle" -Count 10` — recent videos of a channel (public RSS feed, no token): id, title, published, views, description. Accepts `@handle`, channel/video URL or `UC...` id.
- `template -Channel "@handle" -Count 15` — **description style analysis** of the channel's old videos: length avg/min/max/median, average lines, how often blank lines / timestamps / links / hashtags / emojis are used, top hashtags, top links, repeated lines/footer blocks (present in ≥50% of descriptions), common opening lines, frequent words, and 3 full samples. The agent uses it to write a new description in the same style instead of a generic one.
- `upload` — **resumable** upload (large files are fine; handles `308 Resume Incomplete`), optional `-Thumbnail` (custom preview) and `-PlaylistId`, tags, category (default 28 Science & Technology), privacy (default **private**), `-DescriptionFile` for long descriptions. Reports `videoId`, `url`, `studioUrl`, the real `privacy` and a note when the API project is not audited (uploads then stay `private`; publish from Studio).
- `update -VideoId ...` — change title, description, tags, category or privacy of an existing video (GET + merge + PUT).

### Google Drive — `gdrive.ps1` / Google Диск

- `upload` — resumable upload of one file or a comma-separated list, optional `-ParentId` (folder), optional `-Share anyone` (link sharing, `-ShareRole reader|writer`), returns `id`, `webViewLink`, shared status and per-file errors.
- `share` — add a permission to an existing file: `anyone`, `user` + `-Email`, `domain` + `-Domain`, role `reader|writer`.
- `mkdir` — create a folder (optionally inside `-ParentId`).
- `list` / `folders` — list files or find folders by name part; folder `id` feeds back into `-ParentId`.
- `detect` — is Google Drive for desktop installed, running, and where are its sync folders (copying a file there syncs it without a token).

### Google auth helpers / Авторизация Google

- One token file for both scripts (`-TokenFile "C:\path\google-token.json"`): either just `access_token`, or `access_token` + `refresh_token` + `client_id` + `client_secret` + `expires_at`, in which case the scripts refresh the access token automatically via `https://oauth2.googleapis.com/token` and cache it back to the file. (`-AccessToken` and raw `-ClientId/-ClientSecret/-RefreshToken` are also accepted.)
- Raw-socket HTTP PUT + resumable-session engine (chunked transfer decoding, `Range`-based resume), readable Google API errors (`[authError]`, `[insufficientPermissions]`, `[quotaExceeded]`…).
- The skill never signs in to Google, never prints or stores tokens/secrets; you create the token in your own Google Cloud project. Live uploads could not be end-to-end tested by the author without a personal OAuth token — error paths and the resumable transport (tested against a local 308 server) are verified; `channel`/`template` are live-tested.

### Skill instructions and docs / Инструкция и документация

- `SKILL.md` rewritten for v2.0.0: script map, extended safety rules (downloads, file outputs, uploads, sharing, tokens, licence attribution for CC media), command reference for all new scripts, Google token setup, YouTube description-matching workflow, CapCut GUI flow, two new recipes (video from clips + Photoshop cover + upload; Drive upload + share) and 15 new troubleshooting rows.
- `README.md` and `README.ru.md` updated: v2 features, optional requirements table, new scripts reference, Google API tokens section, v2 example session, troubleshooting.
- `docs/INSTALL.md` updated (13 scripts, optional tools table, v2 smoke tests, upgrade from v1.0.0).
- Banner version updated to v2.0.0.

---

## Requirements / Требования

- Windows 10 or Windows 11, Windows PowerShell 5.1 (built in) or PowerShell 7+, OpenCode V2 (recent). No Python, Node or third-party modules for the GUI core, `web.ps1`, `image.ps1`, `youtube.ps1` (channel/template), `gdrive.ps1 detect`.
- Optional, per feature: `ffmpeg`/`ffprobe` (full build recommended; CapCut's bundled ffmpeg covers probe/trim/extract-audio/thumbnail), CapCut (GUI editing), Adobe Photoshop with COM (thumbnails; GDI+ fallback exists), a Google OAuth token file (YouTube uploads/updates, Drive uploads/sharing).

## Upgrade from v1.0.0 / Обновление с v1.0.0

```powershell
# Option A (git):
git -C "$HOME\.config\opencode\skills\opencode-screen-control" pull

# Option B (zip):
Invoke-WebRequest 'https://github.com/mousrobys/opencode-screen-control/releases/download/v2.0.0/screen-control-v2.0.0.zip' -OutFile "$env:TEMP\screen-control.zip"
Expand-Archive "$env:TEMP\screen-control.zip" -DestinationPath (Join-Path $HOME '.config\opencode\skills') -Force
```

Script interfaces of the six v1 scripts are unchanged (they only got faster); eight new scripts are added. Nothing to configure.

## Notes and limitations / Примечания и ограничения

- Safety model: read-only actions (screenshots, listings, searches, probes) run freely; clicks, typing, app launches, downloads, any file written by media scripts, uploads, sharing and folder creation need the user's confirmation. Tokens, passwords and UAC prompts are never handled by the agent.
- Screen may lock (`The handle is invalid`, `"foreground": false`): the agent stops and asks the user to unlock.
- CC media: `web.ps1 image` and `web.ps1 music` report licence and attribution — credit the author in published videos; archive.org licences are often empty, check before publishing.
- Default output folders: `%TEMP%\opencode\media\` (downloads/images/music/video) — temporary working files.
- Google API projects that have not passed YouTube's audit lock API uploads to `private`; publish from YouTube Studio (link in output) or via the browser.
- WinUI apps (Windows 11 Notepad) may still garble very fast synthetic typing — use `paste -RestoreClipboard` or `type -DelayMs 10`.

## Checksums / Контрольные суммы

`screen-control-v2.0.0.zip` — 64 138 bytes

```text
SHA-256  e2e8fdfde9a537d5d039be07ce6de734d06c6b0d0320e18e5f5606729c77abe2
```

Verify in PowerShell:

```powershell
(Get-FileHash "$HOME\Downloads\screen-control-v2.0.0.zip" -Algorithm SHA256).Hash.ToLower()
```

The same checksum is attached to the release as `SHA256SUMS.txt` together with the archive.

## Repository / Репозиторий

- GitHub: https://github.com/mousrobys/opencode-screen-control
- Releases: https://github.com/mousrobys/opencode-screen-control/releases
- Install tutorial: https://github.com/mousrobys/opencode-screen-control/blob/main/docs/INSTALL.md
- Changelog: https://github.com/mousrobys/opencode-screen-control/blob/main/CHANGELOG.md
- License: MIT © 2026 mousrobys

---

**If Screen Control saves you time, please ⭐ star the repository — it helps other OpenCode users find it.**
**Если Screen Control экономит вам время — поставьте ⭐ репозиторию, это помогает другим пользователям OpenCode найти навык.**

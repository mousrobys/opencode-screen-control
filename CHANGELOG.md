# Changelog

All notable changes to **Screen Control** are documented in this file.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses [Semantic Versioning](https://semver.org/).

## [2.0.0] - 2026-12-22

Second public release. **Version 2: faster GUI control + media, research and publishing.**

### Added

- `scripts/web.ps1` - web research and downloads: `search` (DuckDuckGo HTML, automatic Bing fallback), `fetch` (page as readable text), `download`, `image` (CC photos via Openverse, retries the next result when a CDN serves WebP instead of JPEG/PNG), `music` (Internet Archive audio search/download). `image`/`music` downloads report licence and ready-to-paste attribution.
- `scripts/video.ps1` - ffmpeg wrapper: `probe`, `trim` (stream copy or `-Reencode`), `concat` (stream copy when compatible, otherwise re-encode), `extract-audio`, `add-music` (replace or `-Mix`, auto-loop with `-NoLoop`, `-Volume`), `speed` (video + audio), `thumbnail` (frame for a cover), `capcut` (locate CapCut). Finds ffmpeg via `$env:FFMPEG_PATH`, `PATH`, WinGet/Chocolatey links, or CapCut's bundled ffmpeg and reports limited builds clearly.
- `scripts/image.ps1` - GDI+ (no dependencies): `info`, `resize`, `make-thumb` (1280x720 cover: centre-crop, dark gradient, accent bar, wrapped title + subtitle, JPEG).
- `scripts/photoshop.ps1` - Adobe Photoshop via COM + JSX: `info`, `open`, `make-thumb` (same 1280x720 cover built with a gradient layer, accent bar and editable paragraph text layers with drop shadow; closes only the document it created and quits Photoshop only if it launched it).
- `scripts/youtube.ps1` - `channel` (recent videos from the public RSS feed, no token), `template` (description style analysis: length stats, opening lines, repeated blocks, links, hashtags, emojis, frequent words, samples), `upload` (resumable upload with HTTP 308 resume, optional `-Thumbnail` and `-PlaylistId`, private by default, reports real privacy / audit limits), `update` (title/description/tags/category/privacy of an existing video).
- `scripts/gdrive.ps1` - `upload` (resumable, one or many files, optional `-ParentId`, optional `-Share anyone`), `share`, `mkdir`, `list`, `folders`, `detect` (Google Drive for desktop install/sync folders).
- Google helpers in `scripts/common.ps1`: OAuth token loading with automatic refresh from a token file, raw-socket PUT/resumable upload (handles `308 Resume Incomplete` that .NET Framework HTTP clients cannot parse), chunked decoding, readable Google API errors.
- High-resolution timer (`timeBeginPeriod(1)`) and a fast batched `TypeText` in `Native` (per-character SendInput batches, `KEYEVENTF_UNICODE`); `keyboard.ps1 type` defaults to `-DelayMs 0`.
- `SKILL.md` rewritten for v2.0.0: script map, extended safety rules (downloads, uploads, sharing, tokens), sections 10-15 for web, video/CapCut, thumbnails, Google tokens, YouTube and Drive, new recipes and troubleshooting rows.

### Changed

- `keyboard.ps1`: `type` is much faster (470-char mixed text: ~0.5 s in the loop vs ~7.4 s in v1 style; ~1.4 s vs ~7.5 s end to end with PowerShell startup). `-DelayMs` now waits after each character (precise millisecond sleep).
- `keyboard.ps1` and `mouse.ps1`: shorter delays between key presses, modifier gaps and after clicks (`SettleMs` default 40 ms), millisecond sleeps via the native timer.
- `mouse.ps1` accepts `-SettleMs`; click/scroll/drag timings were tightened.
- Docs: `README.md`, `README.ru.md`, `docs/INSTALL.md` updated; new `docs/release-notes-v2.0.0.md`; banner version updated.

### Notes

- The GUI core, `web.ps1`, `image.ps1`, `youtube.ps1` and `gdrive.ps1` remain pure Windows PowerShell 5.1 / .NET with no installable dependencies.
- Optional per feature: ffmpeg (normal build for H.264 output/speed/concat; CapCut's bundled ffmpeg covers probe/trim/extract/thumbnail), CapCut (GUI editing), Adobe Photoshop (COM thumbnails; GDI+ `image.ps1` is the fallback), Google OAuth token file for YouTube uploads/updates and Drive uploads/sharing.
- WinUI apps (Windows 11 Notepad) can still drop characters with very fast synthetic typing - use `keyboard.ps1 paste -RestoreClipboard` for long text.
- Live YouTube/Drive uploads need the user's own OAuth token; the scripts never sign in and never print or store secrets.

## [1.0.0] - 2026-12-21

First public release. **Version 1.**

### Added

- `SKILL.md` - OpenCode skill that teaches an agent to look at the Windows desktop and operate it like a user (Look -> Confirm -> Act -> Verify loop, safety rules, recipes, troubleshooting).
- `scripts/screenshot.ps1` - capture the whole virtual desktop, a single monitor or a region; PNG/JPEG; downscaling to save tokens; list monitors.
- `scripts/mouse.ps1` - cursor position, smooth hover moves, left/right/middle clicks, double-click, drag, scroll, press/release.
- `scripts/keyboard.ps1` - Unicode text typing (works with Cyrillic and other layouts), key combinations (`CTRL+S`, `ALT+TAB`, `WIN+D`, `F5`...), clipboard paste with optional clipboard restore.
- `scripts/window.ps1` - list visible windows, foreground window, info, focus/restore, minimize, maximize, move, close, wait for a window.
- `scripts/app.ps1` - launch executables, documents, shell URIs and URLs; list windowed processes; stop processes.
- `scripts/clipboard.ps1` - get/set clipboard text.
- `scripts/common.ps1` - shared DPI-aware Win32/.NET helpers.
- Safety model: screenshots and hovers run freely, every state-changing action (clicks, typing, launching apps, closing windows, hotkeys, clipboard writes) requires user confirmation; passwords, UAC prompts and license consents are never handled by the agent.
- Bilingual documentation (English and Russian), workflow diagram, generated artwork, MIT license.

### Notes

- Requires Windows 10/11 and the built-in Windows PowerShell 5.1+ (PowerShell 7+ also works). No Python, Node or any other dependency.
- Packaged Store/UWP apps (Notepad, Calculator, Paint, Settings, Photos) hand off to another process on launch; the skill explains how to find the real window with `window.ps1 wait`.

# Changelog

All notable changes to **Screen Control** are documented in this file.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses [Semantic Versioning](https://semver.org/).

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

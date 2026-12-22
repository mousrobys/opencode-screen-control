# Installation tutorial — Screen Control v2.0.0

English | [Русский](#установка--русский)

A complete, copy-paste friendly guide. Takes about two minutes. No admin rights, no package managers, no dependencies for the core features.

## What you get

After installation your global OpenCode config contains the skill `screen-control`:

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

## Before you start

| Requirement | How to check |
| --- | --- |
| Windows 10 / 11 | `[Environment]::OSVersion.Version` |
| OpenCode installed | `opencode --version` |
| Windows PowerShell 5.1 (built in) | `powershell -NoProfile -Command "$PSVersionTable.PSVersion.ToString()"` |
| Git (only for Option A) | `git --version` |

Close nothing — OpenCode reloads skills automatically, no restart is required.

### Optional tools (only for the v2 media features you plan to use)

| Tool | Needed for | Check | If absent |
| --- | --- | --- | --- |
| `ffmpeg` / `ffprobe` | `video.ps1` (probe, trim, concat, extract-audio, add-music, speed, thumbnail) | `powershell -File "$ui\video.ps1" capcut` (shows CapCut's bundled ffmpeg) or `ffmpeg -version` | Install with `winget install Gyan.FFmpeg` or download from [ffmpeg.org](https://ffmpeg.org) and set `$env:FFMPEG_PATH`; CapCut's bundled ffmpeg covers probe/trim/extract-audio/thumbnail, but a normal build is needed for H.264 output, `speed` and `concat` |
| CapCut | GUI video editing (`video.ps1 capcut` → `app.ps1 start`) | `powershell -File "$ui\video.ps1" capcut` | Use `video.ps1` (ffmpeg) only |
| Adobe Photoshop | `photoshop.ps1 make-thumb` / `open` | `powershell -File "$ui\photoshop.ps1" info` | `image.ps1 make-thumb` (GDI+, zero dependencies) makes a similar 1280×720 cover |
| Google OAuth token file | `youtube.ps1 upload/update`, `gdrive.ps1 upload/share/mkdir/list/folders` | see [Google API tokens](../README.md#google-api-tokens-youtube-drive) | Everything else works; you create the token yourself in your own Google Cloud project (never commit it) |

`web.ps1`, `image.ps1`, `youtube.ps1 channel/template`, `gdrive.ps1 detect` and all GUI scripts need nothing beyond Windows.

---

## Option A — install with git (recommended)

Open **PowerShell** and run:

```powershell
git clone https://github.com/mousrobys/opencode-screen-control "$HOME\.config\opencode\skills\opencode-screen-control"
```

That is all. OpenCode searches `~/.config/opencode/skills` up to six levels deep and registers the nested `skills\screen-control\SKILL.md` with the skill ID **`screen-control`**.

**Updating later** (also the way to upgrade from v1.0.0):

```powershell
git -C "$HOME\.config\opencode\skills\opencode-screen-control" pull
```

**Uninstalling:** delete the `opencode-screen-control` folder, then run `/reload` in OpenCode.

---

## Option B — install from the release archive (no git)

1. Open the [Releases page](https://github.com/mousrobys/opencode-screen-control/releases) and download `screen-control-v2.0.0.zip` from release **v2.0.0**.
2. In PowerShell:

```powershell
$dest = Join-Path $HOME '.config\opencode\skills'
New-Item -ItemType Directory -Force -Path $dest | Out-Null

# Option B1: download straight from the command line
Invoke-WebRequest 'https://github.com/mousrobys/opencode-screen-control/releases/download/v2.0.0/screen-control-v2.0.0.zip' -OutFile "$env:TEMP\screen-control.zip"

# Option B2: if you downloaded the zip manually, point to it instead:
# $zip = "$HOME\Downloads\screen-control-v2.0.0.zip"

Expand-Archive "$env:TEMP\screen-control.zip" -DestinationPath $dest -Force
```

3. The archive has a top-level `screen-control\` folder, so the result is `...\skills\screen-control\SKILL.md` + `scripts\`.

**Upgrading from v1.0.0:** run the same `Expand-Archive ... -Force` with the v2.0.0 zip — it overwrites the old files and adds the new scripts. No settings to migrate.

**Uninstalling:** delete `%USERPROFILE%\.config\opencode\skills\screen-control`, then run `/reload`.

---

## Option C — manual copy

If you already cloned or downloaded the repository, copy the skill folder manually:

```powershell
$src = "C:\path\to\opencode-screen-control\skills\screen-control"
$dest = Join-Path $HOME '.config\opencode\skills\screen-control'
New-Item -ItemType Directory -Force -Path $dest | Out-Null
Copy-Item "$src\*" $dest -Recurse -Force
```

Do **not** rename the folder — the folder name becomes the skill ID (`screen-control`).

---

## Verify the installation

### 1. Check the files exist

```powershell
Get-ChildItem "$HOME\.config\opencode\skills\screen-control" -Recurse -File |
  ForEach-Object { $_.FullName.Substring($HOME.Length + 1) }
```

Expected: `SKILL.md` and thirteen `.ps1` files under `scripts\`.

### 2. Check the scripts run (read-only smoke test)

```powershell
$ui = Join-Path $HOME '.config\opencode\skills\screen-control\scripts'
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\screenshot.ps1" -List
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\window.ps1" active
# v2 capabilities (all read-only / no files written):
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\web.ps1" search -Query "opencode skills" -Count 3
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\video.ps1" capcut
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\photoshop.ps1" info
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\gdrive.ps1" detect
```

Expected output (similar to):

```json
[{"index":1,"device":"\\\\.\\DISPLAY1","x":0,"y":0,"width":1920,"height":1080,"primary":true}]
{"handle":1234567,"title":"OpenCode","process":"opencode-desktop","pid":4242,"x":147,"y":125,"width":1375,"height":840,"minimized":false,"maximized":false,"foreground":true}
{"action":"search","engine":"ddg","count":3,"results":[...]}
{"found":true,"exe":"C:\\Users\\...\\CapCut\\Apps\\...\\CapCut.exe","version":"...","ffmpegAt":"..."}
{"action":"info","available":true,"version":"22.2.0",...}
{"action":"detect","installed":false,"installPaths":[],"running":[],"syncFolders":[]}
```

If you see `"foreground": false` with a note — lock/unlock your desktop and try again (a locked screen has no active input desktop). `photoshop.ps1 info` returning `"available": false` or `video.ps1 capcut` returning `"found": false` is fine: those features are optional.

### 3. Check OpenCode sees the skill

Start a new OpenCode session and ask:

> Look at my screen and tell me which window is in front.

or mention the skill explicitly: `@screen-control посмотри на экран и скажи, что открыто`.

The agent should load **Screen Control** and call `screenshot.ps1` and `window.ps1 active`. If it does not appear, run `/reload` in OpenCode and try again.

### 4. First real interaction (optional)

Ask:

> Take a screenshot of my primary monitor.

The agent takes a screenshot (no confirmation needed — it is read-only) and describes what it sees.

Then ask something that changes state, for example:

> Open Notepad and type a draft «hello», do not save it.

The agent should ask you for confirmation before launching/typing, then use `app.ps1`, `window.ps1`, `keyboard.ps1` and verify with screenshots.

And one of the new capabilities, for example:

> Search the web for "opencode skills" and list the top 3 results with links.

The agent calls `web.ps1 search` (read-only) and summarises the results.

---

## Updating

| Installed with | Update command |
| --- | --- |
| Option A (git) | `git -C "$HOME\.config\opencode\skills\opencode-screen-control" pull` |
| Option B (zip) | Download the newer release zip and re-run the `Expand-Archive` command (`-Force` overwrites files). |
| Option C (manual) | Copy the new `skills\screen-control` folder over the old one. |

New versions are listed in [CHANGELOG.md](../CHANGELOG.md) and on the [Releases page](https://github.com/mousrobys/opencode-screen-control/releases).

## Troubleshooting installation

| Problem | Fix |
| --- | --- |
| The agent does not know the skill | Make sure `%USERPROFILE%\.config\opencode\skills\screen-control\SKILL.md` exists (exact name `SKILL.md`), then run `/reload` and check for a duplicate source that overrides `screen-control`. |
| `git` says the destination already exists | You already installed it. Update with `git pull` or remove the folder first. |
| `Expand-Archive` asks to confirm | Re-run with `-Force`, or answer yes. |
| Scripts complain about execution policy | Always start them with `powershell -NoProfile -ExecutionPolicy Bypass -File ...` (the agent does this automatically). |
| `screenshot.ps1` says `The handle is invalid` | Unlock the Windows desktop and keep the session active. |
| Skill is installed but the agent can control only some apps | Apps running as administrator cannot receive synthetic input unless OpenCode also runs elevated (Windows UIPI). |
| `video.ps1 probe` says `ffmpeg not found` | Install ffmpeg (`winget install Gyan.FFmpeg`) or CapCut (its bundled ffmpeg is found automatically), or set `$env:FFMPEG_PATH` and restart OpenCode. |
| `video.ps1` works for probe/trim but `concat`/`speed`/`add-music` fail | Only CapCut's stripped ffmpeg was found (no `libx264`). Install a normal ffmpeg build or set `$env:FFMPEG_PATH`. |
| `photoshop.ps1 make-thumb` says `Adobe Photoshop COM is not available` | Photoshop is not installed or not registered for COM. Nothing else to configure — the skill falls back to `image.ps1 make-thumb`. |
| `youtube.ps1` / `gdrive.ps1` says `Google access token required` | Create `google-token.json` in your own Google Cloud project and pass `-TokenFile <path>` — see [Google API tokens](../README.md#google-api-tokens-youtube-drive). Never share the file or paste tokens into chat. |
| `web.ps1 search` returns no results | Try `-Engine bing` or a simpler query; corporate networks may block DuckDuckGo/Bing. |
| Antivirus/SmartScreen warns about downloaded `.ps1` files | Files from the release zip carry the Mark-of-the-Web. If your security setup blocks them, approve the folder or use the git clone (Option A). |

---

# Установка — русский

Полное руководство, команды можно копировать как есть. Занимает пару минут. Права администратора, пакетные менеджеры и зависимости для базовых возможностей не нужны.

## Что получится

В глобальной конфигурации OpenCode появится навык `screen-control`:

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

## Что нужно заранее

| Требование | Как проверить |
| --- | --- |
| Windows 10 / 11 | `[Environment]::OSVersion.Version` |
| Установлен OpenCode | `opencode --version` |
| Windows PowerShell 5.1 (встроен) | `powershell -NoProfile -Command "$PSVersionTable.PSVersion.ToString()"` |
| Git (только для варианта A) | `git --version` |

Закрывать ничего не нужно — OpenCode перечитывает навыки автоматически, перезапуск не требуется.

### Необязательные инструменты (только для медиа-возможностей v2)

| Инструмент | Для чего | Проверка | Если не установлен |
| --- | --- | --- | --- |
| `ffmpeg` / `ffprobe` | `video.ps1` (probe, trim, concat, extract-audio, add-music, speed, thumbnail) | `powershell -File "$ui\video.ps1" capcut` (показывает встроенный ffmpeg CapCut) или `ffmpeg -version` | `winget install Gyan.FFmpeg` или скачать с [ffmpeg.org](https://ffmpeg.org) и задать `$env:FFMPEG_PATH`; встроенный ffmpeg CapCut умеет probe/trim/extract-audio/thumbnail, но для H.264 на выходе, `speed` и `concat` нужна обычная сборка |
| CapCut | Монтаж в интерфейсе (`video.ps1 capcut` → `app.ps1 start`) | `powershell -File "$ui\video.ps1" capcut` | Использовать только `video.ps1` (ffmpeg) |
| Adobe Photoshop | `photoshop.ps1 make-thumb` / `open` | `powershell -File "$ui\photoshop.ps1" info` | `image.ps1 make-thumb` (GDI+, без зависимостей) сделает похожую обложку 1280×720 |
| Файл Google OAuth-токена | `youtube.ps1 upload/update`, `gdrive.ps1 upload/share/mkdir/list/folders` | см. [Google API-токены](../README.ru.md#google-api-токены-youtube-диск) | Всё остальное работает; токен вы создаёте сами в собственном проекте Google Cloud (никогда не коммитьте его) |

`web.ps1`, `image.ps1`, `youtube.ps1 channel/template`, `gdrive.ps1 detect` и все GUI-скрипты не требуют ничего, кроме Windows.

---

## Вариант A — установка через git (рекомендуется)

Откройте **PowerShell** и выполните:

```powershell
git clone https://github.com/mousrobys/opencode-screen-control "$HOME\.config\opencode\skills\opencode-screen-control"
```

Готово. OpenCode ищет навыки в `~/.config/opencode/skills` до шести уровней вложенности и регистрирует вложенный `skills\screen-control\SKILL.md` с ID навыка **`screen-control`**.

**Обновление позже** (и переход с v1.0.0):

```powershell
git -C "$HOME\.config\opencode\skills\opencode-screen-control" pull
```

**Удаление:** удалите папку `opencode-screen-control` и выполните `/reload` в OpenCode.

---

## Вариант B — установка из архива релиза (без git)

1. Откройте [страницу релизов](https://github.com/mousrobys/opencode-screen-control/releases) и скачайте `screen-control-v2.0.0.zip` из релиза **v2.0.0**.
2. В PowerShell:

```powershell
$dest = Join-Path $HOME '.config\opencode\skills'
New-Item -ItemType Directory -Force -Path $dest | Out-Null

# Вариант B1: скачать прямо из командной строки
Invoke-WebRequest 'https://github.com/mousrobys/opencode-screen-control/releases/download/v2.0.0/screen-control-v2.0.0.zip' -OutFile "$env:TEMP\screen-control.zip"

# Вариант B2: если скачали zip вручную, укажите путь к нему:
# $zip = "$HOME\Downloads\screen-control-v2.0.0.zip"

Expand-Archive "$env:TEMP\screen-control.zip" -DestinationPath $dest -Force
```

3. В архиве есть корневая папка `screen-control\`, поэтому в итоге получится `...\skills\screen-control\SKILL.md` и `scripts\`.

**Переход с v1.0.0:** выполните ту же команду `Expand-Archive ... -Force` с архивом v2.0.0 — она перезапишет старые файлы и добавит новые скрипты. Перенастраивать ничего не нужно.

**Удаление:** удалите `%USERPROFILE%\.config\opencode\skills\screen-control` и выполните `/reload`.

---

## Вариант C — ручное копирование

Если репозиторий уже склонирован или скачан, скопируйте папку навыка вручную:

```powershell
$src = "C:\путь\к\opencode-screen-control\skills\screen-control"
$dest = Join-Path $HOME '.config\opencode\skills\screen-control'
New-Item -ItemType Directory -Force -Path $dest | Out-Null
Copy-Item "$src\*" $dest -Recurse -Force
```

**Не переименовывайте папку** — имя папки становится ID навыка (`screen-control`).

---

## Проверка установки

### 1. Файлы на месте

```powershell
Get-ChildItem "$HOME\.config\opencode\skills\screen-control" -Recurse -File |
  ForEach-Object { $_.FullName.Substring($HOME.Length + 1) }
```

Ожидается `SKILL.md` и тринадцать файлов `.ps1` в `scripts\`.

### 2. Скрипты запускаются (дым-тест только на чтение)

```powershell
$ui = Join-Path $HOME '.config\opencode\skills\screen-control\scripts'
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\screenshot.ps1" -List
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\window.ps1" active
# возможности v2 (только чтение, файлы не записываются):
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\web.ps1" search -Query "opencode skills" -Count 3
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\video.ps1" capcut
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\photoshop.ps1" info
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\gdrive.ps1" detect
```

Ожидаемый вывод (примерно):

```json
[{"index":1,"device":"\\\\.\\DISPLAY1","x":0,"y":0,"width":1920,"height":1080,"primary":true}]
{"handle":1234567,"title":"OpenCode","process":"opencode-desktop","pid":4242,"x":147,"y":125,"width":1375,"height":840,"minimized":false,"maximized":false,"foreground":true}
{"action":"search","engine":"ddg","count":3,"results":[...]}
{"found":true,"exe":"C:\\Users\\...\\CapCut\\Apps\\...\\CapCut.exe","version":"...","ffmpegAt":"..."}
{"action":"info","available":true,"version":"22.2.0",...}
{"action":"detect","installed":false,"installPaths":[],"running":[],"syncFolders":[]}
```

Если вывелось `"foreground": false` с пояснением — разблокируйте рабочий стол и повторите (у заблокированного экрана нет активного рабочего стола ввода). Если `photoshop.ps1 info` вернул `"available": false` или `video.ps1 capcut` вернул `"found": false` — это нормально, эти возможности необязательны.

### 3. OpenCode видит навык

Запустите новую сессию OpenCode и спросите:

> Посмотри, что у меня на экране, и скажи, какое окно сейчас впереди.

или упомяните навык явно: `@screen-control посмотри на экран и скажи, что открыто`.

Агент должен загрузить **Screen Control** и вызвать `screenshot.ps1` и `window.ps1 active`. Если навык не появился — выполните `/reload` в OpenCode и повторите.

### 4. Первое настоящее действие (по желанию)

Попросите:

> Сделай скриншот основного монитора.

Агент снимет экран без подтверждения (это чтение) и опишет увиденное.

Затем попросите что-то изменяющее, например:

> Открой Блокнот и напиши черновик «привет», не сохраняй.

Агент должен спросить подтверждение перед запуском и вводом, затем использовать `app.ps1`, `window.ps1`, `keyboard.ps1` и проверить результат скриншотами.

И что-нибудь из нового, например:

> Поищи в интернете «opencode skills» и покажи топ-3 результата со ссылками.

Агент вызовет `web.ps1 search` (только чтение) и коротко перескажет результаты.

---

## Обновление

| Как установлено | Команда обновления |
| --- | --- |
| Вариант A (git) | `git -C "$HOME\.config\opencode\skills\opencode-screen-control" pull` |
| Вариант B (zip) | Скачайте архив нового релиза и повторите `Expand-Archive` (`-Force` перезапишет файлы). |
| Вариант C (вручную) | Скопируйте новую папку `skills\screen-control` поверх старой. |

Новые версии перечислены в [CHANGELOG.md](../CHANGELOG.md) и на [странице релизов](https://github.com/mousrobys/opencode-screen-control/releases).

## Проблемы при установке

| Проблема | Решение |
| --- | --- |
| Агент не знает про навык | Убедитесь, что есть `%USERPROFILE%\.config\opencode\skills\screen-control\SKILL.md` (имя файла ровно `SKILL.md`), выполните `/reload` и проверьте, не перекрывает ли `screen-control` другой источник. |
| `git` пишет, что папка уже существует | Навык уже установлен. Обновите через `git pull` или сначала удалите папку. |
| `Expand-Archive` просит подтверждение | Повторите с `-Force` или ответьте «да». |
| Скрипты ругаются на политику выполнения | Всегда запускайте так: `powershell -NoProfile -ExecutionPolicy Bypass -File ...` (агент делает это сам). |
| `screenshot.ps1` пишет `The handle is invalid` | Разблокируйте рабочий стол Windows и не давайте сессии засыпать. |
| Навык установлен, но агент управляет не всеми программами | Программы, запущенные от администратора, не принимают синтетический ввод, если OpenCode не запущен от администратора (UIPI Windows). |
| `video.ps1 probe` пишет `ffmpeg not found` | Установите ffmpeg (`winget install Gyan.FFmpeg`) или CapCut (его встроенный ffmpeg находится автоматически), либо задайте `$env:FFMPEG_PATH` и перезапустите OpenCode. |
| `video.ps1` делает probe/trim, но `concat`/`speed`/`add-music` падают | Найден только урезанный ffmpeg из CapCut (без `libx264`). Установите обычную сборку ffmpeg или задайте `$env:FFMPEG_PATH`. |
| `photoshop.ps1 make-thumb` пишет `Adobe Photoshop COM is not available` | Photoshop не установлен или не зарегистрирован для COM. Настраивать ничего не нужно — навык перейдёт на `image.ps1 make-thumb`. |
| `youtube.ps1` / `gdrive.ps1` пишет `Google access token required` | Создайте `google-token.json` в собственном проекте Google Cloud и передайте `-TokenFile <путь>` — см. [Google API-токены](../README.ru.md#google-api-токены-youtube-диск). Не пересылайте файл и не вставляйте токены в чат. |
| `web.ps1 search` ничего не находит | Попробуйте `-Engine bing` или более простой запрос; корпоративная сеть может блокировать DuckDuckGo/Bing. |
| Антивирус/SmartScreen ругается на скачанные `.ps1` | Файлы из архива релиза несут метку «скачано из интернета». Если ваша защита их блокирует, разрешите папку или используйте git clone (вариант A). |

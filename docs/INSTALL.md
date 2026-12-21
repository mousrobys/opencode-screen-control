# Installation tutorial — Screen Control v1.0.0

English | [Русский](#установка--русский)

A complete, copy-paste friendly guide. Takes about two minutes. No admin rights, no package managers, no dependencies.

## What you get

After installation your global OpenCode config contains the skill `screen-control`:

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

## Before you start

| Requirement | How to check |
| --- | --- |
| Windows 10 / 11 | `[Environment]::OSVersion.Version` |
| OpenCode installed | `opencode --version` |
| Windows PowerShell 5.1 (built in) | `powershell -NoProfile -Command "$PSVersionTable.PSVersion.ToString()"` |
| Git (only for Option A) | `git --version` |

Close nothing — OpenCode reloads skills automatically, no restart is required.

---

## Option A — install with git (recommended)

Open **PowerShell** and run:

```powershell
git clone https://github.com/mousrobys/opencode-screen-control "$HOME\.config\opencode\skills\opencode-screen-control"
```

That is all. OpenCode searches `~/.config/opencode/skills` up to six levels deep and registers the nested `skills\screen-control\SKILL.md` with the skill ID **`screen-control`**.

**Updating later:**

```powershell
git -C "$HOME\.config\opencode\skills\opencode-screen-control" pull
```

**Uninstalling:** delete the `opencode-screen-control` folder, then run `/reload` in OpenCode.

---

## Option B — install from the release archive (no git)

1. Open the [Releases page](https://github.com/mousrobys/opencode-screen-control/releases) and download `screen-control-v1.0.0.zip` from release **v1.0.0**.
2. In PowerShell:

```powershell
$dest = Join-Path $HOME '.config\opencode\skills'
New-Item -ItemType Directory -Force -Path $dest | Out-Null

# Option B1: download straight from the command line
Invoke-WebRequest 'https://github.com/mousrobys/opencode-screen-control/releases/download/v1.0.0/screen-control-v1.0.0.zip' -OutFile "$env:TEMP\screen-control.zip"

# Option B2: if you downloaded the zip manually, point to it instead:
# $zip = "$HOME\Downloads\screen-control-v1.0.0.zip"

Expand-Archive "$env:TEMP\screen-control.zip" -DestinationPath $dest -Force
```

3. The archive has a top-level `screen-control\` folder, so the result is `...\skills\screen-control\SKILL.md` + `scripts\`.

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

Expected: `SKILL.md` and seven `.ps1` files under `scripts\`.

### 2. Check the scripts run (read-only smoke test)

```powershell
$ui = Join-Path $HOME '.config\opencode\skills\screen-control\scripts'
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\screenshot.ps1" -List
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\window.ps1" active
```

Expected output (similar to):

```json
[{"index":1,"device":"\\\\.\\DISPLAY1","x":0,"y":0,"width":1920,"height":1080,"primary":true}]
{"handle":1234567,"title":"OpenCode","process":"opencode-desktop","pid":4242,"x":147,"y":125,"width":1375,"height":840,"minimized":false,"maximized":false,"foreground":true}
```

If you see `"foreground": false` with a note — lock/unlock your desktop and try again (a locked screen has no active input desktop).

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

---

# Установка — русский

Полное руководство, команды можно копировать как есть. Занимает пару минут. Права администратора, пакетные менеджеры и зависимости не нужны.

## Что получится

В глобальной конфигурации OpenCode появится навык `screen-control`:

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

## Что нужно заранее

| Требование | Как проверить |
| --- | --- |
| Windows 10 / 11 | `[Environment]::OSVersion.Version` |
| Установлен OpenCode | `opencode --version` |
| Windows PowerShell 5.1 (встроен) | `powershell -NoProfile -Command "$PSVersionTable.PSVersion.ToString()"` |
| Git (только для варианта A) | `git --version` |

Закрывать ничего не нужно — OpenCode перечитывает навыки автоматически, перезапуск не требуется.

---

## Вариант A — установка через git (рекомендуется)

Откройте **PowerShell** и выполните:

```powershell
git clone https://github.com/mousrobys/opencode-screen-control "$HOME\.config\opencode\skills\opencode-screen-control"
```

Готово. OpenCode ищет навыки в `~/.config/opencode/skills` до шести уровней вложенности и регистрирует вложенный `skills\screen-control\SKILL.md` с ID навыка **`screen-control`**.

**Обновление позже:**

```powershell
git -C "$HOME\.config\opencode\skills\opencode-screen-control" pull
```

**Удаление:** удалите папку `opencode-screen-control` и выполните `/reload` в OpenCode.

---

## Вариант B — установка из архива релиза (без git)

1. Откройте [страницу релизов](https://github.com/mousrobys/opencode-screen-control/releases) и скачайте `screen-control-v1.0.0.zip` из релиза **v1.0.0**.
2. В PowerShell:

```powershell
$dest = Join-Path $HOME '.config\opencode\skills'
New-Item -ItemType Directory -Force -Path $dest | Out-Null

# Вариант B1: скачать прямо из командной строки
Invoke-WebRequest 'https://github.com/mousrobys/opencode-screen-control/releases/download/v1.0.0/screen-control-v1.0.0.zip' -OutFile "$env:TEMP\screen-control.zip"

# Вариант B2: если скачали zip вручную, укажите путь к нему:
# $zip = "$HOME\Downloads\screen-control-v1.0.0.zip"

Expand-Archive "$env:TEMP\screen-control.zip" -DestinationPath $dest -Force
```

3. В архиве есть корневая папка `screen-control\`, поэтому в итоге получится `...\skills\screen-control\SKILL.md` и `scripts\`.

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

Ожидается `SKILL.md` и семь файлов `.ps1` в `scripts\`.

### 2. Скрипты запускаются (дым-тест только на чтение)

```powershell
$ui = Join-Path $HOME '.config\opencode\skills\screen-control\scripts'
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\screenshot.ps1" -List
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\window.ps1" active
```

Ожидаемый вывод (примерно):

```json
[{"index":1,"device":"\\\\.\\DISPLAY1","x":0,"y":0,"width":1920,"height":1080,"primary":true}]
{"handle":1234567,"title":"OpenCode","process":"opencode-desktop","pid":4242,"x":147,"y":125,"width":1375,"height":840,"minimized":false,"maximized":false,"foreground":true}
```

Если вывелось `"foreground": false` с пояснением — разблокируйте рабочий стол и повторите (у заблокированного экрана нет активного рабочего стола ввода).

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

# Screen Control — навык OpenCode для управления рабочим столом Windows, работы с медиа и публикаций

[English](README.md) | **Русский**

![Баннер Screen Control](docs/images/banner.svg)

[![Версия](https://img.shields.io/badge/version-2.0.0-22d3ee?style=flat-square)](../../releases/tag/v2.0.0)
[![Лицензия](https://img.shields.io/badge/license-MIT-34d399?style=flat-square)](LICENSE)
[![Платформа](https://img.shields.io/badge/platform-Windows%2010%20%7C%2011-60a5fa?style=flat-square)](#требования)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B%20%7C%207%2B-818cf8?style=flat-square)](#требования)
[![Базовые зависимости](https://img.shields.io/badge/core%20dependencies-none-fbbf24?style=flat-square)](#требования)

> **Дайте агенту OpenCode зрение и руки: он видит экран, управляет компьютером как человек — и тут же делает и публикует контент.**
> Скриншоты, мышь, клавиатура, окна, программы и буфер обмена; плюс поиск в интернете, скачивание фото и музыки, монтаж видео (ffmpeg / CapCut), обложки для YouTube (Photoshop / GDI+), загрузка видео с описанием в стиле старых роликов канала и загрузка файлов на Google Диск — с безопасной моделью подтверждений.

**Screen Control** — навык для [OpenCode](https://opencode.ai). После установки агент умеет делать реальные скриншоты рабочего стола, читать их, нажимать кнопки, вводить текст на любом языке, отправлять горячие клавиши, открывать и переключать программы и проверять каждый шаг новым скриншотом — вместо угадывания. Начиная с **v2.0.0** он также закрывает цикл «сделать и опубликовать» вокруг интерфейса: ищет информацию в сети, скачивает фото и музыку с CC-лицензиями, режет и склеивает клипы, добавляет музыку, меняет скорость, берёт кадр для обложки, собирает обложку 1280×720 в Adobe Photoshop (или встроенным GDI+), анализирует стиль описаний YouTube-канала, загружает видео с похожим описанием и загружает/расшаривает файлы на Google Диске.

Ядро GUI — чистый Windows PowerShell 5.1 и .NET (встроены в Windows 10/11): никакого Python, Node-пакетов и драйверов браузера. Медиа- и загрузочные скрипты используют то, что уже есть на ПК (`ffmpeg`/`ffprobe`, CapCut, Adobe Photoshop, Google OAuth-токены, которые вы создаёте сами).

---

## Содержание

- [Зачем нужен Screen Control](#зачем-нужен-screen-control)
- [Что нового в v2.0.0](#что-нового-в-v200)
- [Возможности](#возможности)
- [Как это работает](#как-это-работает)
- [Безопасность](#безопасность)
- [Требования](#требования)
- [Установка](#установка)
- [Быстрый старт: что попросить у агента](#быстрый-старт-что-попросить-у-агента)
- [Справочник по скриптам](#справочник-по-скриптам)
- [Google API-токены (YouTube, Диск)](#google-api-токены-youtube-диск)
- [Пример работы](#пример-работы)
- [Структура репозитория](#структура-репозитория)
- [Решение проблем и ограничения](#решение-проблем-и-ограничения)
- [Релизы](#релизы)
- [Участие в проекте](#участие-в-проекте)
- [Лицензия](#лицензия)

---

## Зачем нужен Screen Control

Агенты умеют править код и запускать команды, но слепы там, где задача живёт в графическом интерфейсе: «открой OBS», «нажми Сохранить», «заполни форму», «посмотри, что у меня на экране». А контентная задача — найти материал, смонтировать ролик, сделать обложку, загрузить — обычно требует десятка разных инструментов. Screen Control даёт агенту глаза и руки для рабочего стола Windows **и** компактный набор инструментов для этого цикла, под контролем:

- **Видит** — снимает любой монитор или точный регион в картинку, которую модель читает напрямую.
- **Действует** — двигает и кликает мышью, вводит Unicode-текст, нажимает горячие клавиши, открывает окна и программы.
- **Спрашивает** — действия только на чтение бесплатны, всё, что меняет компьютер или видно другим, требует подтверждения.
- **Проверяет** — навык требует строгий цикл *Посмотреть → Подтвердить → Сделать → Проверить*, чтобы агент не кликал вслепую.
- **Делает** — ищет в интернете, скачивает CC-фото и музыку, монтирует видео через ffmpeg, управляет CapCut в интерфейсе, строит обложки в Photoshop (COM) или GDI+.
- **Публикует** — разбирает старые описания YouTube-канала, загружает видео (resumable, + обложка + плейлист), загружает и расшаривает файлы на Google Диске.
- **Без базовых зависимостей** — чистый PowerShell + Win32/.NET для всего GUI; опциональные инструменты определяются автоматически, и всегда есть запасной вариант.

## Что нового в v2.0.0

- **Поиск в интернете (`web.ps1`)** — DuckDuckGo с запасным Bing, извлечение текста страницы, скачивание файлов, поиск CC-фото (Openverse) и музыки (Internet Archive).
- **Видео (`video.ps1`)** — `probe`, `trim`, `concat`, `extract-audio`, `add-music` (замена или `-Mix`, автоповтор), `speed`, `thumbnail` (кадр для обложки), `capcut` (найти редактор).
- **Обложки** — `image.ps1 make-thumb` (GDI+, без зависимостей) и `photoshop.ps1 make-thumb` (Adobe Photoshop COM + JSX, настоящие редактируемые текстовые слои с тенью, ~13 с на «прогретом» Photoshop).
- **YouTube (`youtube.ps1`)** — `channel`, `template` (аналитика описаний: длина, первые строки, повторяющиеся блоки и ссылки, хештеги, эмодзи, примеры), `upload` (resumable, опционально обложка и плейлист), `update`.
- **Google Диск (`gdrive.ps1`)** — resumable-загрузка `upload` одного или нескольких файлов, `-Share anyone`, `share`, `mkdir`, `list`, `folders`, `detect` (клиент Drive для ПК).
- **Быстрее управление GUI** — `keyboard.ps1 type` больше не спит между символами, горячие клавиши и клики используют точность таймера 1 мс (`timeBeginPeriod(1)`) и короткие задержки. Замер на 470 символах смешанного английского/русского текста: ~0,5 с внутри цикла ввода против ~7,4 с в стиле v1 (примерно в 14 раз быстрее), или ~1,4 с против ~7,5 с целиком, включая запуск PowerShell.
- **Правила безопасности расширены** на скачивание, запись файлов, загрузку и шаринг; токены и секреты навык никогда не печатает и не сохраняет.

## Возможности

![Обзор возможностей](docs/images/features.svg)

| Область | Что умеет агент | Скрипт |
| --- | --- | --- |
| **Скриншоты** | Весь виртуальный стол, один монитор или регион `x,y,w,h`; PNG или JPEG; уменьшение ширины; список мониторов с физическими координатами | `screenshot.ps1` |
| **Мышь** | Позиция курсора, плавное наведение, левый / правый / средний клик, двойной клик, перетаскивание, прокрутка, нажатие/отпускание кнопки | `mouse.ps1` |
| **Клавиатура** | Ввод Unicode-текста (кириллица, эмодзи, символы) при любой раскладке; горячие клавиши `CTRL+S`, `ALT+TAB`, `WIN+D`, `F5`; быстрая вставка через буфер с его восстановлением | `keyboard.ps1` |
| **Окна** | Список видимых окон, активное окно, поиск по заголовку / процессу / handle, фокус, свернуть, развернуть, восстановить, переместить, закрыть, ожидание появления окна | `window.ps1` |
| **Программы** | Запуск exe, документов, shell-URI (`ms-settings:…`) и URL; список процессов с окнами; корректная остановка | `app.ps1` |
| **Буфер обмена** | Чтение и запись текста | `clipboard.ps1` |
| **Интернет** | Поиск (DuckDuckGo, запасной Bing), чтение страницы текстом, скачивание файла, поиск и скачивание CC-фото (Openverse), поиск и скачивание музыки (Internet Archive) | `web.ps1` |
| **Видео** | Обзор файла, обрезка, склейка, извлечение звука, добавление/замена музыки (с повтором и миксом), изменение скорости, кадр из видео; поиск CapCut | `video.ps1` |
| **Изображения** | Информация, изменение размера, обложка 1280×720 с заголовком и подзаголовком на GDI+ | `image.ps1` |
| **Photoshop** | Та же обложка внутри Adobe Photoshop с редактируемыми текстовыми слоями, градиентом и тенью; открыть изображение в Photoshop | `photoshop.ps1` |
| **YouTube** | Последние видео канала, анализ стиля описаний, загрузка видео (resumable, + обложка + плейлист), обновление названия/описания/тегов/доступа | `youtube.ps1` |
| **Google Диск** | Resumable-загрузка, шаринг по ссылке, права, папки, список файлов, поиск клиента Drive для ПК | `gdrive.ps1` |

Особенности:

- **Мультимониторность и DPI** — все координаты в физических пикселях; мониторы левее или выше основного имеют отрицательные координаты.
- **Unicode-ввод, который работает** — текст отправляется через `KEYEVENTF_UNICODE`, поэтому кириллица и другие языки вводятся независимо от раскладки.
- **Надёжное переключение фокуса** — `AttachThreadInput`, `BringWindowToTop` и запасной трюк с ALT.
- **Экономные скриншоты** — вырезайте регион вместо отправки полноразмерного 4K-кадра; `-MaxWidth` уменьшает картинку для обзора.
- **Учёт упакованных приложений** — Блокнот, Калькулятор, Paint, Параметры, Фото запускаются через процесс-заглушку; навык объясняет, как найти настоящее окно.
- **Resumable-загрузка в Google** — большие видео и файлы уходят возобновляемыми сессиями (обработка HTTP 308 на уровне сокета) с понятными ошибками Google API.
- **Разумные запасные варианты** — нет Photoshop? GDI+-скрипт `image.ps1` всё равно сделает обложку. Нет полного ffmpeg? Встроенный в CapCut ffmpeg умеет probe/trim/extract/thumbnail, и навык скажет, чего не хватает. Нет ffmpeg вообще? Управляйте CapCut через интерфейс.
- **Документация на двух языках** — инструкции навыка на английском, документация для людей на английском и русском.

## Как это работает

![Цикл: Посмотреть, Подтвердить, Сделать, Проверить](docs/images/workflow.svg)

Каждая задача в GUI идёт по одному циклу:

1. **Посмотреть** — `screenshot.ps1` + `window.ps1 list/active`. Агент смотрит картинку через инструмент чтения файлов; слоя OCR нет.
2. **Подтвердить** — если следующий шаг меняет состояние (клик, ввод, запуск программы, горячая клавиша, закрытие окна, запись или скачивание файла, загрузка или шаринг), агент коротко спрашивает вас. Если в вашем запросе уже описан весь план, он считается подтверждением этих шагов.
3. **Сделать** — одно действие за вызов: клик, строка текста, горячая клавиша, запуск — или один детерминированный вызов скрипта (`web.ps1`, `video.ps1`, `youtube.ps1`…).
4. **Проверить** — свежий скриншот после действия в GUI или JSON-вывод скрипта после медиа-операции; если не получилось — посмотреть заново, а не кликать вслепую.

Модель читает скриншоты сама; скрипты только снимают пиксели, синтезируют ввод или запускают медиа-инструмент и возвращают JSON.

## Безопасность

| Без спроса (только чтение / безвредно) | Спрашивает (меняет состояние или видно извне) | Никогда |
| --- | --- | --- |
| Скриншоты, списки окон и процессов, чтение буфера, позиция курсора, наведение мыши, ожидание; поиск/чтение в интернете и поиск медиа без скачивания; `video.ps1 probe`/`capcut`, `image.ps1 info`, `photoshop.ps1 info`, `gdrive.ps1 detect`, `youtube.ps1 channel`/`template` | Клики, перетаскивание, прокрутка; ввод текста, горячие клавиши, вставка, запись в буфер; фокус / свернуть / переместить / закрыть окно; запуск и остановка программ; скачивание и любой файл, записанный медиа-скриптами; `photoshop.ps1 open`; загрузка, обновление, шаринг и создание папок в YouTube / Google Диске | Ввод паролей, PIN и карт; нажатия в UAC / SmartScreen / системных диалогах; принятие лицензий; отправка сообщений и оплата без явного разрешения; разблокировка компьютера; печать, копирование или хранение OAuth-токенов, client secret и файлов токенов; вход в Google от имени пользователя; скачивание пиратского или нелицензированного материала |

- Необратимые или видимые извне действия (отправка сообщения, публикация видео, доступ к файлу Диска «у кого угодно по ссылке», удаление файлов, убийство процесса через `-Force`, закрытие документов с несохранёнными изменениями) всегда требуют отдельного подтверждения, даже внутри плана.
- Загрузки по умолчанию используют самый безопасный вариант: YouTube `-Privacy private`, файл Диска не шарится без `-Share anyone`.
- Если рабочий стол заблокирован или появился UAC, агент останавливается и просит вас разобраться.
- Агент не должен вводить пароли и личные данные с экрана в другие приложения или сообщения.

> Модель подтверждений задаётся инструкцией навыка. Это сильный поведенческий барьер, но не жёсткая песочница — присматривайте за агентом, особенно на важных машинах.

## Требования

| Требование | Детали |
| --- | --- |
| ОС | Windows 10 или Windows 11 |
| OpenCode | Любая свежая версия V2 — навыки находятся автоматически в `~/.config/opencode/skills` |
| PowerShell | Windows PowerShell 5.1 (встроен) или PowerShell 7+ |
| Базовые зависимости | Нет — для GUI, интернета, GDI+-обложек, YouTube и Диска не нужны ни Python, ни Node, ни сторонние модули |
| Права | Обычная сессия пользователя. Окна программ, запущенных от администратора, не управляются, если OpenCode сам не запущен от администратора (UIPI Windows). |

Опционально, только для отдельных возможностей v2 (всё определяется во время работы):

| Возможность | Что нужно | Если не установлено |
| --- | --- | --- |
| `video.ps1` (все действия с ffmpeg) | `ffmpeg`/`ffprobe` в `PATH`, через `$env:FFMPEG_PATH`, ссылки WinGet/Chocolatey или встроенный ffmpeg из CapCut | Скрипт скажет, чего не хватает; CapCut в интерфейсе всё равно доступен |
| Полный монтаж (H.264 на выходе, скорость, склейка разнородных клипов) | Обычная сборка ffmpeg, например `winget install Gyan.FFmpeg` (у ffmpeg из CapCut нет `libx264`) | `probe`, `trim`, `extract-audio`, `thumbnail` работают и со сборкой CapCut |
| CapCut в интерфейсе | Установленный CapCut (`video.ps1 capcut` находит `CapCut.exe`) | Используйте действия ffmpeg |
| `photoshop.ps1 make-thumb` | Adobe Photoshop, зарегистрированный для COM (`Photoshop.Application`) | Запасной вариант — `image.ps1 make-thumb` (GDI+, без зависимостей) |
| `youtube.ps1 upload/update`, `gdrive.ps1` (upload/share/folders/list) | Файл Google OAuth-токена с доступом к YouTube Data API v3 / Drive API (см. [Google API-токены](#google-api-токены-youtube-диск)) | Скрипты завершаются с понятным сообщением «нужен токен» или ошибкой Google API |

## Установка

Подробный пошаговый туториал с проверкой и удалением: **[docs/INSTALL.md](docs/INSTALL.md)**.

### Вариант A — git clone (рекомендуется, легко обновлять)

```powershell
git clone https://github.com/mousrobys/opencode-screen-control "$HOME\.config\opencode\skills\opencode-screen-control"
```

Навык лежит в репозитории по пути `skills\screen-control\SKILL.md`; OpenCode находит вложенные навыки автоматически и регистрирует его с ID `screen-control`.

> Если папка конфигурации другая (XDG-пути, macOS/Linux) — используйте аналогичный `~/.config/opencode/skills/`. Сами скрипты работают только на Windows.

### Вариант B — архив из релиза (без git)

Скачайте [`screen-control-v2.0.0.zip`](../../releases/download/v2.0.0/screen-control-v2.0.0.zip) со [страницы релизов](../../releases) и выполните:

```powershell
$dest = Join-Path $HOME '.config\opencode\skills'
New-Item -ItemType Directory -Force -Path $dest | Out-Null
Invoke-WebRequest 'https://github.com/mousrobys/opencode-screen-control/releases/download/v2.0.0/screen-control-v2.0.0.zip' -OutFile "$env:TEMP\screen-control.zip"
Expand-Archive "$env:TEMP\screen-control.zip" -DestinationPath $dest -Force
```

Должно получиться так:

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

### Проверка

Перезапуск не нужен — OpenCode перечитывает навыки при сохранении и видит новые папки на следующем шаге. Спросите агента:

> Посмотри, что у меня на экране, и скажи, какое окно сейчас активно.

Агент должен загрузить навык `screen-control` (например, через `@screen-control`) и вызвать `screenshot.ps1` и `window.ps1 active`. Если список навыков не обновился — выполните `/reload` в OpenCode.

Можно проверить скрипты напрямую:

```powershell
$ui = Join-Path $HOME '.config\opencode\skills\screen-control\scripts'
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\screenshot.ps1" -List
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\web.ps1" search -Query "opencode skills" -Count 3
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\video.ps1" capcut
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\photoshop.ps1" info
```

### Обновление / удаление

- **Вариант A:** `git -C "$HOME\.config\opencode\skills\opencode-screen-control" pull`
- **Вариант B:** скачайте архив нового релиза и повторите команду распаковки.
- **Удаление:** удалите папку `opencode-screen-control` (вариант A) или `screen-control` (вариант B) и выполните `/reload`.
- **Переход с v1.0.0:** просто обновите/перезапишите — шесть исходных скриптов сохраняют интерфейс (только работают быстрее), новые скрипты добавляются. Настраивать ничего не нужно.

## Быстрый старт: что попросить у агента

| Запрос (Русский) | Ask (English) |
| --- | --- |
| «Посмотри, что у меня на экране, и скажи, какие окна открыты.» | "Look at my screen and tell me what is open." |
| «Открой Блокнот, напиши черновик „привет“ и не сохраняй.» | "Open Notepad, type a draft 'hello' and do not save it." |
| «Заполни поля формы на экране, но кнопку „Отправить“ пока не нажимай.» | "Fill the form fields on screen, but don't press Send yet." |
| «Поищи в интернете последний релиз ffmpeg и коротко перескажи со ссылками.» | "Search the web for the latest ffmpeg release and summarise it with links." |
| «Найди фото рыжей лисы в снегу с CC-лицензией и скачай его.» | "Find a CC-licensed photo of a red fox in snow and download it." |
| «Найди спокойную lofi-музыку на Internet Archive и проверь лицензию.» | "Find calm lofi music on the Internet Archive and check its licence." |
| «Обрежь эти три клипа, склей, добавь музыку на 25% громкости, ускорь в 1,5 раза, оригиналы не трогай.» | "Cut these three clips, join them, add the music at 25% volume, speed up 1.5×, and don't touch the original files." |
| «Я монтирую в CapCut — открой его, импортируй клип, добавь автосубтитры, экспортируй 1080p.» | "I'm editing this in CapCut — open it, import the clip, add auto captions, export 1080p." |
| «Возьми кадр из готового видео и сделай обложку для YouTube в Photoshop: заголовок „…“, подзаголовок „…“.» | "Grab a frame from the final video and make a YouTube thumbnail in Photoshop: title '…', subtitle '…'." |
| «Посмотри мои последние 15 видео на YouTube и напиши описание для нового в том же стиле.» | "Look at my last 15 videos on YouTube and write a description for the new one in the same style." |
| «Загрузи видео на YouTube как „доступ по ссылке“ с этим описанием и обложкой.» | "Upload the video to YouTube as unlisted with that description and the thumbnail." |
| «Загрузи архив проекта в папку на Google Диске и пришли ссылку.» | "Upload the project archive to my Google Drive folder and send me the link." |

Агент переводит вашу задачу в команды навыка, спрашивает подтверждение перед изменяющими или видимыми извне шагами и показывает/проверяет результат скриншотами или JSON-выводом.

## Справочник по скриптам

Все скрипты печатают одну строку JSON при успехе и возвращают ненулевой код при ошибке. Запуск:

```powershell
$ui = Join-Path $HOME '.config\opencode\skills\screen-control\scripts'
powershell -NoProfile -ExecutionPolicy Bypass -File "$ui\<скрипт>" <аргументы>
```

### Ядро GUI

| Скрипт | Действие | Пример |
| --- | --- | --- |
| `screenshot.ps1` | Список мониторов | `screenshot.ps1 -List` |
| | Основной монитор | `screenshot.ps1 -Screen primary` |
| | Весь виртуальный стол, уменьшенный JPEG | `screenshot.ps1 -Screen all -MaxWidth 1280 -Format jpg` |
| | Монитор по индексу | `screenshot.ps1 -Screen 2` |
| | Регион `x,y,w,h` в полном разрешении | `screenshot.ps1 -Region "100,100,800,500"` |
| `mouse.ps1` | Позиция курсора | `mouse.ps1 pos` |
| | Плавное наведение | `mouse.ps1 move -X 500 -Y 300 -DurationMs 300` |
| | Клик / правый клик / двойной клик | `mouse.ps1 click -X 500 -Y 300` · `rclick` · `dclick` |
| | Прокрутка (отрицательное — вниз) | `mouse.ps1 scroll -X 800 -Y 500 -Amount -3` |
| | Перетаскивание из A в B | `mouse.ps1 drag -X 100 -Y 100 -X2 400 -Y2 300` |
| `keyboard.ps1` | Unicode-текст (быстро, без пауз по умолчанию) | `keyboard.ps1 type -Text "Hello, мир!"` · `-DelayMs 10` для капризных приложений |
| | Текст из UTF-8 файла | `keyboard.ps1 type -TextFile C:\temp\text.txt` |
| | Горячая клавиша | `keyboard.ps1 key -Keys "CTRL+S"` |
| | Вставка через буфер | `keyboard.ps1 paste -Text "long text" -RestoreClipboard` |
| `window.ps1` | Список окон / активное окно | `window.ps1 list` · `window.ps1 active` |
| | Фокус / свернуть / развернуть / восстановить | `window.ps1 focus -Title "*Notepad*"` · `minimize` · `maximize` · `restore` |
| | Переместить / закрыть / ждать | `window.ps1 move -Title "*Notepad*" -X 100 -Y 100 -Width 900 -Height 600` · `close` · `wait -Title "*Notepad*" -TimeoutSec 15` |
| `app.ps1` | Запуск программы / файла / URI / URL | `app.ps1 start -Target notepad` · `app.ps1 start -Target "ms-settings:display"` |
| | Список процессов с окнами / остановка | `app.ps1 running` · `app.ps1 stop -Name notepad` |
| `clipboard.ps1` | Чтение / запись текста | `clipboard.ps1 get` · `clipboard.ps1 set -Text "abc"` |

### Интернет, медиа и публикации

| Скрипт | Действие | Пример |
| --- | --- | --- |
| `web.ps1` | Поиск в интернете (DuckDuckGo, запасной Bing) | `web.ps1 search -Query "opencode skills" -Count 8` |
| | Страница как читаемый текст | `web.ps1 fetch -Url "https://example.com/article" -MaxChars 4000` |
| | Скачать файл | `web.ps1 download -Url "https://site/file.zip" -OutFile "C:\dir\file.zip"` |
| | Поиск CC-фото (Openverse) | `web.ps1 image -Query "red fox in snow" -Count 8` |
| | Скачать лучший JPEG/PNG | `web.ps1 image -Query "red fox in snow" -Download -Index 2 -OutDir "C:\assets"` |
| | Поиск музыки (Internet Archive) | `web.ps1 music -Query "lofi hip hop" -Count 8` |
| | Скачать трек | `web.ps1 music -Query "lofi hip hop" -Download -Index 1 -OutDir "C:\assets\music"` |
| `video.ps1` | Информация о файле | `video.ps1 probe -File "C:\clips\raw.mp4"` |
| | Обрезать клип | `video.ps1 trim -File raw.mp4 -Start 00:00:02 -End 00:00:08 -OutFile part1.mp4` |
| | Склеить клипы | `video.ps1 concat -Files "a.mp4,b.mp4,c.mp4" -OutFile full.mp4` |
| | Извлечь звук | `video.ps1 extract-audio -File in.mp4 -OutFile voice.mp3` |
| | Добавить / заменить музыку (повтор, `-Mix`, `-Volume`) | `video.ps1 add-music -File in.mp4 -Audio track.mp3 -Volume 0.25 -OutFile final.mp4` |
| | Изменить скорость | `video.ps1 speed -File in.mp4 -Factor 1.5 -OutFile fast.mp4` |
| | Кадр для обложки | `video.ps1 thumbnail -File final.mp4 -Time 00:00:03 -Width 1280 -OutFile bg.jpg` |
| | Найти CapCut | `video.ps1 capcut` |
| `image.ps1` | Информация об изображении | `image.ps1 info -Image "C:\assets\photo.jpg"` |
| | Изменить размер | `image.ps1 resize -Image in.jpg -OutFile out.jpg -Width 1280` |
| | Обложка 1280×720 с заголовком (GDI+) | `image.ps1 make-thumb -Image bg.jpg -Title "My video" -Subtitle "episode 12" -OutFile thumb.jpg` |
| `photoshop.ps1` | Доступен ли Photoshop | `photoshop.ps1 info` |
| | Обложка в Photoshop (редактируемые текстовые слои) | `photoshop.ps1 make-thumb -Image bg.jpg -Title "My video" -Subtitle "episode 12" -OutFile thumb.jpg` |
| | Открыть изображение в Photoshop | `photoshop.ps1 open -Image "C:\assets\photo.jpg"` |
| `youtube.ps1` | Последние видео канала | `youtube.ps1 channel -Channel "@handle" -Count 10` |
| | Анализ стиля описаний | `youtube.ps1 template -Channel "@handle" -Count 15` |
| | Загрузка видео (resumable) | `youtube.ps1 upload -File final.mp4 -Title "..." -DescriptionFile desc.txt -Tags "a,b" -Privacy private -Thumbnail thumb.jpg -TokenFile token.json` |
| | Обновить существующее видео | `youtube.ps1 update -VideoId "ID" -Title "..." -Description "..." -TokenFile token.json` |
| `gdrive.ps1` | Загрузка / шаринг / папки | `gdrive.ps1 upload -File "C:\out\final.mp4" -ParentId <id> -Share anyone -TokenFile token.json` |
| | Список / поиск папок | `gdrive.ps1 folders -Name "Project" -TokenFile token.json` · `gdrive.ps1 list -ParentId <id> -TokenFile token.json` |
| | Новая папка | `gdrive.ps1 mkdir -Name "Project X" -ParentId <id> -TokenFile token.json` |
| | Установлен ли Drive для ПК? | `gdrive.ps1 detect` |

Полный справочник команд, имена аргументов, правила безопасности, рецепты и таблица решения проблем — в **[skills/screen-control/SKILL.md](skills/screen-control/SKILL.md)** (на английском).

## Google API-токены (YouTube, Диск)

Для `youtube.ps1 upload/update` и действий `gdrive.ps1`, работающих с вашим Диском, нужен **access token** Google OAuth 2.0 с нужным scope. Навык никогда не входит в аккаунт и не хранит и не печатает токен — вы создаёте его сами и передаёте только путь к файлу:

```powershell
youtube.ps1 upload ... -TokenFile "C:\path\google-token.json"
```

Файл JSON может содержать только `access_token` или полный набор для автообновления:

```json
{
  "access_token": "ya29....",
  "expires_at": 1799999999,
  "refresh_token": "1//...",
  "client_id": "123-abc.apps.googleusercontent.com",
  "client_secret": "GOCSPX-..."
}
```

Как получить токен (один раз, в собственном проекте Google Cloud):

1. Создайте проект в [console.cloud.google.com](https://console.cloud.google.com), включите **YouTube Data API v3** (для `youtube.ps1`) и/или **Google Drive API** (для `gdrive.ps1`).
2. Настройте экран согласия OAuth (External, добавьте себя в тестовые пользователи), создайте **OAuth client ID** типа *Desktop app* и запомните client ID и client secret.
3. Получите refresh token с нужными scope — `https://www.googleapis.com/auth/youtube.upload` (или `youtube` / `youtube.force-ssl` для `update`, добавления в плейлист и установки обложки) и `https://www.googleapis.com/auth/drive.file` (или `drive`) — через OAuth 2.0 Playground (*OAuth 2.0 Playground → шестерёнка → Use your own OAuth credentials*) или другой привычный вам инструмент.
4. Сохраните четыре значения в `google-token.json` как показано выше. Файл держите приватно, никуда не коммитьте и не пересылайте.

Примечания:

- Если токен истёк или отозван, скрипты сообщают `Google API error: Request had invalid authentication credentials ... [authError]` — выпустите новый токен или добавьте поля для обновления.
- `[insufficientPermissions]` — у токена нет нужного scope.
- **Ограничение аудита YouTube:** в проекте Google Cloud, не прошедшем аудит YouTube, API-загрузки блокируются в статусе `private`, даже если запрошены `public`/`unlisted`. Скрипт сообщает реальный статус `privacy` и даёт ссылку на YouTube Studio, где видео можно опубликовать.
- Квота: одна загрузка на YouTube — ~1600 единиц из базовых 10 000 в день.

## Пример работы

```text
Пользователь: Найди на рабочем столе OBS, наведи мышку и запусти.

Агент: [screenshot.ps1 -Screen primary]        -> видит рабочий стол и мешающие окна
       [keyboard.ps1 key -Keys "WIN+D"]         -> показывает рабочий стол
       [screenshot.ps1 -Screen primary]         -> находит «OBS Studio» около 1322,338
       [mouse.ps1 move -X 1322 -Y 338]          -> только наведение (подтверждение не нужно)
       [window.ps1 active]                      -> проверяет, что наведено на нужное
       [mouse.ps1 dclick -X 1322 -Y 338]        -> запуск (покрыт запросом пользователя)
       [window.ps1 wait -Process obs64]         -> "OBS 33.0.1 - Профиль: Безымянный ..."
       [screenshot.ps1 -Screen primary]         -> проверяет, что окно OBS открыто
```

```text
Пользователь: Сделай ролик из этих клипов со спокойной музыкой, обложку — в Photoshop,
              и загрузи на YouTube как «доступ по ссылке» с описанием в стиле моих старых видео.

Агент: [video.ps1 probe ...]                    -> длительности, кодеки
       [web.ps1 music -Query "calm ambient"]    -> лицензия проверена, просит разрешение скачать
       (подтверждено) [web.ps1 music -Download ...]
       [video.ps1 trim ...] [video.ps1 concat ...] [video.ps1 add-music -Volume 0.25 ...]
       [video.ps1 thumbnail -File final.mp4 -Time 00:00:03 -OutFile bg.jpg]
       [photoshop.ps1 make-thumb -Image bg.jpg -Title "..." -OutFile thumb.jpg]   -> 13 с
       [youtube.ps1 template -Channel "@mychannel" -Count 15]  -> длина/ссылки/подвал
       -> черновик названия и описания (+ атрибуция CC), показывает их, ждёт явного «да»
       (подтверждено) [youtube.ps1 upload -File final.mp4 -Title ... -DescriptionFile desc.txt
                       -Thumbnail thumb.jpg -Privacy unlisted -TokenFile ...]
       -> {"videoId":"...","url":"...","studioUrl":"...","privacy":"unlisted"}
```

## Структура репозитория

```text
opencode-screen-control/
├── README.md                  # документация на английском
├── README.ru.md               # документация на русском (этот файл)
├── CHANGELOG.md               # история версий
├── LICENSE                    # MIT
├── docs/
│   ├── INSTALL.md             # пошаговая установка (EN + RU)
│   ├── release-notes-v1.0.0.md
│   ├── release-notes-v2.0.0.md
│   └── images/
│       ├── banner.svg
│       ├── features.svg
│       └── workflow.svg
└── skills/
    └── screen-control/        # сам навык (эту папку копируют при ручной установке)
        ├── SKILL.md           # инструкция для агента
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

## Решение проблем и ограничения

| Симптом / ограничение | Объяснение |
| --- | --- |
| Скриншот падает с `The handle is invalid` | Рабочий стол заблокирован, активно защищённое окно UAC или сессия отключена. Разблокируйте ПК и не давайте ему засыпать. |
| `window.ps1 active` возвращает `"foreground": false` | Нет активного рабочего стола ввода — экран заблокирован или выключен. |
| Клики или клавиши не работают в конкретной программе | Программа запущена от администратора, а OpenCode — нет; Windows UIPI блокирует синтетический ввод. Запустите OpenCode от администратора или сделайте шаг вручную. |
| Символы теряются или дублируются в Блокноте Windows 11 / WinUI-приложениях | Быстрый синтетический Unicode-ввод перегружает текстовый стек WinUI. Используйте `keyboard.ps1 paste -Text ... -RestoreClipboard` (атомарно) или `type -DelayMs 10`–`15`. Классические Win32-поля и браузеры работают нормально. |
| Окно UAC или предупреждение безопасности | Навык никогда не работает с защищёнными диалогами. Подтвердите или отклоните их сами. |
| Чёрный скриншот | Экран выключен / сессия заблокирована, либо защищённая (DRM) поверхность. |
| OCR отсутствует | Модель читает скриншот напрямую. Вырежьте `-Region`, если текст слишком мелкий. |
| Только Windows | Скрипты опираются на `user32.dll`, `System.Windows.Forms` и `System.Drawing`. |
| Упакованные приложения Store | Запуск `notepad` / `calc` / `mspaint` возвращает заглушку, которая сразу завершается; ищите настоящее окно через `window.ps1 wait -Process Notepad`. |
| Временные файлы в `%TEMP%` | Кадры пишутся в `%TEMP%\opencode\screen\`, медиа по умолчанию — в `%TEMP%\opencode\media\`. Там может быть личное — не пересылайте и удаляйте. |
| `web.ps1 search`: `No results` | Обе поисковые системы ничего не вернули (блокировка сети или капча). Попробуйте `-Engine bing`, упростите запрос или откройте поиск в браузере. |
| `web.ps1 image`: сохранился `.webp` или `No images found` | Некоторые CDN отдают WebP независимо от URL. Скрипт сам пробует следующие результаты (смотрите `saved.resultIndex`); если не помогло — упростите запрос (английскими словами) или конвертируйте WebP в Photoshop. GDI+ не читает WebP. |
| `web.ps1 music -Download` не срабатывает | У выбранного элемента archive.org нет обычного аудиофайла или он ограничен. Выберите другой `-Index` или запрос. Всегда проверяйте `license` перед публикацией. |
| `ffmpeg not found` / `No usable H.264 encoder` | Найден только урезанный ffmpeg из CapCut (без `libx264`). Установите обычную сборку: `winget install Gyan.FFmpeg` или скачайте с ffmpeg.org и задайте `$env:FFMPEG_PATH`. `probe`, `trim`, `extract-audio`, `thumbnail` работают и со сборкой CapCut. |
| `photoshop.ps1`: `Adobe Photoshop COM is not available` | Photoshop не установлен или не зарегистрирован для COM. Используйте `image.ps1 make-thumb`. |
| `photoshop.ps1 make-thumb` долго выполняется в первый раз | Холодный старт Photoshop может занять 10–60 с; «прогретый» — около 13 с. Дождитесь JSON, не убивайте процесс. |
| `Google access token required ...` | Передайте `-TokenFile <путь>` (или `-AccessToken`), см. [Google API-токены](#google-api-токены-youtube-диск). Не просите пользователя вставлять токен в чат, если можно указать путь. |
| `Google API error: ... [authError]` | Токен истёк или отозван, а данных для обновления в файле нет. Выпустите новый токен или добавьте `refresh_token`, `client_id`, `client_secret`. |
| `Google API error: ... [insufficientPermissions]` | У токена нет нужного scope или аккаунт не добавлен в тестовые пользователи OAuth-проекта. |
| Загрузка на YouTube вернула `privacy: private`, хотя запрошены `public`/`unlisted` | Проект не прошёл аудит YouTube; API-загрузки блокируются в private. Опубликуйте из YouTube Studio (ссылка в выводе) или через браузер. |
| `Google API error: ... [quotaExceeded]` | Дневная квота API исчерпана (загрузка на YouTube ≈ 1600 единиц). Повторите завтра или используйте браузер. |
| `gdrive.ps1 upload` вернул `shareError` | Файл загружен, но шаринг по ссылке запрещён политикой Workspace или у токена нет прав менять доступ. Откройте доступ вручную или используйте личный Диск. |
| `youtube.ps1 channel/template`: `Cannot read the channel feed` | youtube.com недоступен или такого handle нет. Проверьте `-Channel` (используйте ID `UC...` или полный URL) и соединение. |

## Релизы

- **[Все релизы](../../releases)** — каждая версия с исходным кодом (zip / tar.gz), ссылками на скачивание и инструкцией по установке.
- **[v2.0.0 — медиа, поиск и публикации](../../releases/tag/v2.0.0)** — поиск и скачивание в интернете, CC-фото и музыка, монтаж видео на ffmpeg, поиск CapCut, обложки в Photoshop и GDI+, анализ канала YouTube / загрузка / обновление, загрузка и шаринг на Google Диске, ускоренный ввод и управление.
  - Архив навыка: `screen-control-v2.0.0.zip` (прикреплён к релизу вместе с `SHA256SUMS.txt`)
  - Заметки о релизе: [docs/release-notes-v2.0.0.md](docs/release-notes-v2.0.0.md)
- **[v1.0.0 — первый релиз](../../releases/tag/v1.0.0)** — версия 1: полный GUI-навык, шесть скриптов, документация на двух языках, лицензия MIT.
- **[CHANGELOG.md](CHANGELOG.md)** — что изменилось в каждой версии.

## Участие в проекте

Issues и pull requests приветствуются. Идеи, которые подходят проекту:

- дополнительные действия с окнами (изменение размера за края, прилипание, поверх всех),
- больше источников в `web.ps1` и более точный поиск фото (только JPEG),
- пакетные видеодействия (много клипов → одна команда) и вжигание субтитров через ffmpeg,
- больше рецептов в `SKILL.md` (браузер, Проводник, Office, сцены CapCut),
- переводы документации.

Пожалуйста, сохраняйте модель безопасности: по умолчанию только чтение, изменяющие и видимые извне действия — с подтверждением, никаких паролей, токенов и UAC.

Если Screen Control экономит вам время, **поставьте звезду репозиторию** — это помогает другим пользователям OpenCode его найти.

## Лицензия

[MIT](LICENSE) © 2026 mousrobys

Вы можете свободно использовать, изменять и распространять навык, в том числе коммерчески, при условии сохранения текста лицензии и копирайта.

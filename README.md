# starclick_beta

Последний iOS-экспорт StarClick (Xcode-проект Unity в `ios/`) и сборка неподписанного IPA
через GitHub Actions (xtool + fallback xcodebuild).

## Как собрать IPA

- **Actions → iOS IPA → Run workflow** (или push в `main`, меняющий `ios/**`, `Tools/**`).
  При ручном запуске можно указать input `runner` (по умолчанию `macos-26`; для Intel-раннера —
  `macos-26-intel`).
- `.github/workflows/ios.yml` (раннер `macos-26`, Apple Silicon, Xcode 26.6):
  1. `Tools/ci/restore_ios_large_files.sh ios` — склеивает файлы >100 МБ из 45-МБ кусков в
     `ios/_parts/` (сейчас это только `Libraries/libiPhone-lib.a`; GitHub не принимает файлы
     больше 100 МБ). Скрипт универсальный: восстанавливает все группы
     `ios/_parts/<путь>.partNNN` → `ios/<путь>`.
  2. Восстанавливает кэш объектов IL2CPP через `actions/cache` (`.il2cpp-cache`).
  3. **Build IPA with xtool** — `Tools/mobile/build_ipa_xtool.sh`: xtool 2.0.0-beta.4,
     `xtool dev build --configuration release --ipa --scheme Unity-iPhone` (таймаут 75 мин).
  4. Если xtool упал — **Fallback build with xcodebuild** (`CODE_SIGNING_ALLOWED=NO`,
     упаковка `Payload/StarClick.app` в IPA, таймаут 150 мин).
  5. Артефакт **`StarClick-ios-ipa`**: `StarClick-unsigned.ipa` + `xtool-console.log`,
     `xtool-exit-code.txt`, `xcodebuild.log`.
- IPA неподписанный (ad-hoc): после скачивания переподписать своим Apple ID (3uTools, ESign,
  AltStore, Sideloadly и т.п.).

## Версия 0.2.2 (build code 4)

- В `ios/` — экспорт **StarClick 0.2.2** (Unity 6000.3.2f1): `Info.plist`
  `CFBundleShortVersionString 0.2.2`, `CFBundleVersion 4`, 3268 файлов, 1 427 013 902 Б.
- Фрагментированный контент: тяжёлые ассеты (модели, Fankit, озвучка, скины, ранги, фоны)
  вынесены из сборки в AssetBundles и скачиваются с сервера при входе (стартовый гейт
  «Проверка обновлений…» → «Обновление файлов…» с прогресс-баром). Поэтому `Data/` в экспорте
  меньше: `resources.assets` 7,2 МБ и `resources.assets.resS` 47 МБ теперь лежат в репозитории
  целиком, а в `_parts/` разбит только `Libraries/libiPhone-lib.a` (226 241 032 Б, 5 кусков).
- Стартовый гейт: тёмная подложка под текстом, контрастные надписи, состояние «Не удалось
  загрузить файлы игры с сервера» вместо молчаливого прохода «Все файлы актуальны».
- Отдельный полноэкранный экран подбора, облачные сохранения без Firebase/Google
  (вход/регистрация, конфликт, вытеснение второго устройства), исправления тостов и SSAO.
- `Il2CppOutputProject/IL2CPP/build/`: обе папки `deploy_arm64` и `deploy_x86_64` (по 333 файла)
  присутствуют в экспорте; `project.pbxproj` пропатчен на `.il2cpp-cache` (делает
  `MobileBuild.FixIosExport`).

## Последняя сборка

- Run **52489859627** (`workflow_dispatch`, `runner=macos-26-intel`, коммит `73f5945`, 29.12.2026
  09:19:48–09:27:46 UTC): **success** за **7 мин 58 с**; шаг **Build IPA with xtool** —
  success (xtool 2.0.0-beta.4, fallback xcodebuild пропущен), кэш IL2CPP восстановлен и сохранён.
  IPA: `StarClick-unsigned.ipa`, **183 778 226 байт**, SHA256
  `3f72c2ba055a3c6a3d598c7a08c16068ad4951f633037ef189d0febb344a60d4`, 59 записей, zip
  integrity OK; внутри `Payload/StarClick.app` (`com.brawkl.starclick`, версия **0.2.2**,
  `CFBundleVersion 4`, iOS 15.0+, arm64 — и `StarClick`, и `UnityFramework`, ad-hoc подпись).
  Артефакт `StarClick-ios-ipa` (id 18132226023, 57 976 008 байт): `StarClick-unsigned.ipa`,
  `xtool-console.log`, `xtool-exit-code.txt` (0). Локально: `Builds\iOS\StarClick-unsigned.ipa`
  и `Builds\Release\iOS\StarClick-unsigned.ipa`.
- Первый запуск 0.2.2 — run **52483951288** (`macos-26-intel`, коммит `777b46f`): **failure** —
  в `restore_ios_large_files.sh` была ошибка: `libiPhone-lib.a` склеивался в
  `ios/_parts/Libraries/libiPhone-lib.a` вместо `ios/Libraries/libiPhone-lib.a`, поэтому xtool и
  fallback-xcodebuild падали на линковке (`ld: library 'iPhone-lib' not found`). Исправлено в
  коммите `73f5945`; кэш IL2CPP от этого запуска (IL2CPP-часть уже была собрана) переиспользован
  следующим run. Push-запуск `52489825239` (macos-26) отменён dispatch-запуском (concurrency),
  push-run `52480592338` (macos-26) — GitHub через 15 мин (capacity constraints macOS arm64).

## Предыдущие сборки (0.2.0 / Patch 33b)

- Run **51672714959** (коммит `dc95c98`, 25.12.2026, `macos-26`): **success** за **4 мин 46 с**,
  xtool-шаг успешен (fallback пропущен).
  IPA: `StarClick-unsigned.ipa`, **724 893 466 байт**, SHA256
  `a1e4caa4351ed2f965147685b90b37ffe591226cf8d49df46cd7e87875cb5d71`, arm64, iOS 15.0+,
  `com.brawkl.starclick`, версия 0.1.0, ad-hoc подпись. Zip integrity OK (59 записей).
- В `ios/` был экспорт **Patch 33b** (Patch 33 + исправление приглашений, SSAO, верстка
  iPhone/широких экранов, Duo Showdown, Star/Chaos дропы, зимний экран загрузки, боевой пропуск).
- Ранее: run `51670837546` (коммит `0a7fa3c`, `macos-26-intel`) — failure: не хватило
  `deploy_x86_64`; run `51422461150`, `51434143423` — cancelled (раннеры не были выданы);
  run `50689308629` (коммит `0084f08`, 21.12.2026) — success за 6 мин 43 с, IPA 725 918 098 байт,
  SHA256 `5840217b07fdece939de4ea3976a67496f1d752bfdb146d1f9338c2cfb8dddf5` (Patch 32);
  run `50603292322` (коммит `d0675c8`) — success, IPA 725 895 870 байт.

## Обновление репозитория после правок

1. Экспортировать Xcode-проект из Unity: `StarClick → Mobile → Build iOS Xcode Project`
   (или `-executeMethod StarClick.Editor.MobileBuild.BuildIosXcodeBatch`).
2. Заменить `ios/` на `Builds/iOS`; файлы >100 МБ разбить на куски по 45 МБ в `ios/_parts/`
   (имя: `<относительный путь>.part000`, ...; восстановление — `Tools/ci/restore_ios_large_files.sh`,
   универсальный для всех групп). `xtool.yml` и правки `project.pbxproj` (IL2CPP-кэш, удаление
   windows-пути usymtool) уже делает `MobileBuild.FixIosExport`.
3. `git add -A && git commit && git push` — сборка запустится автоматически.
4. Скачать `StarClick-unsigned.ipa` из артефакта **StarClick-ios-ipa** последнего run.

Подробности — в `Docs/MOBILE_BUILD.md` исходного проекта StarClick.

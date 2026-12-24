# starclick_beta

Последний iOS-экспорт StarClick (Xcode-проект Unity в `ios/`) и запасная сборка неподписанного IPA
через GitHub Actions.

## Как собрать IPA

- **Actions → iOS IPA → Run workflow** (или push в `main`, меняющий `ios/**`, `Tools/**`).
  При ручном запуске можно указать input `runner` (по умолчанию `macos-26`; для Intel-раннера —
  `macos-26-intel`).
- `.github/workflows/ios.yml` (раннер `macos-26`, Apple Silicon, Xcode 26.6):
  1. `Tools/ci/restore_ios_large_files.sh ios` — склеивает файлы >100 МБ из 45-МБ кусков в
     `ios/_parts/` (`Data/resources.assets`, `Data/resources.assets.resS`,
     `Libraries/libiPhone-lib.a` — GitHub не принимает файлы больше 100 МБ).
  2. Восстанавливает кэш объектов IL2CPP через `actions/cache` (`.il2cpp-cache`).
  3. **Build IPA with xtool** — `Tools/mobile/build_ipa_xtool.sh`: xtool 2.0.0-beta.4,
     `xtool dev build --configuration release --ipa --scheme Unity-iPhone` (таймаут 75 мин).
  4. Если xtool упал — **Fallback build with xcodebuild** (`CODE_SIGNING_ALLOWED=NO`,
     упаковка `Payload/StarClick.app` в IPA, таймаут 150 мин).
  5. Артефакт **`StarClick-ios-ipa`**: `StarClick-unsigned.ipa` + `xtool-console.log`,
     `xtool-exit-code.txt`, `xcodebuild.log`.
- IPA неподписанный (ad-hoc): после скачивания переподписать своим Apple ID (3uTools, ESign,
  AltStore, Sideloadly и т.п.).

## Последняя сборка

- Run **51672714959** (коммит `dc95c98`, 25.12.2026, `macos-26`): **success** за **4 мин 46 с**,
  xtool-шаг успешен (fallback пропущен).
  IPA: `StarClick-unsigned.ipa`, **724 893 466 байт**, SHA256
  `a1e4caa4351ed2f965147685b90b37ffe591226cf8d49df46cd7e87875cb5d71`, arm64, iOS 15.0+,
  `com.brawkl.starclick`, версия 0.1.0, ad-hoc подпись. Zip integrity OK (59 записей).
- В `ios/` — экспорт **Patch 33b** (поверх Patch 33):
  - восстановлен URP-ассет с ресурсами SSAO (в рабочей копии ранее отсутствовали два RID —
    из-за этого в релизном плеере не отображались 3D-модели);
  - исправлены приглашения в команду (пустой код команды больше не считается «в команде»);
  - верстка для iPhone/широких экранов: CanvasScaler Expand (виртуальный холст ≥ 1920×1080),
    safe area без уменьшения высоты, full-bleed фоны/оверлеи, масштаб интерфейса 85–110%
    (телефоны 105%), компактные экраны, зимняя загрузка.
- Предыдущие сборки: run `51670837546` (коммит `0a7fa3c`, `macos-26-intel`) — failure: не хватило
  `deploy_x86_64`; run `51422461150`, `51434143423` — cancelled (раннеры не были выданы);
  run `50689308629` (коммит `0084f08`, 21.12.2026) — success за 6 мин 43 с, IPA 725 918 098 байт,
  SHA256 `5840217b07fdece939de4ea3976a67496f1d752bfdb146d1f9338c2cfb8dddf5` (Patch 32);
  run `50603292322` (коммит `d0675c8`) — success, IPA 725 895 870 байт.
- iOS использует только качество `Mobile` (`Mobile_Renderer` без SSAO): ресурсы SSAO в iOS-данных
  Unity/URP вырезает штатно (так же в экспорте Patch 33, `4a4ac17`) — на отображение моделей на
  iPhone это не влияет. Восстановленный URP-ассет с SSAO нужен для Windows-релиза (`PC_Renderer`).
- В `ios/Il2CppOutputProject/IL2CPP/build/` теперь лежат обе папки хост-инструментов IL2CPP:
  `deploy_arm64` и `deploy_x86_64` (333 файла, 79,6 МБ; скопирована из Unity 6000.3.2f1
  `PlaybackEngines/iOSSupport/il2cpp/build/deploy_x86_64`). Для `macos-26` используется arm64,
  для `macos-26-intel` — x86_64.

## Что вошло в игру (Patch 33 + 33b)

- Исправлены приглашения в команду (реальный сервер: `online=1 eligible=1 inTeam=0`, приглашение
  доходит, входящий баннер «Вас приглашают!»).
- 3D-модели снова отображаются в релизных сборках (восстановлены ресурсы SSAO в URP Global Settings).
- Верстка iPhone/широких экранов: full-bleed фоны и оверлеи, safe area, масштаб UI 85–110%,
  компактные главный экран/режимы/бойцы/карточки/пре-бой/результаты; без перекрытий и «рамок».
- Ранее: своя команда с 3D-моделями напарников на главном экране, Duo Showdown («Столкновение
  2×2», 5 команд по 2, возрождение 15 с), UI открытия Star/Chaos дропов, зимний экран загрузки
  с иконкой, Prime-бейдж с цифрами уровня, боевой пропуск на 50 уровней, переключение языка
  с мягким перезапуском. Yandex Mobile Ads SDK 8.8.0 подключён только к Android, iOS использует
  заглушку.

## Обновление репозитория после правок

1. Экспортировать Xcode-проект из Unity: `StarClick → Mobile → Build iOS Xcode Project`
   (или `-executeMethod StarClick.Editor.MobileBuild.BuildIosXcodeBatch`).
2. Скопировать `Builds/iOS` в корень репозитория как `ios/`, не удаляя
   `Il2CppOutputProject/IL2CPP/build/deploy_x86_64` (папка `deploy_arm64` создаётся экспортом;
   `deploy_x86_64` берётся из Unity Editor `PlaybackEngines/iOSSupport/il2cpp/build/deploy_x86_64`),
   а файлы >100 МБ разбить на куски по 45 МБ в `ios/_parts/` (как в `.gitignore`).
   `xtool.yml` и правки `project.pbxproj` (IL2CPP-кэш, удаление windows-пути usymtool) уже
   делает `MobileBuild.FixIosExport`.
3. `git add -A && git commit && git push` — сборка запустится автоматически.
4. Скачать `StarClick-unsigned.ipa` из артефакта **StarClick-ios-ipa** последнего run.

Подробности — в `Docs/MOBILE_BUILD.md` исходного проекта StarClick.

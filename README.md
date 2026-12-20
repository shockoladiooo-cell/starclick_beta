# starclick_beta

Исходники iOS-экспорта StarClick (Xcode-проект Unity в `ios/`) и облачная сборка неподписанного IPA
через GitHub Actions.

## Как собрать IPA

- **Actions → iOS IPA → Run workflow** (или push в `main`, меняющий `ios/**`, `Tools/**`).
- `.github/workflows/ios.yml` (раннер `macos-26`, Apple Silicon, Xcode 26.6):
  1. `Tools/ci/restore_ios_large_files.sh ios` — склейка файлов >100 МБ из 45-МБ кусков в
     `ios/_parts/` (`Data/resources.assets`, `Data/resources.assets.resS`,
     `Libraries/libiPhone-lib.a` — GitHub не принимает файлы больше 100 МБ).
  2. Восстановление кэша объектов IL2CPP через `actions/cache` (`.il2cpp-cache`).
  3. **Build IPA with xtool** — `Tools/mobile/build_ipa_xtool.sh`: xtool 2.0.0-beta.4,
     `xtool dev build --configuration release --ipa --scheme Unity-iPhone` (таймаут 75 мин).
  4. Если xtool упал — **Fallback build with xcodebuild** (`CODE_SIGNING_ALLOWED=NO`,
     упаковка `Payload/StarClick.app` в IPA, таймаут 150 мин).
  5. Артефакт **`StarClick-ios-ipa`**: `StarClick-unsigned.ipa` + `xtool-console.log`,
     `xtool-exit-code.txt`, `xcodebuild.log`.
- IPA неподписанный (ad-hoc): после скачивания переподпишите своим Apple ID (3uTools, ESign,
  AltStore, Sideloadly и т.п.).

## Последняя сборка

- Run **50689308629** (коммит `0084f08`, 21.12.2026): success за **6 мин 43 с**, xtool-шаг
  успешен (fallback пропущен). IPA: `StarClick-unsigned.ipa`, 725 918 098 байт, SHA256
  `5840217b07fdece939de4ea3976a67496f1d752bfdb146d1f9338c2cfb8dddf5`, arm64, iOS 15.0+,
  `com.brawkl.starclick`, версия 0.1.0, ad-hoc подпись.
- Предыдущая сборка run `50603292322` (коммит `d0675c8`): 8 мин 45 с, IPA 725 895 870 байт.
- В экспорт входят: сервер команд на главном экране (3D-модели напарников), режим «Столкновение
  2×2» (5 команд по 2 бойца, возрождение 15 с), UI открытия Star/Chaos дропов, зимний экран
  загрузки с иконкой игры, бейджи Прайм 1/2/3. Рекламный Yandex SDK подключён только к Android,
  iOS собирается без рекламного SDK.

## Обновление репозитория после правок игры

1. Экспортируйте Xcode-проект из Unity: `StarClick → Mobile → Build iOS Xcode Project`
   (или `-executeMethod StarClick.Editor.MobileBuild.BuildIosXcodeBatch`).
2. Скопируйте `Builds/iOS` в папку `ios/` этого репозитория, исключив
   `Il2CppOutputProject/IL2CPP/build/deploy_x86_64` (раннер arm64, нужен только `deploy_arm64`),
   а три файла >100 МБ разбейте на куски по 45 МБ в `ios/_parts/` (они в `.gitignore`),
   `xtool.yml` и патчи `project.pbxproj` (IL2CPP-кэш, удаление windows-аргумента usymtool) уже
   делает `MobileBuild.FixIosExport`.
3. `git add -A && git commit && git push` — сборка стартует автоматически.
4. Скачайте `StarClick-unsigned.ipa` из артефакта **StarClick-ios-ipa** последнего run.

Подробности — в `Docs/MOBILE_BUILD.md` основного проекта StarClick.

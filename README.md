# starclick_beta

Бета-ветка StarClick: экспорт Xcode-проекта Unity (`ios/`) и сборка неподписанного IPA
через GitHub Actions.

## Как собрать IPA

- **Actions → iOS IPA → Run workflow** (или push в `main`, меняющий `ios/**`, `Tools/**`).
- `.github/workflows/ios.yml` (раннер `macos-26`, Apple Silicon):
  1. `Tools/ci/restore_ios_large_files.sh ios` — склеивает файлы >100 МБ из кусков по 45 МБ
     в `ios/_parts/` (`Data/resources.assets`, `Data/resources.assets.resS`,
     `Libraries/libiPhone-lib.a` — GitHub не принимает файлы больше 100 МБ).
  2. Восстанавливает кэш объектов IL2CPP из `actions/cache` (`.il2cpp-cache`).
  3. **Build IPA with xtool** — `Tools/mobile/build_ipa_xtool.sh`: xtool 2.0.0-beta.4,
     `xtool dev build --configuration release --ipa --scheme Unity-iPhone` (таймаут 75 мин).
  4. Если xtool упал — **Fallback build with xcodebuild** (`CODE_SIGNING_ALLOWED=NO`,
     упаковка `Payload/StarClick.app` в IPA, таймаут 150 мин).
  5. Сохраняет кэш IL2CPP и загружает артефакт **`StarClick-ios-ipa`**:
     `StarClick-unsigned.ipa` + `xtool-console.log`, `xtool-exit-code.txt`, `xcodebuild.log`.
- IPA неподписанный (ad-hoc): при установке переподписать своим Apple ID (3uTools, ESign,
  AltStore, Sideloadly и т.п.).

## Время сборки

- Тёплый кэш IL2CPP (код игры не менялся): весь job ~3.5 мин, шаг xtool ~2 мин.
- Холодная сборка / после изменения C#-кода (генерация IL2CPP): ~11–13 мин.

## Обновление после правок игры

1. Переэкспортировать Xcode-проект из Unity: `StarClick → Mobile → Build iOS Xcode Project`
   (или `-executeMethod StarClick.Editor.MobileBuild.BuildIosXcodeBatch`).
2. Обновить `ios/` в этом репозитории: без `Il2CppOutputProject/IL2CPP/build/deploy_x86_64`
   (раннер arm64, нужен `deploy_arm64`), три больших файла — снова порезать на куски в
   `ios/_parts/` (оригиналы в `.gitignore`), `xtool.yml` и пропатченный `project.pbxproj`
   создаёт `MobileBuild.FixIosExport` при экспорте.
3. `git add -A && git commit && git push` — сборка стартует автоматически.
4. Скачать `StarClick-unsigned.ipa` из артефакта **StarClick-ios-ipa** последнего run.

Подробности — в `Docs/MOBILE_BUILD.md` основного проекта StarClick.

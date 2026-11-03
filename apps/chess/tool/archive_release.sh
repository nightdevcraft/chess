#!/bin/bash
# Складывает собранный релиз в releases/<версия+сборка>/<цель>/ (папка вне git):
#
#   apps/chess/tool/archive_release.sh rustore   — AAB и mapping.txt (без него
#                                                 стек-трейсы R8 не расшифровать)
#   apps/chess/tool/archive_release.sh appstore  — ipa и dSYM
#   apps/chess/tool/archive_release.sh mac       — pkg (или app) и dSYM
#
# Запускать после tool/build_release.sh <цель>. Версия и номер сборки — из
# pubspec.yaml. Уже сложенное не перезаписывается: каждая загрузка в магазин —
# новый номер сборки.
set -euo pipefail

target="${1:-}"
case "$target" in
  rustore | appstore | mac) ;;
  *)
    echo "Использование: $0 <rustore|appstore|mac>" >&2
    exit 2
    ;;
esac

app="$(cd "$(dirname "$0")/.." && pwd)"
root="$(cd "$app/../.." && pwd)"
cd "$app"

version="$(grep -E '^version:' pubspec.yaml | awk '{print $2}')"
dest="$root/releases/$version/$target"
if [[ -e "$dest" ]]; then
  echo "Уже есть ${dest#"$root"/}. Новая загрузка — новый номер сборки в pubspec.yaml." >&2
  exit 1
fi

need() {
  if [[ ! -e "$1" ]]; then
    echo "Нет $1 — сначала tool/build_release.sh $target" >&2
    exit 1
  fi
}

# Собранное должно быть той же версии, что в pubspec: иначе в папку версии
# легла бы старая сборка.
check_plist_version() {
  local plist="$1" name build
  name="$(plutil -extract CFBundleShortVersionString raw -o - "$plist")"
  build="$(plutil -extract CFBundleVersion raw -o - "$plist")"
  if [[ "$name+$build" != "$version" ]]; then
    echo "Сборка $name+$build, а в pubspec.yaml $version — пересоберите." >&2
    exit 1
  fi
}

files=()
case "$target" in
  rustore)
    aab=build/app/outputs/bundle/release/app-release.aab
    mapping=build/app/outputs/mapping/release/mapping.txt
    need "$aab"
    need "$mapping"
    # mapping должен быть от этого же AAB: R8 кладёт его копию в бандл.
    # По времени не сравнить: без изменений в Java R8 не перезапускается.
    inner="$(unzip -p "$aab" BUNDLE-METADATA/com.android.tools.build.obfuscation/proguard.map 2>/dev/null | shasum | cut -d' ' -f1)"
    if [[ "$inner" != "$(shasum "$mapping" | cut -d' ' -f1)" ]]; then
      echo "mapping.txt не от этого AAB — пересоберите: tool/build_release.sh rustore" >&2
      exit 1
    fi
    files=("$aab" "$mapping")
    ;;
  appstore)
    archive=build/ios/archive/Runner.xcarchive
    need "$archive"
    ipa="$(find build/ios/ipa -maxdepth 1 -name '*.ipa' 2>/dev/null | head -1)"
    need "${ipa:-build/ios/ipa/*.ipa}"
    check_plist_version "$archive/Products/Applications/Runner.app/Info.plist"
    files=("$ipa" "$archive/dSYMs")
    ;;
  mac)
    archive=build/macos/archive/Chess.xcarchive
    need "$archive"
    check_plist_version "$archive/Products/Applications/Chess.app/Contents/Info.plist"
    pkg="$(find build/macos/export -maxdepth 1 -name '*.pkg' 2>/dev/null | head -1)"
    if [[ -n "$pkg" ]]; then
      files=("$pkg")
    else
      app_bundle="$(find build/macos/export -maxdepth 1 -name '*.app' 2>/dev/null | head -1)"
      need "${app_bundle:-build/macos/export/Chess.pkg}"
      files=("$app_bundle")
    fi
    files+=("$archive/dSYMs")
    ;;
esac

mkdir -p "$dest"
for f in "${files[@]}"; do
  cp -R "$f" "$dest/"
done
echo "Сложено в ${dest#"$root"/}:"
ls -1 "$dest" | sed 's/^/  /'

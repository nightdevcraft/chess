#!/bin/bash
# Сборка для магазина с проверкой ключей.
#
#   apps/chess/tool/build_release.sh rustore   — AAB для RuStore (реклама, метрика)
#   apps/chess/tool/build_release.sh appstore  — ipa для App Store Connect (реклама, метрика)
#   apps/chess/tool/build_release.sh mac       — pkg для Mac App Store (без рекламы и метрики)
#
# Ключи — в .vscode/defines/<цель>.local.json (вне git; образцы рядом:
# rustore.example.json, appstore.example.json). Стор-сборка не собирается,
# если файла нет, CHESS_DIST в нём не тот, хотя бы один рекламный блок пуст или
# демо, или пуст CHESS_METRICA_KEY. Для mac из appstore.local.json берётся только
# CHESS_REMOTE_CONFIG_URL.
#
#   --allow-demo  только appstore: внутренняя тестовая сборка, отказ снимается,
#                 демо-блоки и пустая метрика разрешены, в сборку уходит
#                 CHESS_ALLOW_DEMO=true (в настройках пометка «Демо-ключи»).
#                 В магазин не отправлять. На Android проверка ключей прежняя.
#   --no-sign     appstore и mac: всё, что не требует подписи (проверка ключей,
#                 Generated.xcconfig, release-сборка без подписи), без архива.
#
# Подпись — автоматическая, команда 58F7JEH7HS. Без сертификата Apple
# Distribution (и для Mac — установщика) скрипт останавливается до архива.
# Если сертификаты выдаёт Xcode из облака (Settings → Accounts), проверку
# можно снять: CHESS_SKIP_CERT_CHECK=1.
#
# Номер сборки берётся из pubspec.yaml (version: X.Y.Z+N) и здесь не меняется:
# каждая загрузка в магазин — новый N (docs/apple/store/PUBLISHING.md).
set -euo pipefail

usage() {
  echo "Использование: $0 <rustore|appstore|mac> [--allow-demo] [--no-sign]" >&2
  exit 2
}

target="${1:-}"
shift || true
allow_demo=false
no_sign=false
for arg in "$@"; do
  case "$arg" in
    --allow-demo) allow_demo=true ;;
    --no-sign) no_sign=true ;;
    *) usage ;;
  esac
done
case "$target" in
  rustore | appstore | mac) ;;
  *) usage ;;
esac

app="$(cd "$(dirname "$0")/.." && pwd)"
root="$(cd "$app/../.." && pwd)"
cd "$app"

team=58F7JEH7HS

if [[ "$allow_demo" == true && "$target" != appstore ]]; then
  echo "--allow-demo — только для appstore: на Android проверка ключей прежняя, на Mac ключей нет." >&2
  exit 2
fi
if [[ "$no_sign" == true && "$target" == rustore ]]; then
  echo "--no-sign — только для appstore и mac." >&2
  exit 2
fi

# Сертификаты подписи в связке ключей. Подписывает Андрей; без них — понятный
# отказ до архива, а не ошибка xcodebuild в середине.
require_certs() {
  [[ "${CHESS_SKIP_CERT_CHECK:-}" == 1 ]] && return 0
  local ids missing=()
  ids="$(security find-identity -v -p codesigning 2>/dev/null || true)"
  grep -qE '"Apple Development|"Apple Distribution|"iPhone Distribution|"3rd Party Mac Developer Application' <<<"$ids" ||
    missing+=("Apple Development (архив)")
  grep -qE '"Apple Distribution|"iPhone Distribution|"3rd Party Mac Developer Application' <<<"$ids" ||
    missing+=("Apple Distribution (выгрузка для App Store Connect)")
  if [[ "$1" == mac ]]; then
    # Установщик pkg — отдельный сертификат, find-identity без -p его видит.
    security find-identity -v 2>/dev/null | grep -qE '"3rd Party Mac Developer Installer|"Mac Installer Distribution' ||
      missing+=("Mac Installer Distribution (pkg)")
  fi
  if ((${#missing[@]})); then
    echo "Нет сертификатов подписи для $1:" >&2
    printf '  - %s\n' "${missing[@]}" >&2
    echo "Xcode → Settings → Accounts → команда $team → Manage Certificates → «+»." >&2
    echo "Сертификаты из облака Xcode: CHESS_SKIP_CERT_CHECK=1 $0 $target" >&2
    echo "Без подписи проверить сборку: $0 $target --no-sign" >&2
    exit 1
  fi
}

# Флаги из ios/Flutter/Generated.xcconfig: их берёт архив из Xcode.
generated_defines() {
  local line
  line="$(grep -E '^DART_DEFINES=' "$1" | cut -d= -f2- || true)"
  tr ',' '\n' <<<"$line" | while read -r d; do
    [[ -n "$d" ]] && base64 -d <<<"$d" 2>/dev/null && echo
  done
}

version="$(grep -E '^version:' pubspec.yaml | awk '{print $2}')"
echo "Версия: $version (pubspec.yaml)"

if [[ "$target" == mac ]]; then
  # macOS бесплатна: ни рекламных ключей, ни метрики, ни флага магазина.
  # Нужен только адрес удалённого конфига — из appstore.local.json.
  defines_args=()
  appstore_defines="$root/.vscode/defines/appstore.local.json"
  url=""
  [[ -f "$appstore_defines" ]] && url="$(plutil -extract CHESS_REMOTE_CONFIG_URL raw -o - "$appstore_defines" 2>/dev/null || true)"
  if [[ -n "$url" ]]; then
    defines_args+=("--dart-define=CHESS_REMOTE_CONFIG_URL=$url")
  else
    echo "Внимание: CHESS_REMOTE_CONFIG_URL пуст — Mac-сборка без удалённого конфига." >&2
  fi
  [[ "$no_sign" == true ]] || require_certs mac
  # Последняя команда flutter пишет macos/Flutter/ephemeral/Flutter-Generated.xcconfig:
  # архив ниже собирает Dart с теми же флагами.
  flutter build macos --release ${defines_args[@]+"${defines_args[@]}"}
  if [[ "$no_sign" == true ]]; then
    echo "Собрано без подписи: build/macos/Build/Products/Release/Chess.app"
    exit 0
  fi
  archive="build/macos/archive/Chess.xcarchive"
  export_dir="build/macos/export"
  rm -rf "$archive" "$export_dir"
  xcodebuild -workspace macos/Runner.xcworkspace -scheme Runner -configuration Release \
    -destination 'generic/platform=macOS' -archivePath "$archive" \
    -allowProvisioningUpdates \
    CODE_SIGN_STYLE=Automatic DEVELOPMENT_TEAM="$team" CODE_SIGN_IDENTITY="Apple Development" \
    archive
  xcodebuild -exportArchive -archivePath "$archive" \
    -exportOptionsPlist macos/ExportOptions.plist -exportPath "$export_dir" \
    -allowProvisioningUpdates
  echo "Готово: $export_dir (pkg), архив и dSYM — $archive"
  echo "Сложить в releases/: tool/archive_release.sh mac"
  exit 0
fi

defines="$root/.vscode/defines/$target.local.json"
problems=()

# Значение ключа из JSON; пусто, если ключа нет.
value() { plutil -extract "$1" raw -o - "$defines" 2>/dev/null || true; }

if [[ ! -f "$defines" ]]; then
  problems+=("нет файла ${defines#"$root"/}")
else
  dist="$(value CHESS_DIST)"
  [[ "$dist" == "$target" ]] || problems+=("CHESS_DIST=\"$dist\", а нужно \"$target\"")
  for key in CHESS_AD_REWARDED CHESS_AD_INTERSTITIAL CHESS_AD_BANNER; do
    v="$(value "$key")"
    if [[ -z "$v" || "$v" == demo-* ]]; then
      problems+=("$key: ${v:-пусто} — демо-блок")
    fi
  done
  [[ -n "$(value CHESS_METRICA_KEY)" ]] || problems+=("CHESS_METRICA_KEY пуст")
fi

if [[ "$target" == rustore && ! -f android/key.properties ]]; then
  # Без ключа подписи бандл был бы подписан debug-ключом.
  echo "Нет android/key.properties (образец: key.properties.example)." >&2
  exit 1
fi

if ((${#problems[@]})); then
  if [[ "$allow_demo" != true ]]; then
    echo "Сборка для $target не собрана: ключи не боевые." >&2
    printf '  - %s\n' "${problems[@]}" >&2
    [[ "$target" == appstore ]] && echo "Для внутренних тестов: $0 $target --allow-demo" >&2
    exit 1
  fi
  echo "Внимание: демо-сборка для $target, в магазин не отправлять:" >&2
  printf '  - %s\n' "${problems[@]}" >&2
fi

[[ "$target" == appstore && "$no_sign" != true ]] && require_certs appstore

# Во временный файл — только непустые значения: пустая строка затёрла бы
# демо-блок по умолчанию. Ключи не попадают в командную строку.
tmpdir="$(mktemp -d -t chess-build)"
trap 'rm -rf "$tmpdir"' EXIT
tmp="$tmpdir/$target.json"
if [[ -f "$defines" ]]; then
  cp "$defines" "$tmp"
  for key in $(plutil -convert json -o - "$defines" | grep -oE '"[A-Z_]+"[[:space:]]*:' | sed -E 's/[":[:blank:]]//g'); do
    [[ -n "$(value "$key")" ]] || plutil -remove "$key" "$tmp"
  done
else
  echo '{"CHESS_DIST": ""}' >"$tmp"
fi
plutil -replace CHESS_DIST -string "$target" "$tmp"
plutil -remove CHESS_DEV "$tmp" 2>/dev/null || true
if [[ "$allow_demo" == true ]]; then
  plutil -replace CHESS_ALLOW_DEMO -string true "$tmp"
fi

echo "Ключи сборки: $(plutil -convert json -o - "$tmp" | grep -oE '"[A-Z_]+"' | tr -d '"' | sort | tr '\n' ' ')"

case "$target" in
  rustore)
    flutter build appbundle --release --dart-define-from-file="$tmp"
    echo "Сложить в releases/: tool/archive_release.sh rustore"
    ;;
  appstore)
    # Грабля: архив из Xcode (Product → Archive) берёт флаги Dart из
    # ios/Flutter/Generated.xcconfig, а его переписывает последняя команда
    # flutter. Сначала — флаги App Store, и проверка, что они на месте.
    flutter build ios --release --config-only --dart-define-from-file="$tmp"
    # Сначала в переменную: grep -q в конвейере при pipefail дал бы ложный отказ.
    flags="$(generated_defines ios/Flutter/Generated.xcconfig)"
    if ! grep -qx 'CHESS_DIST=appstore' <<<"$flags"; then
      echo "В ios/Flutter/Generated.xcconfig нет CHESS_DIST=appstore — архив ушёл бы без рекламы." >&2
      exit 1
    fi
    echo "ios/Flutter/Generated.xcconfig: флаги App Store на месте."
    if [[ "$no_sign" == true ]]; then
      flutter build ios --release --no-codesign --dart-define-from-file="$tmp"
      echo "Собрано без подписи: build/ios/iphoneos/Runner.app"
      exit 0
    fi
    flutter build ipa --release --export-options-plist=ios/ExportOptions.plist --dart-define-from-file="$tmp"
    echo "Готово: build/ios/ipa/ (ipa), архив и dSYM — build/ios/archive/Runner.xcarchive"
    echo "Сложить в releases/: tool/archive_release.sh appstore"
    ;;
esac

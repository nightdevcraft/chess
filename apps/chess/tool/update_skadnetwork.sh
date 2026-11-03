#!/bin/bash
# Дописывает в ios/Runner/Info.plist недостающие SKAdNetworkItems из списка
# Яндекса (https://ads.yandex.com/helpcenter/en/dev/ios/skadnetwork).
# Запускать руками перед выпуском, не фазой сборки:
#
#   apps/chess/tool/update_skadnetwork.sh            — скачать список и дописать
#   apps/chess/tool/update_skadnetwork.sh FILE.xml   — взять список из файла
#
# Уже записанные идентификаторы не трогает и не удаляет; сравнение без учёта
# регистра. Изменённый Info.plist нужно закоммитить.
set -euo pipefail

URL="https://yastatic.net/pcode-static/skadnetwork/skadids.xml"
cd "$(dirname "$0")/.."
PLIST="ios/Runner/Info.plist"

tmp="$(mktemp -t skadids)"
trap 'rm -f "$tmp"' EXIT

if [[ $# -ge 1 ]]; then
  cp "$1" "$tmp"
else
  curl -fsSL --retry 2 "$URL" -o "$tmp"
fi

ids() { { grep -oiE '[a-z0-9]+\.skadnetwork' || true; } | tr 'A-Z' 'a-z'; }

remote="$(ids < "$tmp" | awk '!seen[$0]++')"
count="$(printf '%s\n' "$remote" | grep -c . || true)"
if [[ "$count" -lt 10 ]]; then
  echo "В списке Яндекса подозрительно мало идентификаторов ($count) — Info.plist не трогаю." >&2
  exit 1
fi

if ! plutil -extract SKAdNetworkItems raw "$PLIST" >/dev/null 2>&1; then
  plutil -insert SKAdNetworkItems -array "$PLIST"
fi
present="$(plutil -extract SKAdNetworkItems xml1 -o - "$PLIST" | ids)"

added=0
while IFS= read -r id; do
  [[ -z "$id" ]] && continue
  if ! grep -qxF "$id" <<<"$present"; then
    plutil -insert SKAdNetworkItems -json "{\"SKAdNetworkIdentifier\":\"$id\"}" -append "$PLIST"
    present+=$'\n'"$id"
    added=$((added + 1))
  fi
done <<<"$remote"

plutil -lint "$PLIST" >/dev/null
total="$(plutil -extract SKAdNetworkItems xml1 -o - "$PLIST" | ids | grep -c . || true)"
echo "SKAdNetwork: в списке Яндекса $count, дописано $added, в Info.plist всего $total."

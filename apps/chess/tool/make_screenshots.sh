#!/bin/bash
# Скриншоты и графика App Store — одной командой:
#
#   apps/chess/tool/make_screenshots.sh
#
# 1. Кадры приложения: flutter test, test/shots/store_shots_test.dart, тег
#    appstore — те же сцены, что на слайдах RuStore (store/rustore_chess/),
#    без звука, рекламы и пометок, позиции заданы заранее, ИИ не вызывается.
#    iPhone Duo — приложение целиком с шеллом (кнопки в системной колонке).
#    → store/appstore/_frames/ и manifest.json.
# 2. Слайды, заголовок, поиск и исходник экрана запуска: HTML + Playwright
#    (tool/store_art/render.mjs; шрифты Unbounded и Onest из npm).
#    → store/appstore/<ru|en>/<устройство>/NN.png, header/, search/, splash/.
# 3. Размеры всех PNG сверяются с таблицей Connect; альфа-канала нет.
# Всё — вне git.
set -euo pipefail
cd "$(dirname "$0")/.."

rm -rf store/appstore
flutter test --update-goldens --run-skipped --tags appstore test/shots/store_shots_test.dart
(cd tool/store_art && { [[ -d node_modules ]] || npm ci --no-audit --no-fund; } && node render.mjs all)

# Размеры Connect (ноябрь 2026).
expected() {
  case "$1" in
    iphone) echo 1206x2622 ;;
    ipad) echo 2064x2752 ;;
    ipad-landscape) echo 2752x2064 ;;
    duo-folded) echo 1398x2034 ;;
    duo-unfolded) echo 2853x2007 ;;
    mac) echo 2880x1800 ;;
    header_5244x2950) echo 5244x2950 ;;
    header_3840x1646) echo 3840x1646 ;;
    *_3840x2560) echo 3840x2560 ;;
    *_1920x1280) echo 1920x1280 ;;
    splash_2752x1548) echo 2752x1548 ;;
    *) echo "?" ;;
  esac
}

bad=0
count=0
check() {
  local f="$1" kind="$2"
  w="$(sips -g pixelWidth "$f" | awk '/pixelWidth/ {print $2}')"
  h="$(sips -g pixelHeight "$f" | awk '/pixelHeight/ {print $2}')"
  alpha="$(sips -g hasAlpha "$f" | awk '/hasAlpha/ {print $2}')"
  count=$((count + 1))
  if [[ "${w}x${h}" != "$(expected "$kind")" ]]; then
    echo "Не тот размер: $f — ${w}x${h}, нужно $(expected "$kind")" >&2
    bad=1
  fi
  if [[ "$alpha" != no ]]; then
    echo "Есть альфа-канал: $f" >&2
    bad=1
  fi
}
for f in store/appstore/header/*.png store/appstore/search/*.png store/appstore/splash/*.png; do
  check "$f" "$(basename "$f" .png)"
done
for f in store/appstore/ru/*/*.png store/appstore/en/*/*.png; do
  check "$f" "$(basename "$(dirname "$f")")"
done
echo "PNG: $count, размеры и альфа-канал $([[ $bad == 0 ]] && echo 'в порядке' || echo 'с ошибками')."
exit $bad

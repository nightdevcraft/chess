#!/bin/bash
# Скриншоты для App Store Connect и Mac App Store — одной командой:
#
#   apps/chess/tool/make_screenshots.sh
#
# Те же сцены, подписи и оформление, что на слайдах RuStore
# (store/rustore_chess/), во всех размерах Connect, ru и en. Кадры рендерятся
# вне устройства (flutter test, test/shots/store_shots_test.dart, тег
# appstore): без звука, рекламы и пометок, позиции заданы заранее, ИИ не
# вызывается. Результат — store/appstore/<ru|en>/<устройство>/NN.png (вне git).
# В конце размеры всех PNG сверяются с таблицей Connect.
set -euo pipefail
cd "$(dirname "$0")/.."

rm -rf store/appstore
flutter test --update-goldens --run-skipped --tags appstore test/shots/store_shots_test.dart

# Размеры Connect (ноябрь 2026).
expected() {
  case "$1" in
    iphone) echo 1206x2622 ;;
    ipad) echo 2064x2752 ;;
    ipad-landscape) echo 2752x2064 ;;
    duo-folded) echo 1398x2034 ;;
    duo-unfolded) echo 2853x2007 ;;
    mac) echo 2880x1800 ;;
    *) echo "?" ;;
  esac
}

bad=0
count=0
for f in store/appstore/*/*/*.png; do
  device="$(basename "$(dirname "$f")")"
  w="$(sips -g pixelWidth "$f" | awk '/pixelWidth/ {print $2}')"
  h="$(sips -g pixelHeight "$f" | awk '/pixelHeight/ {print $2}')"
  count=$((count + 1))
  if [[ "${w}x${h}" != "$(expected "$device")" ]]; then
    echo "Не тот размер: $f — ${w}x${h}, нужно $(expected "$device")" >&2
    bad=1
  fi
done
echo "Скриншотов: $count, размеры $([[ $bad == 0 ]] && echo 'в порядке' || echo 'с ошибками')."
exit $bad

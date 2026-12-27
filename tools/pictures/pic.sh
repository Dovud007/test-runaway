#!/bin/zsh
# Картинки из сцен этой папки (Mac на Apple Silicon, нужны Command Line Tools: swiftc).
#   ./pic.sh draft <папка> <сцена[:вариант]>…   черновики и общий лист sheet.png — секунды
#   ./pic.sh final <папка> <сцена[:вариант]>…   чистовик: PNG и JPG без потери цвета
#   SPP=3072 SIZE=1080x1080 ./pic.sh final …    больше проб, другой размер
set -e
[[ $# -ge 3 && ( $1 == draft || $1 == final ) ]] || { sed -n 2,6p "$0"; exit 2; }
SRC="${0:A:h}"; MODE=$1; OUT="${2:A}"; shift 2; mkdir -p "$OUT"
BIN="${TMPDIR:-/tmp}/3d-pictures-$(echo "$SRC" | md5 -q)"; mkdir -p "$BIN"; cp "$SRC/trace.metal" "$BIN/"
swiftc -O -suppress-warnings "$SRC"/*.swift -o "$BIN/render" # ошибка сборки останавливает всё: старые кадры не выдаём за новые
[[ $MODE == draft ]] && K=0.5 P=${SPP:-192} || K=1 P=${SPP:-2048}
F=()
for x in "$@"; do
    f="$OUT/${x/:/-}.png"; "$BIN/render" "$x" $P "$f" $K ${SIZE:-1200x675}; F+=("$f")
    [[ $MODE == final ]] && ffmpeg -v error -y -i "$f" -pix_fmt yuvj444p -q:v 2 "${f%.png}.jpg"
done
"$BIN/render" sheet "$OUT/sheet.png" $(( $# > 1 ? 2 : 1 )) 800 $F && echo "лист: $OUT/sheet.png"

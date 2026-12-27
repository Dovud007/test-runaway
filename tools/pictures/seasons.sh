#!/bin/zsh
# Картинки окна входа: снег, луг, пляж и осенняя поляна, даль за ними, то, что летит по клику, и край кнопки; день и ночь. Итог — в ../../img/<время года>
#   ./seasons.sh               чистовик всего (около минуты)
#   K=0.15 ./seasons.sh        быстро, для проверки (доля проб)
#   ONLY=meadow ./seasons.sh   только сцены, в имени которых есть это слово (drift, snowball, meadow, cap, blossom, beach, sandcap, grove, leafcap, acorn, leaf, icon, night…)
# Сцены sleigh, snowman и snowballs от прошлого варианта окна остались в коде, но здесь не считаются.
set -e
SRC="${0:A:h}"; OUT="$SRC/../../img"; BIN="$(mktemp -d)"; mkdir -p "$OUT"/{winter,spring,summer,autumn} "$BIN"/{winter,spring,summer,autumn}; cp "$SRC/trace.metal" "$BIN/"
swiftc -O -suppress-warnings "$SRC"/*.swift -o "$BIN/render"
zmodload zsh/mathfunc
shot() { # сцена:время:слой  проб  размер  ширина готовой  имя  качество
    [[ -n $ONLY && $1 != *$ONLY* ]] && return 0
    local spp=$(( int(${2} * ${K:-1}) )); "$BIN/render" "$1" $spp "$BIN/$5.png" 1 "$3"; cwebp -quiet -q $6 -alpha_q 92 -m 6 -resize "$4" 0 "$BIN/$5.png" -o "$OUT/$5.webp"; }
for t in day night; do
    shot drift:${t}:front   768 2320x608 2320 winter/ground-${t} 93
    shot drift:${t}:hills   512 1160x304 1160 winter/hills-${t}  95
    shot snowball:${t}:object 512 300x300 150 winter/ball-${t}   86
    shot meadow:${t}:front  512 2320x608 2320 spring/ground-${t} 84
    shot meadow:${t}:hills  384 1740x456 1740 spring/hills-${t}  84
    shot cap:${t}:all       768 1760x320 1320 spring/cap-${t}    88
    shot blossom:${t}:all   512 300x300 150 spring/ball-${t}     90
    shot beach:${t}:front   768 2320x608 2320 summer/ground-${t} 88
    shot beach:${t}:hills   768 1740x456 1740 summer/hills-${t}  90
    shot sandcap:${t}:all   768 1760x320 1320 summer/cap-${t}    90
    shot beachball:${t}:all 512 300x300 150 summer/ball-${t}     92
    shot grove:${t}:front   512 2320x608 2320 autumn/ground-${t} 84
    shot grove:${t}:hills   384 1740x456 1740 autumn/hills-${t}  86
    shot leafcap:${t}:all   768 1760x320 1320 autumn/cap-${t}    88
    shot acorn:${t}:all     512 300x300 150 autumn/ball-${t}     90
done
for k in 0 1 2 3; do shot leaf:day:${k} 512 256x256 128 autumn/leaf-${k} 90; done   # листья для листопада, одни на день и ночь
k=0; for n in winter spring summer autumn; do shot icon:day:${k} 768 256x256 112 ${n}/icon 92; k=$((k + 1)); done   # значки переключателя времён года
# день и ночь не могут совпадать: одинаковые файлы — признак ошибки
[[ -z $(md5 -q "$OUT"/*/*.webp | sort | uniq -d) ]] || { echo "ОШИБКА: есть одинаковые картинки"; exit 1; }
rm -rf "$BIN"; ls -la "$OUT"/*/ | awk '{print $5, $9}'

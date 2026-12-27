#!/bin/zsh
# Метки версий в index.html: файл изменился — изменилась метка, и браузер берёт новый файл, а не старый из памяти.
# Запускать перед каждой отправкой на GitHub: tools/version.sh
cd "${0:A:h}/.."
for f in login.css season.js scene.js weather.js plush.js login.js; do
    v=$(md5 -q "$f" 2>/dev/null || md5sum "$f"); sed -E "s/\"${f}(\?v=[0-9a-f]+)?\"/\"${f}?v=${v[1,8]}\"/" index.html > index.tmp && mv index.tmp index.html
done
grep -oE '"[a-z]+\.(css|js)\?v=[0-9a-f]+"' index.html

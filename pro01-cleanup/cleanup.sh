#!/usr/bin/env bash
# cleanup.sh — оставляет 2 последние версии myapp, остальные удаляет
set -euo pipefail

read -rs -p "Пароль admin: " PASSWORD
echo
REPO="myapp-local"
ART_URL="http://localhost:8081/artifactory"
KEEP=2

versions=$(curl -fsS -u "admin:$PASSWORD" "$ART_URL/api/storage/$REPO/myapp/" \
  | sed -En 's#^[[:space:]]*"uri" *: *"/([0-9]+\.[0-9]+\.[0-9]+)",.*#\1#p' \
  | sort -V)

total=$(printf '%s\n' "$versions" | sed '/^$/d' | wc -l | tr -d ' ')
echo "Найдено версий: $total, оставляем последние $KEEP"
if (( total <= KEEP )); then
  exit 0
fi

to_delete=$(echo "$versions" | head -n "$((total - KEEP))")

# Удаляем только архив приложения, чтобы сохранить посторонние файлы.
for v in $to_delete; do
  echo "$REPO/myapp/$v/myapp-$v.tar.gz"
done
read -r -p "Удалить перечисленные архивы? [y/N] " answer
[[ "$answer" == y ]] || exit 0

for v in $to_delete; do
  curl -fsS -u "admin:$PASSWORD" -X DELETE -o /dev/null \
    "$ART_URL/$REPO/myapp/$v/myapp-$v.tar.gz"
  echo "Удалено: $v"
done

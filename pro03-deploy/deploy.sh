#!/usr/bin/env bash
# deploy.sh — находит последнюю версию myapp и распаковывает в deploy/
set -euo pipefail
cd "$(dirname "$0")"

read -rs -p "Пароль admin: " PASSWORD
echo
[[ -n "$PASSWORD" ]] || exit 1
REPO="myapp-local"
ART_URL="http://localhost:8081/artifactory"

versions=$(curl -fsS -u "admin:$PASSWORD" "$ART_URL/api/storage/$REPO/myapp/" \
  | sed -En 's#^[[:space:]]*"uri" *: *"/([0-9]+\.[0-9]+\.[0-9]+)",.*#\1#p' \
  | sort -V)

latest=$(echo "$versions" | tail -n 1)
if [[ -z "$latest" ]]; then
  echo "Нет доступных версий myapp" >&2
  exit 1
fi
echo "Последняя версия: $latest"

file="myapp-$latest.tar.gz"
stage=$(mktemp -d ./deploy.XXXXXX)
trap 'rm -rf "$stage"' EXIT
curl -fsS -u "admin:$PASSWORD" -o "$stage/$file" \
  "$ART_URL/$REPO/myapp/$latest/$file"

# Проверяем новую версию до замены предыдущей.
mkdir "$stage/app"
tar -xzf "$stage/$file" -C "$stage/app"
actual=$(cat "$stage/app/VERSION")
if [[ "$actual" != "$latest" ]]; then
  echo "Ошибка: в архиве версия $actual вместо $latest" >&2
  exit 1
fi

rm -rf ./deploy
mv "$stage/app" ./deploy
echo "Развёрнута версия: $(cat deploy/VERSION)"

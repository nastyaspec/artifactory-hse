#!/usr/bin/env bash
# publish.sh — упаковка и публикация артефакта с проверкой результата
# Использование: ./publish.sh <версия>
set -euo pipefail

VERSION="${1:?Использование: ./publish.sh <версия>}"
REPO="myapp-local"
ART_URL="http://localhost:8081/artifactory"
ART_NAME="myapp-$VERSION.tar.gz"
URL="$ART_URL/$REPO/myapp/$VERSION/$ART_NAME"

if [[ ! -f myapp/VERSION || "$(cat myapp/VERSION)" != "$VERSION" ]]; then
  echo "Версия $VERSION не найдена в myapp/VERSION" >&2
  exit 1
fi

PASSWORD="${ART_PASSWORD:?Задайте переменную ART_PASSWORD}"

# Упаковываем содержимое myapp без служебных файлов macOS
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
COPYFILE_DISABLE=1 tar -czf "$stage/$ART_NAME" -C myapp .

# Загружаем и запоминаем HTTP-код ответа
CODE=$(curl -sS -u "admin:$PASSWORD" -o /dev/null -w "%{http_code}" \
  -T "$stage/$ART_NAME" "$URL") || exit 1

if [[ "$CODE" == "201" ]]; then
  echo "Опубликовано: $REPO/myapp/$VERSION/$ART_NAME (HTTP $CODE)"
else
  echo "Ошибка публикации: HTTP $CODE" >&2
  exit 1
fi

# Проверяем SHA-256 после обратного скачивания
LOCAL_SUM=$(shasum -a 256 "$stage/$ART_NAME" | cut -d' ' -f1)
REMOTE_SUM=$(curl -fsS -u "admin:$PASSWORD" "$URL" | shasum -a 256 | cut -d' ' -f1)
if [[ "$LOCAL_SUM" != "$REMOTE_SUM" ]]; then
  echo "Ошибка: контрольные суммы не совпадают" >&2
  exit 1
fi
mv "$stage/$ART_NAME" "$ART_NAME"
echo "SHA-256 совпадает: $LOCAL_SUM"

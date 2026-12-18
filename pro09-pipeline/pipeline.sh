#!/usr/bin/env bash
# pipeline.sh — мини-CI/CD: публикация → деплой → проверка
# Использование: ./pipeline.sh <версия>
set -euo pipefail
cd "$(dirname "$0")"

VERSION="${1:?Использование: ./pipeline.sh <версия>}"

echo "=== Этап 1: публикация $VERSION ==="
(cd ../pro02-publish && ./publish.sh "$VERSION")

echo "=== Этап 2: деплой ==="
# deploy.sh читает пароль из стандартного ввода.
(cd ../pro03-deploy && printf '%s\n' "$ART_PASSWORD" | ./deploy.sh)

echo "=== Этап 3: проверка ==="
ACTUAL=$(cat ../pro03-deploy/deploy/VERSION)
if [[ "$ACTUAL" == "$VERSION" ]]; then
  echo "OK: в продуктиве версия $ACTUAL"
else
  echo "ПРОВАЛ: просили $VERSION, а развернулась $ACTUAL" >&2
  exit 1
fi

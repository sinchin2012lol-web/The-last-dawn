#!/usr/bin/env bash
set -e
cd "$(dirname "$0")"

if ! command -v node >/dev/null 2>&1; then
  echo "Node.js не найден. Установите Node.js 20+ с https://nodejs.org и запустите снова."
  exit 1
fi

if [ ! -d node_modules ]; then
  echo "Устанавливаю зависимости..."
  npm install
fi

(sleep 2 && (command -v xdg-open >/dev/null && xdg-open http://localhost:3000 || open http://localhost:3000 || true)) &
node server/index.js

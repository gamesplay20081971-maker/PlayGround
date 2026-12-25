#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$PROJECT_DIR"
PORT="${PORT:-3000}"
[[ "$PORT" =~ ^[0-9]+$ ]] || { echo 'PORT must be numeric.' >&2; exit 1; }
/usr/bin/time -p test -f "$PROJECT_DIR/src/index.html"
/usr/bin/time -p mkdir -p "$PROJECT_DIR/dist"
# This static app has no package manifest or third-party dependencies to install.
if [[ -f "$PROJECT_DIR/package.json" ]]; then
  /usr/bin/time -p npm install --no-audit --no-fund
fi
/usr/bin/time -p cp -R "$PROJECT_DIR/src/." "$PROJECT_DIR/dist/"
/usr/bin/time -p test -s "$PROJECT_DIR/dist/index.html"
/usr/bin/time -p mkdir -p /home/runner/work/_temp/omgithub-web
/usr/bin/time -p python3 -c 'import json,os; json.dump({"project":"/home/runner/work/PlayGround/PlayGround","directory":"/home/runner/work/PlayGround/PlayGround/dist"},open("/home/runner/work/_temp/omgithub-web/deployment-output.json","w"))'
exec /usr/bin/time -p python3 -m http.server "$PORT" --bind 0.0.0.0 --directory "$PROJECT_DIR/dist"

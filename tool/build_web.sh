#!/usr/bin/env bash
# Build the web bundle and stamp it, so a new deploy takes over on the first
# reload instead of the browser serving the previous build from its cache.
#
#   tool/build_web.sh            release build into build/web, stamped
#
# What the stamping does:
#   * writes build/web/version.json with the build id (md5 of main.dart.js)
#   * replaces __BUILD_ID__ in build/web/index.html with the same id
#
# The page compares the two on load. If they differ, index.html reloads once
# against the new build, which is what makes a deploy land on the first reload.
set -euo pipefail

cd "$(dirname "$0")/.."

flutter build web --release \
  --base-href "/EggFlap-Level-Journey/" \
  --no-wasm-dry-run \
  "$@"

id=$(md5sum build/web/main.dart.js | cut -d' ' -f1)

printf '{"id":"%s"}\n' "$id" > build/web/version.json

python3 - "$id" <<'PY'
import sys
path = 'build/web/index.html'
build_id = sys.argv[1]
html = open(path, encoding='utf-8').read()
html = html.replace('__BUILD_ID__', build_id)
open(path, 'w', encoding='utf-8').write(html)
PY

echo "stamped build $id"

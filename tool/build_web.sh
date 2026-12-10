#!/usr/bin/env bash
# Build the web bundle and stamp it, so a new deploy takes over on the first
# reload instead of the browser serving the previous build from its cache.
#
#   tool/build_web.sh            release build into build/web, stamped
#
# What the stamping does:
#   * adds the build id (md5 of main.dart.js) to build/web/version.json
#   * replaces __BUILD_ID__ in build/web/index.html with the same id
#
# The page compares the two on load. If they differ, index.html reloads once
# against the new build, which is what makes a deploy land on the first reload.
set -euo pipefail

cd "$(dirname "$0")/.."

flutter build web --release \
  --base-href "/EggFlap-Level-Journey/" \
  --no-wasm-dry-run \
  --pwa-strategy=none \
  "$@"

# No service worker in this build: the cache layer is what made a phone show
# an old build until the third refresh. Remove any copy left by an earlier
# build in the same output directory.
rm -f build/web/flutter_service_worker.js

# The build id stamped into the bundle is the label the home screen shows
# (kBuildLabel in lib/brand.dart) when BUILD_LABEL is set, so the string on
# screen is the string the cache and version.json carry. Without it the id is
# the md5 of the bundle.
id=${BUILD_LABEL:-$(md5sum build/web/main.dart.js | cut -d' ' -f1)}

# Flutter writes its own version.json (app name, version, build number). Keep
# those fields and add the build id to them rather than replacing the file.
python3 - "$id" <<'PYV'
import json, sys
path = 'build/web/version.json'
build_id = sys.argv[1]
try:
    data = json.load(open(path, encoding='utf-8'))
    if not isinstance(data, dict):
        data = {}
except Exception:
    data = {}
data['id'] = build_id
json.dump(data, open(path, 'w', encoding='utf-8'))
open(path, 'a', encoding='utf-8').write('\n')
PYV

python3 - "$id" <<'PY'
import sys
path = 'build/web/index.html'
build_id = sys.argv[1]
html = open(path, encoding='utf-8').read()
html = html.replace('__BUILD_ID__', build_id)
open(path, 'w', encoding='utf-8').write(html)
PY

# The service worker: this build's file list, stamped with the build id. Only
# what the app actually loads is precached. The wasm renderer variants, the
# source maps and the licence text are not.
python3 - "$id" <<'PYSW'
import json, os, sys
build_id = sys.argv[1]
root = 'build/web'
files = ['./']
skip = {
    'sw.js', 'flutter_service_worker.js', 'version.json', 'NOTICES',
    'flutter.js.map', 'canvaskit/canvaskit.js.symbols', 'index.html',
}
for dirpath, dirnames, filenames in os.walk(root):
    for name in sorted(filenames):
        rel = os.path.relpath(os.path.join(dirpath, name), root).replace(os.sep, '/')
        if rel in skip:
            continue
        # GitHub Pages drops dotfiles (it builds the branch through Jekyll), so
        # a dotfile in the list is a 404 that costs the whole cache.
        if os.path.basename(rel).startswith('.'):
            continue
        # The engine loads CanvasKit from Flutter's CDN, not from this
        # directory, so none of it is worth precaching.
        if rel.startswith('canvaskit/'):
            continue
        files.append('./' + rel)
template = open('web/sw.js', encoding='utf-8').read()
out = template.replace('__BUILD_ID__', build_id).replace(
    '__PRECACHE__', json.dumps(sorted(files), indent=0))
open(os.path.join(root, 'sw.js'), 'w', encoding='utf-8').write(out)
print('sw.js: %d files precached' % len(files))
PYSW

echo "stamped build $id"

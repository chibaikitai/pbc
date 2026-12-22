#!/usr/bin/env bash
# Rebuilds tools/web_template/web_nothreads_release.zip, the web export template the game ships
# with (Godot 4.8-stable minus the modules it does not use, see custom.py). Linux or WSL only.
# Needs git, python3 and about 30 minutes; everything is set up under $WORK (default ~/godot-build).
# Rebuild only when upgrading Godot (change GODOT_TAG and EM_VERSION together: EM_VERSION is the
# one in Godot's own .github/workflows/web_builds.yml for that tag) or when changing custom.py.
set -euo pipefail
GODOT_TAG="${GODOT_TAG:-4.8-stable}"
EM_VERSION="${EM_VERSION:-6.0.12}"
WORK="${WORK:-$HOME/godot-build}"
HERE="$(cd "$(dirname "$0")" && pwd)"
JOBS="${JOBS:-$(nproc)}"

mkdir -p "$WORK"
if [ ! -d "$WORK/godot" ]; then
	git clone --depth 1 --branch "$GODOT_TAG" https://github.com/godotengine/godot.git "$WORK/godot"
fi
if [ ! -d "$WORK/emsdk" ]; then
	git clone --depth 1 https://github.com/emscripten-core/emsdk.git "$WORK/emsdk"
fi
"$WORK/emsdk/emsdk" install "$EM_VERSION"
"$WORK/emsdk/emsdk" activate "$EM_VERSION"
if [ ! -x "$WORK/venv/bin/scons" ]; then
	python3 -m venv "$WORK/venv"
	"$WORK/venv/bin/pip" install scons
fi
# shellcheck disable=SC1091
source "$WORK/emsdk/emsdk_env.sh"
cp "$HERE/custom.py" "$WORK/godot/custom.py"
cd "$WORK/godot"
"$WORK/venv/bin/scons" platform=web target=template_release lto=full -j"$JOBS"
cp bin/godot.web.template_release.wasm32.nothreads.zip "$HERE/web_nothreads_release.zip"
echo "Updated $HERE/web_nothreads_release.zip"

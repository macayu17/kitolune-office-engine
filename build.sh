#!/usr/bin/env bash
# Build the headless Office engine from pinned LibreOffice and Emscripten sources.
# Requires Linux x86-64, gcc/g++, make, autoconf, automake, libtool, pkg-config,
# flex, bison, gperf, nasm, ccache, meson, ninja, python3, git, curl, zip/unzip,
# patch and util-linux (flock). Allow about 60 GB of disk and 16 GB RAM plus swap.
# Usage: ./build.sh /path/to/work-directory
set -euo pipefail
build_root=${1:?work directory required}
mkdir -p "$build_root"
build_root=$(realpath "$build_root")
recipe_root=$(dirname "$(realpath "$0")")
build_parallelism=${PARALLELISM:-8}
case "$build_parallelism" in
  ''|*[!0-9]*|0) printf 'PARALLELISM must be a positive integer.\n' >&2; exit 1 ;;
esac
exec 9>"$build_root/.office-engine-build.lock"
flock -n 9 || { printf 'Another recipe build is running in %s.\n' "$build_root" >&2; exit 1; }
lo_tag=libreoffice-25.8.7.3
lo_commit=30742500f2d3eb4366ac312fa33d3dcabdb3eba5
emsdk_commit=62ecf50c5abc884c8f57b4f16e24ef42e8dcf91b
emsdk_version=3.1.46
mkdir -p "$build_root/tarballs" "$build_root/tmp/emscripten" "$build_root/ccache"
export TMPDIR="$build_root/tmp"
export CCACHE_DIR=${CCACHE_DIR:-$build_root/ccache}
cd "$build_root"
if [[ ! -d emsdk ]]; then
  git clone https://github.com/emscripten-core/emsdk.git emsdk
  git -C emsdk checkout --detach "$emsdk_commit"
fi
[[ $(git -C emsdk rev-parse HEAD) == "$emsdk_commit" ]] || {
  printf 'Existing emsdk must be at %s. No checkout was changed.\n' "$emsdk_commit" >&2
  exit 1
}
(cd emsdk && ./emsdk install "$emsdk_version" && ./emsdk activate "$emsdk_version")
python3 - "$build_root/emsdk/.emscripten" <<'PYCONFIG'
from pathlib import Path
import sys
config = Path(sys.argv[1])
block = "\n# Keep compiler scratch files on the build work drive.\nos.environ['EMCC_TEMP_DIR'] = emsdk_path + '/../tmp/emscripten'\nos.environ['TMPDIR'] = os.environ['EMCC_TEMP_DIR']\n"
text = config.read_text()
if block not in text:
    config.write_text(text + block)
PYCONFIG
export EMSDK_QUIET=1
# emsdk_env.sh supports Bash; use its selected Node for any build-time JS tools.
source "$build_root/emsdk/emsdk_env.sh"
export PATH="$(dirname "$EMSDK_NODE"):$PATH"
if [[ ! -d core ]]; then
  git clone --depth 1 --branch "$lo_tag" https://github.com/LibreOffice/core.git core
fi
cd core
[[ $(git rev-parse HEAD) == "$lo_commit" ]] || {
  printf 'Existing LibreOffice core must be at %s. No checkout was changed.\n' "$lo_commit" >&2
  exit 1
}
for source_patch in "$recipe_root"/patches/*.patch; do
  if git apply --check "$source_patch" 2>/dev/null; then
    git apply "$source_patch"
  elif git apply --reverse --check "$source_patch" 2>/dev/null; then
    printf 'Patch already applied: %s\n' "$(basename "$source_patch")"
  else
    printf 'Patch does not apply cleanly: %s\n' "$source_patch" >&2
    exit 1
  fi
done
python3 - "$recipe_root/autogen.input" "$build_root/tarballs" <<'PY'
from pathlib import Path
import sys
Path('autogen.input').write_text(Path(sys.argv[1]).read_text().replace('TARBALLS_DIR', sys.argv[2]))
PY
# Patches 0003 and 0004 add fonts LibreOffice's own download server does not carry; fetch them pinned.
while read -r sha name url; do
  [[ -f $build_root/tarballs/$name ]] || curl -fL --retry 5 -o "$build_root/tarballs/$name" "$url"
  echo "$sha  $build_root/tarballs/$name" | sha256sum -c -
done <<'FONTS'
820c7da45b1e63562cb41c0a8cac5d9a4202312043a3a040ed1325857ef469b1 NotoSansDevanagari-v2.007.zip https://github.com/notofonts/devanagari/releases/download/NotoSansDevanagari-v2.007/NotoSansDevanagari-v2.007.zip
af889cc673fc714060ce5e4e088fbad32aa4c0571a19958efeaff128a22da485 NotoSansThai-v2.002.zip https://github.com/notofonts/thai/releases/download/NotoSansThai-v2.002/NotoSansThai-v2.002.zip
528f4e1b25ff3badb0321b38d015d954c4c0de926c7830ef50e4a1948f6a3eed NotoSansCJK-OTC-Sans2.004.zip https://github.com/notofonts/noto-cjk/releases/download/Sans2.004/03_NotoSansCJK-OTC.zip
FONTS
./autogen.sh
make PARALLELISM="$build_parallelism"
ls -l workdir/installation/LibreOffice/emscripten/

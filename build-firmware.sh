#!/bin/sh
# Build the FM-1 firmware (the Felucca fork in ./Felucca) in a Linux container.
#
#   ./build-firmware.sh                 build Felucca/build/felucca.fwsc
#   ./build-firmware.sh --release 1.0   a release build (arguments go to Felucca's build.sh)
#   ./build-firmware.sh serve           build, then serve the web installer with this build
#                                       at http://localhost:8000/webapp/installer/
#
# Needs Docker Desktop running, the JieLi toolchain (Felucca/tools/get_toolchain.sh) and the
# AC79 SDK (see Felucca/BUILDING.md). The whole build runs in Debian, because the font step
# needs libraqm, which Homebrew can't install on this Mac.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
IMAGE=equator-fm-build
TOOLCHAIN="${JIELI_TOOLCHAIN:-$HOME/.jieli/toolchain}"
SDK="${AC79_SDK:-$HOME/fw-AC79_AIoT_SDK}"

SERVE=0
if [ "$1" = serve ]; then SERVE=1; shift; fi

docker info >/dev/null 2>&1 || { echo "Docker isn't running: start Docker Desktop and try again"; exit 1; }
[ -x "$TOOLCHAIN/pi32v2/bin/clang" ] || { echo "No toolchain in $TOOLCHAIN: run Felucca/tools/get_toolchain.sh"; exit 1; }
[ -f "$SDK/cpu/wl82/tools/uboot.boot" ] || { echo "No AC79 SDK in $SDK: see Felucca/BUILDING.md"; exit 1; }
[ -n "$(ls -A "$HERE/Felucca/firmware/engines" 2>/dev/null)" ] || git -C "$HERE/Felucca" submodule update --init

# The build image: Debian with Python, Pillow, fontTools and libraqm. Made once, then reused.
if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
    echo "Making the build image (once)..."
    docker build -q --platform linux/amd64 -t "$IMAGE" - <<'EOF' >/dev/null
FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
        python3 python3-pil python3-fonttools libraqm0 git ca-certificates \
    && rm -rf /var/lib/apt/lists/*
EOF
fi

# The toolchain link points into ~/.jieli: mount what it points at.
TC_REAL="$(cd "$TOOLCHAIN" && pwd -P)"
docker run --rm --platform linux/amd64 \
    -v "$HERE":/src -v "$TC_REAL":/opt/jieli:ro -v "$SDK":/opt/sdk:ro \
    -e JIELI_TOOLCHAIN=/opt/jieli -e AC79_SDK=/opt/sdk \
    -w /src/Felucca "$IMAGE" ./build.sh "$@"

PKG="$(ls -t "$HERE"/Felucca/build/*.fwsc | head -1)"
echo "Package: $PKG"

if [ "$SERVE" = 1 ]; then
    SITE="$HERE/Felucca/build/site"
    rm -rf "$SITE"
    python3 "$HERE/Felucca/web/make_site.py" "$PKG" dev "$SITE"
    echo "Installer: http://localhost:8000/webapp/installer/ (Chrome or Edge; Ctrl-C to stop)"
    cd "$SITE" && exec python3 -m http.server 8000
fi

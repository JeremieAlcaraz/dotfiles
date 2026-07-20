#!/usr/bin/env bash
# Build the local tmux 3.6a gridguard v2 binary in a separate prefix.
# This never touches the running tmux server; rollout requires an explicit switch.
set -euo pipefail

TAG="${TMUX_GRIDGUARD_TAG:-3.6a}"
UPSTREAM_URL="${TMUX_GRIDGUARD_UPSTREAM_URL:-https://github.com/tmux/tmux.git}"
SRC_ROOT="${TMUX_GRIDGUARD_SRC_ROOT:-$HOME/.local/src}"
SRC_DIR="${TMUX_GRIDGUARD_SRC_DIR:-$SRC_ROOT/tmux-${TAG}-gridguard-src}"
PREFIX="${TMUX_GRIDGUARD_PREFIX:-$HOME/.local/opt/tmux-${TAG}-gridguard-v2}"
PATCH_FILE="${TMUX_GRIDGUARD_PATCH:-$HOME/dotfiles/tmux/patches/tmux-3.6a-gridguard-invalid-free.patch}"
INSTALL_DEPS=0

usage() {
  cat <<EOF
Usage: $0 [--install-deps]

Builds tmux $TAG with the local gridguard v2 patch and installs it to:
  $PREFIX/bin/tmux

Environment overrides:
  TMUX_GRIDGUARD_TAG=$TAG
  TMUX_GRIDGUARD_SRC_DIR=$SRC_DIR
  TMUX_GRIDGUARD_PREFIX=$PREFIX
  TMUX_GRIDGUARD_PATCH=$PATCH_FILE
EOF
}

for arg in "$@"; do
  case "$arg" in
    --install-deps) INSTALL_DEPS=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown arg: $arg" >&2; usage >&2; exit 2 ;;
  esac
done

need() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "missing required command: $1" >&2
    return 1
  fi
}

need git
need make
need brew

if [ "$INSTALL_DEPS" = 1 ]; then
  HOMEBREW_NO_AUTO_UPDATE=1 brew install automake autoconf pkgconf libevent ncurses utf8proc
fi

missing=0
for cmd in aclocal autoconf automake pkg-config; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "missing $cmd; run: $0 --install-deps" >&2
    missing=1
  fi
done
[ "$missing" = 0 ] || exit 1

if [ ! -f "$PATCH_FILE" ]; then
  echo "missing patch file: $PATCH_FILE" >&2
  exit 1
fi

mkdir -p "$SRC_ROOT" "$(dirname "$PREFIX")"
rm -rf "$SRC_DIR"
git clone --quiet --branch "$TAG" --depth 1 "$UPSTREAM_URL" "$SRC_DIR"

cd "$SRC_DIR"
patch -p1 < "$PATCH_FILE"
sh autogen.sh

mkdir -p build
cd build
LE="$(brew --prefix libevent)"
NC="$(brew --prefix ncurses)"
UTF="$(brew --prefix utf8proc)"
export PKG_CONFIG_PATH="$LE/lib/pkgconfig:$NC/lib/pkgconfig:$UTF/lib/pkgconfig:${PKG_CONFIG_PATH:-}"
../configure \
  CPPFLAGS="-I$LE/include -I$NC/include -I$UTF/include" \
  LDFLAGS="-L$LE/lib -L$NC/lib -L$UTF/lib" \
  CFLAGS="-g3 -O1 -fno-omit-frame-pointer" \
  --enable-debug --enable-utf8proc
make -j"$(sysctl -n hw.ncpu)"

mkdir -p "$PREFIX/bin"
tmp_t="$(mktemp "$PREFIX/bin/tmux.new.XXXXXX")"
cp ./tmux "$tmp_t"
chmod +x "$tmp_t"
# Replacing an executable that may currently back the live tmux server can leave
# a binary macOS kills on exec. Install by atomic rename, and ad-hoc sign when
# codesign is available.
xattr -c "$tmp_t" 2>/dev/null || true
codesign -s - -f "$tmp_t" >/dev/null 2>&1 || true
mv -f "$tmp_t" "$PREFIX/bin/tmux"
cat > "$PREFIX/PATCH-NOTES.txt" <<EOF
tmux $TAG local gridguard v2 build

Patch: $PATCH_FILE
Source: $SRC_DIR
Built:  $(date -u '+%Y-%m-%dT%H:%M:%SZ')

The patch tracks celldata/extddata ownership and allocation generations without
malloc introspection. Unknown, duplicated, or stale grid pointers are quarantined
instead of being passed to free/realloc. It also clears moved-from history lines
to prevent stale aliases after trimming.
EOF

"$PREFIX/bin/tmux" -V
echo "Installed: $PREFIX/bin/tmux"
echo "Test first: TMUX_GRIDGUARD_BIN=$PREFIX/bin/tmux ~/dotfiles/tmux/scripts/test-gridguard-v2.sh"
echo "The active tmux runtime was not changed. Rollout requires explicit approval."

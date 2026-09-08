#!/usr/bin/env bash
# Rebuild the pinned tmux 3.6a gridguard v1 or v2 variant.
# Source commit and patch digests are fixed; installation uses an atomic rename.
set -euo pipefail

TAG="3.6a"
SOURCE_COMMIT="cc117b5048f77a4842820f8ebbe3a86e5c077224"
UPSTREAM_URL="https://github.com/tmux/tmux.git"
SCRIPT_DIR="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)"
DOTFILES_ROOT="$(CDPATH='' cd -- "$SCRIPT_DIR/../.." && pwd)"
PATCH_ROOT="$DOTFILES_ROOT/tmux/patches"
SRC_ROOT="${TMUX_GRIDGUARD_SRC_ROOT:-$HOME/.local/src}"
VARIANT="${TMUX_GRIDGUARD_VARIANT:-v2}"
PREFIX_OVERRIDE="${TMUX_GRIDGUARD_PREFIX:-}"
SRC_OVERRIDE="${TMUX_GRIDGUARD_SRC_DIR:-}"
INSTALL_DEPS=0

usage() {
  cat <<EOF
Usage: $0 [--variant v1|v2|all] [--install-deps]

Rebuilds tmux $TAG from the pinned upstream commit:
  $SOURCE_COMMIT

Variants:
  v1  malloc-zone guard preserved for exact fallback reconstruction
  v2  generation-aware allocation guard (recommended)
  all build and install both variants

Defaults:
  v1 source:  ~/.local/src/tmux-$TAG-gridguard-v1-src
  v1 prefix:  ~/.local/opt/tmux-$TAG-gridguard
  v2 source:  ~/.local/src/tmux-$TAG-gridguard-src
  v2 prefix:  ~/.local/opt/tmux-$TAG-gridguard-v2

Advanced overrides for isolated validation:
  TMUX_GRIDGUARD_SRC_ROOT
  TMUX_GRIDGUARD_SRC_DIR     (single variant only)
  TMUX_GRIDGUARD_PREFIX      (single variant only)
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --variant)
      [ "$#" -ge 2 ] || { echo "--variant requires a value" >&2; exit 2; }
      VARIANT="$2"
      shift 2
      ;;
    --install-deps)
      INSTALL_DEPS=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "unknown argument: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

case "$VARIANT" in
  v1|v2|all) ;;
  *) echo "unsupported variant: $VARIANT" >&2; exit 2 ;;
esac
if [ "$VARIANT" = all ] && { [ -n "$PREFIX_OVERRIDE" ] || [ -n "$SRC_OVERRIDE" ]; }; then
  echo "prefix/source overrides are incompatible with --variant all" >&2
  exit 2
fi

need() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "missing required command: $1" >&2
    return 1
  }
}

need git
need make
need brew
need patch
need python3
need shasum
need strip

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

sha256_file() {
  shasum -a 256 "$1" | awk '{print $1}'
}

# Apple's linker assigns a random LC_UUID on every invocation. Replace it with
# a stable value derived from the immutable source and patch inputs before the
# ad-hoc signature is applied, otherwise identical rebuilds get different hashes.
normalize_macho_uuid() {
  local binary="$1" variant="$2" patch_sha="$3"
  python3 - "$binary" "$variant" "$SOURCE_COMMIT" "$patch_sha" <<'PY'
import hashlib
import struct
import sys
from pathlib import Path

path = Path(sys.argv[1])
variant, source_commit, patch_sha = sys.argv[2:]
data = bytearray(path.read_bytes())
if len(data) < 32 or struct.unpack_from("<I", data, 0)[0] != 0xFEEDFACF:
    raise SystemExit(f"unsupported Mach-O format: {path}")
ncmds = struct.unpack_from("<I", data, 16)[0]
offset = 32
stable_uuid = hashlib.sha256(
    f"j12z-tmux-gridguard\\0{variant}\\0{source_commit}\\0{patch_sha}".encode()
).digest()[:16]
for _ in range(ncmds):
    command, size = struct.unpack_from("<II", data, offset)
    if size < 8 or offset + size > len(data):
        raise SystemExit(f"invalid Mach-O load command in {path}")
    if command == 0x1B:  # LC_UUID
        if size != 24:
            raise SystemExit(f"unexpected LC_UUID size in {path}: {size}")
        data[offset + 8 : offset + 24] = stable_uuid
        path.write_bytes(data)
        break
    offset += size
else:
    raise SystemExit(f"LC_UUID not found in {path}")
PY
}

build_variant() {
  local variant="$1" patch_file patch_sha expected_binary_sha source_dir prefix description
  case "$variant" in
    v1)
      patch_file="$PATCH_ROOT/tmux-3.6a-gridguard-v1-malloc-zone.patch"
      patch_sha="98d0e1e2edbde245119d9ee26c0412ee97bb0a66842e3ba0e624a7548f4c7545"
      expected_binary_sha="203c62f0738d69332eb3e1bf7634ad599d74c0a9cf5640aa1e4011ffd0558e92"
      source_dir="${SRC_OVERRIDE:-$SRC_ROOT/tmux-$TAG-gridguard-v1-src}"
      prefix="${PREFIX_OVERRIDE:-$HOME/.local/opt/tmux-$TAG-gridguard}"
      description="malloc-zone fallback guard"
      ;;
    v2)
      patch_file="$PATCH_ROOT/tmux-3.6a-gridguard-invalid-free.patch"
      patch_sha="cc9bf993e619002560db77bc7ef8ca9170c54b6a57cd468dd166ee886fc3d045"
      expected_binary_sha="558fecf7c551a00d095dc64ebba5e67395455b89cfc8df6c7efb867ed5279a9f"
      source_dir="${SRC_OVERRIDE:-$SRC_ROOT/tmux-$TAG-gridguard-src}"
      prefix="${PREFIX_OVERRIDE:-$HOME/.local/opt/tmux-$TAG-gridguard-v2}"
      description="generation-aware allocation guard"
      ;;
  esac

  [ -f "$patch_file" ] || { echo "missing patch: $patch_file" >&2; return 1; }
  local actual_patch_sha
  actual_patch_sha="$(sha256_file "$patch_file")"
  [ "$actual_patch_sha" = "$patch_sha" ] || {
    echo "patch checksum mismatch for $patch_file" >&2
    echo "expected: $patch_sha" >&2
    echo "actual:   $actual_patch_sha" >&2
    return 1
  }

  mkdir -p "$SRC_ROOT" "$(dirname "$prefix")"
  rm -rf "$source_dir"
  git init --quiet "$source_dir"
  git -C "$source_dir" remote add origin "$UPSTREAM_URL"
  git -C "$source_dir" fetch --quiet --depth 1 origin "$SOURCE_COMMIT"
  git -C "$source_dir" checkout --quiet --detach FETCH_HEAD
  [ "$(git -C "$source_dir" rev-parse HEAD)" = "$SOURCE_COMMIT" ] || {
    echo "source commit verification failed" >&2
    return 1
  }
  git -C "$source_dir" apply --check "$patch_file"
  git -C "$source_dir" apply "$patch_file"

  (
    cd "$source_dir"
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
  )

  local candidate="$source_dir/build/tmux"
  [ -x "$candidate" ] || { echo "build did not produce $candidate" >&2; return 1; }
  [ "$($candidate -V)" = "tmux $TAG" ] || { echo "unexpected tmux version" >&2; return 1; }

  mkdir -p "$prefix/bin"
  local tmp_binary
  tmp_binary="$(mktemp "$prefix/bin/tmux.new.XXXXXX")"
  cp -f "$candidate" "$tmp_binary"
  chmod +x "$tmp_binary"
  # Debug tables encode per-build metadata. Keep them in the source build, but
  # strip the installed runtime so repeated builds produce identical bytes.
  strip -S "$tmp_binary"
  normalize_macho_uuid "$tmp_binary" "$variant" "$patch_sha"
  xattr -c "$tmp_binary" 2>/dev/null || true
  codesign -s - -f --identifier "com.j12z.tmux-gridguard.$variant" "$tmp_binary" >/dev/null 2>&1 || true

  local binary_sha
  binary_sha="$(sha256_file "$tmp_binary")"
  if [ "$binary_sha" != "$expected_binary_sha" ]; then
    echo "reproducibility check failed for gridguard $variant" >&2
    echo "expected: $expected_binary_sha" >&2
    echo "actual:   $binary_sha" >&2
    echo "the installed runtime was not replaced; inspect toolchain drift" >&2
    rm -f "$tmp_binary"
    return 1
  fi
  mv -f "$tmp_binary" "$prefix/bin/tmux"
  {
    echo "tmux gridguard $variant build manifest"
    echo
    echo "variant=$variant"
    echo "description=$description"
    echo "tag=$TAG"
    echo "source_url=$UPSTREAM_URL"
    echo "source_commit=$SOURCE_COMMIT"
    echo "patch=$patch_file"
    echo "patch_sha256=$patch_sha"
    echo "binary=$prefix/bin/tmux"
    echo "binary_sha256=$binary_sha"
    echo "expected_binary_sha256=$expected_binary_sha"
    echo "built_at_utc=$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
    echo "macos=$(sw_vers -productVersion 2>/dev/null || true)"
    echo "architecture=$(uname -m)"
    echo "compiler=$(${CC:-cc} --version 2>/dev/null | head -1 || true)"
    for formula in automake autoconf pkgconf libevent ncurses utf8proc; do
      echo "brew_${formula}=$(brew list --versions "$formula" 2>/dev/null || true)"
    done
  } > "$prefix/BUILD-MANIFEST.txt"

  "$prefix/bin/tmux" -V
  echo "Installed $variant: $prefix/bin/tmux"
  echo "SHA-256: $binary_sha"
  echo "Manifest: $prefix/BUILD-MANIFEST.txt"
}

if [ "$VARIANT" = all ]; then
  build_variant v1
  build_variant v2
else
  build_variant "$VARIANT"
fi

echo "No tmux server was restarted. Validate on an isolated socket before rollout."

#!/usr/bin/env bash
# Builds static musl binaries: dist/hoststat-x86_64 and dist/hoststat-aarch64.
# Needs blood, clang and lld. The musl files come from Alpine and are cached
# in ~/.cache/hoststat; delete that folder to fetch newer ones.
set -euo pipefail
cd "$(dirname "$0")"
export PATH="$HOME/.blood/bin:$PATH"

mirror=https://dl-cdn.alpinelinux.org/alpine/latest-stable/main
cache=${XDG_CACHE_HOME:-$HOME/.cache}/hoststat

fetch_sysroot() {
    local arch=$1 tmp version pkg
    [ -d "$cache/musl-$arch" ] && return
    mkdir -p "$cache"
    tmp=$(mktemp -d "$cache/tmp.XXXXXX")
    mkdir "$tmp/root"
    curl -fsSL "$mirror/$arch/APKINDEX.tar.gz" | tar -xzO --warning=no-unknown-keyword APKINDEX > "$tmp/index"
    for pkg in musl-dev libgcc-static gcc; do
        version=$(awk -v want="P:$pkg" '/^P:/ { hit = $0 == want } hit && /^V:/ { print substr($0, 3) }' "$tmp/index")
        curl -fsSL "$mirror/$arch/$pkg-$version.apk" -o "$tmp/$pkg.apk"
        tar -xzf "$tmp/$pkg.apk" --warning=no-unknown-keyword -C "$tmp/root"
    done
    # Clang looks for GCC's startup files and libgcc next to libc.
    find "$tmp/root/usr/lib/gcc" \( -name 'crt*.o' -o -name 'libgcc*.a' \) -exec cp {} "$tmp/root/usr/lib/" \;
    mv "$tmp/root" "$cache/musl-$arch"
    rm -r "$tmp"
}

build() {
    local arch=$1 cpu=$2
    fetch_sysroot "$arch"
    BLOOD_CPU=$cpu BLOOD_MUSL_SYSROOT="$cache/musl-$arch" \
        blood build --target "$arch-unknown-linux-musl" -o "dist/hoststat-$arch"
}

mkdir -p dist
build x86_64 x86-64-v3
build aarch64 generic # the Raspberry Pi 4 lacks the dotprod instructions Blood uses by default

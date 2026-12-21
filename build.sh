#!/bin/sh
set -eu
cd "$(dirname "$0")"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
root="$stage/package"
dest="$root/Library/MobileSubstrate/DynamicLibraries"
mkdir -p "$dest" "$root/DEBIAN"
install -m644 control "$root/DEBIAN/control"
python -m ziglang clang -target arm64-apple-ios14.3 -fno-objc-arc -fblocks -Os -Wall -Werror -c TextCompat.m -o "$stage/main.o"
python -m ziglang cc -target aarch64-ios.14.3 -shared -nostdlib -Lstubs -lobjc -lFoundation -lCoreFoundation -Wl,-headerpad,0x100,-install_name,/Library/MobileSubstrate/DynamicLibraries/WATextCompat.dylib "$stage/main.o" -o WATextCompat.dylib
python bindings.py WATextCompat.dylib --repair
python sign.py
install -m755 WATextCompat.dylib "$dest/"
printf '%s\n' '{ Filter = { Bundles = ( "net.whatsapp.WhatsApp" ); }; }' > "$dest/WATextCompat.plist"
dpkg-deb -Zxz --root-owner-group --build "$root" WAPollTest_0.0.2_taurine_rootful.deb

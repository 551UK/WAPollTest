#!/bin/sh
set -eu
python -m ziglang clang -target arm64-apple-ios15.0 -fno-objc-arc -fblocks -Os -Wall -Werror -c TextCompat.m -o tweak.o
python -m ziglang cc -target aarch64-ios.15.0 -shared -nostdlib -Lstubs -lobjc -lFoundation -lCoreFoundation -Wl,-headerpad,0x100,-install_name,@rpath/WATextCompat.dylib tweak.o -o WATextCompat.dylib
python bindings.py WATextCompat.dylib --repair
python sign.py
name="WAPollTest"
for variant in rootless; do
 case "$variant" in
  rootless) arch=iphoneos-arm64; prefix=/var/jb ;;
 esac
 d=$(mktemp -d)
 chmod 755 "$d"
 dest="$d$prefix/Library/MobileSubstrate/DynamicLibraries"
 mkdir -p "$dest" "$d/DEBIAN"
 install -m755 WATextCompat.dylib "$dest/"
 echo '{ Filter = { Bundles = ( "net.whatsapp.WhatsApp" ); }; }' > "$dest/WATextCompat.plist"
 cat > "$d/DEBIAN/control" <<END
Package: uk.551.watextcompat
Name: $name
Version: 0.0.3
Architecture: $arch
Maintainer: 551.UK
Author: 551.UK
Section: Tweaks
Depends: mobilesubstrate, firmware (>= 15.0), firmware (<< 18.0)
Description: TEMPORARY WORKAROUND  WAPollTest lets you send short texts on compatible WhatsApp Messenger builds until a permanent fix is available. The underlying delivery issue remains.  Type your message as usual and tap Send. It appears as a normal text bubble on your phone.  Recipients see a WhatsApp poll with your message as the question and two blank options.  WAPollTest accepts up to 1,024 UTF-8 bytes of plain text. WhatsApp may reject longer polls. Longer messages, quoted replies and media may still fail to deliver.
END
 dpkg-deb -Zxz --root-owner-group --build "$d" "WAPollTest_0.0.3_$variant.deb"
 rm -rf "$d"
done

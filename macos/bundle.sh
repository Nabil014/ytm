#!/bin/sh
# Make "YouTube Music.app" from a built binary:
#   macos/bundle.sh target/release/ytm-rs 0.2.24 out [portable]
# With `portable`, the app keeps its data in a folder beside itself (see portable.txt).
# The app is signed with the self-signed "YouTube Music Local" certificate from the login
# keychain (YTM_SIGN_IDENTITY picks another), so the Keychain keeps trusting it across
# rebuilds. Without that certificate it falls back to an ad hoc signature, and the
# Keychain asks again after every rebuild.
set -e
identity=${YTM_SIGN_IDENTITY:-YouTube Music Local}

bin=$1
version=$2
out=$3
kind=$4
[ -n "$bin" ] && [ -n "$version" ] && [ -n "$out" ] || { echo "usage: $0 <binary> <version> <out dir>"; exit 1; }
here=$(cd "$(dirname "$0")" && pwd)
# The "official" icon at 1024 px with macOS's margin around it (Linux keeps assets/icon).
icon="$here/icon.png"
app="$out/YouTube Music.app"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin" "$app/Contents/MacOS/ytm-rs"
chmod 755 "$app/Contents/MacOS/ytm-rs"
# macOS wants numbers only: a nightly (0.2.34-nightly.20261110) shows as its base version.
sed "s/@VERSION@/${version%%-*}/g" "$here/Info.plist" > "$app/Contents/Info.plist"

# The Dock and Finder icon, at each size iconutil takes up to the 1024 px source.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
set=$tmp/ytm-rs.iconset
mkdir "$set"
for spec in 16:16x16 32:16x16@2x 32:32x32 64:32x32@2x 128:128x128 256:128x128@2x 256:256x256 512:256x256@2x 512:512x512 1024:512x512@2x; do
    sips -z "${spec%%:*}" "${spec%%:*}" "$icon" --out "$set/icon_${spec#*:}.png" >/dev/null
done
iconutil -c icns "$set" -o "$app/Contents/Resources/ytm-rs.icns"

# Before signing: the signature seals everything in Resources.
[ "$kind" = portable ] && cp "$here/portable.txt" "$app/Contents/Resources/portable.txt"

if security find-certificate -c "$identity" >/dev/null 2>&1; then
    codesign --force --sign "$identity" "$app"
    echo "Signed with \"$identity\""
else
    echo "warning: no \"$identity\" certificate in the keychain, signing ad hoc" >&2
    codesign --force --sign - "$app"
fi
echo "Made $app"

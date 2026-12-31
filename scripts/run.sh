#!/bin/bash
# Builds Bakbak, signs it with a certificate that exists only on this Mac, installs it in /Applications and opens it.
set -euo pipefail
cd "$(dirname "$0")/.."
[ -f vendor/tinyasr/target/release/libtinyasr.a ] || scripts/setup.sh

APP="/Applications/Bakbak.app" # where Raycast, Spotlight and other launchers look
SIGNING="$HOME/Library/Application Support/Bakbak Signing"
KEYCHAIN="$SIGNING/signing.keychain-db"
PASSWORD=bakbak # protects a key that is trusted by nothing except this app's own permissions

# Same identity for every build, so macOS keeps the Accessibility permission.
# It lives in its own keychain: your login keychain and trust settings are not touched.
if [ ! -f "$KEYCHAIN" ]; then
  mkdir -p "$SIGNING" && chmod 700 "$SIGNING"
  TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
  printf '[req]\ndistinguished_name=dn\nx509_extensions=ext\nprompt=no\n[dn]\nCN=Bakbak Local\n[ext]\nbasicConstraints=critical,CA:false\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=critical,codeSigning\n' > "$TMP/cert.conf"
  /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -config "$TMP/cert.conf" -keyout "$TMP/key.pem" -out "$TMP/cert.pem" 2>/dev/null
  /usr/bin/openssl pkcs12 -export -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -out "$TMP/id.p12" -passout "pass:$PASSWORD"
  security create-keychain -p "$PASSWORD" "$TMP/signing.keychain-db"
  security import "$TMP/id.p12" -k "$TMP/signing.keychain-db" -P "$PASSWORD" -T /usr/bin/codesign >/dev/null
  security set-key-partition-list -S apple-tool:,apple: -s -k "$PASSWORD" "$TMP/signing.keychain-db" >/dev/null
  mv "$TMP/signing.keychain-db" "$KEYCHAIN"
fi

swift build -c release --product Bakbak
BIN="$(swift build -c release --show-bin-path)/Bakbak"

pkill -x Bakbak && sleep 0.5 || true
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/"
cp icon/AppIcon.icns "$APP/Contents/Resources/"
cp vendor/models/{en-ru-uk.tzf,hi-mr-ur.tzf,silero_vad.onnx} vendor/tinyasr/LICENSE "$APP/Contents/Resources/"
cp "$BIN" "$APP/Contents/MacOS/Bakbak"
strip -x "$APP/Contents/MacOS/Bakbak" 2>/dev/null
xattr -cr "$APP"

security unlock-keychain -p "$PASSWORD" "$KEYCHAIN"
IDENTITY=$(security find-identity -p codesigning "$KEYCHAIN" | awk '/Bakbak Local/ {print $2; exit}')
codesign --force --sign "$IDENTITY" --keychain "$KEYCHAIN" "$APP"
codesign --verify --strict "$APP"
open "$APP"
echo "Installed and opened $APP"

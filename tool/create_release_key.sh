#!/bin/sh
# Creates the Streakme release signing key, once.
#
#   sh tool/create_release_key.sh
#
# It makes a random password, a keystore at ~/keys/streakme-release.jks and
# android/key.properties (which git ignores), then copies the password to the
# clipboard for your password manager. The password is never printed.
#
# Back up the keystore file and the password. Without both, no update can be
# installed over a published Streakme.
set -eu

keystore="$HOME/keys/streakme-release.jks"
properties="$(cd "$(dirname "$0")/.." && pwd)/android/key.properties"
keytool="/Applications/Android Studio.app/Contents/jbr/Contents/Home/bin/keytool"

if [ -e "$keystore" ] || [ -e "$properties" ]; then
  echo "A key already exists ($keystore or $properties). Nothing was changed." >&2
  exit 1
fi
if [ ! -x "$keytool" ]; then
  keytool=$(command -v keytool) || {
    echo "keytool not found. Install Android Studio or a JDK." >&2
    exit 1
  }
fi

# 32 random bytes, base64 without symbols that need escaping in key.properties.
password=$(openssl rand -base64 32 | tr -d '/+=\n')

mkdir -p "$(dirname "$keystore")"
umask 077
"$keytool" -genkeypair -noprompt \
  -keystore "$keystore" -storetype PKCS12 \
  -alias streakme -keyalg RSA -keysize 4096 -validity 10000 \
  -dname "CN=Streakme" \
  -storepass "$password" -keypass "$password" >/dev/null

cat > "$properties" <<EOF
storeFile=$keystore
storePassword=$password
keyAlias=streakme
keyPassword=$password
EOF

printf '%s' "$password" | pbcopy
echo "Created $keystore and android/key.properties."
echo "The password is on your clipboard: save it in your password manager now."
echo "Then back up $keystore as well."

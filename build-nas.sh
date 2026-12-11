#!/usr/bin/env bash
# Сборка Slauncher на NAS из локального SDK (/sdk = /volume1/docker/kiosk-sdk), без скачиваний с maven.
# Запуск: sudo -n /usr/local/bin/docker run --rm -v /volume1/docker/tv_launcher:/r -v /volume1/docker/kiosk-sdk:/sdk -w /r eclipse-temurin:17-jdk-jammy bash build-nas.sh
set -euo pipefail
cd "$(dirname "$0")"
BT=/sdk/build-tools/34.0.0
JAR=/sdk/platforms/android-34/android.jar
[[ -f release.jks ]] || { echo "error: нет release.jks — новый ключ НЕ создаю"; exit 1; }
command -v zip >/dev/null || { apt-get update -qq >/dev/null && apt-get install -y -qq zip >/dev/null; }

rm -rf build && mkdir -p build/res build/gen build/classes build/dex build/stubs
"$BT/aapt2" compile --dir res -o build/res/res.zip
"$BT/aapt2" link -o build/unsigned.apk -I "$JAR" --manifest AndroidManifest.xml --java build/gen \
  --min-sdk-version 26 --target-sdk-version 29 build/res/res.zip
javac -source 8 -target 8 -Xlint:-options -bootclasspath "$JAR" -d build/stubs stubs/java/lang/invoke/LambdaMetafactory.java
javac -source 8 -target 8 -Xlint:-options -encoding UTF-8 -bootclasspath "$JAR:build/stubs" -d build/classes \
  $(find src build/gen -name '*.java')
"$BT/d8" --release --min-api 26 --lib "$JAR" --output build/dex $(find build/classes -name '*.class')
(cd build/dex && zip -q -j ../unsigned.apk classes.dex)
"$BT/zipalign" -p -f 4 build/unsigned.apk build/aligned.apk
"$BT/apksigner" sign --ks release.jks --ks-pass pass:tvhome1 --ks-key-alias tvhome --key-pass pass:tvhome1 \
  --out tvhome.apk build/aligned.apk
"$BT/apksigner" verify --print-certs tvhome.apk | grep -E 'DN|SHA-256'
echo "Готово: $PWD/tvhome.apk"

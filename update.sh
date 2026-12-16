#!/bin/sh
# Son sürümü indirir, derler ve kurulu uygulamanın yerine koyar. Ayarların korunur.
set -e
cd "$(dirname "$0")"
git pull --ff-only
./build.sh
pkill -f 'Uppersist.app/Contents/MacOS/Uppersist' || true
sleep 1
mkdir -p "$HOME/Applications"
ditto Uppersist.app "$HOME/Applications/Uppersist.app"
open "$HOME/Applications/Uppersist.app"
echo "Uppersist güncellendi."

#!/bin/bash
# Setup Ghigi per macOS. Uso, dal Terminale:
#   curl -fsSL https://raw.githubusercontent.com/SIJ82/minecraft-setup/main/setup.sh | bash
# Installa Java 25 e PolyMC nella home (niente admin), allinea il modpack e avvia PolyMC.
# Si scarica sempre da main: niente auto-aggiornamento ne' release.
set -euo pipefail

RAW="https://raw.githubusercontent.com/SIJ82/minecraft-setup/main/modpack"
JVMS="$HOME/Library/Java/JavaVirtualMachines"
POLY="$HOME/Applications/PolyMC.app"
INSTANCE="$HOME/Library/Application Support/PolyMC/instances/Ghigi"
case "$(uname -m)" in arm64) ARCH=aarch64 ;; *) ARCH=x64 ;; esac

# --- Java 25 (Temurin, tar.gz scompattato in ~/Library/Java/JavaVirtualMachines) ---
if ! JHOME=$(/usr/libexec/java_home -v 25 2>/dev/null); then
    echo "Installo Java Temurin 25 ($ARCH)..."
    mkdir -p "$JVMS"
    curl -fL# "https://api.adoptium.net/v3/binary/latest/25/ga/mac/$ARCH/jdk/hotspot/normal/eclipse" | tar xz -C "$JVMS"
    JHOME=$(/usr/libexec/java_home -v 25)
fi
JAVA="$JHOME/bin/java"
echo "[OK] Java 25: $JAVA"

# --- PolyMC (build universale dall'ultima release) ---
if [ ! -d "$POLY" ]; then
    echo "Installo PolyMC..."
    URL=$(curl -fsSL https://api.github.com/repos/PolyMC/PolyMC/releases/latest \
        | grep -o '"browser_download_url": *"[^"]*PolyMC-macOS-[0-9][^"]*\.tar\.gz"' | cut -d'"' -f4)
    mkdir -p "$HOME/Applications"
    # curl non mette l'attributo quarantine: Gatekeeper non blocca l'app
    curl -fL# "$URL" | tar xz -C "$HOME/Applications" 2>/dev/null
fi
echo "[OK] PolyMC: $POLY"

# --- Modpack ---
echo "Aggiorno il modpack..."
MODS="$INSTANCE/.minecraft/mods"
mkdir -p "$MODS"
curl -fsSL "$RAW/mmc-pack.json" -o "$INSTANCE/mmc-pack.json"
# instance.cfg solo la prima volta: PolyMC ci salva le impostazioni del giocatore
if [ ! -f "$INSTANCE/instance.cfg" ]; then
    { curl -fsSL "$RAW/instance.cfg"; printf 'OverrideJavaLocation=true\nJavaPath=%s\n' "$JAVA"; } > "$INSTANCE/instance.cfg"
fi

# ponytail: mods.json letto con sed, regge finche' export.py scrive name/sha1/url su righe separate
LIST=$(curl -fsSL "$RAW/mods.json" | sed -nE 's/^ *"(name|sha1|url)": "(.*)",?$/\2/p')
KEEP=""
while read -r name && read -r sha1 && read -r url; do
    KEEP="$KEEP/$name/"
    dest="$MODS/$name"
    [ -f "$dest" ] && [ "$(shasum -a 1 "$dest" | cut -d' ' -f1)" = "$sha1" ] && continue
    echo "  Scarico $name"
    curl -fsSL "$url" -o "$dest.tmp"
    if [ "$(shasum -a 1 "$dest.tmp" | cut -d' ' -f1)" != "$sha1" ]; then
        rm -f "$dest.tmp"
        echo "[X] sha1 diverso da quello atteso per $name"; exit 1
    fi
    mv -f "$dest.tmp" "$dest"
done <<< "$LIST"

for f in "$MODS"/*.jar; do
    [ -e "$f" ] || continue
    case "$KEEP" in *"/$(basename "$f")/"*) ;; *) echo "  Rimuovo $(basename "$f")"; rm -f "$f" ;; esac
done
echo "[OK] Modpack aggiornato."

open "$POLY"

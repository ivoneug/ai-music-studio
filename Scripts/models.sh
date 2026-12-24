#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dir="$HOME/Library/Application Support/AIMusicStudio/Models"
mkdir -p "$dir"
base=https://huggingface.co/Serveurperso/MiniMax-Music3-GGUF/resolve/d4f7a6402a4ca10c8b3ca2f648c8a46c103558bc
while read -r part size hash; do
    file="MiniMax-Music3-$part.gguf"
    path="$dir/$file"
    if [[ -f "$path" ]]; then
        echo "$hash  $path" | shasum -a 256 -c -
        continue
    fi
    echo "$file $size"
    curl -fsSL --retry 4 --connect-timeout 20 --speed-limit 1024 --speed-time 90 -C - "$base/$file" -o "$path.part"
    echo "$hash  $path.part" | shasum -a 256 -c -
    mv "$path.part" "$path"
done < AIMusicStudio/Resources/Models.tsv

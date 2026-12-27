#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
rev=6958f1ed508d9742451ae5e8a9ae75387ab5a8d5
if [[ ! -d build/yue ]]; then
    git clone --no-checkout https://github.com/ServeurpersoCom/yue2.cpp.git build/yue
    git -C build/yue checkout --detach "$rev"
fi
[[ "$(git -C build/yue rev-parse HEAD)" == "$rev" ]] || exit 1
git -C build/yue submodule update --init --depth 1
cmake -S build/yue -B build/yue-native -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_DEPLOYMENT_TARGET=14.0 \
    -DBUILD_SHARED_LIBS=OFF -DGGML_METAL=ON -DGGML_METAL_EMBED_LIBRARY=ON -DGGML_NATIVE=OFF
cmake --build build/yue-native --target yue-synth yue-transcribe yue-tokenize -j 5
otool -L build/yue-native/yue-synth

#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
rev=9054773550ab25dd37fd80c1016b195abe966546
if [[ ! -d build/engine ]]; then
    git clone --no-checkout https://github.com/ServeurpersoCom/minimaxmusic.cpp.git build/engine
    git -C build/engine checkout --detach "$rev"
    git -C build/engine submodule update --init --depth 1
fi
[[ "$(git -C build/engine rev-parse HEAD)" == "$rev" ]] || exit 1
for patch in progress reinterpret; do
    if ! git -C build/engine apply --reverse --check "../../Scripts/$patch.patch" 2>/dev/null; then
        git -C build/engine apply "../../Scripts/$patch.patch"
    fi
done
cmake -S build/engine -B build/native -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_DEPLOYMENT_TARGET=14.0 -DBUILD_SHARED_LIBS=OFF -DGGML_METAL=ON -DGGML_METAL_EMBED_LIBRARY=ON -DGGML_NATIVE=OFF
cmake --build build/native --target mm-synth mm-lm -j 5
otool -L build/native/mm-synth
./Scripts/yue-engine.sh

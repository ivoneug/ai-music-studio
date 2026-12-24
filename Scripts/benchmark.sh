#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
models="$HOME/Library/Application Support/AIMusicStudio/Models"
dir=$(mktemp -d build/benchmark.XXXXXX)
echo "$dir"
for duration in 15 30 60; do
    base="$dir/$duration"
    cat > "$base-input.json" <<JSON
{"caption":"Synthwave, 118 BPM, D minor, cinematic retro synths, pulsing analog bass, warm male baritone, wide gated drums, night drive","lyrics":"[Intro]\n[Verse]\nStreetlights shimmer in the haze\nEvery turn a golden maze\n[Chorus]\nFollow the river of light\nCarry the stars through the night\n[Instrumental]\n[Outro]","duration":$duration,"steps":30,"seed":74,"lm_seed":74,"output_format":"wav16"}
JSON
    /usr/bin/time -l build/native/mm-synth --models "$models" --request "$base-input.json" --max-seq 4096 --out "$base.wav" >"$base.log" 2>&1 || { result=$?; tail -30 "$base.log"; exit "$result"; }
    grep -E 'frames total|CFG=.*windows|Decode:|total$|peak memory footprint|maximum resident| real ' "$base.log"
    python3 - "$base.wav" <<'PY'
import array, math, sys, wave
with wave.open(sys.argv[1]) as w:
    assert w.getnchannels()==2 and w.getframerate()==44100 and w.getsampwidth()==2
    frames=w.getnframes()
    samples=array.array('h',w.readframes(frames))
    rms=math.sqrt(sum(i*i for i in samples)/len(samples))
    print(sys.argv[1],frames/44100, 'seconds, RMS',rms,'peak',max(map(abs,samples)))
    assert frames>0 and rms>1
PY
done

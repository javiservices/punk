#!/usr/bin/env bash
set -euo pipefail

# Compilación y verificación paralela multi-núcleo de todas las suites smpl
echo "=== smpl Parallel Build & Verify (multi-core) ==="
FILES=(
    examples/verify_all.smpl
    examples/hola.smpl
    examples/bench_loop.smpl
    examples/bench_fib.smpl
    selfhost/smpl_ssa.smpl
    selfhost/smpl_safety.smpl
    selfhost/smpl_targets.smpl
    selfhost/smpl_formats.smpl
    selfhost/smpl_fmt.smpl
    selfhost/smpl_bench.smpl
    selfhost/smpl_arena.smpl
    selfhost/smpl_typesys.smpl
    selfhost/smpl_debug.smpl
    selfhost/smpl_json.smpl
    selfhost/smpl_fpu.smpl
    selfhost/smpl_fuzz.smpl
    selfhost/smpl_core_check.smpl
    selfhost/smpl_ext.smpl
)

PIDS=()
for f in "${FILES[@]}"; do
    out="/tmp/smpl_par_$$_$(basename "$f" .smpl)"
    ./smpl "$f" "$out" &
    PIDS+=("$!")
done

FAIL=0
for pid in "${PIDS[@]}"; do
    wait "$pid" || FAIL=$((FAIL + 1))
done

rm -f /tmp/smpl_par_$$_*
echo "Compiled ${#FILES[@]} modules in parallel (failures = $FAIL)"
exit "$FAIL"

#!/usr/bin/env bash
set -euo pipefail

echo "=== smpl Master Verification Suite (100% self-hosted) ==="
./smpl examples/verify_all.smpl
./smpl examples/hola.smpl
./smpl examples/bench_loop.smpl
./smpl examples/bench_fib.smpl
./smpl selfhost/smpl_ssa.smpl
./smpl selfhost/smpl_safety.smpl
./smpl selfhost/smpl_targets.smpl
./smpl selfhost/smpl_formats.smpl
./smpl selfhost/smpl_fmt.smpl
./smpl selfhost/smpl_bench.smpl
./smpl selfhost/smpl_arena.smpl
./smpl selfhost/smpl_typesys.smpl
./smpl selfhost/smpl_debug.smpl
./smpl selfhost/smpl_json.smpl
./smpl selfhost/smpl_fpu.smpl
./smpl selfhost/smpl_lsp.smpl | python3 -m json.tool > /dev/null
./smpl selfhost/smpl_fuzz.smpl
./smpl selfhost/smpl_core_check.smpl
./smpl selfhost/smpl_ext.smpl
./examples/diff_test.sh

# Fixed-point self-hosting verification
./smpl selfhost/smplc_boot.smpl /tmp/smplc_fp
cmp ./smplc /tmp/smplc_fp
rm -f /tmp/smplc_fp /tmp/rv32 /tmp/a64b /tmp/wasm /tmp/pe32 /tmp/maco /tmp/uf2b /tmp/thmb /tmp/fz1 /tmp/t65 /tmp/fpu

echo ""
echo "=== ALL 19 SUITES + DIFFERENTIAL TEST + FIXED POINT PASSED! ==="

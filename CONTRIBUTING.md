# Contributing to smpl

Thank you for your interest in contributing to **smpl**!

`smpl` is a **100% self-hosted** compiler (no C, no Rust, no LLVM, no `as`/`ld`/`libc`). Every change to the compiler must preserve the **byte-for-byte reproducible fixed point** (`stage2 == stage3`).

## Development Workflow

1. Edit [selfhost/smplc_boot.smpl](selfhost/smplc_boot.smpl) or modules under `selfhost/` and `examples/`.
2. If you modified `selfhost/smplc_boot.smpl`, run the 3-stage bootstrap and verify the fixed point:
   ```bash
   ./smpl selfhost/smplc_boot.smpl /tmp/s1
   /tmp/s1 selfhost/smplc_boot.smpl /tmp/s2
   /tmp/s2 selfhost/smplc_boot.smpl /tmp/s3
   cmp /tmp/s2 /tmp/s3 && cp /tmp/s3 ./smplc
   rm -f /tmp/s1 /tmp/s2 /tmp/s3
   ```
3. Run the full verification suites:
   ```bash
   ./verify.sh
   ./examples/verify_par.sh
   ```
4. Check formatting and built-in unit tests:
   ```bash
   ./smpl fmt selfhost/smplc_boot.smpl
   ./smpl test examples/verify_all.smpl
   ```

## Project Principles

- **Zero external dependencies** in the compiler and emitted binaries (`0 libc`, `0 LLVM`, `0 GC`).
- **Deterministic, reproducible builds:** two independent compilations must yield identical SHA-256 hashes.
- **Honest roadmap tracking:** only check `[x]` in [docs/ROADMAP.md](docs/ROADMAP.md) for genuinely implemented and verified features.

## High-Impact Areas for v1.0

See Section 7.2 of [docs/ROADMAP.md](docs/ROADMAP.md):
- Global multi-block SSA optimizer (`domtree`, graph-coloring GPR/SIMD regalloc, `AVX2`/`NEON` auto-vectorization).
- Full production type system (payload `enum`, generics `<T>`, traits, closures, lifetimes).
- Full native backends for `ARM64`, `RISC-V`, `WebAssembly`, Windows `PE32+`, macOS `Mach-O`, and physical microcontrollers.
- Native Wayland/Win32/Cocoa windows and full standard library (TLS, async, audio, TrueType fonts).

## License

All contributions are dual-licensed under `MIT OR Apache-2.0` (see [LICENSE-MIT](LICENSE-MIT) and [LICENSE-APACHE](LICENSE-APACHE)).

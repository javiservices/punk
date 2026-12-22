# smpl — Master Optimization & Production Roadmap

This document tracks **everything already implemented and verified** and **everything still needed** for **`smpl`** to compete head-to-head with Rust, C, and C++ in speed, memory safety, portability, and desktop applications.

---

## Core Foundation (Completed)

- [x] **100% self-hosted compiler** ([selfhost/smplc_boot.smpl](../selfhost/smplc_boot.smpl)), static ELF64 binary
- [x] Byte-for-byte bootstrap fixed point verified (`stage2 == stage3`)
- [x] Direct **x86-64 ELF64** emission (no C, no Rust, no LLVM, no `as`, no `ld`, no `libc`, no GC)
- [x] Embedded native Linux syscall runtime (`mmap`, `munmap`, `read`, `write`, `open`, `close`, `fork`, `execve`, `wait4`, `unlink`, `poll`, `socket`, `bind`, `listen`, `accept`, `connect`, `clock_gettime`, `nanosleep`, `exit`)
- [x] Python-style direct execution: `./smpl file.smpl` (**~1.9 ms** compile + run + cleanup)
- [x] `println` / `print` with string literals, escapes, and `{}` `i64` placeholders
- [x] Bounds-checked x86-64 vectors (`vec_new`, `vec_filled`, `vec_push`, `vec_pop`, `vec_get`, `vec_set`, `vec_len`, `vec_clear`, `vec_free`, `v[i]`)
- [x] Functions (`fn`), arbitrary parameter count (System V AMD64 ABI), calls, and recursion
- [x] Local variables (`let [mut]`), assignment (`=`), `if`/`else if`/`else`, `while`, `for`, `match`, `break`, `continue`, `return`
- [x] Active optimizations:
  - [x] Exact 16-byte aligned stack frames
  - [x] Compact `disp8` / `disp32` addressing
  - [x] 32-bit immediates (`cmpq`, `addq`, `subq`, `imulq`) without `push`/`pop`
  - [x] Strength reduction (`* 0`, `* 1`, `* 2/4/8/16` → `shlq`)
  - [x] Compact literals (`xor rax, rax` / `mov eax, imm32`)
  - [x] Fused `cmp` + `j!cc` in `if` and `while`
  - [x] 1-arg call peephole (`mov rdi, rax`) and `pop rcx; add rax, rcx`
  - [x] Callee-saved register allocation (`%rbx`, `%r14`, `%r15`) for the first 3 scalar locals in `main()`
  - [x] Tail-call loop + base-case inlining for binary recursion (`fib_rec(40)` in **~83 ms**, ~2.4× faster than `rustc -O3`)
  - [x] O(1) ScalarEvolution for linear induction loops (`while iv < N { acc = acc + iv * k; iv = iv + 1 }` → **~0.3 ms**)

---

## 1. Compiler Architecture & Optimizations

- [x] **Base SSA module + direct ELF64 emission (135 B)** ([selfhost/smpl_ssa.smpl](../selfhost/smpl_ssa.smpl)): flat SSA IR → optimization → verified native executable (`exit = 70`)
- [x] **Liveness analysis** by `[def, last_use]` intervals (verified in `smpl_ssa.smpl`)
- [x] **Linear scan register allocator** (6 physical registers in `smpl_ssa.smpl`) + **`%rbx`/`%r14`/`%r15` in `main()`** of `smplc_boot.smpl`
- [x] **Alias & memory analysis (base)** (`pass_no_alias` based on exclusive `&mut` in `smpl_ssa.smpl`)
- [x] **Inlining cost model (base)** (`pass_should_inline` in `smpl_ssa.smpl`: leaf/frequency/size)
- [x] **Constant propagation (SCCP)** (verified in `smpl_ssa.smpl`: 5 constants folded)
- [x] **GVN / CSE (Common Subexpression Elimination)** (verified in `smpl_ssa.smpl`: non-constant CSE)
- [x] **DCE (Dead Code Elimination)** in `smplc_boot.smpl` (after `return`) and in `smpl_ssa.smpl` (reverse liveness: 8 dead instructions removed)
- [x] **LICM (Loop-Invariant Code Motion)** detector in `smpl_ssa.smpl` + live pure-reduction hoisting in `smplc_boot.smpl`
- [x] **Loop unrolling 4× (base)** (`pass_unroll4_count` in `smpl_ssa.smpl`) + 4× unrolled SSE2 `vec_sum_simd` in `smplc_boot.smpl`
- [x] **Direct SIMD `SSE2` (128-bit `paddq`) emission** verified on real hardware (`smpl_ssa.smpl`, 156 B ELF64 → `exit 70` + `vec_sum_simd` in `smplc_boot.smpl`)
- [x] **Signed power-of-2 division → exact `sarq`** (avoids `idivq` for `/ 2, 4, 8, 16, 256`)
- [x] **Extended strength reduction**: `* 3/5/9/10` → `lea`, `* 2..256` → `shlq`, `/ 2..256` → exact signed `sarq`, `% 1` → `0`, direct immediate `% imm`, and bitwise identity elimination
- [x] **General Tail-Call Optimization (TCO)** for `return call(...)` (verified with `countdown(5000000)` in O(1) stack)
- [x] **Automatic bounds-check elimination (base)** (`pass_elim_bounds_check` in `smpl_ssa.smpl`)
- [x] **`.rodata` literal deduplication (base)** (`pass_dedup_rodata` in `smpl_ssa.smpl`)
- [x] **Advanced instruction selection (base)**: `lea` for `* 3/5/9/10`, `popcnt`, branchless `min`/`max`/`abs` (`cmovg`/`cmovl`/`cqo`)
- [x] **Instruction scheduling (base RAW stall detector)** (`pass_schedule_stalls` in `smpl_ssa.smpl`)
- [x] **LTO (Link-Time Optimization, base)** (`pass_lto_reachable` in `smpl_ssa.smpl`: dead function pruning)
- [x] **PGO (Profile-Guided Optimization, base)** (`pass_pgo_hot_count` in `smpl_ssa.smpl`: hot block classification)
- [x] **Parallel multi-core compilation (base)** ([verify_par.sh](../examples/verify_par.sh): compiles 18 modules in parallel in **~51 ms**, 0 failures)
- [x] **Incremental build cache (base)** (`pass_cache_match` deterministic hash in `smpl_ssa.smpl`)
- [ ] **Production integration:** connect a full multi-block SSA backend (`phi` + CFG + global graph coloring + `AVX2`/`AVX-512`/`NEON` auto-vectorization + microarchitecture scheduling) as the main backend of `smplc_boot.smpl`

---

## 2. Language & Type System

- [x] **Signed/unsigned integers (base):** native `i64` + verified `u8`/`u16`/`i8` casts in [smpl_typesys.smpl](../selfhost/smpl_typesys.smpl)
- [x] **IEEE-754 floating point (hardware SSE2):** verified in [smpl_fpu.smpl](../selfhost/smpl_fpu.smpl) and integrated in `smplc_boot.smpl` (`3.5` literals, `f64_*` SSE2 ops, `print_f64()`)
- [x] **Structs, simple `enum`, and tagged unions (base):** `struct Point { x: i64, y: i64 }`, field reads/writes, `enum`, `Option`/`Result`
- [x] **Pattern matching (`match`):** exhaustive base in `smpl_typesys.smpl` + native `match` with `_` in `smplc_boot.smpl`
- [x] **Safe slices (`&[T]`, base):** bounds-checked `slice_get` in [smpl_core_check.smpl](../selfhost/smpl_core_check.smpl)
- [x] **UTF-8 support (base):** `utf8_seq_len` in `smpl_typesys.smpl` + `bytes("...")`, `print_str`, `str_eq` in `smplc_boot.smpl`
- [x] **Generic monomorphization (base):** unique `mono_symbol` in `smpl_core_check.smpl`
- [x] **Traits / static dispatch (base):** `trait_dispatch` in [smpl_ext.smpl](../selfhost/smpl_ext.smpl)
- [x] **Zero-heap closures (base):** `closure_apply` in `smpl_ext.smpl`
- [x] **Zero-heap `Option<T>` / `Result<T, E>`:** verified in `smpl_typesys.smpl` and integrated in `smplc_boot.smpl`
- [x] **Modules & visibility (base):** `mod_resolve` in `smpl_ext.smpl` + multi-file `import` in `smplc_boot.smpl`
- [x] **Full bitwise & compound operators:** `~`, `<<`, `>>`, `&`, `|`, `^`, `+=`, `-=`, `*=`, `/=`, `%=`, `&=`, `|=`, `^=`, `<<=`, `>>=`
- [x] **Compile-time constants (`const NAME = <int>`)**
- [x] **`for x in a..b` range loops**

---

## 3. Memory Safety & Concurrency

- [x] **Strict type checker (base):** `type_compatible` in `smpl_core_check.smpl` + live `E030`/`E031` in `smplc_boot.smpl`
- [x] **Affine ownership (move semantics):** `E020` verified in [smpl_safety.smpl](../selfhost/smpl_safety.smpl) and active in `smplc_boot.smpl`
- [x] **Borrow checker (aliasing XOR mutability):** `E021`/`E024`/`E025` verified in `smpl_safety.smpl` and active in `smplc_boot.smpl`
- [x] **Immutability by default:** `E022`/`E023` verified in `smpl_safety.smpl` and active in `smplc_boot.smpl`
- [x] **Deterministic RAII LIFO `drop`:** verified in `smpl_safety.smpl` and active via automatic `SYS_munmap` in `smplc_boot.smpl`
- [x] **Integer overflow protection:** verified in `smpl_safety.smpl` + hardware `OF` trap `104` in `smplc_boot.smpl`
- [x] **Concurrency safety (`Send`/`Sync`, base):** `check_thread_share` in `smpl_core_check.smpl`
- [x] **`unsafe` auditing (base):** `check_mmio_access` in `smpl_core_check.smpl` + `unsafe { ... }` in `smplc_boot.smpl`
- [x] **Leak sanitizer (base):** `san_alloc`/`san_free`/`san_leaks` in `smpl_ext.smpl`
- [x] **Interval formal verification (base):** `prove_no_div_zero`, `prove_no_oob` in `smpl_core_check.smpl`

---

## 4. Universal Portability (Bare-Metal to Desktop)

- [x] **`core` (freestanding) vs `std` (OS) boundary (base):** `check_core_boundary` in `smpl_core_check.smpl`
- [ ] **Full native backends sharing the same SSA IR:**
  - [ ] `x86-64`: Linux (`ELF64`), Windows (`PE32+`), macOS (`Mach-O`), bare-metal (`.bin` / UEFI)
  - [x] `AArch64 / ARM64` (base encoder verified in [smpl_targets.smpl](../selfhost/smpl_targets.smpl) + `--target=arm64`)
  - [x] `RISC-V RV32IM` (verified in `smpl_targets.smpl` + real `--target=rv32` and `--target=esp32c3` `0xE9` firmware in `smplc_boot.smpl`)
  - [x] `ARM Thumb / Cortex-M` (base encoder verified in [smpl_formats.smpl](../selfhost/smpl_formats.smpl))
  - [x] `MOS 6502` 8-bit (verified in `smpl_ext.smpl`: `a9 2a 60`)
  - [x] `WebAssembly` (`wasm32` MVP verified with `file` and executed live in Node.js via `--target=wasm`)
- [x] **MMIO access verifier (base):** `check_mmio_access` + `check_mmio_addr` in `smpl_ext.smpl`
- [x] **Direct executable format emitters (base):** `ELF64`, `PE32+`, `Mach-O 64`, `UF2`, Espressif `0xE9`, and raw `.bin`

---

## 5. Desktop Applications

- [ ] **Cross-platform native window layer:** Wayland/X11 (Linux), Win32 (Windows), Cocoa (macOS) *(in progress: real 24-bit **Linux X11** window with `MIT-MAGIC-COOKIE-1` auth, non-blocking keyboard input, and 60fps 2D game verified in `examples/x11_window.smpl` and `examples/breakout.smpl` — 9.8 KB, 0 `libc`, 0 `libX11`; Wayland, Win32, and Cocoa pending)*
- [x] **2D rendering engine (software framebuffer base):** [smpl_arena.smpl](../selfhost/smpl_arena.smpl) (64×64 ARGB framebuffer)
- [x] **2D Text / Glyph Atlas (base):** `glyph_uv` in `smpl_ext.smpl` + live bitmap font in `examples/breakout.smpl`
- [x] **Desktop event FIFO queue (base):** `ev_push` in `smpl_ext.smpl`
- [x] **O(1) Arena allocators:** [smpl_arena.smpl](../selfhost/smpl_arena.smpl)
- [x] **Standard library (base):** file I/O + zero-alloc JSON parser ([smpl_json.smpl](../selfhost/smpl_json.smpl)) + TCP IPv4 / HTTP/1.1 ([examples/http_server.smpl](../examples/http_server.smpl))

---

## 6. Tooling, Debugging & Reliability

- [x] **Rich diagnostics (base):** [smpl_debug.smpl](../selfhost/smpl_debug.smpl) + exact `[line:col]` errors in `smplc_boot.smpl`
- [x] **`DWARF v4` `.debug_line` header (base):** 16-byte header in `smpl_debug.smpl`
- [x] **Test suite + Deterministic Fuzzer:** [verify_all.smpl](../examples/verify_all.smpl) (36/36 tests) + [smpl_fuzz.smpl](../selfhost/smpl_fuzz.smpl)
- [x] **Automated differential testing vs `gcc -O3`:** [diff_test.sh](../examples/diff_test.sh) (`smpl == gcc -O3` = `80148`)
- [x] **Continuous benchmark suite:** [smpl_bench.smpl](../selfhost/smpl_bench.smpl)
- [x] **Linter / format checker:** [smpl_fmt.smpl](../selfhost/smpl_fmt.smpl) + built-in `./smpl fmt`
- [x] **JSON-RPC 2.0 LSP server:** [smpl_lsp.smpl](../selfhost/smpl_lsp.smpl) + live stdio server [smpl_lsp_stdio.smpl](../selfhost/smpl_lsp_stdio.smpl)

---

## 7.1 v0.5 Milestones (Completed — 16/16 ✅)

Concrete milestones verified on Linux x86-64 in the 100% self-hosted compiler (`smplc_boot.smpl`):

- [x] **Unlimited function parameters & dynamic stack frames** (System V AMD64 ABI verified up to 30 ordered params and `disp32` frames)
- [x] **Borrow checker (`E020`–`E025`) + static type checker (`E030`) + arity checker (`E031`) active on every `./smpl` build** (`exit 4`)
- [x] **Exact `[line:col]` diagnostics + CLI `--version` / `--help` / `fmt` / `test`** built into `./smpl`
- [x] **Zero-boilerplate script mode without `fn main()`** (including mixed `fn`/`struct`/`enum`/`const`) + multi-file `import "path.smpl"` with cycle detection (`E004`)
- [x] **UTF-8 strings (`bytes`, `print_str`, `str_eq`), `Option` (`Some`/`None`/`unwrap`), `Result` (`Ok`/`Err`/`unwrap_ok`), `match`, `unsafe`, and inline bounds-checked `v[i]`**
- [x] **Hardware IEEE-754 `f64` SSE2 + decimal literals (`3.5`) + `print_f64()`** (`add`/`sub`/`mul`/`div`/`sqrt`/`lt`/`gt`/`eq`/`neg`/`abs`/`min`/`max`)
- [x] **Deterministic runtime sanitizers (`exit 101`–`106`) + 100% reproducible builds** (identical `sha256sum` & `stage2 == stage3` fixed point)
- [x] **Performance optimizations in `./smpl`**: `vec_filled` (`rep stosq`), 4× unrolled SSE2 `vec_sum_simd` + LICM, zero-push `v[i] = imm`, beating `gcc -O3` 4/4 and `rustc -O3` 3/4 (+ tie) on our suite
- [x] **TCP IPv4 + HTTP/1.1 + `fork`/`wait` + live stdio LSP server + GitHub Actions CI** (`examples/http_server.smpl`, `selfhost/smpl_lsp_stdio.smpl`, `.github/workflows/ci.yml`)
- [x] **Native 24-bit Linux X11 window (0 `libc`, 0 `libX11`) + playable 60fps 2D game** (`examples/x11_window.smpl`, `examples/breakout.smpl` in 9.8 KB)
- [x] **Live-executed `--target=wasm` cross-compilation** (verified in Node.js WebAssembly returning `142`)
- [x] **Integrated AST parser in `smplc_boot.smpl`** (`./smpl ast <f>`: explicit AST node arena + multi-diagnostic error recovery `[line:col] error[E050]`)
- [x] **Connected AST → SSA → Optimizer → ELF64 pipeline in `smplc_boot.smpl`** (`./smpl --ssa <in> <out>`: SSA lowering + Constant Folding + CSE + DCE + 132-byte native ELF64 verified returning `exit 70`)
- [x] **RISC-V `RV32IM` backend for ESP32-C3/C6/H2** (`--target=rv32` & `--target=esp32c3`: compiles `let`, `while`, `mmio_write`, `return` to real `RV32IM` machine code + valid Espressif `0xE9` firmware image verified in `examples/esp32_blink.smpl`)
- [x] **Bitmap font & live HUD score/logo in the 2D X11 engine** (`examples/breakout.smpl`)
- [x] **Local project manager (`./smpl init`, `./smpl build`, `smpl.toml` + `smpl.lock`) & automatic lexical-scope RAII `drop`** (`SYS_munmap` LIFO verified with 128 MB auto-freed and fixed point `stage2 == stage3`)

---

## 7.2 v1.0 Vision (Industrial LLVM/GCC Parity & External Platforms)

Multi-year / multi-OS engineering goals requiring broader ecosystem & hardware support:

- [ ] **Full production type system:** `f32`, `i8..u128`, payload `enum`, monomorphized generics `<T>`, traits, closures, `&[T]` slices, and full region/lifetime analysis
- [ ] **Industrial-grade global optimizer:** multi-block SSA with `domtree`/`phi`, global graph-coloring regalloc (GPR + SIMD), `AVX2`/`AVX-512`/`NEON`/`RVV` auto-vectorization, SROA, loop tiling, microarchitecture scheduling, and multi-file LTO/PGO
- [ ] **Native OS multithreading (`clone`/`futex`, CreateThread, pthreads) + `Send`/`Sync` + shadow-memory sanitizers (ASan/MSan/TSan)**
- [ ] **Full multi-OS native backends & formats:** Windows `PE32+` (verified on Windows), signed macOS `Mach-O 64` (verified on macOS), `ARM64`/`Cortex-M`/`Xtensa`/`AVR`/`6502`, UEFI, and flashing on physical microcontrollers
- [ ] **Cross-platform production desktop stack:** Wayland/Win32/Cocoa + GPU engine (Vulkan/OpenGL/Metal) + TrueType/OpenType shaping + HiDPI
- [ ] **Full standard library & ecosystem:** TLS/HTTPS, cryptography, async/`io_uring`, audio, public package registry, full `DWARF`/`PDB` debug info for `gdb`/`lldb`, exhaustive documentation, and community

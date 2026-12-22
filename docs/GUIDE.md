# smpl Language & Compiler Guide (v0.5.0)

Welcome to **smpl** — a 100% self-hosted systems and desktop programming language built from scratch in x86-64 machine code with **zero C, zero Rust, zero LLVM, zero `as`/`ld`, zero `libc`, and zero Garbage Collector**.

---

## 1. Running & Compiling Programs

`smpl` supports both instant script execution and standalone static ELF64 compilation:

```bash
# Run directly (compiles to a temporary ELF64, runs, and cleans up in ~1.9 ms)
./smpl examples/hello.smpl

# Compile to a standalone static Linux x86-64 executable
./smpl examples/hello.smpl my_app
./my_app
```

### CLI Reference

| Command | Description |
| --- | --- |
| `./smpl <file.smpl>` | Compile & run immediately (script mode or `fn main()`) |
| `./smpl <in.smpl> <out>` | Compile to static ELF64 executable `<out>` |
| `./smpl --target=<t> <in> <out>` | Cross-compile (`elf`, `bin`, `wasm`, `rv32`, `arm64`, `pe32`, `macho`, `esp32c3`) |
| `./smpl --ssa <in.smpl> <out>` | Compile via AST → SSA → Constant Folding / CSE / DCE → ELF64 |
| `./smpl ast <file.smpl>` | Parse into explicit AST with multi-error recovery (`E050`) |
| `./smpl fmt <file.smpl>` | Check delimiter balance (`{}`, `()`, `[]`) & line/byte stats (`E040`) |
| `./smpl test <file.smpl>` | Compile & run assertions (`TEST PASS` / `TEST FAIL`) |
| `./smpl init` | Create `smpl.toml` and `smpl.lock` in the current directory |
| `./smpl build` | Build the `entry` in `smpl.toml` → `smpl_app` and update `smpl.lock` |
| `./smpl --version` / `--help` | Show version and CLI usage |

---

## 2. Language Syntax

### Zero-Boilerplate Script Mode
You do not need `fn main()` for scripts — top-level statements run directly, even alongside `fn`, `struct`, `enum`, and `const` definitions:

```smpl
const SCALE = 2

fn double_it(x: i64) -> i64 {
    return x * SCALE
}

let answer = double_it(21)
println("Answer = {}", answer)
```

### Variables & Immutability
Variables are **immutable by default**. Attempting to reassign a `let` variable without `mut` triggers compile-time error **`E023`**:

```smpl
let x = 10          // immutable
let mut y = 20      // mutable
y += 5              // ok: += -= *= /= %= &= |= ^= <<= >>=
```

### Control Flow
```smpl
if x < 10 {
    println("small")
} else if x == 10 {
    println("ten")
} else {
    println("large")
}

for i in 0..10 {
    println("i = {}", i)
}

let mut n = 5
while n > 0 {
    if n == 2 { break }
    n -= 1
}

match n {
    0 => { println("zero") }
    2 => { println("two") }
    _ => { println("other") }
}
```

### Structs, Enums & Multi-File Imports
```smpl
import "path/to/utils.smpl"

enum State { Idle, Running, Done }

struct Vec2 {
    x: i64,
    y: i64,
}

let mut p = Vec2 { x: 3, y: 4 }
p.x += 10
println("({}, {})", p.x, p.y)
```

---

## 3. Memory Safety, Ownership & Automatic RAII

`smpl` enforces memory safety **without a Garbage Collector**:

1. **Move semantics (`E020`–`E024`):** Heap-backed `VecI64` values are moved on `let w = v`. Using, borrowing, assigning, or moving `v` afterward aborts compilation with `[line:col] error[E020..E024]`.
2. **Aliasing XOR mutability (`E025`):** Passing two simultaneous `&mut` references to the same variable in a call (`f(&mut v, &mut v)`) is rejected at compile time.
3. **Static type & arity checks (`E030`–`E031`):** Type mismatches on annotated `let` bindings and wrong argument counts on function calls fail at compile time with `exit 4`.
4. **Automatic lexical-scope RAII `drop`:** Every owned `VecI64` created via `vec_new()`, `vec_filled()`, or `bytes()` is automatically unmapped (`SYS_munmap`) in LIFO order when leaving its `{ ... }` block or returning.
5. **Deterministic runtime traps:**
   - `exit 101`: Out-of-bounds vector access (`v[i]`, `vec_get`, `vec_set`, `vec_pop`)
   - `exit 102`: Failed `assert(cond)`
   - `exit 103`: Division or modulo by zero (`/` and `%`, preventing `SIGFPE`)
   - `exit 104`: Hardware `OF` signed integer overflow (`checked_add`, `checked_sub`, `checked_mul`)
   - `exit 105`: `unwrap(None())`
   - `exit 106`: `unwrap_ok(Err(code))`

---

## 4. Built-in Primitives (Zero `libc`)

### Vectors & UTF-8 Strings
- `vec_new()`, `vec_filled(n, val)` *(single `mmap` + hardware `rep stosq`)*
- `vec_push(&mut v, x)`, `vec_pop(&mut v)`, `vec_get(&v, i)`, `vec_set(&mut v, i, x)`, `v[i]`, `vec_len(&v)`, `vec_clear(&mut v)`, `vec_free(&mut v)`
- `vec_sum_simd(&v)` *(4× unrolled 128-bit SSE2 `paddq`)*
- `let s = bytes("UTF-8 text")`, `print_str(&s)`, `str_eq(&a, &b)`

### IEEE-754 `f64` (Hardware SSE2)
- Decimal literals (`3.5`, `0.25`) + `f64_from_i64`, `f64_to_i64`, `print_f64`
- `f64_add`, `f64_sub`, `f64_mul`, `f64_div`, `f64_sqrt`, `f64_neg`, `f64_abs`, `f64_min`, `f64_max`, `f64_lt`, `f64_gt`, `f64_eq`

### `Option` & `Result` (Zero Heap)
- `Some(v)`, `None()`, `is_some(x)`, `is_none(x)`, `unwrap(x)`
- `Ok(v)`, `Err(code)`, `is_ok(x)`, `is_err(x)`, `err_code(x)`, `unwrap_ok(x)`

### Math, OS, Networking & X11 Graphics
- Math: `abs(x)`, `min(a, b)`, `max(a, b)`, `popcnt(x)`, `checked_add`, `checked_sub`, `checked_mul`, `assert(cond)`
- OS / Time: `argc()`, `argv_read(i, &mut v)`, `fs_read_vpath(&p, &mut out)`, `fs_write_vpath(&p, &data)`, `time_ms()`, `sleep_ms(ms)`, `rdtsc()`, `getpid()`, `sys_fork()`, `sys_wait(pid)`, `exit_code(n)`
- Sockets / X11: `tcp_listen(port)`, `tcp_accept(fd)`, `tcp_connect_local(port)`, `x11_connect()`, `x11_blit_2x(fd, drawable, gc, &fb)`, `fd_poll_read(fd)`, `sys_read_byte(fd)`, `sys_write_byte(fd, b)`, `sys_close(fd)`

---

## 5. Showcase Examples

| Example | Description | How to Run |
| --- | --- | --- |
| [examples/hello.smpl](../examples/hello.smpl) | Zero-boilerplate script | `./smpl examples/hello.smpl` |
| [examples/doom.smpl](../examples/doom.smpl) | **34.4 KB 3D DOOM-style FPS** (double-buffered Pixmap, textures, Z-buffered Imps, fireballs, HUD) | `./smpl examples/doom.smpl /tmp/smpl_doom && /tmp/smpl_doom "$XAUTHORITY"` |
| [examples/breakout.smpl](../examples/breakout.smpl) | **9.8 KB 2D Breakout** (60fps X11, bitmap HUD) | `./smpl examples/breakout.smpl /tmp/smpl_breakout && /tmp/smpl_breakout "$XAUTHORITY"` |
| [examples/http_server.smpl](../examples/http_server.smpl) | Zero-`libc` TCP + HTTP/1.1 loopback server & client | `./smpl examples/http_server.smpl` |
| [examples/esp32_blink.smpl](../examples/esp32_blink.smpl) | Bare-metal RISC-V `RV32IM` + Espressif `0xE9` firmware for ESP32-C3 | `./smpl --target=esp32c3 examples/esp32_blink.smpl /tmp/esp32c3.bin` |
| [selfhost/smpl_lsp_stdio.smpl](../selfhost/smpl_lsp_stdio.smpl) | Live JSON-RPC 2.0 stdio LSP server | `./smpl selfhost/smpl_lsp_stdio.smpl /tmp/smpl_lsp` |

---

## 6. How Self-Hosting Works

The entire compiler lives in [selfhost/smplc_boot.smpl](../selfhost/smplc_boot.smpl). You can rebuild the compiler from itself and verify byte-for-byte reproducibility at any time:

```bash
./smpl selfhost/smplc_boot.smpl /tmp/s1
/tmp/s1 selfhost/smplc_boot.smpl /tmp/s2
/tmp/s2 selfhost/smplc_boot.smpl /tmp/s3
cmp /tmp/s2 /tmp/s3 && echo "Byte-for-byte fixed point verified!"
```

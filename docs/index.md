---
hide:
  - navigation
  - toc
---

<style>
.md-typeset h1 {
    display: none;
}
.grid.cards li > p:first-child {
    text-align: center;
}
</style>

<div align="center" markdown>

<img src="assets/logo.svg" alt="zig4py Logo" class="hero-logo">

# **⚡ zig4py**

### Zig's power meets Python's simplicity 🐍✨

[![GitHub](https://img.shields.io/github/stars/babar-xagi/zig4py?style=flat&color=blue)](https://github.com/babar-xagi/zig4py)
[![Python](https://img.shields.io/badge/python-3.10--3.14-blue)](https://www.python.org/)
[![Zig](https://img.shields.io/badge/zig-0.17.1-orange)](https://ziglang.org/)
[![License](https://img.shields.io/badge/license-MIT-green)](https://github.com/babar-xagi/zig4py/blob/main/LICENSE)

---

**Zig's power meets Python's simplicity.**  
Build blazing-fast extensions with zero boilerplate and zero Python C API headaches.

[🚀 Get Started](quickstart.md){ .md-button .md-button--primary }
[🐙 View on GitHub](https://github.com/babar-xagi/zig4py){ .md-button }

</div>

---

<div class="grid cards" markdown>

-   :material-lightning-bolt:{ .lg .middle .icon-orange } **High Performance**

    ---

    Native Zig code compiles to optimized machine code. No GC overhead, predictable performance.

-   :material-shield-check:{ .lg .middle .icon-green } **Type Safe**

    ---

    Zig's compile-time checks catch bugs before runtime. zig4py adds Python type safety on top.

-   :material-puzzle:{ .lg .middle .icon-purple } **Simple API**

    ---

    Declarative module definitions. Just write Zig functions - zig4py handles the bindings.

-   :fontawesome-brands-python:{ .lg .middle .icon-blue } **Full Python Support**

    ---

    Classes, magic methods, properties, NumPy arrays, enums, exceptions, async (`await`), and free-threaded Python.

</div>

---

!!! tip "Upgrading from 0.12?"
    zig4py 0.13 requires Zig 0.17.1 and Python 3.10+. See [Upgrading to 0.13](upgrading.md).

## ⚡ Quick Example

```zig
const zig4py = @import("zig4py");

fn add(a: i64, b: i64) i64 {
    return a + b;
}

pub const MyModule = zig4py.module(.{
    .name = "mymodule",
    .funcs = &.{
        zig4py.func("add", add, "Add two numbers"),
    },
});

comptime {
    for (@typeInfo(@This()).@"struct".decl_names) |decl_name| {
        _ = @field(@This(), decl_name);
    }
}
```

```python
import mymodule
print(mymodule.add(2, 3))  # 5
```

---

## 📊 Comparison

<div class="comparison-table" markdown>

| | :material-lightning-bolt:{ .zig4py-icon } **zig4py** | :fontawesome-brands-rust:{ .rust-icon } **PyO3** | :fontawesome-brands-python:{ .python-icon } **Cython** |
|:--|:--:|:--:|:--:|
| **Language** | Zig | Rust | Python/C |
| **API Style** | :material-check-all:{ .green } Declarative | :material-check:{ .lime } Macro-based | :material-check:{ .orange } Mixed syntax |
| **Build Setup** | :material-check-all:{ .green } Simple | :material-check:{ .orange } Maturin/setuptools | :material-check:{ .orange } setuptools |
| **C Library Interop** | :material-check-all:{ .green } Seamless | :material-check:{ .orange } Via unsafe/bindgen | :material-check-all:{ .green } Native |
| **Compile Time** | :material-check-all:{ .green } Fast | :material-check:{ .orange } Slow | :material-check:{ .lime } Medium |
| **Cross-Compile** | :material-check-all:{ .green } Built-in | :material-check:{ .orange } Via cross/cargo | :material-check:{ .orange } Complex |
| **NumPy Support** | :material-check-all:{ .green } Zero-copy | :material-check:{ .lime } Via crate | :material-check-all:{ .green } Native |
| **Async Support** | :material-check-all:{ .green } Yes (`std.Io`) | :material-check-all:{ .green } Yes | :material-check:{ .orange } Limited |
| **Free-Threading** | :material-check-all:{ .green } Yes (auto-locking) | :material-check-all:{ .green } Yes | :material-check:{ .orange } Experimental |
| **Ecosystem** | :material-check:{ .orange } Growing | :material-check-all:{ .green } Mature | :material-check-all:{ .green } Mature |

</div>

---

<div align="center" markdown>

[Installation](installation.md){ .md-button } 
[Quick Start](quickstart.md){ .md-button }
[Guide](guide/functions.md){ .md-button }

</div>

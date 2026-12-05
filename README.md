<div align="center">

<img src="docs/assets/logo.svg" alt="zig4py Logo" width="150">

# ⚡ zig4py

**Zig's power meets Python's simplicity.** 🐍✨

Build blazing-fast Python extensions with zero boilerplate and zero Python C API headaches — powered by **Zig 0.17.1**.

[![GitHub Stars](https://img.shields.io/github/stars/babar-xagi/zig4py?style=flat)](https://github.com/babar-xagi/zig4py)
[![Python](https://img.shields.io/badge/python-3.10--3.14-blue)](https://www.python.org/)
[![Zig](https://img.shields.io/badge/zig-0.17.1-orange)](https://ziglang.org/)
[![License](https://img.shields.io/badge/license-MIT-green)](LICENSE)

[📚 Documentation](docs/index.md) · [🚀 Getting Started](docs/quickstart.md) · [🧩 Examples](docs/examples/complete-module.md) · [📋 Changelog](CHANGELOG.md)

</div>

---

## ⚡ Quick Example

```zig
const zig4py = @import("zig4py");

fn add(a: i64, b: i64) i64 {
    return a + b;
}

pub const Module = zig4py.module(.{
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

## ✨ Features

- 🧩 **Declarative API** — Define modules, functions, and classes with clean Zig struct literals
- 🔄 **Automatic Type Conversion** — Zig primitives, slices, tuples, arrays, optionals, and error unions map naturally to Python
- 🏗️ **Full Class Support** — Constructors, magic methods, operators, properties, inheritance, GC, and weakrefs
- 🔢 **NumPy Integration** — Zero-copy array access via Python's buffer protocol
- 🚨 **Error Handling** — Zig errors automatically map to Python exceptions, plus custom exception types
- ⏳ **Async (`await`)** — Call Zig `std.Io` tasks directly from Python `asyncio` with real cancellation
- 🧵 **Free-Threading (PEP 703)** — Runs without the GIL on free-threaded CPython (`3.14t`) with automatic per-object locking
- 🛡️ **Stable ABI (ABI3)** — Build one `cp310-abi3` wheel that works across Python 3.10–3.14+
- 📝 **Automatic Type Stubs** — Compile-time `.pyi` generation embedded in the binary for IDE autocomplete & type checking
- 🛠️ **Simple CLI Tooling** — `zig4py init`, `zig4py build`, `zig4py develop`, `zig4py test`, `zig4py bench`, `zig4py publish`

---

## 📦 Installation

```bash
pip install zig4py
```

Or build the CLI directly from source with Zig 0.17.1:

```bash
git clone https://github.com/babar-xagi/zig4py.git
cd zig4py
zig build cli
```

---

## 🚀 Getting Started

```bash
# 1. Create a new project
zig4py init myproject
cd myproject

# 2. Build and install in development mode
zig4py develop

# 3. Import and run from Python
python -c "import myproject; print(myproject.add(1, 2))"
```

---

## 📚 Documentation

Full documentation is available in **[docs/](docs/index.md)**:

| Guide | Topic |
|---|---|
| 📦 [Installation](docs/installation.md) | Requirements & setup for Linux, macOS, Windows |
| 🚀 [Quick Start](docs/quickstart.md) | Build your first extension in 5 minutes |
| ⚙️ [Functions](docs/guide/functions.md) | Positional, optional & keyword arguments |
| 🏗️ [Classes](docs/guide/classes.md) | Structs, methods, magic methods & inheritance |
| 🔢 [NumPy Integration](docs/guide/numpy.md) | Zero-copy `BufferView` & `BufferViewMut` |
| 🚨 [Error Handling](docs/guide/errors.md) | Zig errors & custom Python exceptions |
| ⏳ [Async](docs/guide/async.md) | `asyncio` integration built on `std.Io` |
| 🧵 [Free-Threading](docs/guide/free-threading.md) | GIL-free execution on CPython 3.14t |
| 🛡️ [ABI3 (Stable ABI)](docs/guide/abi3.md) | Single wheel for Python 3.10+ |
| 🛠️ [CLI Reference](docs/cli/build.md) | Building, cross-compiling & publishing wheels |

---

## ⚙️ Requirements

- ⚡ **Zig** `0.17.1` (`0.17.x`)
- 🐍 **Python** `3.10` – `3.14` (including free-threaded `3.14t`)

---

## 📄 License

MIT License — see [LICENSE](LICENSE) for details.

## 🤝 Contributing

Contributions are welcome! Feel free to open an issue or submit a pull request.

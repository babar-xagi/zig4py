# ⚡ zig4py

**Zig's power meets Python's simplicity.** 🐍✨ Build blazing-fast Python extensions with zero boilerplate and zero Python C API headaches — powered by **Zig 0.17.1**.

[📚 Documentation](https://github.com/babar-xagi/zig4py/blob/main/docs/index.md) · [🚀 Getting Started](https://github.com/babar-xagi/zig4py/blob/main/docs/quickstart.md) · [🧩 Examples](https://github.com/babar-xagi/zig4py/blob/main/docs/examples/complete-module.md) · [🐙 GitHub](https://github.com/babar-xagi/zig4py)

---

## ⚡ Quick Example

Write normal Zig code — `zig4py` handles all the Python integration automatically:

```zig
const zig4py = @import("zig4py");

const Point = struct {
    x: f64,
    y: f64,

    pub fn magnitude(self: *const Point) f64 {
        return @sqrt(self.x * self.x + self.y * self.y);
    }
};

fn add(a: i64, b: i64) i64 {
    return a + b;
}

pub const Module = zig4py.module(.{
    .name = "mymodule",
    .funcs = &.{
        zig4py.func("add", add, "Add two numbers"),
    },
    .classes = &.{
        zig4py.class("Point", Point),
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

p = mymodule.Point(3.0, 4.0)
print(p.magnitude())  # 5.0
print(p.x, p.y)       # 3.0 4.0
```

---

## ✨ Features

- 🧩 **Declarative API** — Define modules, functions, and classes with simple struct literals
- 🔄 **Automatic type conversion** — Zig `i64`, `f64`, `[]const u8`, structs, optionals, error unions all map to Python automatically
- 🏗️ **Full class support** — `__init__`, `__repr__`, `__add__`, `__iter__`, `__getitem__`, properties, static/class methods, inheritance
- 🔢 **NumPy integration** — Zero-copy array access via the buffer protocol
- 🚨 **Error handling** — Zig errors become Python exceptions; custom exception types supported
- 📝 **Type stubs** — Automatic `.pyi` generation for IDE autocomplete and type checking
- 🔓 **GIL management** — Release the GIL for CPU-bound Zig code with `zig4py.releaseGIL()`
- ⏳ **Async** — `await` Zig functions and methods from `asyncio` (built on Zig's `std.Io`), with cancellation
- 🧵 **Free-threading** — Runs without the GIL on free-threaded CPython (`3.14t`) with per-object locking
- 🛡️ **Stable ABI (ABI3)** — Build cross-version `cp310-abi3` wheels
- 🛠️ **Simple tooling** — `zig4py init`, `zig4py build`, `zig4py develop`, `zig4py test`, `zig4py publish`

---

## 📦 Installation

```bash
pip install zig4py
```

Requires ⚡ **Zig 0.17.1** and 🐍 **Python 3.10–3.14**.

---

## 🚀 Getting Started

```bash
# Create a new project
zig4py init myproject
cd myproject

# Build and install for development
zig4py develop

# Test it
python -c "import myproject; print(myproject.add(1, 2))"
```

---

## 📚 Documentation

Full documentation at **[github.com/babar-xagi/zig4py](https://github.com/babar-xagi/zig4py)**:

- 📦 [Installation](https://github.com/babar-xagi/zig4py/blob/main/docs/installation.md) — Setup and requirements
- 🚀 [Quickstart](https://github.com/babar-xagi/zig4py/blob/main/docs/quickstart.md) — Your first zig4py module in 5 minutes
- ⚙️ [Functions](https://github.com/babar-xagi/zig4py/blob/main/docs/guide/functions.md) — Module-level functions & keyword arguments
- 🏗️ [Classes](https://github.com/babar-xagi/zig4py/blob/main/docs/guide/classes.md) — Full class support with magic methods
- 🔄 [Types](https://github.com/babar-xagi/zig4py/blob/main/docs/guide/types.md) — Type conversion reference
- 🏷️ [Properties](https://github.com/babar-xagi/zig4py/blob/main/docs/guide/properties.md) — Computed properties and getters/setters
- 🚨 [Error Handling](https://github.com/babar-xagi/zig4py/blob/main/docs/guide/errors.md) — Zig errors to Python exceptions
- 🔢 [NumPy](https://github.com/babar-xagi/zig4py/blob/main/docs/guide/numpy.md) — Zero-copy buffer protocol
- 🔓 [GIL](https://github.com/babar-xagi/zig4py/blob/main/docs/guide/gil.md) — Releasing the GIL for parallelism
- 🛠️ [CLI Reference](https://github.com/babar-xagi/zig4py/blob/main/docs/cli/build.md) — Build, develop, publish commands
- 🧩 [Complete Example](https://github.com/babar-xagi/zig4py/blob/main/docs/examples/complete-module.md) — Full-featured module walkthrough

---

## 📄 License

MIT

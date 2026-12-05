# 🔍 Auto-Scan with `.from`

The `.from` API auto-scans Zig namespaces and registers all Python-compatible public declarations automatically. What was 100+ lines of `zig4py.func()` / `zig4py.class()` / `zig4py.constant()` boilerplate becomes a single line.

## The Problem

A typical module definition repeats every name three times:

```zig
pub const Example = zig4py.module(.{
    .name = "example",
    .funcs = &.{
        zig4py.func("add", add, "Add two integers"),
        zig4py.func("subtract", subtract, "Subtract two numbers"),
        zig4py.func("multiply", multiply, "Multiply two floats"),
        // ... 50+ more identical patterns ...
    },
    .classes = &.{
        zig4py.class("Point", Point),
        zig4py.class("Vector", Vector),
    },
    .enums = &.{
        zig4py.enumDef("Color", Color),
    },
    .consts = &.{
        zig4py.constant("PI", 3.14159),
        zig4py.constant("VERSION", "1.0.0"),
    },
});
```

## The Solution

Move your declarations into separate files and let `.from` scan them:

```zig
const zig4py = @import("zig4py");

pub const Example = zig4py.module(.{
    .name = "example",
    .from = &.{
        zig4py.withSource(@import("math.zig"), @embedFile("math.zig")),
        zig4py.withSource(@import("types.zig"), @embedFile("types.zig")),
    },
});
```

zig4py inspects every `pub` declaration in each namespace at compile time and registers it as the appropriate Python construct — function, class, enum, or constant.

`withSource` enables automatic extraction of `///` doc comments as docstrings and real function parameter names for `help()`, `inspect.signature()`, and `.pyi` stubs — no boilerplate needed in the `.from` files. See [Source Introspection](#source-introspection-with-withsource) for details.

You can also use bare imports without `withSource` — everything works, but you'll need explicit `__doc__` constants and parameter names will default to `arg0`, `arg1`, etc.

## Auto-Detection Rules

zig4py classifies each `pub` declaration by its type:

| Declaration | Python Construct | Detection Rule |
|-------------|-----------------|----------------|
| `pub fn add(a: i64, b: i64) i64` | Function | Any `pub fn` with Python-compatible params |
| `pub const Point = struct { x: f64, ... }` | Class | Struct with fields, methods, `__doc__`, or `__new__` |
| `pub const Color = enum(i32) { ... }` | Enum | Any `enum` type |
| `pub const PI: f64 = 3.14159` | Constant | Scalar (`int`, `float`, `bool`) |
| `pub const VERSION: []const u8 = "1.0"` | Constant | String type |
| `pub const MyErr = zig4py.Exception(...)` | Exception | `zig4py.Exception` marker |
| `pub const __errors__ = zig4py.ErrorMap(...)` | Error mappings | `zig4py.ErrorMap` marker |
| `fn private(...)` | *(skipped)* | Not `pub` |
| `pub fn _helper(...)` | *(skipped)* | `_` prefix convention |
| `pub const add__doc__ = "..."` | *(consumed)* | `__doc__` suffix → docstring for `add` |

### What Gets Skipped

These declarations are silently skipped (not exported, no error):

- **Non-public** declarations (no `pub`)
- **`_` prefixed** names (private convention)
- **`__doc__` suffixed** names (consumed as docstrings)
- **`__errors__`** (consumed as error mappings)
- **`__tests__`** and **`__benchmarks__`** (consumed for inline tests/benchmarks)
- **Incompatible signatures** — functions with generic/comptime/`type` parameters
- **Type aliases** to primitive types

## Docstrings

### With `withSource` (recommended)

When using `withSource`, just write standard Zig `///` doc comments — they're automatically extracted as Python docstrings:

```zig
/// Add two integers together.
pub fn add(a: i64, b: i64) i64 {
    return a + b;
}

/// Divide a by b (raises ZeroDivisionError if b=0).
pub fn divide(a: f64, b: f64) !f64 {
    if (b == 0) return error.DivisionByZero;
    return a / b;
}
```

No `__doc__` boilerplate needed. `help(example.add)` shows the doc comment, and parameter names come from the Zig source automatically.

Class docstrings use `///` above the struct definition:

```zig
/// A 2D point in space.
pub const Point = struct {
    x: f64,
    y: f64,

    pub fn length(self: *const Point) f64 {
        return @sqrt(self.x * self.x + self.y * self.y);
    }
};
```

Module-level `//!` comments become the module docstring:

```zig
//! Mathematical utility functions.
//! Provides fast Zig implementations of common math operations.

/// Add two integers together.
pub fn add(a: i64, b: i64) i64 { return a + b; }
```

### Without `withSource` (explicit convention)

Without `withSource`, docstrings use a naming convention — declare a `pub const` with the suffix `__doc__`:

```zig
pub fn add(a: i64, b: i64) i64 {
    return a + b;
}
pub const add__doc__ = "Add two integers together";
```

The `__doc__` constant is consumed and never exported to Python. Classes use `pub const __doc__` inside the struct, methods use `pub const method__doc__`.

### Module Docstring

If the module config has no `.doc` field, zig4py looks for a module docstring from the first non-submodule `.from` entry. With `withSource`, this is extracted from `//!` comments. Without `withSource`, it falls back to a namespace-level `pub const __doc__`.

### Priority

Explicit `{name}__doc__` constants always take priority over `///` comments. This means you can use `withSource` for most functions and override specific docstrings with explicit constants when needed.

## Source Introspection with `withSource`

Zig's `@typeInfo` exposes function parameter types but not names. Without source introspection, stubs show `def add(arg0: int, arg1: int)` and `help()` shows `add(arg0, arg1, /)`.

`zig4py.withSource` solves this by parsing the Zig source at compile time to extract real parameter names and `///` doc comments:

```zig
// root.zig
.from = &.{
    zig4py.withSource(@import("math.zig"), @embedFile("math.zig")),
},
```

Both `@import` and `@embedFile` are called at your module config site, so file paths resolve correctly. The `.from` file itself needs no boilerplate at all.

### What `withSource` enables

| Feature | Without `withSource` | With `withSource` |
|---------|---------------------|-------------------|
| `help(func)` signature | `add(arg0, arg1, /)` | `add(a, b, /)` |
| `inspect.signature(func)` | `(arg0, arg1, /)` | `(a, b, /)` |
| `.pyi` stub params | `def add(arg0: int, arg1: int)` | `def add(a: int, b: int)` |
| Function docstrings | Requires `pub const add__doc__ = "..."` | Automatic from `///` comments |
| Module docstring | Requires `pub const __doc__ = "..."` | Automatic from `//!` comments |
| Class docstring | Requires `pub const __doc__` inside struct | Automatic from `///` above struct |

### Binary safety

The source text is parsed at compile time only. It is NOT embedded in the final binary — verified with `strings` on `ReleaseFast` builds showing zero matches.

### Composing with other wrappers

`withSource` composes with `zig4py.source()` and `zig4py.sub()`:

```zig
.from = &.{
    // Filtered with source introspection
    zig4py.source(
        zig4py.withSource(@import("math.zig"), @embedFile("math.zig")),
        .{ .only = &.{ "add", "multiply" } },
    ),
    // Submodule with source introspection
    zig4py.sub("utils",
        zig4py.withSource(@import("utils.zig"), @embedFile("utils.zig")),
    ),
},
```

## Keyword Arguments

`.from` auto-detects functions using `zig4py.Args(T)` and registers them with named keyword argument support:

```zig
const zig4py = @import("zig4py");

/// Square root with optional default for negative values.
pub fn safe_sqrt(args: zig4py.Args(struct { value: f64, default: ?f64 = null })) f64 {
    if (args.value.value < 0) return args.value.default orelse 0.0;
    return @sqrt(args.value.value);
}
```

In Python: `safe_sqrt(value=4.0)` or `safe_sqrt(value=-1.0, default=-1.0)`

Struct fields with defaults become optional keyword arguments. Fields without defaults are required. This is the same `zig4py.Args(T)` mechanism used with explicit `zig4py.kwfunc()` — `.from` just detects it automatically.

## Filtering with `zig4py.source()`

By default, `.from` exports everything public. Use `zig4py.source()` to filter:

### `.only` — Export Only Listed Names

```zig
.from = &.{
    zig4py.source(math, .{ .only = &.{ "add", "subtract", "PI" } }),
},
```

### `.exclude` — Export Everything Except Listed Names

```zig
.from = &.{
    zig4py.source(math, .{ .exclude = &.{ "internal_helper", "debug_dump" } }),
},
```

### Validation

- `.only` and `.exclude` are **mutually exclusive** — using both is a compile error.
- Names that don't match any `pub` declaration produce a compile-time warning (helps catch typos).

## Submodules with `zig4py.sub()`

Create nested module structures with `zig4py.sub()`:

```zig
const string_utils = @import("string_utils.zig");
const io_utils = @import("io_utils.zig");

pub const Example = zig4py.module(.{
    .name = "example",
    .from = &.{
        math,
        zig4py.sub("strings", string_utils),
        zig4py.sub("io", io_utils),
    },
});
```

In Python:

```python
import example

example.strings.format_string("hello")
example.io.read_file("data.txt")
```

### Submodule Docstrings

Submodules pick up `__doc__` from their namespace:

```zig
// string_utils.zig
pub const __doc__ = "String utility functions";

pub fn format_string(s: []const u8) []const u8 { ... }
```

### Filtered Submodules

Combine `zig4py.sub()` with `zig4py.source()`:

```zig
.from = &.{
    zig4py.sub("strings", zig4py.source(string_utils, .{ .only = &.{ "format_string", "pad_left" } })),
},
```

## Exception Markers

Define custom exceptions inside `.from` namespaces using `zig4py.Exception()`:

```zig
const zig4py = @import("zig4py");

pub const ValidationError = zig4py.Exception(.ValueError, "Raised when validation fails");
pub const NotFoundError = zig4py.Exception(.KeyError, null);
```

These are auto-detected and registered as importable Python exceptions:

```python
from example import ValidationError
raise ValidationError("invalid input")
```

### Raising from Zig

Use `Module.getException("ValidationError").raise("message")` to raise `.from`-defined exceptions by name.

## Error Map Markers

Define error-to-exception mappings inside `.from` namespaces using `zig4py.ErrorMap()`:

```zig
const zig4py = @import("zig4py");

pub const __errors__ = zig4py.ErrorMap(.{
    .{ "InvalidInput", .ValueError },
    .{ "NotFound", .KeyError },
    .{ "TooBig", .ValueError, "Value exceeds limit" },
});
```

These are merged with any explicit `.error_mappings` in the module config.

## Tests and Benchmarks

Define inline tests and benchmarks inside `.from` namespaces:

```zig
const zig4py = @import("zig4py");

pub fn add(a: i64, b: i64) i64 { return a + b; }

pub const __tests__ = &[_]zig4py.TestDef{
    zig4py.@"test"("add basic", "assert m.add(2, 3) == 5"),
    zig4py.@"test"("add negative", "assert m.add(-1, 1) == 0"),
    zig4py.testRaises("add wrong type", "TypeError", "m.add('a', 'b')"),
};

pub const __benchmarks__ = &[_]zig4py.BenchDef{
    zig4py.bench("add", "m.add(100, 200)"),
};
```

These are merged with any explicit `.tests` / `.benchmarks` in the module config and run via `zig4py test` / `zig4py bench` as usual.

## Mixing `.from` with Explicit Definitions

`.from` and explicit fields (`.funcs`, `.classes`, etc.) compose naturally:

```zig
const math = @import("math.zig");

pub const Example = zig4py.module(.{
    .name = "example",
    .from = &.{ math },
    .funcs = &.{
        // This function needs a custom name different from its Zig identifier
        zig4py.func("compute", internal_compute, "Run computation"),
    },
    .exceptions = &.{
        zig4py.exception("AppError", .RuntimeError),
    },
});
```

### Deduplication

If a name appears in both `.from` and an explicit field, **explicit wins** — the `.from` version is silently skipped. This lets you override specific items while auto-scanning the rest:

```zig
const math = @import("math.zig");  // has pub fn add(...)

pub const Example = zig4py.module(.{
    .name = "example",
    .from = &.{ math },
    .funcs = &.{
        // Override math.add with custom registration (e.g., different doc)
        zig4py.func("add", math.add, "Custom docstring for add"),
    },
});
```

### Duplicate Detection

If the same name appears in multiple `.from` namespaces, you get a compile error. Use `zig4py.source()` with `.exclude` to resolve conflicts.

## Single-File Modules with `@This()`

For small modules, put everything in one file using `@This()`:

```zig
const zig4py = @import("zig4py");

pub fn add(a: i64, b: i64) i64 { return a + b; }
pub const add__doc__ = "Add two integers";

pub fn multiply(a: f64, b: f64) f64 { return a * b; }

pub const PI: f64 = 3.14159;

pub const _module = zig4py.module(.{
    .name = "mymath",
    .from = &.{ @This() },
});
```

The `_module` declaration is skipped automatically by `.from` scanning (`_` prefix).

## Stub Generation

`.from` entries are fully included in the auto-generated `.pyi` type stubs. Functions, classes, enums, constants, exceptions, and submodules all appear in the stub file with correct type annotations and docstrings.

When using `withSource`, stubs show real Zig parameter names (e.g. `def add(a: int, b: int)` instead of `def add(arg0: int, arg1: int)`) and include `///` docstrings automatically.

Submodules are represented as classes with `@staticmethod` methods in the stub.

## ABI3 Compatibility

`.from` works identically in ABI3 (Stable ABI) mode. No special configuration needed — class registration automatically uses the correct code path.

## Complete Example

```zig
// math.zig — pure Zig, no boilerplate needed
const std = @import("std");

/// Add two integers.
pub fn add(a: i64, b: i64) i64 { return a + b; }

/// Calculate the Fibonacci number at position n.
pub fn fibonacci(n: i64) i64 {
    if (n <= 0) return 0;
    if (n == 1) return 1;
    var a: i64 = 0;
    var b: i64 = 1;
    var i: i64 = 2;
    while (i <= n) : (i += 1) {
        const temp = a +% b;
        a = b;
        b = temp;
    }
    return b;
}

pub const PI: f64 = 3.14159265358979;
pub const MAX_FIB_INDEX: i64 = 92;
```

```zig
// types.zig

/// A 2D point in space.
pub const Point = struct {
    x: f64,
    y: f64,

    pub fn length(self: *const Point) f64 {
        return @sqrt(self.x * self.x + self.y * self.y);
    }
};

pub const Color = enum(i32) { Red = 1, Green = 2, Blue = 3 };
```

```zig
// root.zig
const zig4py = @import("zig4py");

pub const Example = zig4py.module(.{
    .name = "example",
    .from = &.{
        zig4py.withSource(@import("math.zig"), @embedFile("math.zig")),
        zig4py.withSource(@import("types.zig"), @embedFile("types.zig")),
    },
});
```

In Python:

```python
import example
import inspect

example.add(2, 3)           # 5
example.fibonacci(10)       # 55
example.PI                  # 3.14159265358979

p = example.Point(3.0, 4.0)
p.length()                  # 5.0

example.Color.Red           # Color.Red (IntEnum, value=1)

# Real parameter names and docstrings from Zig source
inspect.signature(example.add)  # (a, b, /)
help(example.add)               # add(a, b, /) — Add two integers.
example.Point.__doc__           # "A 2D point in space."
```

## Limitations

### `anytype` Parameters

Functions with `anytype` parameters are **skipped** by `.from` auto-scan. Zig's `anytype` is a comptime generic — the concrete type isn't known until the call site, so zig4py cannot generate a Python binding for it.

**Workaround:** Write a typed wrapper function that calls the generic one:

```zig
// This will NOT be auto-exported (has anytype):
pub fn generic_set(sqe: *SQE, optval: anytype) void { ... }

// This WILL be auto-exported (concrete types):
pub fn set_int(sqe: *SQE, optval: i32) void {
    generic_set(sqe, optval);
}
```

### Comptime Parameters

Similarly, functions with `comptime` parameters cannot be exported — they require compile-time-known values that Python cannot provide.

## Next Steps

- [Functions](functions.md) — Explicit function registration with `zig4py.func()` and `zig4py.kwfunc()`
- [Testing & Benchmarks](testing.md) — Inline tests with `zig4py test`
- [Submodules](submodules.md) — Manual submodule creation with `mod.createSubmodule()`
- [Type Stubs](stubs.md) — Auto-generated `.pyi` files

# 📦 Submodules

zig4py supports creating nested module structures, allowing you to organize your API hierarchically (e.g., `mymodule.math.sqrt()`).

## Creating Submodules

Use `.module_init` to add submodules during module initialization:

```zig
fn setupSubmodules(module: *zig4py.PyObject) callconv(.c) c_int {
    const mod = zig4py.Module{ .ptr = module };
    _ = mod.createSubmodule("math", "Math utilities", &math_methods) catch return -1;
    _ = mod.createSubmodule("io", "I/O utilities", &io_methods) catch return -1;
    return 0;
}

pub const MyModule = zig4py.module(.{
    .name = "mymodule",
    .module_init = &setupSubmodules,
    // ...
});
```

## Defining Submodule Methods

Create a method array with `zig4py.methodDef()` and terminate with `zig4py.methodDefSentinel()`:

```zig
fn math_sqrt(x: f64) !f64 {
    if (x < 0) return error.NegativeValue;
    return @sqrt(x);
}

fn math_pow(base: f64, exp: f64) f64 {
    return std.math.pow(f64, base, exp);
}

var math_methods = [_]zig4py.PyMethodDef{
    zig4py.methodDef("sqrt", &zig4py.wrapFunc(math_sqrt), "Square root"),
    zig4py.methodDef("pow", &zig4py.wrapFunc(math_pow), "Power"),
    zig4py.methodDefSentinel(),  // Required terminator
};
```

## API Reference

| Function | Description |
|----------|-------------|
| `zig4py.methodDef(name, fn, doc)` | Create method definition |
| `zig4py.methodDefSentinel()` | Required null terminator |
| `zig4py.wrapFunc(fn)` | Wrap Zig function for submodule use |
| `mod.createSubmodule(name, doc, methods)` | Create and attach submodule |

## Usage in Python

```python
import mymodule
from mymodule import math

# Via parent module
mymodule.math.sqrt(16)  # 4.0

# Direct import
math.pow(2, 10)         # 1024.0
```

## Complete Example

```zig
const std = @import("std");
const zig4py = @import("zig4py");

// Main module
fn version() []const u8 { return "1.0.0"; }

// Math submodule functions
fn math_sqrt(x: f64) !f64 {
    if (x < 0) return error.NegativeValue;
    return @sqrt(x);
}

var math_methods = [_]zig4py.PyMethodDef{
    zig4py.methodDef("sqrt", &zig4py.wrapFunc(math_sqrt), "Square root"),
    zig4py.methodDefSentinel(),
};

fn setupSubmodules(module: *zig4py.PyObject) callconv(.c) c_int {
    const mod = zig4py.Module{ .ptr = module };
    _ = mod.createSubmodule("math", "Math functions", &math_methods) catch return -1;
    return 0;
}

pub const MyLib = zig4py.module(.{
    .name = "mylib",
    .module_init = &setupSubmodules,
    .funcs = &.{ zig4py.func("version", version, "Get version") },
});
```

## Auto-Scan Alternative

If you're using the `.from` API, you can create submodules declaratively with `zig4py.sub()` instead of writing manual init code:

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

All public functions, classes, enums, and constants in the namespace are auto-registered into the submodule. Submodule docstrings come from a `pub const __doc__` in the namespace. You can also combine `zig4py.sub()` with `zig4py.source()` for filtering.

See [Auto-Scan (.from)](from.md) for the full guide.

## Next Steps

- [Auto-Scan (.from)](from.md) - Declarative submodules with `zig4py.sub()`
- [Stubs](stubs.md) - Type stub generation
- [Functions](functions.md) - Function definitions

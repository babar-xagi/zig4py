# 🏷️ Enums and Constants

zig4py supports exposing Zig enums as Python enums (`IntEnum` or `StrEnum`) and defining module-level constants.

## Enums

Use `zig4py.enumDef()` to expose a Zig enum. zig4py automatically detects the Python enum type:

```zig
.enums = &.{
    zig4py.enumDef("Color", Color),
    zig4py.enumDef("Status", Status),
},
```

### Auto-Detection Rules

| Zig Definition | Python Type | Values |
|----------------|-------------|--------|
| `enum(i32) { Red = 1, Green = 2 }` | `IntEnum` | Integer values |
| `enum { pending, active }` | `StrEnum` | Field names as strings |

**IntEnum** - Use when you have explicit integer tags:
```zig
const HttpStatus = enum(i32) { OK = 200, NotFound = 404 };
```

**StrEnum** - Use for plain enums without explicit values:
```zig
const TaskStatus = enum { pending, in_progress, completed };
```

### Using Enums in Python

```python
from mymodule import HttpStatus, TaskStatus

# IntEnum - compare with integers
HttpStatus.OK == 200          # True
HttpStatus(404)               # HttpStatus.NotFound

# StrEnum - compare with strings  
TaskStatus.pending == "pending"  # True

# Iterate
for status in HttpStatus:
    print(f"{status.name} = {status.value}")
```

### Reserved Keywords

Zig keywords need escaping with `@""`:

```zig
const LogLevel = enum { debug, info, warning, @"error" };
```

In Python, use them normally: `LogLevel.error`

### Enums in Functions

Enums work as parameters and return types:

```zig
fn get_color_name(color: Color) []const u8 {
    return switch (color) {
        .Red => "red",
        .Green => "green",
    };
}
```

## Constants

Use `zig4py.constant()` for module-level constants:

```zig
.consts = &.{
    zig4py.constant("VERSION", "1.0.0"),
    zig4py.constant("PI", 3.14159),
    zig4py.constant("MAX_VALUE", @as(i64, 1000000)),
    zig4py.constant("DEBUG", false),
},
```

### Supported Types

| Zig Type | Python Type |
|----------|-------------|
| Integers (`i32`, `i64`, etc.) | `int` |
| Floats (`f32`, `f64`) | `float` |
| `bool` | `bool` |
| `[]const u8` | `str` |

Use `@as()` to specify exact integer/float types when needed.

## Class-Level Constants

Use the `classattr_` prefix for class attributes:

```zig
const Circle = struct {
    radius: f64,
    
    pub const classattr_PI: f64 = 3.14159;
    pub const classattr_UNIT: []const u8 = "meters";
};
```

```python
Circle.PI    # 3.14159
Circle.UNIT  # "meters"
```

## Auto-Scan Alternative

When using the [`.from` auto-scan API](from.md), enums and constants are auto-detected from your namespaces — no explicit `zig4py.enumDef()` or `zig4py.constant()` needed:

```zig
// types.zig
pub const Color = enum(i32) { Red = 1, Green = 2, Blue = 3 };
pub const PI: f64 = 3.14159;
pub const VERSION: []const u8 = "1.0.0";
```

```zig
// root
pub const Example = zig4py.module(.{
    .name = "example",
    .from = &.{ @import("types.zig") },
});
```

zig4py uses the same IntEnum/StrEnum auto-detection rules. Scalar and string constants are registered automatically.

See [Auto-Scan (.from)](from.md) for the full guide.

## Next Steps

- [Auto-Scan (.from)](from.md) - Zero-boilerplate module definitions
- [Functions](functions.md) - Function definitions
- [Classes](classes.md) - Class definitions

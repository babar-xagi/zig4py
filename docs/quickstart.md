# 🚀 Quick Start

This guide walks you through creating your first zig4py module using the `zig4py` CLI.

## 📋 Prerequisites

### Option 1: Install from PyPI (Recommended)

```bash
pip install zig4py
```

This installs the `zig4py` CLI with prebuilt binaries for all major platforms.

### Option 2: Download Prebuilt Binaries

Download the latest `zig4py` binary for your platform from the [GitHub Releases](https://github.com/babar-xagi/zig4py/releases) page and add it to your PATH.

### Option 3: Build from Source

```bash
git clone https://github.com/babar-xagi/zig4py.git
cd zig4py
zig build cli
```

The `zig4py` binary will be in `zig-out/bin/`. Add it to your PATH or use the full path.

## ✨ Your First Module

### Step 1: Initialize a Project

```bash
zig4py init mymodule
cd mymodule
```

This creates a project with:

```
mymodule/
├── build.zig
├── build.zig.zon
├── pyproject.toml
├── README.md
├── .gitignore
└── src/
    └── lib.zig       # Your module code
```

### Step 2: Edit Your Module

Open `src/lib.zig` - it already contains a starter template:

```zig
const zig4py = @import("zig4py");

// ============================================================================
// Define your functions here
// ============================================================================

/// Add two integers
fn add(a: i64, b: i64) i64 {
    return a + b;
}

/// Multiply two floats
fn multiply(a: f64, b: f64) f64 {
    return a * b;
}

/// Greet someone by name
fn greet(name: []const u8) ![]const u8 {
    _ = name;
    return "Hello from mymodule!";
}

// ============================================================================
// Module definition
// ============================================================================

pub const Module = zig4py.module(.{
    .name = "mymodule",
    .doc = "mymodule - A Python extension module built with zig4py",
    .funcs = &.{
        zig4py.func("add", add, "Add two integers"),
        zig4py.func("multiply", multiply, "Multiply two floats"),
        zig4py.func("greet", greet, "Return a greeting"),
    },
    .classes = &.{},
});
```

### Step 3: Build the Wheel

```bash
zig4py build
```

This compiles your module and creates a wheel in `dist/`:

```
dist/
└── mymodule-0.1.0-cp310-cp310-manylinux_2_17_x86_64.whl
```

### Step 4: Install and Test

```bash
pip install dist/mymodule-*.whl
python -c "import mymodule; print(mymodule.add(2, 3))"  # 5
```

## 🛠️ Development Workflow

zig4py provides several commands to streamline your workflow:

| Command | Description |
|---------|-------------|
| `zig4py build` | Build a debug wheel |
| `zig4py build --release` | Build an optimized release wheel |
| `zig4py develop` | Build and install in development mode (symlinked) |
| `zig4py test` | Run embedded inline tests |
| `zig4py test -v` | Run tests with verbose output |
| `zig4py bench` | Run embedded benchmarks (release mode) |
| `zig4py publish` | Publish wheel(s) to PyPI |

For detailed CLI options, see the [CLI Reference](cli/build.md).

## 🏗️ Adding a Class

Edit `src/lib.zig` to add a class:

```zig
const zig4py = @import("zig4py");
const std = @import("std");

// Define a struct - it becomes a Python class
const Point = struct {
    x: f64,
    y: f64,

    // Methods take *const Self or *Self as first parameter
    pub fn magnitude(self: *const Point) f64 {
        return @sqrt(self.x * self.x + self.y * self.y);
    }

    pub fn scale(self: *Point, factor: f64) void {
        self.x *= factor;
        self.y *= factor;
    }

    // Static methods don't take self
    pub fn origin() Point {
        return .{ .x = 0.0, .y = 0.0 };
    }
};

pub const Module = zig4py.module(.{
    .name = "mymodule",
    .doc = "Module with a Point class",
    .funcs = &.{},
    .classes = &.{
        zig4py.class("Point", Point),
    },
});
```

Use it from Python:

```python
import mymodule

# Create instances (fields become __init__ parameters)
p = mymodule.Point(3.0, 4.0)
print(p.x, p.y)           # 3.0 4.0
print(p.magnitude())      # 5.0

# Mutating methods work
p.scale(2.0)
print(p.x, p.y)           # 6.0 8.0

# Static methods
origin = mymodule.Point.origin()
print(origin.x, origin.y) # 0.0 0.0
```

## 🚨 Error Handling

Zig errors automatically become Python exceptions:

```zig
fn divide(a: f64, b: f64) !f64 {
    if (b == 0.0) {
        return error.DivisionByZero;
    }
    return a / b;
}

pub const MyModule = zig4py.module(.{
    .name = "mymodule",
    .funcs = &.{
        zig4py.func("divide", divide, "Divide two numbers"),
    },
});
```

zig4py automatically maps well-known Zig error names to the correct Python exception. `error.DivisionByZero` becomes `ZeroDivisionError`:

```python
import mymodule

try:
    mymodule.divide(10, 0)
except ZeroDivisionError as e:
    print(f"Error: {e}")  # Error: DivisionByZero
```

For custom error names, use explicit [error mappings](guide/errors.md#explicit-error-mapping).

## 🔢 Module Constants

Add compile-time constants to your module:

```zig
pub const MyModule = zig4py.module(.{
    .name = "mymodule",
    .funcs = &.{},
    .consts = &.{
        zig4py.constant("VERSION", "1.0.0"),
        zig4py.constant("PI", 3.14159265358979),
        zig4py.constant("MAX_SIZE", @as(i64, 1000)),
        zig4py.constant("DEBUG", false),
    },
});
```

```python
import mymodule

print(mymodule.VERSION)   # "1.0.0"
print(mymodule.PI)        # 3.14159265358979
print(mymodule.MAX_SIZE)  # 1000
print(mymodule.DEBUG)     # False
```

## 🏷️ Enums

Define Python enums from Zig enums:

```zig
// Integer enum (becomes IntEnum)
const Color = enum(i32) {
    Red = 1,
    Green = 2,
    Blue = 3,
};

// String enum (becomes StrEnum) - no explicit integer type
const Status = enum {
    pending,
    active,
    completed,
};

pub const MyModule = zig4py.module(.{
    .name = "mymodule",
    .funcs = &.{},
    // Auto-detects IntEnum vs StrEnum based on tag type
    .enums = &.{
        zig4py.enumDef("Color", Color),
        zig4py.enumDef("Status", Status),
    },
});
```

```python
import mymodule

# Color is an IntEnum
print(mymodule.Color.Red)        # Color.Red
print(mymodule.Color.Red.value)  # 1

# Status is a StrEnum
print(mymodule.Status.pending)        # Status.pending
print(mymodule.Status.pending.value)  # "pending"
```

## ➡️ Next Steps

- [Functions Guide](guide/functions.md) - Optional parameters, keyword arguments
- [Classes Guide](guide/classes.md) - Magic methods, operators, inheritance
- [Properties Guide](guide/properties.md) - Computed properties, getters/setters
- [Type Mappings](guide/types.md) - Complete type conversion reference
- [Error Handling](guide/errors.md) - Custom exceptions, error mapping
- [Testing & Benchmarks](guide/testing.md) - Inline tests and performance benchmarks
- [CLI Reference](cli/build.md) - Detailed CLI options

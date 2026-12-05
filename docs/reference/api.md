# 📖 API Reference

Quick reference for zig4py's public API.

## Module Definition

### `zig4py.module(config)`

Define a Python module.

```zig
pub const MyModule = zig4py.module(.{
    .name = "mymodule",           // Required: module name
    .doc = "Description",          // Optional: docstring
    .from = &.{ ... },            // Optional: auto-scan namespaces
    .funcs = &.{ ... },           // Optional: functions
    .classes = &.{ ... },         // Optional: classes
    .enums = &.{ ... },           // Optional: enums
    .consts = &.{ ... },          // Optional: constants
    .exceptions = &.{ ... },      // Optional: custom exceptions
    .error_mappings = &.{ ... },  // Optional: error->exception mappings
    .gil_used = false,            // Optional: safe without the GIL (free-threaded CPython)
});
```

`.gil_used = false` declares that the module can run without the GIL on
free-threaded CPython (3.13t/3.14t); without it, importing the module re-enables
the GIL for the whole process. It has no effect on regular builds. See
[Free-Threading](../guide/free-threading.md).

## Auto-Scan (`.from`)

### `.from` Field

Auto-scan Zig namespaces to register all Python-compatible public declarations.

```zig
const math = @import("math.zig");

pub const MyModule = zig4py.module(.{
    .name = "mymodule",
    .from = &.{ math },
});
```

See [Auto-Scan Guide](../guide/from.md) for full details.

### `zig4py.source(namespace, options)`

Filter which declarations to export from a namespace.

```zig
zig4py.source(math, .{ .only = &.{ "add", "PI" } })
zig4py.source(math, .{ .exclude = &.{ "internal_helper" } })
```

`.only` and `.exclude` are mutually exclusive.

### `zig4py.withSource(namespace, source)`

Attach source text to a namespace for automatic `///` doc comment and parameter name extraction.

```zig
zig4py.withSource(@import("math.zig"), @embedFile("math.zig"))
```

Enables: real parameter names in `help()` / `inspect.signature()` / `.pyi` stubs, `///` doc comments as Python docstrings, `//!` module-level doc comments, and `///` above structs as class docstrings. Composes with `source()` and `sub()`. Source text is NOT embedded in the final binary.

### `zig4py.sub(name, namespace)`

Create a submodule from a namespace.

```zig
zig4py.sub("strings", string_utils)
zig4py.sub("io", zig4py.source(io_utils, .{ .exclude = &.{ "debug" } }))
```

### `zig4py.Exception(base, doc)`

Marker type for defining exceptions inside `.from` namespaces.

```zig
pub const MyError = zig4py.Exception(.ValueError, "Raised on invalid input");
```

### `zig4py.ErrorMap(mappings)`

Marker type for defining error-to-exception mappings inside `.from` namespaces.

```zig
pub const __errors__ = zig4py.ErrorMap(.{
    .{ "InvalidInput", .ValueError },
    .{ "TooBig", .ValueError, "Value exceeds limit" },
});
```

### Docstring Convention

With `withSource`, `///` doc comments are automatically extracted as docstrings and `//!` comments become the module docstring. Without `withSource`, use explicit constants:

```zig
pub fn add(a: i64, b: i64) i64 { return a + b; }
pub const add__doc__ = "Add two integers";       // docstring for add
pub const __doc__ = "Module docstring fallback";  // namespace-level docstring
```

Explicit `{name}__doc__` constants take priority over `///` comments.

## Functions

### `zig4py.func(name, fn, doc)`

Define a basic function.

```zig
zig4py.func("add", add, "Add two numbers")
```

### `.withParams(names)`

Name the Python-visible parameters of a `zig4py.func` entry. Zig reflection cannot
recover parameter names, so without it they appear as `arg0, arg1, ...` in
stubs and `help()`:

```zig
zig4py.func("fetch", zig4py.asyncFn(fetch), "Sleep, then add").withParams("delay_ms, a, b"),
```

When every parameter is named and the function has `?T` parameters, those are
optional and can be passed by keyword (`fetch(5, timeout=2)`).

For methods, use `pub const method__params__ = "a, b";` on the class.

### `zig4py.kwfunc(name, fn, doc)`

Define a function with named keyword arguments using `Args(T)`.

```zig
const GreetArgs = struct {
    name: []const u8,
    greeting: []const u8 = "Hello",
};

fn greet(args: zig4py.Args(GreetArgs)) []const u8 { ... }

zig4py.kwfunc("greet", greet, "Greet someone")
```

## Async

See the [Async guide](../guide/async.md) for semantics, cancellation and
performance.

### `zig4py.asyncFn(f)`

Wrap a Zig function so that calling it from Python returns an `asyncio.Future`.
`f` runs on its own `std.Io` task without the GIL. Optional leading parameters:
`std.Io` and `std.mem.Allocator` (per-call arena). Up to 8 Python-visible
parameters, copied at call time.

```zig
fn fetch(io: std.Io, ms: i64, a: i64, b: i64) !i64 {
    try io.sleep(.fromMilliseconds(ms), .awake);
    return a + b;
}
.funcs = &.{ zig4py.func("fetch", zig4py.asyncFn(fetch), "Sleep, then add") },
```

### `zig4py.asyncThen(f, then)`

`asyncFn` with a completion step: when `f` succeeds, `then(result, extra...)`
runs on the event loop thread with Python attached, and the awaitable resolves
to its result. The extra parameters follow `f`'s in the Python signature and may
be `*zig4py.PyObject` / `?*zig4py.PyObject` (kept alive until `then` has run).
`zig4py.asyncMethodThen(f, then)` is the method form.

```zig
fn compileImpl(grammar: []const u8) !Parser { ... }
fn bindImpl(parser: Parser, classes: ?*zig4py.PyObject) !Parser { ... }
zig4py.func("compile_async", zig4py.asyncThen(compileImpl, bindImpl), "...").withParams("grammar, classes"),
```

### `zig4py.asyncMethod(f)`

Async instance method. The `self` parameter type is the safety contract:
`self: T` runs on a copy; `self: *const T` borrows the object (frozen classes
without `*T` methods only); `self: *T` is a compile error.

```zig
fn slowNormImpl(self: *const Vec, io: std.Io) !f64 { ... }
pub const slow_norm = zig4py.asyncMethod(slowNormImpl);
```

### `zig4py.io()`

The process-wide `std.Io` runtime used by async functions; also usable from
synchronous functions.

### `zig4py.setAsyncConcurrency(n)`

Maximum number of async jobs running at once (default 256; further calls
queue). Must be called before the first async call; returns `false` otherwise.

### `zig4py.asyncLiveJobs()`

Number of async jobs not yet fully cleaned up. Useful for leak checks in tests.

## Classes

### `zig4py.class(name, T)`

Define a class from a Zig struct.

```zig
zig4py.class("Point", Point)
```

### `zig4py.base(Parent)`

Declare inheritance from another zig4py class. The child struct must embed the parent as its first field named `_parent`.

```zig
const Animal = struct {
    name: []const u8,
    age: i64,

    pub fn speak(self: *const Animal) []const u8 {
        return "...";
    }
};

const Dog = struct {
    pub const __base__ = zig4py.base(Animal);

    _parent: Animal,       // Must be first field, must match parent type
    breed: []const u8,

    pub fn fetch(self: *const Dog) []const u8 {
        return "fetching!";
    }
};
```

Python constructor accepts flattened fields (parent fields first, then child fields):

```python
d = Dog("Rex", 3, "Labrador")   # name, age from Animal; breed from Dog
d.speak()                         # inherited method
d.fetch()                         # own method
isinstance(d, Animal)             # True
```

Rules:
- Parent class must be listed before child in the `classes` array
- Child's first field must be `_parent: ParentType`
- Parent methods and properties are inherited via Python's MRO
- `isinstance()` and type checks work correctly for subtypes

## Properties

### `zig4py.property(config)`

Define a property with custom getter/setter.

```zig
pub const celsius = zig4py.property(.{
    .get = struct {
        fn get(self: *const Self) f64 { return self._celsius; }
    }.get,
    .set = struct {
        fn set(self: *Self, v: f64) void { self._celsius = v; }
    }.set,
    .doc = "Temperature in Celsius",
});
```

## Enums

### `zig4py.enumDef(name, E)`

Define an enum (auto-detects IntEnum vs StrEnum).

```zig
zig4py.enumDef("Color", Color)      // enum(i32) -> IntEnum
zig4py.enumDef("Status", Status)    // enum -> StrEnum
```

## Constants

### `zig4py.constant(name, value)`

Define a module-level constant.

```zig
zig4py.constant("VERSION", "1.0.0")
zig4py.constant("PI", 3.14159)
zig4py.constant("MAX", @as(i64, 1000))
```

## Exceptions

### `zig4py.exception(name, opts)`

Define a custom exception.

```zig
// Full syntax
zig4py.exception("MyError", .{ .doc = "...", .base = .ValueError })

// Shorthand
zig4py.exception("MyError", .ValueError)
```

### Exception Bases

`.Exception`, `.ValueError`, `.TypeError`, `.RuntimeError`, `.IndexError`, `.KeyError`, `.AttributeError`, `.StopIteration`

### Raising Exceptions

```zig
// One-liner (in functions returning ?T):
if (bad) return zig4py.raiseValueError("message");

// Two-line (discard return, then return null):
_ = zig4py.raiseValueError("message");
return null;
```

All raise functions: `raiseValueError`, `raiseTypeError`, `raiseRuntimeError`, `raiseKeyError`, `raiseIndexError`, `raiseAttributeError`, `raiseMemoryError`, `raiseOSError`, and [many more](../guide/errors.md).

### `zig4py.fmt(comptime format, args)`

Lazily formatted message using Zig's `std.fmt` syntax. Returns a
`zig4py.Formatted(format, @TypeOf(args))` value that captures the arguments and
formats nothing until it is consumed: by any `raise*` function, or when it is
returned from a function or method and converted to a Python `str`.

```zig
// With raise functions:
return zig4py.raiseValueError(zig4py.fmt("value {d} exceeds limit {d}", .{ val, limit }));

// As a return type (the format is written once, in the signature):
pub fn __repr__(self: *const Vec2) zig4py.Formatted("Vec2({d:.2}, {d:.2})", struct { f64, f64 }) {
    return .{ .args = .{ self.x, self.y } };
}
```

Messages up to 512 bytes are formatted on the consumer's stack with no heap
allocation; longer ones use one exact-size allocation and are never truncated.
Slices inside `args` must still be valid when the value is consumed (slices
into `self` are fine; slices into a local buffer of the returning function are
not). To format into your own buffer, use `std.mem.printSentinel`.

### Catching Exceptions

```zig
if (zig4py.catchException()) |*exc| {
    defer @constCast(exc).deinit();
    if (exc.isValueError()) { ... }
    else exc.reraise();
}
```

## Error Mapping

### `zig4py.mapError(name, exc)`

Map Zig error to Python exception.

```zig
zig4py.mapError("OutOfBounds", .IndexError)
```

### `zig4py.mapErrorMsg(name, exc, msg)`

Map with custom message.

```zig
zig4py.mapErrorMsg("InvalidInput", .ValueError, "Input is invalid")
```

## Types

### Input Types

| Type | Python |
|------|--------|
| `zig4py.ListView(T)` | `list` |
| `zig4py.DictView(K, V)` | `dict` |
| `zig4py.SetView(T)` | `set` |
| `zig4py.IteratorView(T)` | Any iterable |
| `zig4py.BufferView(T)` | NumPy array (read) |
| `zig4py.BufferViewMut(T)` | NumPy array (write) |

### Output Types

| Type | Python |
|------|--------|
| `zig4py.Dict(K, V)` | `dict` |
| `zig4py.Set(T)` | `set` |
| `zig4py.FrozenSet(T)` | `frozenset` |

| `zig4py.Formatted(fmt, Args)` | `str` (from `zig4py.fmt`) |

### Special Types

| Type | Python |
|------|--------|
| `zig4py.Complex` | `complex` |
| `zig4py.Date` | `datetime.date` |
| `zig4py.Time` | `datetime.time` |
| `zig4py.DateTime` | `datetime.datetime` |
| `zig4py.TimeDelta` | `datetime.timedelta` |
| `zig4py.Bytes` | `bytes` or `bytearray` |
| `zig4py.ByteArray` | `bytearray` |
| `zig4py.MemoryView` | `memoryview` |
| `zig4py.BytesLike` | `bytes`, `bytearray`, or `memoryview` |
| `zig4py.Path` | `str` or `pathlib.Path` |
| `zig4py.Decimal` | `decimal.Decimal` |

## Allocator-Backed Returns

### `zig4py.Owned(T)`

Wrapper for returning heap-allocated values. zig4py converts the inner value to a Python object, then frees the backing memory.

```zig
fn make_report(count: i64) !zig4py.Owned([]const u8) {
    const allocator = std.heap.page_allocator;
    const result = try std.fmt.allocPrint(allocator, "Report: {d} items", .{count});
    return zig4py.owned(allocator, result);
}
```

### `zig4py.owned(allocator, value)`

Create an `Owned` wrapper. Auto-coerces `[]u8` → `[]const u8`.

```zig
const data = try allocator.alloc(u8, 1024);
return zig4py.owned(allocator, data);  // returns Owned([]const u8)
```

Supports `!Owned(T)` (error union) and `?Owned(T)` (optional) return types.

## Stub Return Type Override

### `zig4py.Signature(T, "stub_string")`

Override the `.pyi` stub return type annotation while preserving runtime behavior. `T` is the actual Zig return type; `"stub_string"` is written verbatim into the generated stub.

```zig
fn validate(n: i64) zig4py.Signature(?i64, "int") {
    if (n < 0) return zig4py.raiseValueError("must be non-negative");
    return .{ .value = n };
}
```

At runtime, `Signature` is a struct with a `.value` field — zig4py unwraps it automatically. Works for module-level functions and class methods (instance, static, class).

| Usage | Stub Output |
|-------|-------------|
| `zig4py.Signature(?i64, "int")` | `-> int` |
| `zig4py.Signature(?*PyObject, "list[Node]")` | `-> list[Node]` |
| `zig4py.Signature(?Node, "Node")` | `-> Node` |

## Strong References

### `zig4py.Ref(T)`

Strong reference to a Python-managed object of type `T`. Prevents use-after-free via automatic refcounting.

```zig
const Child = struct {
    _owner: zig4py.Ref(Owner),
    tag: i64,
};
```

| Method | Description |
|--------|-------------|
| `ref.set(py_obj)` | Store reference (INCREFs new, DECREFs old) |
| `ref.get(class_infos)` | Get `?*const T` to referenced data |
| `ref.getMut(class_infos)` | Get `?*T` to referenced data |
| `ref.object()` | Get raw `?*PyObject` (borrowed) |
| `ref.clear()` | Release reference (DECREF + set null) |

Ref fields are automatically excluded from Python properties, `__init__`, and stubs.

### `Module.selfObject(T, ptr)`

Recover the wrapping `*PyObject` from a `*const T` data pointer. Used to obtain the PyObject needed for `Ref(T).set()`.

```zig
fn make_child(owner: *const Owner, tag: i64) Child {
    var child = Child{ .tag = tag, ._owner = .{} };
    child._owner.set(MyModule.selfObject(Owner, owner));
    return child;
}
```

## GIL Control

### `zig4py.releaseGIL()`

Release the GIL for CPU-intensive work.

```zig
const gil = zig4py.releaseGIL();
defer gil.acquire();
// Work without GIL
```

On free-threaded CPython there is no GIL to release, but the call still detaches
the thread state, which also suspends the per-object critical section of the
method being executed (see [Free-Threading](../guide/free-threading.md)).

### `zig4py.acquireGIL()`

Acquire GIL from non-Python thread.

```zig
const gil = zig4py.acquireGIL();
defer gil.release();
// Python operations
```

## Submodules

### `mod.createSubmodule(name, doc, methods)`

Create a submodule.

```zig
var methods = [_]zig4py.PyMethodDef{
    zig4py.methodDef("func", &zig4py.wrapFunc(fn), "doc"),
    zig4py.methodDefSentinel(),
};

const mod = zig4py.Module{ .ptr = module };
_ = mod.createSubmodule("sub", "Submodule doc", &methods);
```

## Class Features

### Magic Methods

Arithmetic: `__add__`, `__sub__`, `__mul__`, `__truediv__`, `__floordiv__`, `__mod__`, `__pow__`, `__neg__`, `__pos__`, `__abs__`

Comparison: `__eq__`, `__ne__`, `__lt__`, `__le__`, `__gt__`, `__ge__`

Bitwise: `__and__`, `__or__`, `__xor__`, `__invert__`, `__lshift__`, `__rshift__`

Sequence: `__len__`, `__getitem__`, `__setitem__`, `__delitem__`, `__contains__`

Iterator: `__iter__`, `__next__`, `__reversed__`

Other: `__repr__`, `__str__`, `__hash__`, `__bool__`, `__call__`, `__enter__`, `__exit__`

### Class Options

```zig
const MyClass = struct {
    pub const __doc__: [*:0]const u8 = "Class docstring";
    pub const __frozen__: bool = true;  // Immutable
    pub const __lock__: bool = false;   // Free-threaded builds: skip per-object locking
    pub const __freelist__ = 8;         // Object pool (ignored on free-threaded builds)
    pub const __features__ = .{ .dict = true, .weakref = true };
    pub const __base__ = zig4py.bases.list;  // Inherit from builtin
    pub const __base__ = zig4py.base(Parent);  // Inherit from zig4py class
};
```

### Class Attributes

```zig
pub const classattr_PI: f64 = 3.14159;
pub const classattr_NAME: []const u8 = "value";
```

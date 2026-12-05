//! Properties (getset) generation for class generation
//!
//! Generates getters and setters for struct fields and computed properties
//! Supports both get_X/set_X naming convention and zig4py.property() declarations
//!
//! Private fields: Fields starting with underscore (_) are considered private
//! and are NOT exposed to Python as properties or __init__ arguments.

const std = @import("std");
const accessors = @import("accessors.zig");
const errors_mod = @import("../errors.zig");
const py = @import("../python.zig");
const ft = @import("threading.zig");
const conversion = @import("../conversion.zig");
const ref_mod = @import("../ref.zig");

const unwrapSignature = @import("../root.zig").unwrapSignature;
const unwrapSignatureValue = @import("../root.zig").unwrapSignatureValue;

const class_mod = @import("mod.zig");
const ClassInfo = class_mod.ClassInfo;
const source_parser = @import("../source_parser.zig");

/// Check if a field name indicates a private field (starts with underscore)
/// Private fields are not exposed to Python as properties or __init__ arguments
fn isPrivateField(comptime name: []const u8) bool {
    return name.len > 0 and name[0] == '_';
}

/// Check if a declaration is a zig4py.property (checks the actual type value, not metatype)
fn isZig4PyPropertyDecl(comptime T: type, comptime decl_name: []const u8) bool {
    const DeclType = @TypeOf(@field(T, decl_name));
    // If this declaration is a type (e.g., pub const foo = SomeType)
    if (DeclType == type) {
        const ActualType = @field(T, decl_name);
        if (@hasDecl(ActualType, "__zig4py_property__")) {
            return ActualType.__zig4py_property__;
        }
    }
    return false;
}

/// Build properties for a given type
pub fn PropertiesBuilder(comptime T: type, comptime Parent: type, comptime class_infos: []const ClassInfo) type {
    const struct_info = @typeInfo(T).@"struct";
    const field_names = struct_info.field_names;
    const field_types = struct_info.field_types;

    return struct {
        // Pre-parsed source data for comptime source parsing (looked up from class_infos)
        const class_source: ?source_parser.ParsedSource = class_mod.lookupParsedSource(class_infos, T);
        const class_struct_name: ?[]const u8 = blk: {
            for (class_infos) |info| {
                if (info.zig_type == T) break :blk std.mem.span(info.name);
            }
            break :blk null;
        };
        // Check if struct has custom getter or setter
        pub fn hasCustomGetter(comptime field_name: []const u8) bool {
            return accessors.hasGetter(T, field_name);
        }

        pub fn hasCustomSetter(comptime field_name: []const u8) bool {
            return accessors.hasSetter(T, field_name);
        }

        // Count computed properties (get_X style)
        fn countComputedProperties() usize {
            @setEvalBranchQuota(std.math.maxInt(u32));
            const type_decls = @typeInfo(T).@"struct".decl_names;
            var count: usize = 0;
            for (type_decls) |decl_name| {
                if (accessors.isGetter(T, decl_name)) {
                    const prop_name = decl_name[4..];
                    var is_field = false;
                    for (field_names) |field_name| {
                        if (std.mem.eql(u8, field_name, prop_name)) {
                            is_field = true;
                            break;
                        }
                    }
                    if (!is_field) {
                        count += 1;
                    }
                }
            }
            return count;
        }

        // Count zig4py.property() declarations
        fn countZig4PyProperties() usize {
            @setEvalBranchQuota(std.math.maxInt(u32));
            const type_decls = @typeInfo(T).@"struct".decl_names;
            var count: usize = 0;
            for (type_decls) |decl_name| {
                if (isZig4PyPropertyDecl(T, decl_name)) {
                    count += 1;
                }
            }
            return count;
        }

        // Count public fields (excluding private fields starting with _ and Ref fields)
        fn countPublicFields() usize {
            var count: usize = 0;
            for (field_names, field_types) |field_name, FieldType| {
                if (isPrivateField(field_name)) continue;
                if (ref_mod.isRefType(FieldType)) continue;
                count += 1;
            }
            return count;
        }

        pub const public_fields_count = countPublicFields();
        pub const computed_props_count = countComputedProperties();
        pub const zig4py_props_count = countZig4PyProperties();
        pub const total_getset_count = public_fields_count + computed_props_count + zig4py_props_count + 1;

        /// Check if class is frozen
        pub fn isFrozen() bool {
            if (@hasDecl(T, "__frozen__")) {
                const FrozenType = @TypeOf(T.__frozen__);
                if (FrozenType == bool) {
                    return T.__frozen__;
                }
            }
            return false;
        }

        /// Get property docstring, falling back to source-parsed /// doc comment
        /// above the getter function (get_<prop_name>).
        pub fn getPropertyDoc(comptime prop_name: []const u8) ?[*:0]const u8 {
            const doc_name = prop_name ++ "__doc__";
            if (@hasDecl(T, doc_name)) {
                const DocType = @TypeOf(@field(T, doc_name));
                if (DocType != [*:0]const u8) {
                    @compileError(doc_name ++ " must be declared as [*:0]const u8");
                }
                return @field(T, doc_name);
            }
            // Fall back to source-parsed /// doc comment above get_<prop_name>
            if (class_source) |src| {
                if (class_struct_name) |sname| {
                    if (source_parser.getMethodDoc(src, sname, "get_" ++ prop_name)) |doc| {
                        return class_mod.comptimeStrZ(doc);
                    }
                }
            }
            return null;
        }

        pub var getset: [total_getset_count]py.PyGetSetDef = blk: {
            @setEvalBranchQuota(std.math.maxInt(u32));
            var gs: [total_getset_count]py.PyGetSetDef = undefined;

            // Field-based getters/setters (skip private fields starting with _ and Ref fields)
            var field_idx: usize = 0;
            for (field_names, field_types) |field_name, FieldType| {
                // Skip private fields
                if (isPrivateField(field_name)) continue;
                // Skip Ref fields - they are internal references, not Python properties
                if (ref_mod.isRefType(FieldType)) continue;

                gs[field_idx] = .{
                    .name = @ptrCast(field_name.ptr),
                    .get = @ptrCast(ft.locked(T, generateGetter(field_name, FieldType))),
                    .set = if (isFrozen()) null else @ptrCast(ft.locked(T, generateSetter(field_name, FieldType))),
                    .doc = getPropertyDoc(field_name),
                    .closure = null,
                };
                field_idx += 1;
            }

            // Computed properties (get_X/set_X style)
            var comp_idx: usize = public_fields_count;
            const type_decls = @typeInfo(T).@"struct".decl_names;
            for (type_decls) |decl_name| {
                if (accessors.isGetter(T, decl_name)) {
                    const prop_name = decl_name[4..];
                    var is_field = false;
                    for (field_names) |field_name| {
                        if (std.mem.eql(u8, field_name, prop_name)) {
                            is_field = true;
                            break;
                        }
                    }
                    if (!is_field) {
                        gs[comp_idx] = .{
                            .name = @ptrCast(prop_name.ptr),
                            .get = @ptrCast(ft.locked(T, generateComputedGetter(prop_name))),
                            .set = if (isFrozen()) null else @ptrCast(ft.locked(T, generateComputedSetter(prop_name))),
                            .doc = getPropertyDoc(prop_name),
                            .closure = null,
                        };
                        comp_idx += 1;
                    }
                }
            }

            // zig4py.property() declarations
            for (type_decls) |decl_name| {
                if (isZig4PyPropertyDecl(T, decl_name)) {
                    gs[comp_idx] = .{
                        .name = @ptrCast(decl_name.ptr),
                        .get = @ptrCast(ft.locked(T, generateZig4PyPropertyGetter(decl_name))),
                        .set = if (isFrozen()) null else @ptrCast(ft.locked(T, generateZig4PyPropertySetter(decl_name))),
                        .doc = getZig4PyPropertyDoc(decl_name),
                        .closure = null,
                    };
                    comp_idx += 1;
                }
            }

            // Sentinel
            gs[total_getset_count - 1] = .{
                .name = null,
                .get = null,
                .set = null,
                .doc = null,
                .closure = null,
            };

            break :blk gs;
        };

        /// Convert what a getter returned into a new Python reference. Unwraps
        /// `zig4py.Signature`, maps a returned error to an exception, and never
        /// returns null without an exception set.
        fn getterResult(comptime prop_name: []const u8, raw: anytype) ?*py.PyObject {
            const Conv = conversion.Converter(class_infos);
            const unwrapped = unwrapSignatureValue(@TypeOf(raw), raw);
            const py_result = if (@typeInfo(@TypeOf(unwrapped)) == .error_union) blk: {
                const value = unwrapped catch |err| {
                    if (py.PyErr_Occurred() == null) {
                        const msg = @errorName(err);
                        py.PyErr_SetString(errors_mod.mapWellKnownError(msg), msg.ptr);
                    }
                    return null;
                };
                break :blk Conv.toPy(@TypeOf(value), value);
            } else Conv.toPy(@TypeOf(unwrapped), unwrapped);
            if (py_result == null and py.PyErr_Occurred() == null) {
                py.PyErr_SetString(py.PyExc_TypeError(), "Cannot convert property '" ++ prop_name ++ "' to Python object");
            }
            return py_result;
        }

        fn generateGetter(comptime field_name: []const u8, comptime FieldType: type) *const fn (?*py.PyObject, ?*anyopaque) callconv(.c) ?*py.PyObject {
            if (comptime hasCustomGetter(field_name)) {
                return struct {
                    fn get(self_obj: ?*py.PyObject, closure: ?*anyopaque) callconv(.c) ?*py.PyObject {
                        _ = closure;
                        const self: *Parent.PyWrapper = @ptrCast(@alignCast(self_obj orelse return null));
                        const custom_getter = @field(T, "get_" ++ field_name);
                        return getterResult(field_name, custom_getter(self.getDataConst()));
                    }
                }.get;
            }
            return struct {
                fn get(self_obj: ?*py.PyObject, closure: ?*anyopaque) callconv(.c) ?*py.PyObject {
                    _ = closure;
                    const self: *Parent.PyWrapper = @ptrCast(@alignCast(self_obj orelse return null));
                    const value = @field(self.getDataConst().*, field_name);
                    const py_result = conversion.Converter(class_infos).toPy(FieldType, value);
                    // Ensure an exception is set if conversion failed
                    if (py_result == null and py.PyErr_Occurred() == null) {
                        py.PyErr_SetString(py.PyExc_TypeError(), "Cannot convert field '" ++ field_name ++ "' to Python object");
                    }
                    return py_result;
                }
            }.get;
        }

        fn generateSetter(comptime field_name: []const u8, comptime FieldType: type) *const fn (?*py.PyObject, ?*py.PyObject, ?*anyopaque) callconv(.c) c_int {
            if (comptime hasCustomSetter(field_name)) {
                return struct {
                    fn set(self_obj: ?*py.PyObject, value: ?*py.PyObject, closure: ?*anyopaque) callconv(.c) c_int {
                        _ = closure;
                        const self: *Parent.PyWrapper = @ptrCast(@alignCast(self_obj orelse return -1));
                        const py_value = value orelse {
                            py.PyErr_SetString(py.PyExc_AttributeError(), "Cannot delete attribute");
                            return -1;
                        };
                        const custom_setter = @field(T, "set_" ++ field_name);
                        const SetterType = @TypeOf(custom_setter);
                        const setter_info = @typeInfo(SetterType).@"fn";
                        const ValueType = setter_info.param_types[1].?;
                        const converted = conversion.Converter(class_infos).fromPy(ValueType, py_value) catch {
                            if (py.PyErr_Occurred() == null) {
                                py.PyErr_SetString(py.PyExc_TypeError(), "Failed to convert value for: " ++ field_name);
                            }
                            return -1;
                        };
                        const RetType = unwrapSignature(setter_info.return_type orelse void);
                        if (@typeInfo(RetType) == .error_union) {
                            custom_setter(self.getData(), converted) catch |err| {
                                if (py.PyErr_Occurred() == null) {
                                    const msg = @errorName(err);
                                    py.PyErr_SetString(py.PyExc_ValueError(), msg.ptr);
                                }
                                return -1;
                            };
                        } else if (@typeInfo(RetType) == .optional) {
                            if (custom_setter(self.getData(), converted) == null) {
                                if (py.PyErr_Occurred() == null) {
                                    py.PyErr_SetString(py.PyExc_ValueError(), "setter failed for: " ++ field_name);
                                }
                                return -1;
                            }
                        } else {
                            custom_setter(self.getData(), converted);
                        }
                        return 0;
                    }
                }.set;
            }
            return struct {
                fn set(self_obj: ?*py.PyObject, value: ?*py.PyObject, closure: ?*anyopaque) callconv(.c) c_int {
                    _ = closure;
                    const self: *Parent.PyWrapper = @ptrCast(@alignCast(self_obj orelse return -1));
                    const py_value = value orelse {
                        py.PyErr_SetString(py.PyExc_AttributeError(), "Cannot delete attribute");
                        return -1;
                    };
                    @field(self.getData().*, field_name) = conversion.Converter(class_infos).fromPy(FieldType, py_value) catch {
                        if (py.PyErr_Occurred() == null) {
                            py.PyErr_SetString(py.PyExc_TypeError(), "Failed to convert value for: " ++ field_name);
                        }
                        return -1;
                    };
                    return 0;
                }
            }.set;
        }

        fn generateComputedGetter(comptime prop_name: []const u8) *const fn (?*py.PyObject, ?*anyopaque) callconv(.c) ?*py.PyObject {
            const getter_name = "get_" ++ prop_name;
            return struct {
                fn get(self_obj: ?*py.PyObject, closure: ?*anyopaque) callconv(.c) ?*py.PyObject {
                    _ = closure;
                    const self: *Parent.PyWrapper = @ptrCast(@alignCast(self_obj orelse return null));
                    const getter = @field(T, getter_name);
                    return getterResult(prop_name, getter(self.getDataConst()));
                }
            }.get;
        }

        fn generateComputedSetter(comptime prop_name: []const u8) ?*const fn (?*py.PyObject, ?*py.PyObject, ?*anyopaque) callconv(.c) c_int {
            const setter_name = "set_" ++ prop_name;
            if (!accessors.hasSetter(T, prop_name)) {
                return null;
            }
            return struct {
                fn set(self_obj: ?*py.PyObject, value: ?*py.PyObject, closure: ?*anyopaque) callconv(.c) c_int {
                    _ = closure;
                    const self: *Parent.PyWrapper = @ptrCast(@alignCast(self_obj orelse return -1));
                    const py_value = value orelse {
                        py.PyErr_SetString(py.PyExc_AttributeError(), "Cannot delete property: " ++ prop_name);
                        return -1;
                    };
                    const setter = @field(T, setter_name);
                    const SetterType = @TypeOf(setter);
                    const setter_info = @typeInfo(SetterType).@"fn";
                    const ValueType = setter_info.param_types[1].?;
                    const converted = conversion.Converter(class_infos).fromPy(ValueType, py_value) catch {
                        if (py.PyErr_Occurred() == null) {
                            py.PyErr_SetString(py.PyExc_TypeError(), "Failed to convert value for property: " ++ prop_name);
                        }
                        return -1;
                    };
                    const RetType = unwrapSignature(setter_info.return_type orelse void);
                    if (@typeInfo(RetType) == .error_union) {
                        setter(self.getData(), converted) catch |err| {
                            if (py.PyErr_Occurred() == null) {
                                const msg = @errorName(err);
                                py.PyErr_SetString(py.PyExc_ValueError(), msg.ptr);
                            }
                            return -1;
                        };
                    } else if (@typeInfo(RetType) == .optional) {
                        if (setter(self.getData(), converted) == null) {
                            if (py.PyErr_Occurred() == null) {
                                py.PyErr_SetString(py.PyExc_ValueError(), "setter failed for property: " ++ prop_name);
                            }
                            return -1;
                        }
                    } else {
                        setter(self.getData(), converted);
                    }
                    return 0;
                }
            }.set;
        }

        /// Get docstring for a zig4py.property() declaration
        fn getZig4PyPropertyDoc(comptime prop_name: []const u8) ?[*:0]const u8 {
            const PropType = @field(T, prop_name);
            const ConfigType = PropType.config;
            if (@hasField(ConfigType, "doc")) {
                const doc_field = @field(ConfigType{}, "doc");
                return doc_field;
            }
            return null;
        }

        /// Generate getter for a zig4py.property() declaration
        fn generateZig4PyPropertyGetter(comptime prop_name: []const u8) *const fn (?*py.PyObject, ?*anyopaque) callconv(.c) ?*py.PyObject {
            const PropType = @field(T, prop_name);
            const ConfigType = PropType.config;

            if (!@hasField(ConfigType, "get")) {
                @compileError("zig4py.property '" ++ prop_name ++ "' must have a 'get' field");
            }

            return struct {
                fn get(self_obj: ?*py.PyObject, closure: ?*anyopaque) callconv(.c) ?*py.PyObject {
                    _ = closure;
                    const self: *Parent.PyWrapper = @ptrCast(@alignCast(self_obj orelse return null));
                    const config = ConfigType{};
                    const getter = config.get;
                    return getterResult(prop_name, getter(self.getDataConst()));
                }
            }.get;
        }

        /// Generate setter for a zig4py.property() declaration (or null if no setter)
        fn generateZig4PyPropertySetter(comptime prop_name: []const u8) ?*const fn (?*py.PyObject, ?*py.PyObject, ?*anyopaque) callconv(.c) c_int {
            const PropType = @field(T, prop_name);
            const ConfigType = PropType.config;

            if (!@hasField(ConfigType, "set")) {
                return null;
            }

            return struct {
                fn set(self_obj: ?*py.PyObject, value: ?*py.PyObject, closure: ?*anyopaque) callconv(.c) c_int {
                    _ = closure;
                    const self: *Parent.PyWrapper = @ptrCast(@alignCast(self_obj orelse return -1));
                    const py_value = value orelse {
                        py.PyErr_SetString(py.PyExc_AttributeError(), "Cannot delete property: " ++ prop_name);
                        return -1;
                    };
                    const config = ConfigType{};
                    const setter = config.set;
                    const SetterType = @TypeOf(setter);
                    const setter_info = @typeInfo(SetterType).@"fn";
                    const ValueType = setter_info.param_types[1].?;
                    const converted = conversion.Converter(class_infos).fromPy(ValueType, py_value) catch {
                        if (py.PyErr_Occurred() == null) {
                            py.PyErr_SetString(py.PyExc_TypeError(), "Failed to convert value for property: " ++ prop_name);
                        }
                        return -1;
                    };
                    const RetType = unwrapSignature(setter_info.return_type orelse void);
                    if (@typeInfo(RetType) == .error_union) {
                        setter(self.getData(), converted) catch |err| {
                            if (py.PyErr_Occurred() == null) {
                                const msg = @errorName(err);
                                py.PyErr_SetString(py.PyExc_ValueError(), msg.ptr);
                            }
                            return -1;
                        };
                    } else if (@typeInfo(RetType) == .optional) {
                        if (setter(self.getData(), converted) == null) {
                            if (py.PyErr_Occurred() == null) {
                                py.PyErr_SetString(py.PyExc_ValueError(), "setter failed for property: " ++ prop_name);
                            }
                            return -1;
                        }
                    } else {
                        setter(self.getData(), converted);
                    }
                    return 0;
                }
            }.set;
        }
    };
}

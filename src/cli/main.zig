const std = @import("std");
const version = @import("version");

const commands = @import("commands.zig");

pub fn main(init: std.process.Init) !void {
    const allocator = init.gpa;
    const ctx: commands.Ctx = .{ .gpa = allocator, .io = init.io, .environ = init.environ_map };

    const args = try init.minimal.args.toSlice(init.arena.allocator());

    if (args.len < 2) {
        printUsage();
        return;
    }

    const command = args[1];

    if (std.mem.eql(u8, command, "--version") or std.mem.eql(u8, command, "-V")) {
        printVersion();
        return;
    }

    if (std.mem.eql(u8, command, "--help") or std.mem.eql(u8, command, "-h")) {
        printUsage();
        return;
    }

    // Dispatch to command handlers
    const result = if (std.mem.eql(u8, command, "init"))
        commands.init(ctx, args[2..])
    else if (std.mem.eql(u8, command, "build"))
        commands.build(ctx, args[2..])
    else if (std.mem.eql(u8, command, "develop"))
        commands.develop(ctx, args[2..])
    else if (std.mem.eql(u8, command, "publish"))
        commands.publish(ctx, args[2..])
    else if (std.mem.eql(u8, command, "test"))
        commands.runTests(ctx, args[2..])
    else if (std.mem.eql(u8, command, "bench"))
        commands.runBench(ctx, args[2..])
    else {
        std.debug.print("Unknown command: {s}\n\n", .{command});
        printUsage();
        std.process.exit(1);
    };
    result catch |err| {
        switch (err) {
            error.BuildFailed,
            error.PyProjectNotFound,
            error.NoBuildZig,
            error.PythonNotFound,
            error.ZigNotFound,
            error.PipInstallFailed,
            error.DownloadFailed,
            error.ChecksumMissing,
            error.ChecksumMismatch,
            error.UnsupportedPython,
            error.HeadersNotFound,
            error.MissingProjectName,
            error.InvalidModuleName,
            error.DirectoryExists,
            error.UnknownOption,
            => {},
            else => std.debug.print("Error: {s}\n", .{@errorName(err)}),
        }
        std.process.exit(1);
    };
}

fn printVersion() void {
    std.debug.print("zig4py {s}\n", .{version.string});
}

fn printUsage() void {
    std.debug.print(
        \\zig4py {s} - Build and package Zig Python extensions
        \\
        \\Usage: zig4py <command> [options]
        \\
        \\Commands:
        \\  init          Create a new zig4py project
        \\  build         Build the extension module and create wheel
        \\  develop       Build and install in development mode
        \\  publish       Publish to PyPI
        \\  test          Run embedded tests
        \\  bench         Run embedded benchmarks
        \\
        \\Options:
        \\  -h, --help     Show this help message
        \\  -V, --version  Show version information
        \\
        \\Run 'zig4py <command> --help' for more information on a command.
        \\
    , .{version.string});
}

test {
    _ = @import("builder.zig");
    _ = @import("binfo.zig");
    _ = @import("target.zig");
    _ = @import("pyheaders.zig");
    _ = @import("toml.zig");
    _ = @import("metadata.zig");
    _ = @import("zip.zig");
    _ = @import("wheel.zig");
    _ = @import("project.zig");
    _ = @import("sys.zig");
}

const std = @import("std");
const fdup = @import("fdup");

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    var debug_allocator: std.heap.DebugAllocator(.{}) = .init;
    defer _ = debug_allocator.deinit();
    const allocator = debug_allocator.allocator();

    var args_iter = try init.minimal.args.iterateAllocator(allocator);
    defer args_iter.deinit();

    _ = args_iter.next();

    var target_dir: ?[]const u8 = null;
    while (args_iter.next()) |arg| {
        if (std.mem.eql(u8, arg, "--help") or std.mem.eql(u8, arg, "-h")) {
            printUsage(io);
            return;
        }
        if (target_dir == null) {
            target_dir = arg;
        }
    }

    const dir_path = target_dir orelse {
        printUsage(io);
        return;
    };

    const groups = fdup.findDuplicates(allocator, io, dir_path) catch |err| {
        std.debug.print("Error scanning '{s}': {}\n", .{ dir_path, err });
        return;
    };
    defer fdup.freeDuplicates(allocator, groups);

    if (groups.len == 0) {
        std.debug.print("No duplicate files found in '{s}'.\n", .{dir_path});
        return;
    }

    for (groups, 1..) |grp, idx| {
        std.debug.print("\n[Group {d}] Size: {d} bytes | SHA-256: {s}\n", .{
            idx,
            grp.size,
            grp.hex_hash[0..16],
        });
        for (grp.paths) |p| {
            std.debug.print("  - {s}\n", .{p});
        }
    }
}

fn printUsage(io: std.Io) void {
    _ = io;
    std.debug.print(
        \\Usage: fdup <directory>
        \\
        \\Find duplicate files in <directory> by comparing file size and SHA-256 hash.
        \\
    , .{});
}
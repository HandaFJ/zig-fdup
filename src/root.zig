const std = @import("std");
const mem = std.mem;
const crypto = std.crypto;

pub const DuplicateGroup = struct {
    size: u64,
    hex_hash: [64]u8,
    paths: [][]u8,

    pub fn deinit(self: *DuplicateGroup, allocator: mem.Allocator) void {
        for (self.paths) |p| {
            allocator.free(p);
        }
        allocator.free(self.paths);
    }
};

pub fn findDuplicates(
    allocator: mem.Allocator,
    io: std.Io,
    root_path: []const u8,
) ![]DuplicateGroup {
    var dir = try std.Io.Dir.cwd().openDir(io, root_path, .{ .iterate = true });
    defer dir.close(io);

    var size_groups: std.AutoHashMapUnmanaged(u64, std.ArrayListUnmanaged([]u8)) = .empty;
    defer {
        var it = size_groups.iterator();
        while (it.next()) |entry| {
            for (entry.value_ptr.items) |p| allocator.free(p);
            entry.value_ptr.deinit(allocator);
        }
        size_groups.deinit(allocator);
    }

    var iter = dir.iterate();
    while (try iter.next(io)) |entry| {
        if (entry.kind != .file) continue;

        const stat = try dir.statFile(io, entry.name, .{});
        if (stat.size == 0) continue;

        const full_path = try std.fs.path.join(allocator, &.{ root_path, entry.name });
        errdefer allocator.free(full_path);

        const gop = try size_groups.getOrPut(allocator, stat.size);
        if (!gop.found_existing) {
            gop.value_ptr.* = .empty;
        }
        try gop.value_ptr.append(allocator, full_path);
    }

    var results: std.ArrayListUnmanaged(DuplicateGroup) = .empty;
    errdefer {
        for (results.items) |*grp| grp.deinit(allocator);
        results.deinit(allocator);
    }

    var size_it = size_groups.iterator();
    while (size_it.next()) |entry| {
        if (entry.value_ptr.items.len < 2) continue;

        const file_size = entry.key_ptr.*;
        var hash_groups: std.StringHashMapUnmanaged(std.ArrayListUnmanaged([]u8)) = .empty;
        defer {
            var h_it = hash_groups.iterator();
            while (h_it.next()) |h_entry| {
                allocator.free(h_entry.key_ptr.*);
                for (h_entry.value_ptr.items) |p| allocator.free(p);
                h_entry.value_ptr.deinit(allocator);
            }
            hash_groups.deinit(allocator);
        }

        for (entry.value_ptr.items) |path| {
            const bytes = dir.readFileAlloc(io, std.fs.path.basename(path), allocator, .limited(64 * 1024 * 1024)) catch continue;
            defer allocator.free(bytes);

            const hex_fixed = computeSha256HexSlice(bytes);
            const hex_owned = try allocator.dupe(u8, &hex_fixed);

            const gop = try hash_groups.getOrPut(allocator, hex_owned);
            if (!gop.found_existing) {
                gop.value_ptr.* = .empty;
            } else {
                allocator.free(hex_owned);
            }

            const copied_path = try allocator.dupe(u8, path);
            try gop.value_ptr.append(allocator, copied_path);
        }

        var h_it = hash_groups.iterator();
        while (h_it.next()) |h_entry| {
            if (h_entry.value_ptr.items.len < 2) continue;

            var fixed_hex: [64]u8 = undefined;
            @memcpy(&fixed_hex, h_entry.key_ptr.*[0..64]);

            const owned_paths = try allocator.alloc([]u8, h_entry.value_ptr.items.len);
            for (h_entry.value_ptr.items, 0..) |p, idx| {
                owned_paths[idx] = try allocator.dupe(u8, p);
            }

            try results.append(allocator, .{
                .size = file_size,
                .hex_hash = fixed_hex,
                .paths = owned_paths,
            });
        }
    }

    return results.toOwnedSlice(allocator);
}

pub fn freeDuplicates(allocator: mem.Allocator, groups: []DuplicateGroup) void {
    for (groups) |*grp| {
        grp.deinit(allocator);
    }
    allocator.free(groups);
}

pub fn computeSha256HexSlice(bytes: []const u8) [64]u8 {
    var digest: [32]u8 = undefined;
    crypto.hash.sha2.Sha256.hash(bytes, &digest, .{});
    return std.fmt.bytesToHex(digest, .lower);
}

test "sha256 hex matches for identical content" {
    const h1 = computeSha256HexSlice("hello duplicate world");
    const h2 = computeSha256HexSlice("hello duplicate world");
    const h3 = computeSha256HexSlice("different content!!");

    try std.testing.expectEqualSlices(u8, &h1, &h2);
    try std.testing.expect(!std.mem.eql(u8, &h1, &h3));
}
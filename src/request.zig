const std = @import("std");

pub const Target = struct {
    path: []const u8,
    query: ?[]const u8,
};

pub const TargetError = error{
    InvalidTarget,
};

pub const DecodeError = error{
    InvalidPercentEncoding,
    OutputTooSmall,
};

pub const UserIdError = error{
    NotUserPath,
    InvalidUserId,
};

pub fn parseTarget(target: []const u8) TargetError!Target {
    if (target.len == 0 or target[0] != '/') {
        return error.InvalidTarget;
    }

    if (std.mem.indexOfScalar(u8, target, '#') != null) {
        return error.InvalidTarget;
    }

    const query_start = std.mem.indexOfScalar(u8, target, '?') orelse {
        return .{
            .path = target,
            .query = null,
        };
    };

    return .{
        .path = target[0..query_start],
        .query = target[query_start + 1 ..],
    };
}

pub fn findQueryParam(
    query: []const u8,
    wanted_key: []const u8,
) ?[]const u8 {
    var iterator = std.mem.splitScalar(u8, query, '&');

    while (iterator.next()) |part| {
        const equal_index = std.mem.indexOfScalar(u8, part, '=') orelse {
            if (std.mem.eql(u8, part, wanted_key)) {
                return "";
            }

            continue;
        };

        const key = part[0..equal_index];
        const value = part[equal_index + 1 ..];

        if (std.mem.eql(u8, key, wanted_key)) {
            return value;
        }
    }

    return null;
}

pub fn decodeComponent(output: []u8, input: []const u8) DecodeError![]u8 {
    if (output.len < input.len) {
        return error.OutputTooSmall;
    }

    var input_index: usize = 0;
    var output_index: usize = 0;

    while (input_index < input.len) {
        const current = input[input_index];

        if (current == '+') {
            output[output_index] = ' ';
            input_index += 1;
            output_index += 1;
            continue;
        }

        if (current == '%') {
            if (input_index + 2 >= input.len) {
                return error.InvalidPercentEncoding;
            }

            const high = hexValue(input[input_index + 1]) orelse {
                return error.InvalidPercentEncoding;
            };

            const low = hexValue(input[input_index + 2]) orelse {
                return error.InvalidPercentEncoding;
            };

            output[output_index] = high * 16 + low;

            input_index += 3;
            output_index += 1;
            continue;
        }

        output[output_index] = current;
        input_index += 1;
        output_index += 1;
    }
    return output[0..output_index];
}

pub fn parseUserId(path: []const u8) UserIdError!u64 {
    const prefix = "/users/";

    if (!std.mem.startsWith(u8, path, prefix)) {
        return error.NotUserPath;
    }

    const id_text = path[prefix.len..];

    if (id_text.len == 0) {
        return error.InvalidUserId;
    }

    if (std.mem.indexOfScalar(u8, id_text, '/') != null) {
        return error.InvalidUserId;
    }

    return std.fmt.parseInt(u64, id_text, 10) catch {
        return error.InvalidUserId;
    };
}

fn hexValue(bytes: u8) ?u8 {
    return switch (bytes) {
        '0'...'9' => bytes - '0',
        'a'...'f' => bytes - 'a' + 10,
        'A'...'F' => bytes - 'A' + 10,
        else => null,
    };
}

test "parse target without query" {
    const target = try parseTarget("/hello");

    try std.testing.expectEqualStrings("/hello", target.path);
    try std.testing.expect(target.query == null);
}

test "parse target with query" {
    const target = try parseTarget("/hello?name=Zig");

    try std.testing.expectEqualStrings("/hello", target.path);
    try std.testing.expectEqualStrings("name=Zig", target.query.?);
}

test "reject invalid target" {
    try std.testing.expectError(
        error.InvalidTarget,
        parseTarget("http://example.com/hello"),
    );
}

test "find query parameter" {
    const value = findQueryParam("name=Zig&age=10", "name");

    try std.testing.expectEqualStrings("Zig", value.?);
}

test "find query parameter with empty value" {
    const value = findQueryParam("name=", "name");

    try std.testing.expect(value != null);
    try std.testing.expectEqual(@as(usize, 0), value.?.len);
}

test "missing query parameter" {
    const value = findQueryParam("age=10", "name");

    try std.testing.expect(value == null);
}

test "decode percent encoded value" {
    var buffer: [64]u8 = undefined;

    const decoded = try decodeComponent(
        &buffer,
        "Hello%20Zig",
    );

    try std.testing.expectEqualStrings("Hello Zig", decoded);
}

test "decode plus as space" {
    var buffer: [64]u8 = undefined;

    const decoded = try decodeComponent(
        &buffer,
        "Hello+Zig",
    );

    try std.testing.expectEqualStrings("Hello Zig", decoded);
}

test "reject invalid percent encoding" {
    var buffer: [64]u8 = undefined;

    try std.testing.expectError(
        error.InvalidPercentEncoding,
        decodeComponent(&buffer, "Hello%2"),
    );

    try std.testing.expectError(
        error.InvalidPercentEncoding,
        decodeComponent(&buffer, "Hello%XZ"),
    );
}

test "parse user id" {
    try std.testing.expectEqual(
        @as(u64, 100),
        try parseUserId("/users/100"),
    );
}

test "reject invalid user id" {
    try std.testing.expectError(
        error.InvalidUserId,
        parseUserId("/users/abc"),
    );
}

test "reject empty user id" {
    try std.testing.expectError(
        error.InvalidUserId,
        parseUserId("/users/"),
    );
}

test "reject extra user path" {
    try std.testing.expectError(
        error.InvalidUserId,
        parseUserId("/users/100/profile"),
    );
}

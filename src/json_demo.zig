const std = @import("std");

const User = struct {
    id: u32,
    name: []const u8,
    active: bool,
};

test "json demo" {
    const user = User{
        .id = 1,
        .name = "Alice",
        .active = true,
    };

    var buffer: [1024]u8 = undefined;
    var writer: std.Io.Writer = .fixed(&buffer);

    try std.json.Stringify.value(user, .{}, &writer);

    const json_text = writer.buffered();

    std.debug.print("{s}\n", .{json_text});
}

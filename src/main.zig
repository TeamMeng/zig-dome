const std = @import("std");
const router = @import("router.zig");

const Io = std.Io;
const Stream = Io.net.Stream;
const http = std.http;
const Allocator = std.mem.Allocator;

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const io = init.io;

    const address = try std.Io.net.IpAddress.parse(
        "127.0.0.1",
        8080,
    );

    var listener = try address.listen(
        io,
        .{ .reuse_address = true },
    );

    defer listener.deinit(io);

    std.debug.print(
        "HTTP Server already start: 127.0.0.1:8080\n",
        .{},
    );

    while (true) {
        const stream = try listener.accept(io);

        handleConnection(io, stream, gpa);
    }
}

fn handleConnection(
    io: Io,
    stream: Stream,
    allocator: Allocator,
) void {
    defer stream.close(io);

    var read_buffer: [4096]u8 = undefined;
    var write_buffer: [4096]u8 = undefined;

    var stream_reader = stream.reader(io, &read_buffer);
    var stream_writer = stream.writer(io, &write_buffer);

    var http_server = std.http.Server.init(
        &stream_reader.interface,
        &stream_writer.interface,
    );

    var request = http_server.receiveHead() catch |err| {
        std.debug.print(
            "Read HTTP request failed: {s}\n",
            .{@errorName(err)},
        );
        return;
    };

    router.dispatch(&request, allocator) catch |err| {
        std.debug.print(
            "Failed to dispatch HTTP request: {s}\n",
            .{@errorName(err)},
        );
    };
}

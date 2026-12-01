const std = @import("std");

const Io = std.Io;
const Stream = Io.net.Stream;
const http = std.http;

pub fn main(init: std.process.Init) !void {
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

    std.debug.print(
        "Waiting client connecting...\n",
        .{},
    );

    while (true) {
        const stream = try listener.accept(io);

        handleConnection(io, stream) catch |err| {
            std.debug.print("handle client failed: {s}\n", .{
                @errorName(err),
            });
        };
    }
}

fn handleConnection(io: Io, stream: Stream) !void {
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

    std.debug.print("\n========== HTTP Request ==========\n", .{});

    std.debug.print(
        "Method: {s}\n",
        .{@tagName(request.head.method)},
    );

    std.debug.print(
        "Target: {s}\n",
        .{request.head.target},
    );

    std.debug.print(
        "Version: {s}\n",
        .{@tagName(request.head.version)},
    );

    std.debug.print("Headers: \n", .{});

    var headers = request.iterateHeaders();

    while (headers.next()) |header| {
        std.debug.print(
            "  {s}: {s}\n",
            .{ header.name, header.value },
        );
    }

    const body: []const u8 = switch (request.head.method) {
        .GET => blk: {
            if (std.mem.eql(u8, request.head.target, "/")) {
                break :blk "Welcome to Zig HTTP Server!";
            }

            if (std.mem.eql(u8, request.head.target, "/hello")) {
                break :blk "Hello from Zig Server!";
            }

            break :blk "Not Found";
        },
        else => "Method Not Allowed",
    };

    const status: http.Status = switch (request.head.method) {
        .GET => if (std.mem.eql(u8, request.head.target, "/") or
            std.mem.eql(u8, request.head.target, "/hello")) .ok else .not_found,
        else => .method_not_allowed,
    };

    const response_headers = [_]http.Header{
        .{
            .name = "content-type",
            .value = "text/plain; charset=utf-8",
        },
    };

    try request.respond(
        body,
        .{
            .status = status,
            .keep_alive = false,
            .extra_headers = &response_headers,
        },
    );

    std.debug.print(
        "Response status: {d}\n",
        .{@backingInt(status)},
    );
}

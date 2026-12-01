const std = @import("std");

const Io = std.Io;
const Stream = Io.net.Stream;
const http = std.http;

const Route = struct {
    method: std.http.Method,
    path: []const u8,
    body: []const u8,
};

const router = [_]Route{
    .{
        .method = .GET,
        .path = "/",
        .body = "Welcome to Zig HTTP Server!",
    },
    .{
        .method = .GET,
        .path = "/hello",
        .body = "Hello from Zig!",
    },
    .{
        .method = .GET,
        .path = "/health",
        .body = "Service is running normally.",
    },
    .{
        .method = .GET,
        .path = "/about",
        .body = "Zig 0.17.0 HTTP Server",
    },
};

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

    while (true) {
        const stream = try listener.accept(io);

        handleConnection(io, stream);
    }
}

fn handleConnection(io: Io, stream: Stream) void {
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

    dispathc(&request) catch |err| {
        std.debug.print(
            "Failed to dispatch HTTP request: {s}\n",
            .{@errorName(err)},
        );
    };
}

fn sendResponse(
    request: *std.http.Server.Request,
    status: std.http.Status,
    body: []const u8,
    allow: ?[]const u8,
) !void {
    const content_type: std.http.Header = .{
        .name = "content-type",
        .value = "text/plain; charset=utf-8",
    };

    if (allow) |allow_value| {
        const allow_header: std.http.Header = .{
            .name = "allow",
            .value = allow_value,
        };

        const headers = [_]std.http.Header{
            content_type,
            allow_header,
        };

        try request.respond(body, .{
            .status = status,
            .extra_headers = &headers,
            .keep_alive = false,
        });
    } else {
        const headers = [_]std.http.Header{
            content_type,
        };

        try request.respond(body, .{
            .status = status,
            .extra_headers = &headers,
            .keep_alive = false,
        });
    }
}

pub fn dispathc(request: *std.http.Server.Request) !void {
    // 去掉 query string，只比较 path
    const target = std.mem.sliceTo(request.head.target, '?');

    for (router) |route| {
        if (!std.mem.eql(u8, target, route.path)) {
            continue;
        }

        if (request.head.method == route.method) {
            return sendResponse(
                request,
                .ok,
                route.body,
                null,
            );
        }

        // 路径存在但方法不匹配：405 Method Not Allowed，并带上 Allow 头
        return sendResponse(
            request,
            .method_not_allowed,
            "405 Method Not Allowed",
            @tagName(route.method),
        );
    }

    // 没有任何路由匹配：必须回复 404，否则客户端只能看到连接被关闭
    return sendResponse(
        request,
        .not_found,
        "404 Not Found",
        null,
    );
}

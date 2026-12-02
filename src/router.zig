const std = @import("std");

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
    var path_exists = false;

    for (router) |route| {
        if (!std.mem.eql(
            u8,
            request.head.target,
            route.path,
        )) {
            continue;
        }

        path_exists = true;

        if (request.head.method == route.method) {
            return sendResponse(
                request,
                .ok,
                route.body,
                null,
            );
        }
    }

    if (path_exists) {
        return sendResponse(
            request,
            .method_not_allowed,
            "405 Method Not Allowed",
            "GET",
        );
    }

    return sendResponse(
        request,
        .not_found,
        "404 Not Found",
        null,
    );
}

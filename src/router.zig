const std = @import("std");
const Allocator = std.mem.Allocator;

const max_body_size: usize = 1024 * 1024;
const read_chunk_size: usize = 4096;

const content_type_header = std.http.Header{
    .name = "content-type",
    .value = "text/plain; charset=utf-8",
};

const Route = struct {
    method: std.http.Method,
    path: []const u8,
    body: []const u8,
};

const HelloResponse = struct {
    message: []const u8,
    version: []const u8,
};

const InfoResponse = struct {
    name: []const u8,
    version: []const u8,
    status: []const u8,
    description: []const u8,
};

const User = struct {
    id: u32,
    name: []const u8,
    active: bool,
};

const UserResponse = struct {
    users: []const User,
    total: usize,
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
    .{
        .method = .POST,
        .path = "/api/echo",
    },
};

pub fn dispatch(request: *std.http.Server.Request, allocator: Allocator) !void {
    const method = request.head.method;
    const path = request.head.target;

    if (std.mem.eql(u8, path, "/")) {
        if (method == .GET) {
            try sendResponse(
                request,
                .ok,
                "Welcome to Zig HTTP Server",
                null,
            );
        } else {
            try sendResponse(
                request,
                .method_not_allowed,
                "Method Not Allowed",
                "GET",
            );
        }
        return;
    }

    if (std.mem.eql(u8, path, "/hello")) {
        if (method == .GET) {
            try sendResponse(
                request,
                .ok,
                "Hello from Zig HTTP Server",
                null,
            );
        } else {
            try sendResponse(
                request,
                .method_not_allowed,
                "Method Not Allowed",
                "GET",
            );
        }
        return;
    }

    if (std.mem.eql(u8, path, "/health")) {
        if (method == .GET) {
            try sendResponse(
                request,
                .ok,
                "OK",
                null,
            );
        } else {
            try sendResponse(
                request,
                .method_not_allowed,
                "Method Not Allowed",
                "GET",
            );
        }
        return;
    }

    if (std.mem.eql(u8, path, "/about")) {
        if (method == .GET) {
            try sendResponse(
                request,
                .ok,
                "Zig version 0.17.0",
                null,
            );
        } else {
            try sendResponse(
                request,
                .method_not_allowed,
                "Method Not Allowed",
                "GET",
            );
        }
        return;
    }

    if (std.mem.eql(u8, path, "/api/hello")) {
        if (method == .GET) {
            try handleApiHello(request);
        } else {
            try sendResponse(
                request,
                .method_not_allowed,
                "Method Not Allowed",
                "GET",
            );
        }
        return;
    }

    if (std.mem.eql(u8, path, "/api/info")) {
        if (method == .GET) {
            try handleApiInfo(request);
        } else {
            try sendResponse(
                request,
                .method_not_allowed,
                "Method Not Allowed",
                "GET",
            );
        }
        return;
    }

    if (std.mem.eql(u8, path, "/api/users")) {
        if (method == .GET) {
            try handleApiUser(request);
        } else {
            try sendResponse(
                request,
                .method_not_allowed,
                "Method Not Allowed",
                "GET",
            );
        }
        return;
    }

    if (std.mem.eql(u8, path, "/api/echo")) {
        if (method == .POST) {
            try handlePost(request, allocator);
        } else {
            try sendResponse(
                request,
                .method_not_allowed,
                "Method Not Allowed",
                "POST",
            );
        }
        return;
    }

    try sendResponse(
        request,
        .not_found,
        "Not Found",
        null,
    );
}

fn sendResponse(
    request: *std.http.Server.Request,
    status: std.http.Status,
    body: []const u8,
    allow: ?[]const u8,
) !void {
    if (allow) |allow_value| {
        const allow_header: std.http.Header = .{
            .name = "allow",
            .value = allow_value,
        };

        const headers = [_]std.http.Header{
            content_type_header,
            allow_header,
        };

        try request.respond(body, .{
            .status = status,
            .extra_headers = &headers,
            .keep_alive = false,
        });
    } else {
        const headers = [_]std.http.Header{
            content_type_header,
        };

        try request.respond(body, .{
            .status = status,
            .extra_headers = &headers,
            .keep_alive = false,
        });
    }
}

fn sendJsonResponse(
    request: *std.http.Server.Request,
    value: anytype,
) !void {
    var buffer: [4096]u8 = undefined;
    var writer: std.Io.Writer = .fixed(&buffer);

    try std.json.Stringify.value(value, .{}, &writer);

    const body = writer.buffered();

    const headers = [_]std.http.Header{
        .{
            .name = "Content-type",
            .value = "application/json; charset=utf-8",
        },
    };

    try request.respond(
        body,
        .{
            .status = .ok,
            .extra_headers = &headers,
            .keep_alive = false,
        },
    );
}

fn handleApiHello(
    request: *std.http.Server.Request,
) !void {
    const response = HelloResponse{
        .message = "Hello from Zig",
        .version = "0.17.0",
    };

    try sendJsonResponse(request, response);
}

fn handleApiInfo(
    request: *std.http.Server.Request,
) !void {
    const response = InfoResponse{
        .name = "Zig Http Server",
        .version = "0.17.0",
        .status = "running",
        .description = "A lightweight Http Server Written in Zig",
    };

    try sendJsonResponse(request, response);
}

fn handleApiUser(
    request: *std.http.Server.Request,
) !void {
    const users = [_]User{
        .{
            .id = 1,
            .name = "Alice",
            .active = true,
        },
        .{
            .id = 2,
            .name = "Bob",
            .active = false,
        },
        .{
            .id = 3,
            .name = "Charlie",
            .active = true,
        },
    };

    const response = UserResponse{
        .users = users[0..],
        .total = users.len,
    };

    try sendJsonResponse(request, response);
}

fn handlePost(
    request: *std.http.Server.Request,
    allocator: Allocator,
) !void {
    var body_buffer: [read_chunk_size]u8 = undefined;

    var body_reader = try request.readerExpectContinue(
        &body_buffer,
    );

    var body = std.ArrayList(u8).empty;
    defer body.deinit(allocator);

    var chunk: [read_chunk_size]u8 = undefined;

    while (true) {
        const n = try body_reader.readSliceShort(&chunk);

        if (n == 0) {
            break;
        }

        if (n > max_body_size - body.items.len) {
            try request.respond(
                "Request body is too large",
                .{
                    .status = .payload_too_large,
                    .extra_headers = &.{content_type_header},
                },
            );
            return;
        }

        try body.appendSlice(
            allocator,
            chunk[0..n],
        );
    }

    try request.respond(
        body.items,
        .{
            .status = .ok,
            .extra_headers = &.{content_type_header},
        },
    );
}

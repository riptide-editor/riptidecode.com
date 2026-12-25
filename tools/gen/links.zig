//! The links of a page: those to other pages as Zine wants them, those to
//! other files of RIPTIDE's repository as addresses on GitHub. From Skein's
//! site/gen/portable.zig and links.zig (chasingdaylight/skein@63ab69d).

const std = @import("std");
const pages_txt = @import("pages.zig");

const Page = pages_txt.Page;

pub const Context = struct {
    arena: std.mem.Allocator,
    pages: []const Page,
    /// `OWNER/NAME` of RIPTIDE's repository on GitHub.
    repository: []const u8,
    /// The files linked that are not pages, which must exist.
    files: std.ArrayList(File) = .empty,

    pub const File = struct { from: []const u8, path: []const u8 };
};

pub const Error = error{OutOfMemory} || std.Io.Writer.Error;

/// `text`, a line of `page`, with its relative links resolved; code spans
/// are left alone.
pub fn writeInline(w: *std.Io.Writer, context: *Context, page: Page, text: []const u8) Error!void {
    var in_code = false;
    var i: usize = 0;
    while (i < text.len) {
        if (text[i] == '`') in_code = !in_code;
        if (!in_code and std.mem.startsWith(u8, text[i..], "](")) {
            if (std.mem.findScalarPos(u8, text, i, ')')) |close| {
                const target = text[i + 2 .. close];
                if (isRelative(target)) {
                    try w.writeAll("](");
                    try writeTarget(w, context, page, target);
                    try w.writeByte(')');
                    i = close + 1;
                    continue;
                }
            }
        }
        try w.writeByte(text[i]);
        i += 1;
    }
}

fn writeTarget(w: *std.Io.Writer, context: *Context, page: Page, target: []const u8) Error!void {
    const hash = std.mem.findScalar(u8, target, '#');
    const path = try join(context.arena, page.dir(), target[0 .. hash orelse target.len]);
    const anchor = if (hash) |h| target[h + 1 ..] else null;
    for (context.pages) |other| {
        if (!std.mem.eql(u8, other.source, path)) continue;
        // SuperMD takes no empty path, but `/` is the site's root
        if (other.isHome()) {
            try w.writeByte('/');
            if (anchor) |id| try w.print("#{s}", .{id});
            return;
        }
        // Zine checks that the page has the anchor
        try w.print("$link.page('{s}')", .{other.place});
        if (anchor) |id| try w.print(".ref('{s}')", .{id});
        return;
    }
    try context.files.append(context.arena, .{ .from = page.source, .path = path });
    try w.print("https://github.com/{s}/blob/main/{s}", .{ context.repository, path });
    if (anchor) |id| try w.print("#{s}", .{id});
}

/// Whether a link's target is a path relative to the page.
pub fn isRelative(target: []const u8) bool {
    if (target.len == 0 or target[0] == '/' or target[0] == '#') return false;
    return std.mem.find(u8, target, "://") == null and !std.mem.startsWith(u8, target, "mailto:");
}

/// `path` relative to the directory `dir`, with `.` and `..` resolved.
pub fn join(arena: std.mem.Allocator, dir: []const u8, path: []const u8) error{OutOfMemory}![]const u8 {
    var parts: std.ArrayList([]const u8) = .empty;
    for ([_][]const u8{ dir, path }) |piece| {
        var segments = std.mem.tokenizeScalar(u8, piece, '/');
        while (segments.next()) |segment| {
            if (std.mem.eql(u8, segment, ".")) continue;
            if (std.mem.eql(u8, segment, "..")) {
                _ = parts.pop();
                continue;
            }
            try parts.append(arena, segment);
        }
    }
    return std.mem.join(arena, "/", parts.items);
}

/// The id a heading gets on GitHub: lower case, spaces to hyphens,
/// punctuation dropped.
pub fn writeAnchor(w: *std.Io.Writer, heading: []const u8) std.Io.Writer.Error!void {
    for (heading) |c| {
        if (std.ascii.isAlphanumeric(c) or c == '_' or c == '-') {
            try w.writeByte(std.ascii.toLower(c));
        } else if (c == ' ') {
            try w.writeByte('-');
        }
    }
}

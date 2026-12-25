//! riptide-site-gen DIR OWNER/NAME
//!
//! Turns the pages of a RIPTIDE checkout (DIR) that pages.txt lists into
//! what Zine builds, `site/content/*.smd`, and writes
//! `site/assets/search.json` for the search. OWNER/NAME is where RIPTIDE's
//! repository is on GitHub. Fails when a page links to a file that is not
//! there. Runs in the root of this repository.

const std = @import("std");
const links = @import("links.zig");
const pages_txt = @import("pages.zig");
const plain = @import("plain.zig");
const smd = @import("smd.zig");

const usage = "usage: riptide-site-gen DIR OWNER/NAME\n";
const content_dir = "site/content";

/// A section of a page as site/assets/site.js reads it.
const Entry = struct { page: []const u8, title: []const u8, url: []const u8, text: []const u8 };

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    var arena_state: std.heap.ArenaAllocator = .init(init.gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    const args = try init.minimal.args.toSlice(arena);
    if (args.len != 3) {
        try std.Io.File.stderr().writeStreamingAll(io, usage);
        std.process.exit(2);
    }
    const riptide = args[1];
    const cwd = std.Io.Dir.cwd();

    const pages = try pages_txt.parse(arena, try cwd.readFileAlloc(io, "pages.txt", arena, .limited(1 << 16)));
    for (pages) |*page| {
        const path = try arena.print("{s}/{s}", .{ riptide, page.source });
        const raw = cwd.readFileAlloc(io, path, arena, .limited(1 << 24)) catch |err| {
            std.debug.print("error: {s}: {t}; -Driptide=DIR names a checkout of RIPTIDE\n", .{ path, err });
            std.process.exit(1);
        };
        page.setText(try std.mem.replaceOwned(u8, arena, raw, "\r\n", "\n"));
    }

    try cwd.deleteTree(io, content_dir);
    const commit = try git(arena, io, riptide, &.{ "rev-parse", "--short=7", "HEAD" });
    const version = try arena.print("Built from RIPTIDE at {s}", .{commit});

    var context: links.Context = .{ .arena = arena, .pages = pages, .repository = args[2] };
    var entries: std.ArrayList(Entry) = .empty;
    for (pages) |page| {
        const date = try git(arena, io, riptide, &.{ "log", "-1", "--format=%cI", "--", page.source });
        if (date.len < 19) return error.PageWithoutHistory;
        const rendered = try smd.render(&context, page, date[0..19], version);
        const name = if (page.isHome()) "index" else page.place;
        try write(io, arena, try arena.print("{s}/{s}.smd", .{ content_dir, name }), rendered.text);
        for (rendered.sections) |section| {
            var url: std.Io.Writer.Allocating = .init(arena);
            try pages_txt.writeAddress(&url.writer, page);
            if (section.id.len > 0) try url.writer.print("#{s}", .{section.id});
            const text = try plain.text(arena, section.text.items);
            try entries.append(arena, .{
                .page = page.nav,
                .title = section.title,
                .url = url.written(),
                .text = try std.mem.replaceOwned(u8, arena, text, "`", ""),
            });
        }
    }
    try write(io, arena, "site/assets/search.json", try std.json.Stringify.valueAlloc(arena, entries.items, .{}));

    var missing: usize = 0;
    for (context.files.items) |file| {
        cwd.access(io, try arena.print("{s}/{s}", .{ riptide, file.path }), .{}) catch {
            std.debug.print("error: {s} links to {s}, which is not there\n", .{ file.from, file.path });
            missing += 1;
        };
    }
    if (missing > 0) std.process.exit(1);
}

fn write(io: std.Io, arena: std.mem.Allocator, path: []const u8, data: []const u8) !void {
    const slash = std.mem.findScalarLast(u8, path, '/') orelse 0;
    try std.Io.Dir.cwd().createDirPath(io, try arena.dupe(u8, path[0..slash]));
    try std.Io.Dir.cwd().writeFile(io, .{ .sub_path = path, .data = data });
}

fn git(arena: std.mem.Allocator, io: std.Io, repository: []const u8, args: []const []const u8) ![]const u8 {
    const result = try std.process.run(arena, io, .{
        .argv = try std.mem.concat(arena, []const u8, &.{ &.{"git"}, args }),
        .cwd = .{ .path = repository },
        .stdout_limit = .limited(1 << 10),
    });
    if (!result.term.success()) {
        std.debug.print("error: git: {s}\n", .{result.stderr});
        return error.GitFailed;
    }
    return std.mem.trim(u8, result.stdout, " \r\n");
}

//! A page as Zine reads it (SuperMD): Ziggy front matter, headings with the
//! ids they have on GitHub, resolved links, and images and code that Zine
//! does not highlight as finished HTML. From Skein's site/gen/smd.zig
//! (chasingdaylight/skein@63ab69d).

const std = @import("std");
const fence = @import("fence.zig");
const links = @import("links.zig");
const pages_txt = @import("pages.zig");
const plain = @import("plain.zig");

const Page = pages_txt.Page;

/// A heading and the text under it, for the search.
pub const Section = struct {
    title: []const u8,
    /// Empty for what stands above the first heading.
    id: []const u8,
    /// Its Markdown, without the code blocks.
    text: std.ArrayList(u8) = .empty,
};

pub const Rendered = struct { text: []const u8, sections: []const Section };

pub const Error = links.Error;

/// What Zine highlights as RIPTIDE's documents use it.
const highlighted = [_][]const u8{ "c", "zig" };

/// `date` is `YYYY-MM-DDTHH:MM:SS`; `version` is what the footer shows.
/// Allocated from the context's arena.
pub fn render(context: *links.Context, page: Page, date: []const u8, version: []const u8) Error!Rendered {
    const arena = context.arena;
    var out: std.Io.Writer.Allocating = .init(arena);
    const w = &out.writer;
    try frontMatter(w, context, page, date, version);

    var sections: std.ArrayList(Section) = .empty;
    try sections.append(arena, .{ .title = page.title, .id = "" });
    var ids: std.StringHashMapUnmanaged(void) = .empty;
    var state: fence.Fence = .{};
    var code: std.ArrayList(u8) = .empty;
    var lang: []const u8 = "";
    // the indent of a fence in a list
    var lead: usize = 0;
    var in_comment = false;

    var lines = std.mem.splitScalar(u8, page.body, '\n');
    while (lines.next()) |line| {
        const text = std.mem.trimStart(u8, line, " ");
        const step = state.step(text);
        if (step == .outside) {
            // an HTML comment is for the reader of the source
            if (std.mem.startsWith(u8, text, "<!--")) in_comment = true;
            if (in_comment) {
                in_comment = std.mem.find(u8, text, "-->") == null;
                continue;
            }
            if (headingLevel(line)) |level| {
                const words_md = std.mem.trim(u8, line[level..], " ");
                const words = try std.mem.replaceOwned(u8, arena, try plain.text(arena, words_md), "`", "");
                const id = try uniqueId(arena, &ids, words);
                try sections.append(arena, .{ .title = words, .id = id });
                try w.print("{s} [", .{line[0..level]});
                try links.writeInline(w, context, page, words_md);
                try w.print("]($section.id('{s}'))\n", .{id});
                continue;
            }
            if (try image(context, page, text)) |html| {
                try rawHtml(arena, w, 0, html);
                continue;
            }
            try links.writeInline(w, context, page, line);
            try w.writeByte('\n');
            const section = &sections.items[sections.items.len - 1];
            try section.text.appendSlice(arena, line);
            try section.text.append(arena, '\n');
            continue;
        }
        if (step == .open) {
            lang = std.mem.trim(u8, text, "`~ ");
            lead = line.len - text.len;
            code.clearRetainingCapacity();
        }
        if (isHighlighted(lang)) {
            try w.print("{s}\n", .{line});
        } else if (step == .inside) {
            try code.appendSlice(arena, line[@min(lead, line.len - text.len)..]);
            try code.append(arena, '\n');
        } else if (step == .close) {
            var block: std.Io.Writer.Allocating = .init(arena);
            try block.writer.writeAll("<pre><code>");
            try escaped(&block.writer, std.mem.trimEnd(u8, code.items, "\n"));
            try block.writer.writeAll("</code></pre>");
            try rawHtml(arena, w, lead, block.written());
        }
    }
    return .{ .text = out.written(), .sections = sections.items };
}

fn isHighlighted(lang: []const u8) bool {
    for (highlighted) |known| {
        if (std.mem.eql(u8, known, lang)) return true;
    }
    return false;
}

// a line that is an image alone, `![words](docs/images/a.png)`, as HTML: the
// build copies RIPTIDE's docs/ to the same place on the site
fn image(context: *links.Context, page: Page, line: []const u8) Error!?[]const u8 {
    if (!std.mem.startsWith(u8, line, "![") or !std.mem.endsWith(u8, line, ")")) return null;
    const middle = std.mem.findLast(u8, line, "](") orelse return null;
    const target = line[middle + 2 .. line.len - 1];
    if (!links.isRelative(target)) return null;
    const path = try links.join(context.arena, page.dir(), target);
    try context.files.append(context.arena, .{ .from = page.source, .path = path });
    var out: std.Io.Writer.Allocating = .init(context.arena);
    try out.writer.print("<p><a href=\"/{s}\"><img src=\"/{s}\" alt=\"", .{ path, path });
    try escaped(&out.writer, line[2..middle]);
    try out.writer.writeAll("\"></a></p>");
    return out.written();
}

// HTML as SuperMD takes it: in a `=html` fence longer than any run of
// backquotes inside, each line after `lead` spaces
fn rawHtml(arena: std.mem.Allocator, w: *std.Io.Writer, lead: usize, html: []const u8) Error!void {
    var longest: usize = 0;
    var run: usize = 0;
    for (html) |c| {
        run = if (c == '`') run + 1 else 0;
        longest = @max(longest, run);
    }
    const marks = try arena.alloc(u8, @max(3, longest + 1));
    @memset(marks, '`');
    try w.splatByteAll(' ', lead);
    try w.print("{s}=html\n", .{marks});
    var lines = std.mem.splitScalar(u8, html, '\n');
    while (lines.next()) |line| {
        try w.splatByteAll(' ', lead);
        try w.print("{s}\n", .{line});
    }
    try w.splatByteAll(' ', lead);
    try w.print("{s}\n", .{marks});
}

/// The depth of an ATX heading line, or null.
pub fn headingLevel(line: []const u8) ?usize {
    var n: usize = 0;
    while (n < line.len and line[n] == '#') n += 1;
    if (n == 0 or n > 6 or n >= line.len or line[n] != ' ') return null;
    return n;
}

// the GitHub id of a heading, made unique within the page
fn uniqueId(arena: std.mem.Allocator, ids: *std.StringHashMapUnmanaged(void), words: []const u8) Error![]const u8 {
    var buffer: std.Io.Writer.Allocating = .init(arena);
    try links.writeAnchor(&buffer.writer, words);
    var id: []const u8 = buffer.written();
    var n: usize = 0;
    while (ids.contains(id)) {
        n += 1;
        id = try arena.print("{s}-{d}", .{ buffer.written(), n });
    }
    try ids.put(arena, id, {});
    return id;
}

fn frontMatter(w: *std.Io.Writer, context: *links.Context, page: Page, date: []const u8, version: []const u8) Error!void {
    var nav: std.Io.Writer.Allocating = .init(context.arena);
    for (context.pages) |other| {
        try nav.writer.writeAll("<a href=\"");
        try pages_txt.writeAddress(&nav.writer, other);
        try nav.writer.writeAll(if (std.mem.eql(u8, other.source, page.source)) "\" aria-current=\"page\">" else "\">");
        try escaped(&nav.writer, other.nav);
        try nav.writer.writeAll("</a>\n");
    }
    const head_title = if (page.isHome()) "RIPTIDE" else try context.arena.print("{s} · RIPTIDE", .{page.nav});
    const markdown = try context.arena.print("/{s}", .{page.source});
    const github = try context.arena.print("https://github.com/{s}", .{context.repository});
    const source = try context.arena.print("{s}/blob/main/{s}", .{ github, page.source });

    try w.writeAll("---\n.title = ");
    try ziggyString(w, page.title);
    try w.print(",\n.date = .date(\"{s}\"),\n.layout = \"{s}\",\n.custom = {{", .{
        date,
        if (page.isHome()) "home.shtml" else "page.shtml",
    });
    for ([_][2][]const u8{
        .{ "head_title", head_title },
        .{ "nav", nav.written() },
        .{ "markdown", markdown },
        .{ "github", github },
        .{ "source", source },
        .{ "version", version },
    }, 0..) |field, i| {
        try w.print("{s} \"{s}\": ", .{ if (i > 0) "," else "", field[0] });
        try ziggyString(w, field[1]);
    }
    try w.writeAll(" },\n---\n");
}

fn ziggyString(w: *std.Io.Writer, text: []const u8) std.Io.Writer.Error!void {
    try w.writeByte('"');
    for (text) |c| {
        switch (c) {
            '"' => try w.writeAll("\\\""),
            '\\' => try w.writeAll("\\\\"),
            '\n' => try w.writeAll("\\n"),
            else => try w.writeByte(c),
        }
    }
    try w.writeByte('"');
}

fn escaped(w: *std.Io.Writer, text: []const u8) std.Io.Writer.Error!void {
    for (text) |c| {
        switch (c) {
            '&' => try w.writeAll("&amp;"),
            '<' => try w.writeAll("&lt;"),
            '>' => try w.writeAll("&gt;"),
            '"' => try w.writeAll("&quot;"),
            else => try w.writeByte(c),
        }
    }
}

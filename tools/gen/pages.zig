//! The pages of the site (pages.txt): Markdown files of RIPTIDE's
//! repository, each with a place on the site.

const std = @import("std");

pub const Page = struct {
    /// The file in RIPTIDE's repository: `docs/guide.md`.
    source: []const u8,
    /// Where the page is on the site: `guide`; empty for the home page.
    place: []const u8,
    /// Its name in the menu.
    nav: []const u8,
    /// The first heading.
    title: []const u8 = "",
    /// The text after the title, with LF line ends.
    body: []const u8 = "",

    pub fn isHome(self: Page) bool {
        return self.place.len == 0;
    }

    /// The directory of the file: `docs` for `docs/guide.md`.
    pub fn dir(self: Page) []const u8 {
        const slash = std.mem.findScalarLast(u8, self.source, '/') orelse return "";
        return self.source[0..slash];
    }

    /// The page's title and body from its file's text.
    pub fn setText(self: *Page, text: []const u8) void {
        self.title = self.nav;
        self.body = text;
        if (!std.mem.startsWith(u8, text, "# ")) return;
        const end = std.mem.findScalar(u8, text, '\n') orelse text.len;
        self.title = std.mem.trim(u8, text[2..end], " ");
        self.body = std.mem.trimStart(u8, text[end..], "\n");
    }
};

pub const ParseError = error{ OutOfMemory, IncompleteLine };

/// Each line is `SOURCE PLACE NAME`; `#` starts a comment line. The pages
/// have no text yet. Allocated from `arena`.
pub fn parse(arena: std.mem.Allocator, text: []const u8) ParseError![]Page {
    var pages: std.ArrayList(Page) = .empty;
    var lines = std.mem.splitScalar(u8, text, '\n');
    while (lines.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \r");
        if (line.len == 0 or line[0] == '#') continue;
        const first = std.mem.findScalar(u8, line, ' ') orelse return error.IncompleteLine;
        const second = std.mem.findScalarPos(u8, line, first + 1, ' ') orelse return error.IncompleteLine;
        try pages.append(arena, .{
            .source = line[0..first],
            .place = std.mem.trim(u8, line[first + 1 .. second], "/"),
            .nav = std.mem.trim(u8, line[second..], " "),
        });
    }
    return pages.items;
}

/// The page's address from the root of the site: `/guide/`.
pub fn writeAddress(w: *std.Io.Writer, page: Page) std.Io.Writer.Error!void {
    try w.writeByte('/');
    if (!page.isHome()) try w.print("{s}/", .{page.place});
}

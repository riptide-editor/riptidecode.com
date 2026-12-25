//! The list of pages, and a page's title and body.

const std = @import("std");
const testing = std.testing;

const pages_txt = @import("../pages.zig");

test "pages.txt gives each page its source, place and name" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    const pages = try pages_txt.parse(arena.allocator(), "# a comment\nreadme.md / Overview\n\ndocs/guide.md guide The guide\n");
    try testing.expectEqual(2, pages.len);
    try testing.expect(pages[0].isHome());
    try testing.expectEqualStrings("docs/guide.md", pages[1].source);
    try testing.expectEqualStrings("guide", pages[1].place);
    try testing.expectEqualStrings("The guide", pages[1].nav);
    try testing.expectError(error.IncompleteLine, pages_txt.parse(arena.allocator(), "docs/guide.md guide\n"));
}

test "a page's first heading is its title" {
    var page: pages_txt.Page = .{ .source = "docs/forms.md", .place = "forms", .nav = "Forms" };
    page.setText("# Forms of RIPTIDE\n\nText.\n");
    try testing.expectEqualStrings("Forms of RIPTIDE", page.title);
    try testing.expectEqualStrings("Text.\n", page.body);
    page.setText("Text.\n");
    try testing.expectEqualStrings("Forms", page.title);
    try testing.expectEqualStrings("Text.\n", page.body);
}

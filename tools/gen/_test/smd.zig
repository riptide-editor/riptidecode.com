//! A page as SuperMD: links, headings, code, images, comments.

const std = @import("std");
const testing = std.testing;

const links = @import("../links.zig");
const pages_txt = @import("../pages.zig");
const smd = @import("../smd.zig");

const pages = [_]pages_txt.Page{
    .{ .source = "readme.md", .place = "", .nav = "Overview" },
    .{ .source = "docs/guide.md", .place = "guide", .nav = "Guide" },
    .{ .source = "docs/forms.md", .place = "forms", .nav = "Forms" },
};

fn expectBody(expected: []const u8, index: usize, text: []const u8) !void {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    var context: links.Context = .{ .arena = arena.allocator(), .pages = &pages, .repository = "owner/riptide" };
    var page = pages[index];
    page.setText(text);
    const rendered = try smd.render(&context, page, "2026-12-25T00:00:00", "at 1234567");
    const front = "\n---\n";
    const start = std.mem.find(u8, rendered.text, front) orelse return error.NoFrontMatter;
    try testing.expectEqualStrings(expected, std.mem.trimEnd(u8, rendered.text[start + front.len ..], "\n"));
}

test "links to pages, to the home page, to files of the repository and to the web" {
    try expectBody(
        "[forms]($link.page('forms').ref('events')), [home](/#state), [an example](https://github.com/owner/riptide/blob/main/examples/hello), " ++
            "[here](#keys), [there](https://example.com/), `[code](forms.md)`.",
        1,
        "# The guide\n\n[forms](forms.md#events), [home](../readme.md#state), [an example](../examples/hello), " ++
            "[here](#keys), [there](https://example.com/), `[code](forms.md)`.\n",
    );
}

test "headings get the ids they have on GitHub, each once" {
    try expectBody(
        "## [Keys and `commands`]($section.id('keys-and-commands'))\n### [Keys, and commands]($section.id('keys-and-commands-1'))",
        1,
        "# The guide\n\n## Keys and `commands`\n### Keys, and commands\n",
    );
}

test "code that Zine highlights stays, other code is HTML at its indent" {
    try expectBody("```zig\nconst a = b < c;\n```", 1, "# G\n\n```zig\nconst a = b < c;\n```\n");
    try expectBody(
        "- item\n\n  ```=html\n  <pre><code>a &lt; b\n    c</code></pre>\n  ```",
        1,
        "# G\n\n- item\n\n  ```text\n  a < b\n    c\n  ```\n",
    );
}

test "an image alone on its line is HTML, a comment is left out" {
    try expectBody(
        "```=html\n<p><a href=\"/docs/images/a.png\"><img src=\"/docs/images/a.png\" alt=\"RIPTIDE's &quot;window&quot;\"></a></p>\n```\n\nText.",
        0,
        "# RIPTIDE\n\n![RIPTIDE's \"window\"](docs/images/a.png)\n\n<!-- a note\nto the reader -->\nText.\n",
    );
}

test "the sections for the search have their text and no code" {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    var context: links.Context = .{ .arena = arena.allocator(), .pages = &pages, .repository = "owner/riptide" };
    var page = pages[1];
    page.setText("# The guide\n\nAbove.\n\n## Keys\n\nBelow.\n\n```zig\ncode\n```\n");
    const sections = (try smd.render(&context, page, "2026-12-25T00:00:00", "")).sections;
    try testing.expectEqual(2, sections.len);
    try testing.expectEqualStrings("The guide", sections[0].title);
    try testing.expectEqualStrings("Above.\n\n", sections[0].text.items);
    try testing.expectEqualStrings("keys", sections[1].id);
    try testing.expectEqualStrings("Below.\n\n\n", std.mem.trimStart(u8, sections[1].text.items, "\n"));
}

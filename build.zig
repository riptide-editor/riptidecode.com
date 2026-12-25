//! The website: `tools/gen` turns the pages of a RIPTIDE checkout into what
//! Zine builds, and Zine writes the site.
//!
//!   zig build -Driptide=DIR          the site in zig-out/public
//!   zig build serve -Driptide=DIR    Zine's live server
//!   zig build test                   the generator's tests

// cspell:ignore llms

const std = @import("std");
const zine = @import("zine");

/// Where RIPTIDE's repository is on GitHub, `OWNER/NAME`.
const repository = std.mem.trim(u8, @embedFile("riptide.txt"), " \r\n");

pub fn build(b: *std.Build) !void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const riptide = b.option([]const u8, "riptide", "The checkout of RIPTIDE whose pages are taken (default: ../riptide)") orelse "../riptide";

    const gen_exe = b.addExecutable(.{
        .name = "riptide-site-gen",
        .root_module = b.createModule(.{
            .root_source_file = b.path("tools/gen/main.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    const gen = b.addRunArtifact(gen_exe);
    gen.setCwd(b.path("."));
    gen.has_side_effects = true;
    gen.addArgs(&.{ riptide, repository });
    b.step("gen", "Write the input of Zine").dependOn(&gen.step);

    const site = zine.website(b, .{
        .website_root = b.path("site"),
        .output_path = "public",
        .force = true,
    });
    site.step.dependOn(&gen.step);
    b.getInstallStep().dependOn(&site.step);

    // beside the pages: their images, and their Markdown for llms.txt
    const root: std.Build.LazyPath = .{ .cwd_relative = riptide };
    const docs = b.addInstallDirectory(.{
        .source_dir = root.path(b, "docs"),
        .install_dir = .prefix,
        .install_subdir = "public/docs",
        .include_extensions = &.{ ".md", ".png", ".svg" },
    });
    const readme = b.addInstallFile(root.path(b, "readme.md"), "public/readme.md");
    const llms = b.addInstallFile(b.path("site/llms.txt"), "public/llms.txt");
    for ([_]*std.Build.Step{ &docs.step, &readme.step, &llms.step }) |step| {
        step.dependOn(&site.step);
        b.getInstallStep().dependOn(step);
    }

    const serve = zine.serve(b, .{ .website_root = b.path("site") });
    serve.step.dependOn(&gen.step);
    b.step("serve", "Start the Zine dev server").dependOn(&serve.step);

    const tests = b.addTest(.{
        .root_module = b.createModule(.{
            .root_source_file = b.path("tools/gen/__root__.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    b.step("test", "Run the generator's tests").dependOn(&b.addRunArtifact(tests).step);
}

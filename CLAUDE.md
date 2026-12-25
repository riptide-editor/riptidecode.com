# Notes for coding agents

<!-- cspell:ignore llms -->

What a coding agent needs to know besides the [readme](readme.md), which says how the site is built and published and how the mirror follows it.

## Where things are

- The text of the pages is RIPTIDE's (`readme.md` and `docs/` of the repository named in `riptide.txt`): change it there, never here. What is written here is the menu (`pages.txt`), the layouts, and `site/llms.txt`.
- A new page is a line in `pages.txt` and one in `site/llms.txt`.
- When RIPTIDE's repository moves, change `riptide.txt`; the workflows, the generator and the layouts take it from there. The clone command in the readme and the readme's first link are changed by hand.
- `site/layouts/home.shtml` says that RIPTIDE is a pre-release without a download: change it with the first release.
- The site is served under two domains, so no page names its own; `site.yml` checks for the stand-in `riptide.invalid`.
- The site is the latest draft or release on RIPTIDE's `main`. It has no editions of earlier releases yet, as Skein's site and cesiumlang.org have.
- `site.yml` is also what the mirror runs, from `main` here: a change to its inputs changes emanspeaks/riptide-docs too.

## Rules

- Zig 0.17.1 only. Its version is in `build.zig.zon`, `site.yml` and `ci.yml`. No Python or Node programs in the repository; scripts are bash.
- No JavaScript framework, no analytics, nothing loaded from another server (fonts and scripts included). Every page reads without JavaScript. Colors are those of RIPTIDE's default dark theme.
- No dependency besides Zine without asking emanspeaks. Actions are pinned by commit.
- Style: Zig as `zig fmt` writes it, everything else two spaces; files under 500 lines where possible; comments sparse and terse; no em dashes; American English; Markdown with one line per paragraph.
- The owner is written `emanspeaks`; `@emanspeaks` only to ask for his input. Nothing private in anything public.
- Words are added to the dictionary only with his approval.

## Git

- Work reaches `dev` through pull requests; nothing blocks `dev`, and CI does not run for it. `main` is what is published, and takes only the `dev` to `main` pull request, which emanspeaks merges or which is merged on his word.
- On GitHub, agents act as the app RIPTIDE Editor Agent, never as emanspeaks. Commits are one short line and the AI attribution trailer.

## Checks before a pull request

`zig build test`, `zig build -Driptide=DIR` with a checkout of RIPTIDE's `main`, `zig fmt --check build.zig tools`, `npx markdownlint-cli2@VERSION "**/*.md"` (the version is in `.github/workflows/linters.sh`) and `bash .github/workflows/spelling.sh`. Read the built pages in `zig-out/public`; start no server or browser on emanspeaks's screen without asking.

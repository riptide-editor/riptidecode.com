# riptidecode.com

<!-- cspell:ignore llms -->

The website of [RIPTIDE](https://github.com/chasingdaylight/riptide), a native Windows IDE with a visual form designer for C and Zig: <https://riptidecode.com>.

There is almost no text here. The home page is RIPTIDE's readme, and the guide, the forms reference and the design are the files in its `docs/`, all taken from a checkout of RIPTIDE's `main` each time the site is built. To change a page, change it there.

The site is built with [Zine](https://zine-ssg.io), a static site generator written in Zig, as [Skein's documentation](https://skein.chasingdaylight.dev) and [cesiumlang.org](https://cesiumlang.org) are.

## Repository layout

| Path | What |
| --- | --- |
| `pages.txt` | The pages: each one's file in RIPTIDE's repository, its place on the site and its name in the menu |
| `riptide.txt` | Where RIPTIDE's repository is on GitHub, for the checkout and every link to it |
| `tools/gen/` | The generator: writes what Zine builds (`site/content/`) and the search's index from RIPTIDE's Markdown |
| `site/` | Zine's configuration, the layouts, the style sheet and the scripts, and `llms.txt` |
| `build.zig` | Builds the generator and the site |
| `.github/workflows/` | `site.yml` builds the site, `pages.yml` publishes it, `ci.yml` checks pull requests |

## Building

The site needs Zig 0.17.1 and a checkout of RIPTIDE with its history (the pages show when they last changed); its submodules are not needed. The first build fetches Zine and compiles it, which takes some minutes.

```sh
git clone https://github.com/chasingdaylight/riptide.git ../riptide
zig build                     # the site, in zig-out/public
zig build -Driptide=DIR       # from another checkout of RIPTIDE
zig build serve               # Zine's live server
zig build test                # the generator's tests
```

The build fails when a page links to a file or a heading that is not there.

## Publishing

`pages.yml` publishes the site with GitHub Pages on every push to `main`, every day, and by hand. A change to RIPTIDE's pages reaches the site with the next daily run, or at once with `gh workflow run pages.yml`. The domain is set in the repository's Pages settings; a site published by a workflow has no `CNAME` file.

## The mirror

The site is also served at <https://riptide.randyeckman.com>, by the repository [emanspeaks/riptide-docs](https://github.com/emanspeaks/riptide-docs), which has no content: it calls `site.yml` of this repository. After each publication, `pages.yml` commits what it built to `source.txt` there (this repository's commit, then RIPTIDE's), with the deploy key in the secret `MIRROR_DEPLOY_KEY`, and that push starts the mirror's build. Without the secret the step is skipped and the mirror follows with its own daily build.

## License

MIT, see [`LICENSE`](LICENSE). The pages are RIPTIDE's, under the same license.

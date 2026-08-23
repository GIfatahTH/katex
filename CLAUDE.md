# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Package naming — read this first

The two packages were **renamed** partway through the project, and much of the prose
documentation was never updated. The directory names do not mean what the docs say:

| Directory              | pub.dev name | What it actually is                                  |
| ---------------------- | ------------ | ---------------------------------------------------- |
| `packages/katex_dart/` | `katex_dart` | **Pure Dart** core. Parser → box tree → SVG. No Flutter. |
| `packages/katex/`      | `katex`      | **Flutter widget** that paints the box tree.         |

`PLAN.md`, the root `README.md`, and `reference/README.md` still use the *old* names, where
`katex` meant the pure-Dart package and `katex_flutter` meant the widget. When those files say
"`packages/katex`" they mean today's `packages/katex_dart`; `packages/katex_flutter` no longer
exists. Read them for architecture and intent, not for paths.

**The CI workflows are stale and would fail if triggered.** `.github/workflows/katex.yml` runs
`dart pub get`/`dart test` in `packages/katex` (now a Flutter package — needs `flutter`), and
`.github/workflows/katex_flutter.yml` sets `working-directory: packages/katex_flutter`, which
does not exist. Only `pages.yml` (site deploy) is correct. Fix the workflows if you touch CI.

## Commands

Each package resolves independently — there is no melos/pub workspace. Always run from the
package directory.

```sh
# Pure-Dart core
cd packages/katex_dart
dart pub get
dart analyze --fatal-infos
dart test
dart test test/parser_test.dart                    # single file
dart test test/parser_test.dart -n "substring"     # single test by name
dart run bin/katex_dart.dart "\frac{a}{b}" -d -o out.svg

# Flutter widget
cd packages/katex
flutter pub get
flutter analyze
flutter test
flutter test test/painter_test.dart
flutter test --update-goldens test/golden_test.dart   # see the golden caveats below
```

Baseline as of this writing: `dart test` in `katex_dart` is 277 passing / 1 skipped.

### Reference oracle (`reference/`)

`node_modules/` is gitignored, so a fresh clone has no oracle installed. The fixtures it
produces *are* committed, so the core tests run without it. You only need it to regenerate
fixtures or to re-run the Dart code generators.

```sh
cd reference
npm install                    # pinned KaTeX 0.17.0 + puppeteer (downloads Chromium)
node generate_fixtures.mjs     # rewrites fixtures/png/ and fixtures/metrics/
```

Output is byte-deterministic across runs. Bump the version in both `package.json` and
`pin.json` together — `pin.json` is the declared source of truth.

### Comparison site (`site/`)

Jaspr static site with an embedded Flutter engine. Requires `dart pub global activate jaspr_cli`.

```sh
cd site
flutter pub get
jaspr serve      # http://localhost:8080 — must be opened in a real browser
jaspr build      # → build/jaspr/ ; compiles the embedded Flutter automatically
```

The Flutter column needs WebGL/CanvasKit, so it stays blank under `file://` or a headless
screenshot. Deploys to a `/katex/` sub-path via `--dart-define BASE_HREF=/katex/`.

## Architecture

The pipeline mirrors KaTeX's, with one deliberate substitution — KaTeX's DOM output is replaced
by a backend-agnostic box tree:

```
TeX → Lexer → MacroExpander → Parser → parse-node AST → builders → BoxNode tree
                                                                    ├→ SVG serializer  (katex_dart)
                                                                    └→ CustomPainter   (katex)
```

**`BoxNode` (`packages/katex_dart/lib/src/box/box_node.dart`) is the central contract.** It is a
sealed class hierarchy — `GlyphNode`, `HBox`, `VList`, `KernNode`, `RuleNode`, `SpanNode`,
`SvgPathNode`, `EncloseNode`, `ImageNode` — where every node carries computed `height` (above
baseline), `depth` (below), and `width`, all in **em**. Nothing downstream re-parses.

Both backends are *pure consumers* of that tree and must stay in agreement. If you change layout
in a builder, both renderers move together; if you change one backend's traversal, you have
almost certainly introduced a divergence. Their conventions are intentionally identical: em → user
units by multiplying by `fontSize`, y-axis pointing down, origin translated to the root baseline,
`VList` children placed at their resolved downward shifts.

Public API is two functions in `lib/katex_dart.dart`: `renderToBox` (primary) and `renderToSvg`
(built on it). The Flutter side exports `Math` / `AnimatedMath` widgets, `mathSpan`, and the
painter.

Layer map inside `packages/katex_dart/lib/src/`: `parse/` (lexer, macro expander, parser,
settings), `ast/`, `functions/` + `environments/` (command and env definitions), `build/`
(`Options`, `Style`, `buildCommon`, and `builders/` per group type), `box/`, `svg/`, `font/`,
`symbols/`.

### Generated files — never hand-edit

Anything matching `*.g.dart` is generated and excluded from analysis:
`font_metrics_data.g.dart`, `symbols.g.dart`, `spacing_data.g.dart`, `svg_geometry.g.dart`,
`glyph_paths.g.dart`, `embedded_fonts.g.dart`. Regenerate with the scripts in
`packages/katex_dart/tool/` (`dart run tool/gen_symbols.dart`, etc.).

These generators shell out to **Node** and read the vendored KaTeX source under
`reference/node_modules/katex/`, so `npm install` in `reference/` is a prerequisite. They run
KaTeX's *own* registration logic and dump the result rather than re-parsing its source, which is
what keeps the tables faithful. `gen_symbols.dart` needs Node ≥ 22 for
`--experimental-strip-types`.

The site's `lib/supported_data.dart` is likewise generated (from KaTeX's `docs/supported.md`) and
committed; `site/tool/gen_supported.dart` is a one-shot script, not part of any build.

## Verification model

Ground truth is original KaTeX's own output, captured in `reference/fixtures/`. Tests are tiered
by how much they actually prove — know which gate you are looking at before trusting a pass:

- **`test/oracle_dimension_test.dart` is the primary numeric gate.** It compares our box tree's
  em dimensions against KaTeX's internal `domTree` metrics for all 26 gallery entries. Tolerance
  is tight (2% relative or 0.01em absolute, whichever is looser) and all 26 are hard-gated. This
  is the test that catches layout-math errors. Do not loosen the tolerance to force a pass.
- **`test/svg_golden_test.dart` is a coarse signal only.** It rasterizes our SVG and pixel-diffs
  against the KaTeX PNGs, but asserts only a lenient upper bound, because the reference bbox is a
  CSS *line* box while ours is a tight *ink* box, and the rasterizers differ. It **skips entirely**
  when `resvg`/`rsvg-convert` and `node` are absent — that is the 1 skipped test in a default run,
  not a failure.
- **`packages/katex/test/golden_test.dart` goldens are self-captured**, not KaTeX PNGs. They
  guard against regressions in our own pipeline, nothing more.

### Flutter goldens fail on Windows — expected

All 26 goldens fail locally on Windows with sub-1% diffs (~0.2–0.3%, ~150–200px). The goldens were
captured on another platform and there is no custom comparator or tolerance configured, so Skia's
per-platform anti-aliasing is enough to trip them. **This is not a renderer bug — do not "fix" the
layout in response, and do not run `--update-goldens` to make it go away**, since that would commit
Windows-specific goldens and break everyone else. Only regenerate goldens after a *deliberate*
rendering change, on the platform the existing goldens came from.

## Gotchas

- **`flutter pub get` rewrites tracked files.** It appends an `analyzer: exclude:` block to
  `packages/katex/analysis_options.yaml` and `packages/katex/example/analysis_options.yaml`, and
  touches `example/macos/Flutter/GeneratedPluginRegistrant.swift`. Check `git status` after
  running it and restore them unless the change is wanted.
- **Fonts are duplicated on purpose.** The 21 `KaTeX_*.ttf` files exist in both
  `packages/katex_dart/assets/fonts/` and `packages/katex/fonts/`, because Flutter can only bundle
  assets declared in the package's own pubspec. Update both when changing fonts.
- **Each font file gets its own family with no weight/style descriptors.** KaTeX's italic and bold
  fonts bake slant/weight into the glyph outlines but are internally flagged "Regular". Declaring
  them as one family with `style: italic` / `weight: 700` makes Skia synthesize oblique/bold *on
  top* of already-styled outlines — a visible double slant. `font_mapping.textStyleFor` always
  requests `FontWeight.w400` / `FontStyle.normal` and selects the exact file by family name.
- **The gallery is duplicated in three places.** `reference/gallery.json` (26 entries) is the source
  of truth; `packages/katex/test/golden_test.dart` mirrors it as a Dart literal to avoid file IO
  across the package boundary, and `site/lib/examples.dart` is a larger independent set (~69). Keep
  the first two in sync manually.
- **`pubspec_overrides.yaml` files are committed**, despite their own header comments claiming they
  are gitignored. They point `katex_dart` at the local path so the repo builds from source; the
  hosted constraint in `pubspec.yaml` is what publishing uses. `packages/katex/.pubignore` keeps
  them out of the published archive.
- `packages/katex_dart/README.md` shows `import 'package:katex_dart/katex.dart';` — the barrel is
  actually `katex_dart.dart`.

## Ticket workflow

`tickets/BOARD.md` is the live status board, with one `tickets/T-NNN-*.md` file per ticket holding
the full description and acceptance criteria. Tickets move to `done` only after their acceptance
criteria are verified. T-001 through T-050 are essentially complete (T-019, command/environment
expansion, is the open backlog item). If you complete work that corresponds to a ticket, update the
board.

## Licensing

Project code is MIT and ported from KaTeX (MIT); the vendored fonts are SIL OFL. Keep the
attribution files alongside the assets when moving them.

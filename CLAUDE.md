# CLAUDE.md

> SPLIT LAYOUT (2026-12-25). vulkan_canvas_engine (vk_canvas) is now THREE sibling repositories, none inside another:
> `src-vulkan-canvas-engine` (engine only: root CMakeLists, `core/`, `ui/`, `app_shell/`, `platform/`, `first_party/`, `shaders_src/`, `cmake/`, `wip/` code, LICENSE),
> `test-vulkan-canvas-engine` (tests, probes, benchmarks, fuzzers, size probes, `tools/audit.sh`, `tools/check_deps.py`, the top-level CMakeLists that builds and registers every test),
> `doc-vulkan-canvas-engine` (this one: CLAUDE.md, README, USAGE*, CHANGELOG.tex, ADRs, manual, Lean proofs, baselines).
> Its siblings of other projects: `src-vulkan-font-engine` (+ `test-vulkan-font-engine`, which holds the Latin Modern test face) and `src-vulkan-compute-engine`.
> Build and test: `cmake -S test-vulkan-canvas-engine -B build -G Ninja -DCMAKE_BUILD_TYPE=Debug && cmake --build build && ctest --test-dir build`.
> Variables (sibling defaults, the old names still work as overrides): `VK_CANVAS_DIR` (../src-vulkan-canvas-engine), `FONT_ENGINE_DIR` (../src-vulkan-font-engine),
> `VKC_DIR` (../src-vulkan-compute-engine), plus `VCE_DOC_DIR` (../doc-vulkan-canvas-engine) and `FONT_ENGINE_TEST_DIR` (../test-vulkan-font-engine) in test_ (the latter only for the Latin Modern test face).
> OLD path -> NEW location (the text below still uses the OLD paths, historical):
>
> | old path | new location |
> |---|---|
> | `core/` (except `core/tests/`), `ui/` (except `ui/tests/`), `app_shell/` (sources, `os/`, `cmake/`, Java glue, `dev/ui_min_text_size.gen.h.in`), `platform/`, `first_party/`, `shaders_src/`, `cmake/`, `wip/*.cc *.hh`, `LICENSE` | `src-vulkan-canvas-engine/` (same relative path) |
> | `core/CMakeLists.txt`, `ui/CMakeLists.txt`, `app_shell/CMakeLists.txt` (test sections removed), no old root CMakeLists | `src-vulkan-canvas-engine/` + new root `CMakeLists.txt` (libraries + shaders) |
> | `core/tests/*`, `ui/tests/*`, `app_shell/tests/*` | `test-vulkan-canvas-engine/tests/core/`, `tests/ui/`, `tests/app_shell/` |
> | `dev/CMakeLists.txt` (superbuild) and the test sections of core/ui/app_shell CMakeLists | `test-vulkan-canvas-engine/CMakeLists.txt` (+ `cmake/AppShellTests.cmake`) |
> | `dev/vkc_interop/` | `test-vulkan-canvas-engine/tests/vkc_interop/` |
> | `dev/bench/` (canvas_bench, `golden_hashes.txt`), `dev/fuzz/`, `dev/size/` | `test-vulkan-canvas-engine/tools/bench/`, `tools/fuzz/`, `tools/size/` |
> | `app_shell/dev/` (standalone app_shell dev tree, `utf16_fuzz`) | `test-vulkan-canvas-engine/tools/app_shell_dev/` |
> | `tools/audit.sh`, `check_deps.py`, `check_test_catalog.py`, `lean_check.sh`, `size_report.sh`, `size_budgets.txt`, `lsan.supp`, `lsan_keep_dl.c` | `test-vulkan-canvas-engine/tools/` |
> | `docs/*` (ROADMAP.md, TESTING.md, ARCHITECTURE.md, decisions/, manual/, baseline/ ...) | `doc-vulkan-canvas-engine/` root (`ROADMAP.md`, `decisions/`, `manual/`, `baseline/` ...) |
> | `proofs/`, `CHANGELOG.tex`, `README.md`, `USAGE*.md`, `CLAUDE.md` | `doc-vulkan-canvas-engine/` |
> | `app_shell/CLAUDE.md`, `app_shell/README.md`, `app_shell/docs/`, `platform/linux/README.md`, `platform/windows/README.md`, `wip/README.md` | `doc-vulkan-canvas-engine/` (same relative path) |
> | `git_wrapper`, `git_wrapper.exe` (root and `app_shell/`) | not carried (binaries; use the system `git_wrapper`) |
> | `platform/android/app/src/main/assets/shaders/*.spv` (6 compiled shaders), `platform/windows/audio_engine.log` | not carried (build output / stray log; the Android build compiles the shaders) |
> | `.gitignore` | one new `.gitignore` per repository |
> | `.clangd`, `compile_commands.json` (machine-generated) | not carried: run `clangd-ready ensure` in each repo |
>
> The tests of the font engine (`vfe_*`) are no longer run from the canvas tree: they live in `test-vulkan-font-engine`. The old `ctest` of this tree had 54 tests (16 of them `vfe_*`, run through the font engine checkout); it now has 38.
> This file lives here because the author's workflow needs it; src-vulkan-canvas-engine stays minimal on purpose.
> The test `canvas_catalog_check` reads `manual/chapters/appendix-test-catalogue.tex` of this repo and `canvas_lean_proofs` builds `proofs/` here (via `VCE_DOC_DIR`).

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

> **Direction and current phase:** read `docs/ROADMAP.md` before starting work.
> Irreversible choices and their rationale are in `docs/decisions/`.
> It carries the quality goals, target architecture, audit findings and the next
> action. The live checkpoint is in `../.opencode/status.md`.

## What this is

`vulkan_canvas_engine` (vk_canvas) — a reusable, cross-platform Vulkan canvas/UI engine library: 2D primitives (compute-rasterized curves + analytic-SDF shape quads), text (Sharp/Exact) in the separate `vk_canvas_text` library over the separate `vulkan_font_engine` repository (not vendored; `FONT_ENGINE_DIR`), image textures, immediate-mode widgets, and layout/animation/input helpers. Android + Windows backends today; the Linux/Wayland backend builds `vk_canvas_wayland`. Licensed AGPLv3 (see `LICENSE`). Consumed by other apps (e.g. `matrix_player_windows`) — the `platform/` demos here exist to exercise the engine, but `core/` is the product. API-shaping decisions should favor consumers, not the demos.

## Build Commands

```bash
# Text needs the font engine, a SEPARATE repo. Default location is the sibling
# ../vulkan_font_engine; elsewhere pass -DFONT_ENGINE_DIR=<checkout>.
git clone --recurse-submodules https://github.com/minervarr/vulkan_font_engine ../vulkan_font_engine
# Shapes only (no engine needed): -DVCE_WITH_TEXT=OFF

# Android (Gradle project is self-contained in platform/android/)
cd platform/android
./gradlew assembleDebug      # debug APK
./gradlew assembleRelease    # release APK
./install.bat                # install on connected device
./gradlew clean              # clean build artifacts

# Windows (vswhere -> vcvars64 -> Ninja -> cl)
cd platform/windows
./Build.bat                  # produces platform/windows/build/vk_canvas.exe

# Unit tests + dependency/header checks (desktop dev tree)
./tools/audit.sh
```

**Prerequisites:**
- Android NDK 29.0.14206865 (set `ANDROID_NDK_HOME`)
- CMake 3.22.1+
- FreeType sources — vendored inside the separate `vulkan_font_engine` checkout under `$FONT_ENGINE_DIR/third_party/` (clone it with `--recurse-submodules`)
- Slang compiler (`slangc`) from the Vulkan SDK — resolved from `$VULKAN_SDK` (override with `-DVCE_SLANGC=...`); required for recompiling shaders
- Unit tests: pure-logic modules have plain `assert()`-based test exes (no framework) in `core/tests/`. `dev/CMakeLists.txt` is a dev-only superbuild with CTest; `tools/audit.sh` runs the dependency/header checks, 19 unit tests, 4 GPU tests, validation, ASan+UBSan, soak and libFuzzer. On Windows, `Build.bat` still builds the test exes; run them from `platform/windows/build/<name>.exe`. Rendering has no golden suite; the GPU probes exit 77 without shaders/assets and assert structural pixels. Test sources `#undef NDEBUG` so asserts survive a Release build. See `docs/TESTING.md`.

## Shader Compilation

Shaders are written in **Slang** and compiled to SPIR-V into `platform/android/app/src/main/assets/shaders/` (packaged into the APK) or `platform/windows/build/assets/shaders/` (next to the Windows exe), via `vce_compile_slang()` / `vce_compile_slang_stage()` (`cmake/VceShaders.cmake`, the one shader CMake module of this repo) per platform CMakeLists. **Every shader the renderer loads lives in this repo's `shaders_src/`** (13 files): `overlay_vert/frag`, `image_vert/frag`, `shape_vert/frag` (see "SDF Shape Pipeline"), `composite_vert/frag` (graphics) and `tiling`, `coverage` (compiled with `vce_compile_slang_stage(... compute ...)`), plus the shared include `output_encode.slang`. The font engine owns only its text shaders (`text_vert/frag`, `glyph_area`, `glyph_resolve`); a consumer that needs text compiles those from `$FONT_ENGINE_DIR/shaders_src/` with its own `vce_compile_slang()` call. `cmake/check_composite_pc.cmake` checks `composite_frag.slang`'s push block against `CompositePush` inside this repo.

`slangc` is found from `-DVCE_SLANGC=...`, else `$VULKAN_SDK/bin`, else `PATH`; if none, configuring fails with a message (no hard-coded SDK path).

The compile path is intentionally `-emit-spirv-via-glsl -profile glsl_450`: Slang's direct SPIR-V emission targets version 1.5, which a Vulkan 1.1 instance/device rejects (validation VUID-VkShaderModuleCreateInfo-pCode-08737). glslang emits SPIR-V 1.3, valid for the 1.1 floor this engine requests. The graphics stage comes from each entry point's `[shader(...)]`; compute must be named with `-stage compute`.

**Note:** `platform/windows/CMakeLists.txt`'s own standalone demo build does not compile `text_vert/frag` (its demo draws no text). A consumer app that wants text (like `matrix_player_windows`) must compile those two from the font engine's `shaders_src/` in its own top-level `CMakeLists.txt`.

To recompile a shader manually:

```bash
slangc <shader>.slang -entry main -target spirv -emit-spirv-via-glsl \
    -profile glsl_450 -I <shader dir> -I <repo>/shaders_src -o <output>.spv
# compute shaders also need: -stage compute
```

## Architecture

One platform-agnostic engine core plus thin per-platform backends:

```
core/                      # base/draw/text/gpu targets; vk_canvas_engine interface
                           #   (base+draw+gpu, shapes only); vk_canvas_core is a
                           #   deprecated alias (engine + text + ui), one release
  base/                    # types, texture, vce_log, animated_float, text_buffer, undo_redo
  input/                   # input, keys, frame_input, gesture
  layout/                  # layout, type_scale
  draw/                    # canvas: shapes, images, clip, rotation (NO text, no font)
  text/                    # vk_canvas_text: TextCanvas, text_util, text_cover,
                           #   responsive_text, font_assets, text_compat,
                           #   text_atlas (the GPU atlas pass, a Renderer hook)
  gpu/                     # renderer, overlay, image_layer, output_target,
                           #   headless, art_texture, platform.hh (the seam),
                           #   renderer_vk.hh (Vulkan interop + RenderPassHook)
ui/                        # toolkit target: theme, type roles, context/state,
                           #   widgets, textarea, plotview, pager, demo/
wip/                       # unported prototype (archive), not compiled, no API
shaders_src/               # ALL canvas shaders: overlay/image/shape/composite
                           #   + tiling/coverage + output_encode.slang; the font
                           #   engine's own shaders_src/ holds only text_* shaders
platform/
  android/                 # self-contained Gradle project: gradlew, build.gradle,
                           #   settings.gradle, install/logcat/screenshot .bat,
                           #   NDK glue + CMake entry, app/ module (manifest + assets)
  windows/                 # self-contained Win32 backend (raw windows.h, no GLFW):
                           #   Build.bat + build_msvc.ps1 + standalone CMakeLists
  linux/                   # raw-Wayland backend (wayland-client + xkbcommon)
first_party/
  img_decode_kit/          # submodule-like dep (own core/CMakeLists.txt, no vk_canvas
                           #   include anywhere in it): JPEG (turbojpeg if the consumer
                           #   provides a `turbojpeg-static` target, else stb_image) +
                           #   any other stb_image format, decoded/box-downsampled to
                           #   the caller's target size. art_texture.cc is the thin
                           #   Vulkan-aware wrapper that turns its output into a texture.
```

Rules of the structure:
- **Core never includes platform SDK headers.** Platform needs go through `core/gpu/platform.hh`: `AssetReader` (shader/font bytes), `SurfaceProvider` (instance extensions + surface creation + extent; opaque `VceInstance`/`VceSurface`, no Vulkan in the header), `FrameWaker` (wake the render loop). Android implements these in `platform/android/android_platform.{hh,cc}`.
- **Feature use is capability-driven, never platform-hardcoded.** `Renderer` fills a `DeviceCaps` struct at physical-device selection; optional techniques gate on caps so mobile limits never cap PC.
- The Android-only camera path (AHardwareBuffer import + ycbcr conversion) lives in `core/gpu/renderer_camera.cc` under `#if defined(__ANDROID__)`.
- Each platform folder owns its CMake entry: `platform/android/CMakeLists.txt` (reached via `platform/android/app/build.gradle` → `externalNativeBuild.cmake.path`) and `platform/windows/CMakeLists.txt` (standalone project, reached via its `Build.bat`). Both `add_subdirectory` `core/`; there is no root CMakeLists.

### Device and queue selection

`pick_physical_device()` requires `VK_KHR_swapchain` and a **graphics** queue
family that reports `vkGetPhysicalDeviceSurfaceSupportKHR` for this surface,
then prefers a non-CPU device while keeping **enumeration order** among the
rest. The order is the policy on purpose: ranking by device type would silently
move a hybrid laptop to its dGPU — and to its battery cost — which is the
user's decision, not the library's. If nothing qualifies it falls back to the
old `devs[0]` + family 0 and says so in the log, so a consumer that used to work
on an unusual ICD does not regress.

The chosen family is used for the device queue, the command pool and
`vkGetDeviceQueue` — not a literal 0 (family 0 can be compute-only). The choice
is logged once as `Device: <name> (<type>)[ [SOFTWARE]]` and exposed through
`Renderer::deviceName()`, `deviceType()` (a `GpuType`), `isSoftwareDevice()` and
`queueFamily()`, so an application can tell a real GPU from lavapipe instead of
discovering it as "the UI runs at 2 fps".

### Component Map

| File | Role |
|------|------|
| `platform/android/main.cc` | Android NDK `android_main()` entry |
| `platform/android/app.hh/cc` | ALooper event loop, window lifecycle, seam wiring, test scene |
| `platform/android/android_platform.*` | Android impls of the platform.hh seams |
| `core/gpu/renderer.hh` + `renderer_*.cc` | Pimpl public interface (`renderer.hh`, Vulkan-free; raw handles and the `RenderPassHook` seam are in `renderer_vk.hh`), private state (`renderer_impl.hh`), and the device / swapchain / camera / text / shapes / readback TUs. Vulkan instance/device/swapchain; two frames in flight (see below); draws curve buffer, SDF shape quads, and text quads each frame |
| `core/gpu/overlay.hh/cc` | Tiling + coverage compute rasteriser, composites over the frame. Its screen-size GPU resources (curve/tile/row buffers, output image — the expensive part) are allocated **lazily on first non-empty `uploadCurves()`** — a host that only uses `Canvas::useShapes()` (see below) never allocates them at all |
| `core/draw/canvas.hh/cc` | Immediate-mode shape builder (no text: see `core/text/text_canvas.hh/cc`, the `vk_canvas_text` target; link it explicitly for text). Two output modes per primitive: default emits 20-float curve records (compute-rasterized); `useShapes()` reroutes rect/rectOutline/segment/polyline/triangle into SDF shape quads instead (see "SDF Shape Pipeline") |
| `core/gpu/art_texture.hh/cc` | `createTextureFromImageFile()`: read a file via `AssetReader` → decode+scale via img_decode_kit → upload as a `Renderer` texture, one call. `mips` parameter (default true) — pass false when the texture is drawn at ≥ its decode size (never minified): skips the mip chain, ~33% less VRAM, no per-upload blit pass |
| `core/layout/layout.hh/cc` | Resolution-robust layout math (pure, no Vulkan): `UiScale` (proportional scale — floored, uncapped, plus `cappedFactor` for vertically stacking layouts), `clampScroll`, `dockTop/Bottom/Left/Right` (carve strips off a container Rect in place), `centerIn`, `RowCursor`/`ColumnCursor` (gap-chaining). Compute layout from the surface size every frame with these instead of hardcoding pixels. Geometry sibling of `responsive_text.hh` (which stays the text-size formula) |
| `core/base/animated_float.hh/cc` | `AnimatedFloat` + `easeLinear`/`easeInOutCubic`: per-frame interpolation primitive (call `update(dt)` each frame, read `value()`). Clamps at the target on overshoot; `set()` restarts from the current value. The renderer deliberately has no animation concept — callers own these |
| `core/input/frame_input.hh/cc` | `FrameInput`: per-frame edge-detected input state implementing `input.hh`'s `InputSink` (`pointerWentDown`/`pointerWentUp` true only on the transition frame, `wheelDelta` accumulated per frame, `keysWentDown` keycode queue). Call `beginFrame()` once per frame *before* pumping platform events. Saves every consumer hand-rolling event→immediate-mode accumulation |
| `core/text/text_util.hh/cc` | `truncateToWidth`/`splitTwoLines`/`wrapText` (measure-based, UTF-8-safe, work with any `FontStyle`), `textCenteredStyled` (centering measured with the same styled metrics it renders with), `stripHtmlToPlain` (flatten simple HTML sidecar files to readable paragraphs) |
| `font.hh/cc`, `curve_prims.hh/cc`, `raster_font.*`, `outline_cache.*` | (from submodule) FreeType wrapper / rounded-box record / per-size glyph cache / glyph-outline cache — see the font engine's own CLAUDE.md. There is no stroke-glyph fallback and no per-frame curve text: a `TextCanvas` with no text path asserts in Debug (set `TextCanvas::useTextAtlas` or `TextCanvas::useExactText`), see "Choosing a text path" |

### SDF Shape Pipeline (the analytic fast path for primitives)

`Canvas::useShapes(&out)` reroutes `rect()`/`rectOutline()`/`segment()`/`polyline()`/`triangle()` into per-shape quads (14 floats/vert — `Renderer::kShapeFloatsPerVert`) whose fragment shader (`shaders_src/shape_frag.slang`) evaluates the shape's **exact analytic SDF** (rounded-box / rounded-box outline / capsule / triangle — `shape_frag.slang`'s `kind` field selects which) and converts distance to coverage, normalized by `fwidth(d)` so the antialiasing band is one *screen* pixel under magnification. `rectOutline()` is the reusable border primitive: it strokes *inside* the rectangle, so the border follows the corners instead of four straight lines squaring them off. A sharp box (radius 0) caps that band at one pixel: the derivative quad overestimates the corner kink (~2) and the extra width blurs a 1px staircase. Rounded boxes, capsules and triangles stay uncapped. This is deliberately NOT an atlas: a rounded rect is a ~10-instruction closed-form distance function, cheaper than a texture fetch, and exact at every corner radius/size combination (an atlas can't represent that continuous parameter space without either a cell explosion or blurry stretching). Reserve atlasing for what genuinely benefits from baking: text (finite glyph set, complex outlines, baked per size as exact coverage) and fixed complex artwork (logos/ornaments — use a plain image texture via `art_texture.hh`).

When to add a new shape *kind* vs. reach for an atlas instead: if it's a **formula with parameters** (another primitive family), add a `kind` to `shape_frag.slang` (a few lines, no VRAM cost, benefits every consumer at every size). If it's a **fixed picture** with no parameters, it doesn't belong in this pipeline at all — bake it or texture it.

`Canvas::useShapes(nullptr)` (the default) falls back to the original compute-rasterized curve path — needed for rotated UI (shape params are screen-axis-aligned only; rotation isn't supported on this path) and for anything that must go through the winding-fill compute rasterizer.

The shape VBO **grows** (`ensureShapeVboCapacity`, same doubling as the text VBO). It used to silently truncate at 2048 quads; a bitmap UI that emits one rect per pixel-run (Terminus in Matrix Player) died mid-glyph there — later letters, list rows, and anything drawn after (the transport bar) vanished. If an allocation genuinely fails, the fallback rounds down to a whole quad so the tail is a missing shape, never half of one.

### Frames in flight

`Renderer` runs two frames in flight (`kFramesInFlight = 2`): separate fences/semaphores and per-frame copies of every CPU-written dynamic buffer (text VBO, shape VBO), so the CPU can build frame N+1 while the GPU executes frame N. **Exception:** the overlay's compute-rasterizer path (curve buffer, tile/row buffers, output image) is single-buffered — `draw()` detects a non-empty `overlay_curves` argument and serializes that frame against the other slot automatically, so curve-path hosts (Android's demo, any rotated UI) get the old fully-serial behavior for free with no extra code. A host that only ever uses the SDF shape path (empty curve buffer every frame) gets full double-buffered overlap.

### Font engine (separate repository)

`vulkan_font_engine` is not part of this repo (erased from it in refactor phase 5). The three shared checkouts (`Vk_Canvas_Lb_LAW`, `vulkan_font_engine`, `vk_compute`) live once, side by side, in `/home/nerio/code/minervarr`; `FONT_ENGINE_DIR`, `VK_CANVAS_DIR` and `VKC_DIR` default to those siblings, and apps are built with the three shared sibling folders (no nested copies). `cmake/VceFontEngine.cmake` defines the variable (default `<repo>/../vulkan_font_engine`) and `VCE_WITH_TEXT` (default ON; OFF = shapes only, the engine is never read). The engine has first-party sfnt parsing, outline extraction, a shaper and variable-font support; FreeType is only a test oracle (T9), not a runtime dependency. Its `core/` builds `font_core` (CPU only: sfnt/outline/shaper/variable fonts, GPOS kerning, `RasterFont`, `OutlineCache`; no Vulkan) and `font_gpu` (`GlyphBaker`, `gpu_util`; Vulkan); the deprecated `vk_font_core` alias was removed (T16), so link `font_core`/`font_gpu` directly, and the engine's Android demo was deleted. `CurveRasterizer`, `MsdfTextRenderer` and the stroke glyphs were erased in the text cut (git history). The engine-specific text shaders (`text_*`, `glyph_*`) and the CurveRecord producer (`vfe::kCurveFloats`) live here; tiling/coverage/composite sources are owned by this repo. The two libraries have separate asset seams: vk_canvas owns the global `AssetReader` (`core/base/asset_io.hh`, re-exported by `core/gpu/platform.hh`; desktop `FileByteReader` is in `app_shell/os/`), the engine owns `vfe::AssetReader`. Hand a canvas reader to a font-engine call through the thin wrapper `VfeAssets` (`core/text/font_assets.hh`).

### Per-frame consumer pattern

How the pure-logic helpers compose in a host's render loop (the demos and consumer apps all follow this shape):

```
frameInput.beginFrame();          // clear last frame's edges FIRST
pumpPlatformEvents();             // backend feeds InputSink -> FrameInput
anim.update(dtSeconds);           // advance AnimatedFloats
Rect screen{0, 0, w, h};          // recompute layout from the CURRENT size
// ui::Context owns this frame's binding to Canvas + input + theme + StateStore.
ui::Context ui(canvas, frameInput, uiState, theme, metrics);
screenApp(ui, appState);          // ui::toggle/radio/slider/button/textField
```

`ui::StateStore uiState` is a long-lived member; `ui::Context` is constructed per
frame (its ctor calls `beginFrame()`, its dtor applies focus/pointer cleanup).
The legacy pattern — hit-test with `frameInput.pointerWentDown/pointerX/Y`
against widget geoms and draw via `Canvas` + `widgets::` — still works; context
widgets are additive.

Layout is recomputed every frame from the surface size (cheap, pure math) — never cached against a stale resolution.

## Choosing a text path (for humans and AIs)

**Text is the `vk_canvas_text` library (`core/text/`), not part of Canvas.** Link `vk_canvas_text`, `#include "text_canvas.hh"` and call `TextCanvas::of(canvas)` (one `TextCanvas` per Canvas; it holds the font state and emits into the Canvas's own streams under its clip and rotation). `Canvas` has no `text()`, `useTextAtlas()` or font include; `vk_canvas_draw` links no font target (`tools/check_deps.py` enforces it). Old call style: `#include "text_compat.hh"` and `textOf(canvas).text(...)`; the migration table is in `CHANGELOG.tex`. The GPU atlas pipeline (`vce::uploadTextAtlas(renderer, font)`, `text/text_atlas_*.cc`) is a `RenderPassHook` in `vk_canvas_text`; `vk_canvas_gpu` knows no font type. In the table below the "TextCanvas call" column is a `TextCanvas` method (`tc` = `TextCanvas::of(canvas)`).

Text has exactly two paths (three until the author retired the distance-field path on 2026-12-23; the code is under the git tag `mtsdf-final`). Pick by what the text does, never by taste:

| Path | Font object | TextCanvas call | Use it when |
|------|-------------|-------------|-------------|
| **Sharp** (default) | `RasterFont`, one bake per size | `tc.useTextAtlas(&raster, &quads)` | Live UI whose text is static: labels, lists, editors. One quad per glyph per frame. |
| **Exact** | `vfe::OutlineCache` | `tc.useExactText(&cache, face)` | Text that **rotates or scales continuously** (until the font engine's exact-curve GPU path, phase F3, replaces it) and offline export (render a frame to a file at any size/rotation). Outlines are transformed on the CPU every frame and filled as winding records: heavy by design. |

Rules:
- Sharp is the default for live UI. If you do not know which, it is Sharp.
- `TextCanvas::textTransformed(str, x, y, size, radians, color)` rotates on every path; Sharp's per-size coverage blurs when rotated, so text that really rotates or scales uses Exact (accept its cost for that text only).
- Exact is never the implicit default for static text in the canvas (Sharp is); nothing in the canvas selects it for you, and labels or lists in canvas demos use Sharp. An app may choose Exact as its own default for quality: Manito does, since 2026-12-24, running on the GPU through vk_compute, which imports the Renderer's device (`vce::vk::deviceInterop`); the Renderer enables `bufferDeviceAddress` and timeline semaphores when the device offers them.
- Sharp now defaults to 8 subpixel phases, grid 1/1024 px, flatten 1/2048 px and overlap union (declared pixel changes T20/T25/T29). An R16_UNORM atlas exists (`RasterFont::setCoverage16`, off by default); probe `text_r16_probe` passes on RTX 3050 and Intel UHD (316 / 476 of 102400 px differ, max 3 / 2).
- Never render continuously just to animate static text. Draw it once (Sharp) and let the host redraw on change; an event-driven host calls `Renderer::takeTextAtlasBaked()` to know when one more frame is needed.
- With no text path set, text asserts in Debug (`no font set: call TextCanvas::useTextAtlas (Sharp) or TextCanvas::useExactText (offline)`).
- Sizes need no host bookkeeping: pass a **non-const** font to `vce::uploadTextAtlas(renderer, font)` (`text_atlas.hh`) once and `draw()` bakes the missing sizes itself (the glyph shows on the next frame). Do not write a `hasMisses()/bakeMisses()/re-upload` loop.
- The old MTSDF-named names (`useMsdf`, `initMsdf`, `msdfFont`, `quadMsdfRect`) were REMOVED on 2026-12-23; use `TextCanvas::useTextAtlas`, `vce::uploadTextAtlas`, `textAtlas`, `quadAtlasRect`. The migration table is in `CHANGELOG.tex`.

## Frames are drawn on demand

Author's requirement (2026-12-19): the GPU must not burn on any option. **Never render continuously to animate static content; request frames.** A live app draws only after input, a window event, `Host::requestFrame()` / `invalidate()`, a cross-thread `postAppEvent()`, or while an animation asks for its next frame (`FrameScheduler::endFrame(animating, ...)`); `Host::pump(frames.haveWork())` blocks with no timeout otherwise. A text bake (`Renderer::takeTextAtlasBaked()`) schedules exactly one extra frame. Continuous drawing is the explicit opt-in `FrameScheduler::setContinuous(true)`, never a default and never a way to show something that does not move. Details: `app_shell/CLAUDE.md`, measurements: `docs/PERFORMANCE.md`.

## Color policy (why there is no "grayscale mode")

Everything draws with a full `Color {r,g,b,a}` (`canvas.hh`); a grayscale look is app policy — pass equal-channel Colors. Deliberately NOT an engine mode: writing R==G==B saves nothing (the swapchain is 4-channel BGRA/RGBA regardless, so fill-rate/bandwidth are identical), and narrowing the API to a single gray channel would break color-capable consumers for zero performance gain. This was evaluated concretely against the `windows_ui_demo` repo's "grayscale-by-construction" pipeline before being rejected here.

## UI capture (headless PNG snapshots — dev tooling)

`core/gpu/headless.hh` + `core/capture/` render UI states off-screen and write lossless PNGs — no window, no compositor. It's built on three pieces:

- **`HeadlessSurfaceProvider`** (`core/gpu/headless.hh`) — a `SurfaceProvider` backed by `VK_EXT_headless_surface`. The whole `Renderer` path (swapchain, render pass, pipelines, `draw()`) runs unchanged; the swapchain just presents to nothing. Check `headless_surface_supported()` first (the extension is per-ICD; Mesa lavapipe has it).
- **`Renderer::readbackLastFrame(rgba_out, w, h)`** — copies the last `draw()`n image to host memory as tightly-packed RGBA8 (the target is `VK_FORMAT_R8G8B8A8_UNORM`, so bytes are PNG-ready, no swizzle). Swapchain images carry `TRANSFER_SRC` usage for this; harmless to the windowed path. Not a hot path (waits for device idle).
- **`vkc::capture_main(argc, argv, scenarios, cfg)`** (`core/capture/capture.hh`, built as `vk_canvas_capture`) — the generic runner. An app supplies `Scenario{path, render}` entries (`render` draws one state into a Renderer) and a `CaptureConfig{init}` (one-time setup, e.g. `uploadTextAtlas`); the runner renders each and writes `<out>/<path>.png`, creating the directory tree. Flags: `--out DIR`, `--frame WxH` (default = `CaptureConfig::default_frame_w/h`, 1280x720; no window system is asked), `--scale N` (1..8 supersample), `--only SUBSTR`, `--list`.

Nomenclature is the app's: `NN-label` segments, `/` for parent/child (`"20-recording/10-warn"` → `20-recording/10-warn.png`). Captures are deterministic — build synthetic states, don't depend on live devices.

**Debug-only**: gate the consumer's capture target on `CMAKE_BUILD_TYPE STREQUAL "Debug"` (precedent: scanersito's `two_window_spike`). `vk_canvas_capture` takes `stb_image_write.h` from `first_party/img_decode_kit/core/` (the one vendored stb directory, next to `stb_image.h`; public domain). `--depth 16` and a no-swapchain offscreen mode (for on-device Android capture) are noted future work — the `Scenario`/`capture_main` contract is stable across both.

## Committing and pushing

Use the wrapper at the repo root — never plain `git commit`/`git push`:

```bat
git_wrapper.exe save "Short summary"     :: stage-all + commit + push in one step
git_wrapper.exe commit "Short summary"   :: commit only (review, then `git_wrapper push`)
```

It forces author/committer to `nava <nava@noreply.com>`, strips `Co-Authored-By:`/"Generated with" lines from the message, and pushes submodules before the parent (pinned/detached third-party submodules are skipped). See `USAGE_gitWrapper.md`.

## Project Configuration

- **App ID**: `io.nava.vkcanvas`
- **Native library**: `vk_canvas` (loaded by `NativeActivity`)
- **Min SDK**: 26 (Android 8.0); **Compile SDK**: 37
- **ABIs**: `armeabi-v7a`, `arm64-v8a`, `x86_64`
- **C++ standard**: C++17, `-O2`

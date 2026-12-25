# Architecture

Status: canonical, 2026-12-19. Deep engine notes remain in `CLAUDE.md`; this
file is the map and the rules, not the full reference.

## Layers and dependency direction

```
consumer app
   |
   +-- app_shell          program lifecycle, platform hosts, paths, input
   |
   +-- ui/                theme, type hierarchy, layout, widgets, UI state
          |
          +-- core/      engine: draw (shapes), text, input, GPU, data
                 |
                 +-- first_party/  image decode  (font engine: separate repo, FONT_ENGINE_DIR)
```

The table is the include graph that `tools/check_deps.py` enforces (`LAYER_GRAPH`:
every layer, every allowed include edge). An include that is not in the row of
the including layer fails the audit. The same script holds `TARGET_LINK_RULES`,
the exact set of project targets each CMake target may link.

| Layer (directory) | CMake target | May include | Must never include |
|---|---|---|---|
| `core/geom` | `vce_geom` | C++ stdlib | everything else |
| `core/color` | `vce_color` | C++ stdlib | everything else |
| `core/paint` | `vce_paint` | geom, color | base, draw, GPU, font, platform |
| `core/base` | `vk_canvas_base` | geom, color | paint, Vulkan, platform SDKs, app concepts |
| `core/input`, `core/layout` | `vk_canvas_base` | base, geom, color | paint, draw, UI, GPU |
| `core/draw` | `vk_canvas_draw` | base, paint, geom, color | input, layout, text, any font-engine header, GPU, platform SDKs |
| `core/gpu` | `vk_canvas_gpu` | draw, base, paint, geom, color, the platform seam | text, any font-engine header, UI, app concepts |
| `core/text` | `vk_canvas_text` | draw, gpu, base, paint, geom, color, font_core, font_gpu | UI, app concepts, platform SDKs |
| `ui/` | `vk_canvas_ui` | text, draw, base, input, layout, paint, geom, color | gpu, Vulkan, platform SDKs, `Renderer` |
| `app_shell` (portable) | `app_shell` | base, input, layout, color, geom | UI, draw, GPU, Vulkan, platform SDKs |
| `app_shell/os` (hosts) | `app_shell_{win32,android,wayland}` | the portable shell, engine up to gpu, `platform/*` | UI |
| `platform/{android,linux,windows}` | `vk_canvas_wayland`, ... | engine up to gpu | text, UI, app_shell |
| `core/capture`, `core/tests`, `ui/tests`, `ui/demo`, `dev/` | `vk_canvas_capture`, test and probe exes | what they exercise (capture: gpu and below; dev: up to ui) | not a library layer; nothing includes them |

Link graph (`TARGET_LINK_RULES`): `vce_paint` -> geom, color; `vk_canvas_base` ->
color, geom; `vk_canvas_draw` -> base, paint; `vk_canvas_gpu` -> draw, base,
`img_decode_kit`; `vk_canvas_text` -> draw, gpu, `font_core`, `font_gpu`;
`vk_canvas_ui` -> text, draw, base; `vk_canvas_engine` -> base, draw, gpu;
`vk_canvas_capture` and `vk_canvas_wayland` -> engine; each `app_shell_*` host ->
`app_shell`.

Phase 2 added three CPU-only value libraries below `base`: `vce_geom` (`Vec2`,
`Rect`, `Transform2D`), `vce_color` (`Color`, sRGB/linear, premultiply, the
`OutputEncode` colour-space policy, and the single palette `palette::`) and
`vce_paint` (`Paint` solid/linear/radial, `Stroke`, `FillRule`). `types.hh` and
`col::` (a namespace alias of `palette::`) are adapters, and `ui::Colors`
defaults, plus `app_shell`'s `ColorRef` (via `toColorRef`/`fromColorRef`), take
their values from the same palette. Record layouts are pinned by
`static_assert` in `core/draw/record_layout.hh`, the one header the emitters and
the renderer take their constants from. `check_deps.py` enforces both the
include edges and the CMake link edges of the three targets.

The module targets are real (Phase 1) and `ui/` is its own target (Phase 2).
`vk_canvas_engine` links base + draw + gpu for consumers that do not use the
toolkit (shapes only: no text, no font); `vk_canvas_core` is a deprecated
INTERFACE alias (engine + text + ui, one release, prints a CMake deprecation
message); link `vk_canvas_engine`, plus `vk_canvas_text` for text and
`vk_canvas_ui` for the toolkit. Phase 5 adds the toolkit's immediate-mode layer: `ui::Context`
binds one frame's `Canvas`/`FrameInput` to a persistent `StateStore` and the
app's `Theme`/type scale; `ui::Id` keys hot/active/focus/scroll/text-edit state.
`tools/check_deps.py` enforces the whole layer graph (every include edge, above),
the target link graph and the per-target source inventory. Phase 6 records the rationale in
[`decisions/`](decisions/README.md). See [`ROADMAP.md`](ROADMAP.md).

## Text is its own library (`vk_canvas_text`)

Refactor phase 4 took text out of `Canvas`. `Canvas` draws shapes, images, clip
and rotation and includes no font header; `core/text/` (`vk_canvas_text`, links
draw, gpu, `font_core`, `font_gpu`) owns every text path:

- `TextCanvas` (`text_canvas.hh`) holds a `Canvas&` and the font state. It emits
  into the Canvas's own curve stream (Exact text) or the quad buffer you give it
  (Sharp), under the same `setClip()`/`setRotation()`, through a small
  documented emitter seam on Canvas (`curves()`, `appendCurve()`,
  `clipCurvesFrom()`, `rotate()`, `screenHeight()`).
- `TextCanvas::of(canvas)` is the one `TextCanvas` of a Canvas, created on first
  use and stored in `Canvas::attachment()`, an opaque slot draw never reads. That
  is how draw stays free of text and still gives every widget the same font state.
- `text_util`, `text_cover.hh`, `responsive_text.hh`, `font_assets.hh`
  (`VfeAssets`) and the migration header `text_compat.hh` (`textOf(canvas)`) are
  in the same target. See `CHANGELOG.tex` for the migration table.
- **The GPU half is a pass hook.** The glyph-atlas image, the quad VBO and the
  pipeline are `vce::TextAtlasPass` (`text/text_atlas_*.cc`), a
  `vce::vk::RenderPassHook` registered on the Renderer by
  `vce::uploadTextAtlas(renderer, font)`. `Renderer::draw()` calls the hook
  inside the UI render pass and inside the sRGB second pass (`gpu/renderer_vk.hh`),
  so gpu includes no font header and text still sits above gpu.
- Enforced by `tools/check_deps.py`: draw and everything below never include
  text or a font-engine header; draw links only base and paint.

## Repository and build topology

- `Vk_Canvas_Lb_LAW` has **no root CMakeLists.txt**. `core/CMakeLists.txt`,
  `ui/CMakeLists.txt`, `app_shell/CMakeLists.txt`,
  `platform/windows/CMakeLists.txt`, `platform/linux/CMakeLists.txt` and
  `platform/android/` own their builds. Consumers add `core/`, `app_shell/` and
  exactly one backend.
- `dev/CMakeLists.txt` is a development superbuild: it adds `core` (which adds
  `ui/`), the Linux backend, `app_shell`, capture and the
  tests so one configure/build/test covers the tree. It is not a library entry
  point.
- `app_shell/` is a top-level directory in this repository. Its portable target
  links nothing; each host links one platform backend. It must not learn
  application concepts, and nothing under `core/`, `ui/` or `platform/` may
  include it. `tools/check_deps.py` enforces both directions.
- Shaders are Slang, compiled per platform by the consuming build. The dev
  superbuild compiles them with `slangc` (`VCE_DEV_BUILD_SHADERS`); the Linux
  backend itself builds the window/protocol layer. Probes skip (`exit 77`)
  when the SPIR-V assets are absent. Every canvas shader (overlay, image, shape,
  composite, tiling, coverage, `output_encode.slang`) lives in this repo's
  `shaders_src/` and is compiled by `cmake/VceShaders.cmake`; the font engine
  owns only its text shaders. `slangc` comes from `-DVCE_SLANGC`, then
  `$VULKAN_SDK`, then `PATH`, with no hard-coded SDK path.
- The `AssetReader` seam is defined here (`core/base/asset_io.hh`). The font
  engine has its own `vfe::AssetReader`; `core/text/font_assets.hh` (`VfeAssets`)
  adapts a canvas reader for font-engine calls. Neither library includes the
  other's seam header.
- `vulkan_font_engine` is NOT part of this repository (it has nested
  a FreeType submodule of its own). It is cloned beside vk_canvas, or
  added as the consumer's own submodule, and found through the one CMake
  variable `FONT_ENGINE_DIR` (`cmake/VceFontEngine.cmake`; default
  `<repo>/../vulkan_font_engine`). `-DVCE_WITH_TEXT=OFF` builds shapes only
  (`vk_canvas_engine`, no `vk_canvas_text`/`vk_canvas_ui`) and never reads it;
  with text ON and no engine, configure stops naming the variable and the clone
  URL. `img_decode_kit` is checked in. Both are independent of `vk_canvas` at
  the include level; `art_texture.cc` is the thin Vulkan-aware wrapper.

## Runtime frame flow

1. The host owns the platform window and a `Renderer`. It implements the
   `SurfaceProvider`, `AssetReader` and `FrameWaker` seams from
   `core/gpu/platform.hh`.
2. The application builds a frame into reusable buffers: curve records
   (`Canvas` default path), SDF shape vertices (`Canvas::useShapes`), text
   quads, background/foreground `ImageDraw` lists.
3. `Renderer::draw()` composites, in order: camera/external image, background
   images, SDF shapes, the curve overlay (compute tiling + coverage), foreground
   images, then the pass hook (text). The sRGB text pass, when active, is a second render
   pass so the blend reads the page in linear light.
4. Two frames are in flight. The curve-overlay path is single-buffered and
   serializes against the previous frame; shape-path hosts get full CPU/GPU
   overlap. The compute rasterizer's large resources are allocated lazily on
   the first non-empty upload, so a shapes-only host never pays for them.
5. `Renderer::recreate_surface()` handles a window that dies and comes back
   under a live process without rebuilding the device, pipelines or textures.
   It reports incompatibility (format/colour-space change) instead of guessing.

## Ownership and lifetime

- The type that creates a Vulkan handle destroys it. `Renderer` owns the
  device, swapchain, pipelines and atlases; it exposes borrowed handles
  (`vce::vk::device(r)`, `vce::vk::queue(r)` in `gpu/renderer_vk.hh`,
  `vce::textAtlasImage(r)` in `text/text_atlas_vk.hh`) for a consumer that needs to
  write the atlas itself. `renderer.hh` and `platform.hh` include no Vulkan
  (`check_deps.py` enforces it); `SurfaceProvider` uses opaque `VceInstance`/`VceSurface`.
  `vce::vk::deviceInterop(r)` bundles those handles, the queue family and the
  features the Renderer enabled for a consumer that adopts the device in another
  library (vk_compute, [ADR 0011](decisions/0011-vk-compute-relationship.md);
  vk_canvas itself depends on neither).
- `OverlayRasterizer` and `ImageLayer` are renderer-internal owners with
  explicit `cleanup()`. Copy construction/assignment is deleted on all three;
  a copy would double-free. `owner_semantics_test` pins this at compile time.
- `Canvas` owns nothing on the GPU. It appends to caller-owned vectors; the
  caller clears/reuses them once per frame.
- `AssetReader`/`SurfaceProvider`/`FrameWaker` are borrowed by reference for
  the renderer's lifetime. The host outlives the renderer.
- `wip/` is not part of any target and has no lifetime guarantees.

## Error handling

Phase 3 applied this policy (see [`RELIABILITY.md`](RELIABILITY.md) and
[ADR 0003](decisions/0003-vulkan-error-and-recovery-policy.md)):

- Every Vulkan call that can fail is checked with file/line/result context.
- Construction fails loudly and leaves no half-initialized owner.
- `cleanup()` is idempotent and safe after a partial init.
- Recoverable conditions (out-of-date/suboptimal swapchain, surface lost,
  device lost) are reported through a return value or status, not an exception
  from a destructor or a hot-path call.
- No `vkQueueWaitIdle` in a per-frame path unless the caller explicitly asked
  for it.

Recovery paths are covered by `renderer_lifecycle_test`; validation runs are
part of `tools/audit.sh`.

## Threading contract

- `Renderer::draw()`, swapchain recreation and texture upload are render-thread
  operations.
- `Renderer::update_camera_frame()` may be called from another thread; the
  Android HWB path is guarded by `hwb_mutex_` and the pending frame is consumed
  on the render thread.
- `FrameWaker::wake()` may be called from any thread; the platform
  implementation owns its synchronization.
- `Renderer::consume_frame_ready()` / the atomic wake flag are the cross-thread
  signal. Nothing else is implicitly thread-safe.
- `app_shell` hosts own their event queues and document their own locking.

## Public-header boundaries

- `core/base/types.hh` is a base-level header and `core/draw/canvas.hh` is a
  draw-level header; neither may pull Vulkan or platform SDKs.
- `core/gpu/renderer.hh` is a GPU-level header; it exposes Vulkan types and the
  platform seam, and hides its state behind `std::unique_ptr<Impl>`. `ui/` must
  not include it.
- `core/gpu/output_target.hh` is Vulkan-free: local `OutputFormat` /
  `OutputColorSpace` plus a compatibility overload that appears only when
  vulkan.h was included first. `core/gpu/platform.hh` is the only core header
  allowed to depend on Vulkan's platform surface types; it is implemented by
  the backends.
- `app_shell/host.hh` and `app_view.hh` are the program seam; they use portable
  `LayoutRect`/`ColorRef`, not Win32 types.

## Known deviations (tracked in the roadmap)

- The largest engine TU is `core/gpu/overlay.cc` at 677 lines; it is one
  subsystem (tiling/coverage), not a mixed TU. The renderer split's largest TU
  is `renderer.cc` at 632 lines. No further split is justified by the Phase 4
  size measurements.
- `core/base/vce_log.hh` and `core/gpu/renderer_vk.hh` contain guarded platform
  includes (the logging shim and the Android camera path). They are allowlisted
  in `check_deps.py`.
- Audit finding 8 remains open: long historical narratives in code comments
  should move to `docs/decisions/`, leaving invariants in code.

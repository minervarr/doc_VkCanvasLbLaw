# Module index

Status: canonical, 2026-12-19. This is the audit index: what exists, what it
depends on, what tests it, and whether it is compiled. Update it whenever a file
moves, a target is split, or a test is added.

Current shape: **55 compiled `.cc` files** — 29 in the nine engine module
directories (`geom/`, `color/`, `paint/`, `base/`, `input/`, `layout/`, `draw/`, `text/`, `gpu/`) and 26 under `ui/`
(25 in `vk_canvas_ui`, one demo in `vk_canvas_ui_demo`). Engine targets:
`vk_canvas_base` (base + input + layout), `vk_canvas_draw`, `vk_canvas_text`, `vk_canvas_gpu`,
plus the CPU-only value targets `vce_geom`, `vce_color`, `vce_paint` below base;
`vk_canvas_engine` is the base+draw+gpu interface (shapes only), and the toolkit is
`vk_canvas_ui`. `vk_canvas_core` is deprecated: an INTERFACE alias of `vk_canvas_engine` +
`vk_canvas_text` + `vk_canvas_ui` that prints a CMake deprecation message, removed
next release. Replacement link sets: engine = `vk_canvas_engine`; text =
`vk_canvas_engine vk_canvas_text`; ui = `vk_canvas_engine vk_canvas_text vk_canvas_ui`.
`-DVCE_BUILD_UI=OFF` configures without the toolkit; the option defaults ON.
`tools/check_deps.py` checks the per-target source inventory, every include edge
of the layer graph (core, ui, app_shell, platform, consumers; see
[`ARCHITECTURE.md`](ARCHITECTURE.md)), the exact link set of every target, and the
platform/WIP/UI include rules. Rationale for the
boundaries is in [`decisions/`](decisions/README.md). Release module objects
carry function/data sections and consumers link with section GC
(`cmake/VceModules.cmake`), so an unused function inside a pulled object is
dropped as well.

## Compiled engine

Files are module-relative. `base/`, `input/` and `layout/` compile into
`vk_canvas_base`; `draw/` into `vk_canvas_draw`; `text/` into `vk_canvas_text`; `gpu/` into `vk_canvas_gpu`.

| Module | Files | Lines | Depends on | Tests | Notes |
|---|---|---|---|---|---|
| geometry | `geom/vce_geom.hh`, `geom/geom.cc` | ~90 | stdlib only | `paint_test` | `vce_geom`. `Vec2`, `Rect`, `Transform2D` (compose, inverse). |
| colour | `color/vce_color.hh`, `color/color.cc` | ~190 | stdlib only | `color_test` | `vce_color`. `Color`, sRGB/linear, premultiply, `OutputEncode` policy + `authoredToOutput`, 8-bit/BGR packing, **the one palette** (`palette::`; `col::`, `ui::Colors` and `ColorRef` resolve to it). |
| paint | `paint/vce_paint.hh`, `paint/paint.cc` | ~160 | vce_color, vce_geom | `paint_test` | `vce_paint`. `Paint` (solid / linear / radial, up to 8 stops), `Stroke` (width, cap, join; Round/Round default), `FillRule`. |
| value types | `base/types.hh`, `base/texture.hh` | ~97 | vce_color, vce_geom | header check | `types.hh` is now an adapter re-exporting `Color` and `Rect`; texture handle/format. Must stay Vulkan-free. |
| record layout | `draw/record_layout.hh` | ~75 | base, color, geom | compile-time | The one header with the `static_assert`s on curve record (20 floats), shape vertex (14), `Color`/`Rect`/`ImageDraw` sizes and offsets. |
| logging | `base/vce_log.hh` | ~30 | stdlib, guarded `android/log.h` | header check | Allowlisted platform shim. |
| platform seam | `gpu/platform.hh` | ~36 | Vulkan, `base/asset_io.hh` | header check | The only core header with platform surface types; implemented by the backends. |
| input | `input/input.hh`, `input/keys.hh`, `input/frame_input.*`, `input/gesture.*` | ~398 | types/stdlib | `frame_input_test`, `gesture_test` | `FrameInput` is the per-frame edge detector; `GestureRecognizer` is the touch classifier. |
| layout/animation | `layout/layout.*`, `base/animated_float.*` | ~163 | types/stdlib | `layout_test`, `animated_float_test` | Pure math: scale, dock, cursors, interpolation. |
| text data | `base/text_buffer.*`, `base/undo_redo.*` | ~360 | stdlib | `text_buffer_test`, `undo_redo_test` | Gap buffer + edit history. No Canvas, no font, no Vulkan. |
| draw | `draw/canvas.*` | ~800 | types, texture, vce_paint | `canvas_records_test` | Shapes, images, clip, rotation: emits curve records or SDF shape quads. No text, no font header or link. `ImageTone` holds the tone/HDR state; an emitter seam (`curves()`, `appendCurve()`, `clipCurvesFrom()`, `rotate()`, `attachment()`) serves vk_canvas_text. The test inspects the floats directly. |
| text | `text/text_canvas.*`, `text/text_compat.hh` | ~640 | draw, gpu, font_core, font_gpu | `text_paths_test`, `text_api_test`, `text_fit_test`, probes | `TextCanvas::of(canvas)`: Sharp routing (`useTextAtlas`), Exact (`useExactText`), `textTransformed`, measurement, `mathGlyph`, `button`, `occlude`. `textOf(canvas)` is the migration bridge. |
| text atlas pass | `text/text_atlas.*`, `text/text_atlas_pass.hh`, `text/text_atlas_{upload,pipeline}.cc`, `text/text_atlas_vk.hh` | ~850 | gpu (`renderer_vk.hh`), font_core | `gpu_smoke_test`, `text_edge_probe` | `vce::TextAtlasPass`, the Renderer's `RenderPassHook` for text: atlas image, quad pipeline, per-frame VBOs. `vce::uploadTextAtlas(renderer, font)` registers it. |
| text helpers | `text/text_util.*`, `text/responsive_text.hh`, `text/text_cover.hh`, `text/font_assets.hh` | ~330 | TextCanvas, types | `text_cover_test`, `text_fit_test` | Truncate/wrap/center, text-size formula, linear-light coverage math, `VfeAssets` adapter. |
| GPU orchestration | `gpu/renderer.hh`, `gpu/renderer_impl.hh`, `gpu/renderer.cc`, `gpu/renderer_api.cc`, `gpu/renderer_{device,swapchain,camera,shapes,readback,vk}.cc`, `gpu/renderer_vk.hh`, `gpu/vk_util.hh` | ~3,050 | platform, canvas, overlay, image_layer, output_target, vk_check | `gpu_smoke_test`, `renderer_lifecycle_test`, probes | **Split.** Public header is a pimpl; largest renderer TU 632 lines. Checked calls, device/surface-loss state. `renderer_text*.cc` is the atlas quad pipeline and stays here (text sits above gpu; see ARCHITECTURE). |
| checked calls | `gpu/vk_check.hh` | ~85 | Vulkan headers | `vk_result_test` | Abort/throw/return policies plus the VkResult classifier; no device needed. |
| overlay rasterizer | `gpu/overlay.*` | ~800 | platform, output_target, vk_check | probes | Compute tiling/coverage path; large resources lazy; init reports shader failure. Largest engine TU (677 lines) but one subsystem. |
| image layer | `gpu/image_layer.*` | ~670 | platform, texture, output_target, vk_check | probes | Texture upload/draw/reaper; upload failures clean up after themselves. |
| output target | `gpu/output_target.*` | ~400 | stdlib only | `output_target_test` | Vulkan-free format/colour-space resolution; the Vulkan adapter is a guarded compatibility overload. |
| headless | `gpu/headless.*` | ~70 | platform | probes, `renderer_lifecycle_test` | `VK_EXT_headless_surface` provider for capture/tests; `set_extent()` drives resize/minimize. |
| art texture | `gpu/art_texture.*` | ~51 | platform, texture, img_decode | none yet | Read file → decode → texture. Candidate for a CPU/GPU integration test. |
| benchmark | `dev/bench/*` | ~380 | text, gpu | none (timing, not a test) | `canvas_bench`: headless 1080p UI frame, p50/p95; results in `PERFORMANCE.md`. |
| vk_compute seam | `dev/vkc_interop/*`, `gpu/renderer_vk.hh` (`deviceInterop`) | ~220 | gpu, optional `VKC_DIR` | `vkc_interop_test` (skips without vk_compute) | Consumer-side proof for ADR 0011; vk_canvas never links vk_compute. |
| capture | `capture/*` | ~190 | engine | `capture_smoke_test` | Dev tool, not part of the library. No window system: frame from `--frame`/config, shaders from `<exe>/assets`. |

## `ui/` toolkit

Built as `vk_canvas_ui`, which links `vk_canvas_text`, `vk_canvas_draw` and `vk_canvas_base`.
Its sources and headers include no Vulkan and no `gpu/` header; the final link
still carries libvulkan because the font-engine archive (`FONT_ENGINE_DIR`) does.
Link `vk_canvas_ui` explicitly; the deprecated `vk_canvas_core` alias still carries it for one release.

| Module | Files | Lines | Depends on | Tests | Notes |
|---|---|---|---|---|---|
| widget contract | `ui/widgets.hh` | 353 | canvas, frame_input | all widget tests | Public structs, styles, geometry/draw declarations. |
| widget helpers | `ui/widgets_internal.hh`, `ui/widgets_text_fit.cc` | ~45 | canvas, text_util | indirectly | Shared `vcenter`/`drawLabelFit` and the opt-in `applyTextFit` policy. |
| context + state | `ui/context.*`, `ui/state.*`, `ui/id.hh` | ~346 | canvas, frame_input, widgets | `context_widgets_test`, `context_demo_test` | Per-frame theme/type binding plus persistent hot/active/focus/scroll/text-edit state; stable FNV Ids. |
| type roles + theme | `ui/theme/theme.hh`, `ui/type.hh` | ~172 | base types, type scale, widgets::TextFit | `theme_test`, `ui_state_test` | Dark/light presets, token overrides, density; role size + overflow policy. |
| context widgets | `ui/widgets_context.hh`, `ui/ctx_*.cc` | ~335 | context, theme, legacy widgets | `context_widgets_test` | Toggle/radio/slider/button/text field/scroll list/label over `ui::Context`; legacy `widgets::` API unchanged. |
| text field | `ui/widgets_text_field.cc` | 295 | canvas, keys | `ui_state_test` | UTF-8-safe editing, click mapping, draw. |
| toggle | `ui/widgets_toggle.cc` | 27 | canvas | `widget_geometry_test` | Switch row. |
| radio | `ui/widgets_radio.cc` | 47 | canvas | none yet (draw path) | Content-fitted pill, dot row. |
| stepper | `ui/widgets_stepper.cc` | 35 | canvas | `widget_geometry_test` | − value + cluster. |
| slider | `ui/widgets_slider.cc` | 57 | canvas | `widget_geometry_test` | Geometry + value mapping. |
| segmented | `ui/widgets_segmented.cc` | 35 | canvas | `widget_geometry_test` | N-way exclusive row. |
| dropdown | `ui/widgets_dropdown.cc` | 43 | canvas | none yet (draw path) | Closed field + chevron. |
| scroll list | `ui/widgets_scroll_list.cc` | 68 | canvas | `widget_geometry_test` (height only) | Windowed rows, pill/underline styles. |
| table | `ui/widgets_table.cc` | 121 | canvas | `widget_geometry_test` (header) | Sortable header, windowed body. |
| button/group | `ui/widgets_button.cc`, `ui/widgets_group_header.cc` | ~61 | canvas, text_util | none yet (draw path) | Fit/two-line button; section label. |
| text area | `ui/textarea.*` | ~253 | canvas, font | none yet | Scrollable, wrapped text view. |
| plot view | `ui/plotview.*` | ~345 | canvas | none yet | Plot widget. |
| pager | `ui/pager.*`, `ui/pager_draw.cc` | ~163 | types; draw half uses Canvas | `pager_test` | Page model tested without Canvas; `drawDots()` is separate. |
| demo | `ui/demo/settings_screen.*` | ~95 | context, widgets_context | `context_demo_test` | Separate `vk_canvas_ui_demo` consumer target; values only in app state. |

Splitting `widgets.cc` into one TU per widget is what makes the one-widget
`size_ui_toggle` probe 32.8 KB smaller than `size_ui_all_widgets`
(`docs/PERFORMANCE.md`); it also gives each widget an independently auditable
file. The font engine, not widget code, dominates any text-drawing binary.

`core/tests/` holds 21 test binaries (17 CPU-only plus the 4 GPU tests
`text_edge_probe`, `shape_outline_probe`, `gpu_smoke_test`,
`renderer_lifecycle_test`); `ui/tests/` holds 7 (`pager_test`,
`widget_geometry_test`, `ui_state_test`, `theme_test`, `context_widgets_test`,
`context_demo_test`, `frame_alloc_test`); `app_shell/tests/` holds 5. The
dev ctest tree registers 40 tests (the 33 above plus the font engine's 7 `vfe_*` tests); 40/40 pass on this
machine as of 2026-12-19, and the whole set is leak-free
under ASan+UBSan. The text tests use the canonical `assets/fonts` face when
checked in, otherwise the small face in the font engine checkout (`FONT_ENGINE_DIR`); with neither
they skip (exit 77). Shaders compile to SPIR-V 1.3 through glslang because the
renderer asks for a Vulkan 1.1 device.

## Not compiled: `wip/`

~75 lines. No target, no supported API. Phase 6 deleted `canvas_host`, `vulkan_state`,
`compute_context`, `text_editor` and `font_weight.hh` (git history keeps them;
reasons in [`../wip/README.md`](../wip/README.md)).

| File | Status |
|---|---|
| `archive.*` | Portable persistence prototype; unused by the engine. Decide with a consumer. |

## Platform backends

| Backend | Files | Status |
|---|---|---|
| Linux/Wayland | `platform/linux/*` | builds `vk_canvas_wayland`; no shader compilation in this target |
| Windows | `platform/windows/*` | Win32 + `Build.bat`; compiles shaders via `VceShaders.cmake` |
| Android | `platform/android/*` | Gradle + NDK; camera/HWB path lives in `core/gpu/renderer_camera.cc` behind `__ANDROID__` |

## app_shell

`app_shell/` is a top-level directory in this repository, not a separate one.
Portable target: `ui_metrics`, `ui_orientation`, `utf16_utf8`, `app_paths`
(desktop). Hosts: Win32, Wayland, Android. The four CPU-only tests are wired
through `dev/CMakeLists.txt` and run in the same `ctest` as the engine; the
UTF-16 libFuzzer harness lives in `app_shell/dev/fuzz/utf16_fuzz.cc` and is
built by `dev/fuzz/` (`VCE_DEV_BUILD_FUZZ=ON`). `ui_metrics` now includes only
the base-layer `type_scale.hh`; `computeUiMetrics(shortSide, minReadablePx)`
takes the app's font-derived floor, so no generated header is required.

## Updating this index

- Add a row when a file or module is added.
- Move a row to `wip/` when a prototype is quarantined.
- Name the test binary that actually covers the module; "none yet" is honest
  and visible.
- Keep the compiled-source count in sync with `tools/check_deps.py`.

# Performance baseline

Status: fifth update, 2026-12-19: a real benchmark scene (`canvas_bench`) and
the measured verdict on three reviewed costs, see "Measured improvements".
Fourth baseline, 2026-10-31 (post-Phase-6 performance pass). Phase 0
and Phase 1 numbers remain below as historical references. Phase 4 adds the
per-feature binary-size table, its budgets and the LTO measurement; the post-6
pass adds CPU/shader measurements and the measured-zero allocation test. Frame
numbers are still smoke measurements, not frame-rate claims.

## Reference machine

| | |
|---|---|
| Date | 2026-10-31 |
| OS | Linux 7.2.11-arch1-1 x86_64 |
| CPU | Intel Core i7-11800H @ 2.30 GHz, 16 threads |
| GPU | Intel TigerLake-H UHD Graphics + NVIDIA RTX 3050 Mobile (GA107M) |
| Vulkan ICDs present | `intel_icd`, `intel_hasvk_icd`, `nouveau_icd` |
| Vulkan loader | 1.4.363 |
| Compiler | GCC 16.2.1 20260810 |
| CMake / Ninja | 4.4.4 / 1.13.2 |
| Build flags | Debug: `-g -O2`; Release: CMake Release, then the module's deliberate `-O2` (see the post-6 section) |
| Build trees | `/tmp/opencode/vk-baseline-{debug,release}`, `/tmp/opencode/app-shell-release` |

This is a laptop with hybrid graphics. Treat absolute numbers as a local
reference, not a hardware-independent claim. Record the machine with every
future baseline.

**Decision (2026-10-31):** this machine is the reference for size and timing
budgets. Any CI uses lavapipe for deterministic correctness runs only; it is not
a timing or size baseline, and no timing gate belongs in CI until a real
benchmark scene exists. The scene now exists (`canvas_bench`), but the iGPU's
two clock states make a single run unfit for a gate; A/B only.

## Build and test

| Measurement | Result |
|---|---|
| Vk dev configure (Debug) | 0.49 s |
| Vk dev build (Debug, cold) | 10.6 s |
| Vk unit tests (11, Debug) | 0.02 s total |
| app_shell standalone dev configure (Release) | 1.26 s |
| app_shell standalone build (Release, cold) | 4.5 s |
| app_shell unit tests (4, Debug; same `ctest` in the Vk dev tree) | 0.00 s total |

Commands:

```bash
cmake -S Vk_Canvas_Lb_LAW/dev -B /tmp/opencode/vk-baseline-debug -G Ninja -DCMAKE_BUILD_TYPE=Debug
cmake --build /tmp/opencode/vk-baseline-debug
ctest --test-dir /tmp/opencode/vk-baseline-debug --output-on-failure
```

## Static library and minimal-link size

| Artifact | Size |
|---|---|
| `libvk_canvas_core.a`, Debug | 4,866,844 bytes |
| `libvk_canvas_core.a`, Release | 386,596 bytes |
| — Release `.text` / `.data` / `.bss` | 185,709 / 296 / 0 bytes |
| `libapp_shell.a`, Release | 22,460 bytes (text 8,506) |
| Minimal layout-only executable, stripped | 14,472 bytes |
| Minimal Canvas + font executable, stripped | 952,888 bytes |

The two minimal executables answer the "unused code" question concretely:

- The layout-only binary references `dockTop`, so the linker pulls only
  `layout.o` from the archive: ~14 KB including startup.
- The Canvas binary pulls `canvas.o`, which references the font engine's text
  helpers, so the font engine comes with it: ~953 KB stripped.

This is the object-file granularity effect described in the roadmap, not a
runtime cost. Phase 4 did the split and section GC; the measured result is in
"Phase 4 pay-for-use baseline" below (the Canvas floor drops from ~953 KB to
~23 KB).

## Phase 1 re-baseline (2026-10-31)

The umbrella is now an INTERFACE target, so there is no single
`libvk_canvas_core.a`. The release archives are measured per module.

| Measurement | Result |
|---|---|
| Dev configure, Release, no platform/capture | 0.39 s |
| Dev build, Release cold, no platform/capture | 9.3 s |
| `libvk_canvas_base.a`, Release | 42,202 bytes (text 16,810 / data 128) |
| `libvk_canvas_draw.a`, Release | 162,410 bytes (text 89,278 / data 16) |
| `libvk_canvas_gpu.a`, Release | 217,866 bytes (text 84,227 / data 200) |
| Module archives, total | 422,478 bytes (text 190,315 / data 344) |
| Minimal layout-only executable, stripped | 14,472 bytes |
| Minimal Canvas + font executable, stripped | 952,888 bytes |
| Full CTest run, Debug (14 tests) | 0.24 s; 11 unit + 3 gpu, all pass |

The minimal binaries are unchanged from Phase 0, which is the useful result:
splitting the renderer did not change what a small consumer pays. The module
archive total is ~9% larger than the old single archive for the same code; that
is archive bookkeeping, not runtime cost, and Phase 4 measures the linked
result.

Commands:

```bash
cmake -S Vk_Canvas_Lb_LAW/dev -B /tmp/opencode/vk-release -G Ninja \
      -DCMAKE_BUILD_TYPE=Release -DVCE_DEV_BUILD_PLATFORM=OFF \
      -DVCE_DEV_BUILD_CAPTURE=OFF
cmake --build /tmp/opencode/vk-release
# minimal layout consumer
g++ -std=c++17 -O2 -Icore/layout -Icore/base <main.cc> \
    /tmp/opencode/vk-release/core/libvk_canvas_base.a -o min_layout
```


## Phase 4 pay-for-use baseline (2026-10-31)

### Build policy

Release-like configurations (`Release`, `RelWithDebInfo`, `MinSizeRel`) now
compile the module targets with `-ffunction-sections -fdata-sections` and link
consumers with `-Wl,--gc-sections` (MSVC `/Gy` + `/OPT:REF`, Apple
`-Wl,-dead_strip`). The policy lives in `cmake/VceModules.cmake`; the option
`VCE_CANVAS_FUNCTION_SECTIONS=OFF` reproduces the old behaviour for the
comparison below. Debug builds stay section-free.

`tools/size_report.sh` builds `dev/size/` twice (GC on/off) and checks
`tools/size_budgets.txt`. The probes are link-only consumers and never run:

| Probe | References |
|---|---|
| `size_layout` | `dockTop` only (`vk_canvas_base`) |
| `size_canvas_rect` | `Canvas` constructor + `rect()` (`vk_canvas_draw`) |
| `size_ui_geometry` | widget geometry helpers only, no Canvas (`vk_canvas_ui`) |
| `size_ui_toggle` | one drawn widget (`vk_canvas_ui`) |
| `size_ui_all_widgets` | every drawn widget (`vk_canvas_ui`) |
| `size_gpu_renderer` | `Renderer::draw` forwarder (`vk_canvas_gpu`) |

### Linked, stripped feature probes

Archives are static; the executable is the honest app-facing number.

| Probe | GC off | GC on (shipped) | GC saves | GC-on `.text` |
|---|---:|---:|---:|---:|
| `size_layout` | 14,472 | 14,464 | 8 | 1,633 |
| `size_canvas_rect` | 952,888 | **22,864** | 930,024 | 15,082 |
| `size_ui_geometry` | 981,592 | **14,592** | 967,000 | 4,143 |
| `size_ui_toggle` | 952,888 | **936,488** | 16,400 | 893,994 |
| `size_ui_all_widgets` | 989,792 | **969,288** | 20,504 | 927,557 |
| `size_gpu_renderer` | 126,296 | **48,040** | 78,256 | 41,462 |

Module archives grow slightly with section GC (more section headers); that is
archive bookkeeping, not app cost:

| Archive | GC off | GC on | GC-on `.text` |
|---|---:|---:|---:|
| `libvk_canvas_base.a` | 44,164 | 55,212 | 247 |
| `libvk_canvas_draw.a` | 76,150 | 91,270 | 27,492 |
| `libvk_canvas_gpu.a` | 285,552 | 319,848 | 9,351 |
| `libvk_canvas_ui.a` | 113,646 | 127,494 | 526 |

What these numbers answer:

- **A primitive-only Canvas app pays ~23 KB, not ~953 KB.** Without section GC
  the linker extracts the whole `canvas.o`, whose unused text methods reference
  the font engine. With GC those sections are dropped before archive extraction,
  so the font engine is linked only when text is actually referenced.
- **Pure widget geometry costs ~14.6 KB.** Drawing text is what costs: the
  one-widget probe is 936 KB, i.e. ~921 KB of font engine, not widget code.
- **One widget no longer pays for every widget.** `size_ui_all_widgets` minus
  `size_ui_toggle` is 32,800 bytes with GC (36,904 without). `ui/widgets.cc` was
  split into one TU per widget, so the toggle probe keeps
  `widgets_toggle.o` + shared helpers instead of a 730-line object.
- **The Renderer entry point costs ~48 KB** plus the shared Vulkan loader.
  Its per-subsystem TUs are already the right granularity; no further split is
  justified by these measurements.

Source, compile time and audit surface are paid regardless of what the linker
keeps; this table measures only the binary an app ships.

### Budgets

`tools/size_budgets.txt` holds the gates for the GC-on column (stripped bytes),
with roughly 10% headroom over the measurement above:

| Probe | Budget |
|---|---:|
| `size_layout` | 16,000 |
| `size_canvas_rect` | 26,000 |
| `size_ui_geometry` | 16,000 |
| `size_ui_toggle` | 1,040,000 |
| `size_ui_all_widgets` | 1,080,000 |
| `size_gpu_renderer` | 55,000 |

`size_gpu_renderer` was re-baselined 2026-12-19 (P1.5b): 48,072 to 72,744 bytes
stripped, budget 55,000 to 80,000. `Renderer::draw()` now bakes pending raster
misses at frame begin, so the atlas upload code (`uploadTextAtlas`,
`uploadMsdfAtlas`, `updateMsdfAtlasPages`, `createMsdfPipeline`, about 24 KB) is
reachable from `draw()` and no longer garbage-collected out of a draw-only link.
It is the linked cost of the automatic bake; every real renderer consumer
already carried that code through `initMsdf`. The GC-off column is unchanged.

`size_gpu_renderer` went back down in phase 6 (2026-12-19): 72,744 to 48,072 bytes
stripped (measured by `tools/size_report.sh`, Release, section GC on; GC off
113,992), budget 80,000 back to 55,000. The atlas pipeline (`uploadAtlas`,
`uploadFull`, `updatePages`, `createPipeline`, the same ~24 KB) moved into
`vk_canvas_text` (`text/text_atlas_*.cc`) and `draw()` now reaches it only
through the `RenderPassHook` virtual call, so a draw-only link carries none of
it; a consumer that uploads a font links it through `vk_canvas_text` exactly as
before. `size_canvas_rect` is unchanged (35,120 GC off, 18,720 GC on).

`tools/audit.sh` runs the report and fails on a budget overrun. These are
per-machine: re-baseline deliberately when the compiler, libc or font-engine
submodule changes; `VK_SIZE_BUDGET=0` reports without gating.

### LTO (optional)

`VCE_CANVAS_LTO=ON` (or the dev tree's `VCE_DEV_LTO=ON`) enables CMake IPO on the
module targets and the targets built with them. A consumer must also enable IPO
on its final executable so the link runs through the LTO plugin.

Measured on the reference machine, same sources:

| Measurement | LTO off | LTO on |
|---|---:|---:|
| Release build, 174 targets incl. size probes (cold) | 9,704 ms | 10,121 ms (+4.3%) |
| Debug dev tree, 249 targets (cold) | 11,944 ms | 11,818 ms (noise) |
| `size_ui_toggle`, stripped | 936,488 | 932,392 (−0.4%) |
| `size_ui_all_widgets`, stripped | 969,288 | 961,104 (−0.8%) |
| `size_canvas_rect` / `size_layout` / `size_gpu_renderer` | 22,864 / 14,464 / 48,040 | unchanged (±8) |
| `gpu_smoke_test` CPU total, median of 5 | 0.059 ms | 0.060 ms |
| `gpu_smoke_test` fence wait / record, median | 0.002 / 0.003 ms | 0.002 / 0.004 ms |

The tiny scene in `gpu_smoke_test` cannot show a frame-time win, and the
sub-1% binary improvement does not pay for a 4% Release build-time increase.
LTO stays opt-in; it needs a real scene measurement before anyone claims it.

Commands:

```bash
Vk_Canvas_Lb_LAW/tools/size_report.sh          # table + budget gate
VK_SIZE_BUDGET=0 Vk_Canvas_Lb_LAW/tools/size_report.sh   # report only

cmake -S Vk_Canvas_Lb_LAW/dev -B /tmp/opencode/vk-lto -G Ninja \
      -DCMAKE_BUILD_TYPE=Release -DVCE_DEV_LTO=ON \
      -DVCE_DEV_BUILD_SIZE_PROBES=ON -DVCE_DEV_BUILD_SHADERS=OFF \
      -DVCE_DEV_BUILD_PLATFORM=OFF -DVCE_DEV_BUILD_CAPTURE=OFF
cmake --build /tmp/opencode/vk-lto
```

## Post-Phase-6 CPU and shader pass (2026-10-31)

A review of the frame-build hot paths, measured on the reference machine with
GCC 16.2.1. All numbers are local; the scene sizes and methodology are stated
because none of this is a frame-rate claim.

### Build policy

- **Shaders now compile at `-O2`.** Slang's default is `-O1`; the shipped
  `shape_frag.spv` fell from 9,368 to 8,092 bytes and from 550 to 450 SPIR-V
  instructions (counted with `spirv-dis`) with no semantic change. C++ already
  used `-O2`, so this removes the mismatch between the two halves.
- **C++ stays at `-O2`, including Release.** Release's default `-O3` was
  measured and rejected: `size_canvas_rect` grew from 22,864 to 26,960 bytes
  (+18%) while the rect/segment/triangle microbenchmark was unchanged
  (18.2 vs 18.1 ns per three primitives). The pay-for-use budget wins until a
  real scene shows otherwise. `cmake/VceModules.cmake` states this explicitly.

### CPU frame build

| Change | Before | After |
|---|---:|---:|
| `Canvas` rect + segment + triangle emission | 43.8 ns / set | 17.3 ns / set |
| `wrapText`, 4,400 chars, fixed 5 px font | 0.048 ms / call | 0.022 ms / call |
| `wrapText` allocations for 63 output lines | one per measured prefix (O(n²)) | 63 (one per line) |
| `ui::Context` steady-state frame (label, toggle, radio, slider, text field, scroll list) | not measured | **0 allocations** after warm-up |

What changed:

- `Canvas` emits all six vertices of a text/shape quad with one vector growth
  instead of 54 `push_back`/insert calls, and curve records are written in
  place after one `resize`.
- `wrapText` uses `Canvas::prefixFitStyled` (one accumulating walk) instead of
  measuring `substr(0, i)` for every codepoint; `splitTwoLines` no longer
  copies and front-erases the remainder.
- Label/button/radio/scroll-list fitting measures once and keeps the original
  `string_view` when no truncation is needed; `scrollList` no longer builds a
  `vector<ListRow>` the context layer discards; the text field writes its
  buffer back only when it changed; app_shell's event pumps reuse their
  pending-event vector.
- `frame_alloc_test` pins the zero-allocation result. It uses the built-in
  stroke font and no renderer, so it proves the frame-build path, not atlas
  upload, glyph baking or GPU work.

### Size after the pass

The six feature probes remain within `tools/size_budgets.txt`; the UI probes
are slightly smaller than the Phase 4 baseline because the same frame now
contains less code:

| Probe | Phase 4 (GC on) | After |
|---|---:|---:|
| `size_layout` | 14,464 | 14,464 |
| `size_canvas_rect` | 22,864 | 22,864 |
| `size_ui_geometry` | 14,592 | 14,592 |
| `size_ui_toggle` | 936,488 | 928,296 |
| `size_ui_all_widgets` | 969,288 | 961,104 |
| `size_gpu_renderer` | 48,040 | 48,040 |

### Reviewed, not changed

These are real costs, left alone because each needs a scene or a deliberate
memory tradeoff. The first, second and the text-walk item of the third bullet
were measured on a real scene on 2026-12-19; the numbers and the verdict (none
reaches a 5% win, nothing was changed) are in "Measured improvements (2026-12-19)"
below:

- The overlay compute path is single-buffered, so any frame with curve records
  waits out the other frame slot (`Renderer::draw`). Double-buffering the
  output image + tile/row/curve buffers costs roughly 28 MB at 1080p; the
  shape path (empty curves) already gets full two-frame overlap.
- `coverage.slang` insertion-sorts up to 256 curve indices **per pixel** for
  painter ordering. It only runs on the curve/bitmap-text path; a per-tile
  sorted list or a sort pass would remove it.
- `Canvas` still walks text once to measure and once to emit for
  `textCentered`/`textRight`, and the SDF shape path uses six vertices per
  shape where instancing could use one.
- `TextFont` glyph/kern lookups are hash tables per codepoint; a direct-mapped
  glyph cache is possible but belongs to the font-engine submodule.
- PGO and `-march=native` are not used: they are not portable, and no scene
  measures them.

## Render on demand (2026-12-19)

Author's requirement: "My GPU was burning... I don't want that on any option."
Live apps now draw only after input, a window event, `requestFrame()`, a
cross-thread post, or while an animation asks for its next frame; see
`app_shell/CLAUDE.md` and the `frame_scheduler.hh` state machine (CPU test
`frame_scheduler_test`).

**What drove frames before.** The app owns the loop. `Host::pump(false)` on
Wayland blocked in `poll()` with a **250 ms timeout** (4 wake-ups a second even
when idle); Win32 and Android already blocked indefinitely. The in-repo
`platform/windows/main.cc` demo drew on every loop iteration (`PeekMessage` then
`draw`, no pacing), and `Renderer`'s default present policy is `Latency`
(MAILBOX), which does not throttle to the display, so a loop like that runs
flat out (fixed below: FIFO is now the default) and keeps the GPU busy: that is the burn. Android's and Wayland's
`invalidate()` were no-ops and a worker thread had no way to request a frame.

**Setup.** `app_shell/os/idle_sample.cc` (640x360 window, one panel and a
button; nothing moves unless clicked), Release build, current Wayland session
(`WAYLAND_DISPLAY=wayland-1`), no input during the run. The renderer selected
**Intel UHD Graphics (TGL GT1), integrated**, not the NVIDIA dGPU. 3 s settle,
then a 20 s window. CPU: `/proc/<pid>/stat` utime+stime (100 Hz ticks). GPU:
Intel `rc6_residency_ms` from sysfs (`100 - RC6%` = iGPU busy; `intel_gpu_top`
and `pidstat` are not installed), plus `nvidia-smi ... -lms 500` for the
RTX 3050 (not used by the demo; recorded only to show it is untouched).
"Before" = the commit before this change built in a copy of the tree
(`-DIDLE_SAMPLE_LEGACY`, pre-P1.5c API only); "after" = this change.

| Case | Frames in 30 s run | CPU over 20 s | Wake-ups / 10 s | iGPU busy (RC6) |
|---|---|---|---|---|
| Before, demo loop (`--always`, draw every iteration) | 108561 | 638 ticks = 31.9 % of a core | n/a | 99.9 % |
| Before, dirty-flag app on the old host (250 ms poll) | 2 | 0 ticks | 40 (4/s) | see note |
| After, on demand (default) | 2 | 0 ticks | **0** | see note |
| After, `--continuous` opt-in (Latency present) | 72281 | 321 ticks = 16.1 % | n/a | 97.5 % |
| No demo running (desktop only), three runs | n/a | 0 | n/a | 94.4 %, 0.3 %, 15.6 % |

The 2 frames are startup (the first frame and the compositor's first configure
resize); a 4 s run also draws 2, so the idle 20 s window draws 0. NVIDIA
`nvidia-smi` utilisation was 0.6 to 27 % in every case including no demo: the
dGPU belongs to the rest of the desktop and says nothing about this demo.

Note on the iGPU column for the idle cases: the RC6 reading is dominated by the
rest of the desktop and was not stable between runs of the same binary (the
same after-on-demand build read 94.8 % in one window and 1.5 % in the next; the
no-demo baseline read 94.4 %, 0.3 % and 15.6 % in three runs). It is therefore only conclusive for the
two busy cases. The conclusive idle evidence is the frame counter (0 frames),
0 CPU ticks and 0 wake-ups, versus 4 wake-ups/s before. The two quiet-desktop
readings of the on-demand build were 1.8 % and 1.5 %, in line with the quietest
no-demo baseline.

**Pacing fix (same day): FIFO is the default present mode.** The `--continuous`
row above (72281 frames, about 2400 fps) shows animation still burned under
MAILBOX. `Renderer` now defaults to `PresentPolicy::Vsync` (FIFO) on every
platform; MAILBOX (`Latency`) is an explicit opt-in. Chosen over Wayland
`wl_surface.frame` callbacks because it fixes Win32 and Android too and needs no
per-host code. Same setup, 120 Hz output (`swaymsg`: HDMI-A-1 1920x1080
119.999 Hz), Intel iGPU, 30 s runs, CPU over the 20 s window:

| Case (after, FIFO) | Frames in 30 s | fps | CPU | Before (MAILBOX) |
|---|---|---|---|---|
| `--continuous` | 3486 | about 116 | 44 ticks = 2.2 % of a core | 72281 frames, 16.1 % |
| `--animate` (looping slide animation, on demand) | 3592 | about 120 | 34 ticks = 1.7 % of a core | not measured (would run unthrottled) |
| idle (default) | 2 | 0 | 0 | unchanged |

Frame rate matches the monitor refresh rate (the log reads `present
mode=2 (vsync-paced)`). iGPU busy while animating read 45 to 53 % in a noisy
desktop session (same caveat as above), versus about 98 to 100 % unthrottled.

Raw logs: `/tmp/minervarr-upgrade/p1.5c/` (`measure.sh`, `measure.out`,
`measure2.out`, `measure3.out`).

## GPU/frame timings

Measured after Phase 1: the dev tree compiles the SPIR-V assets (see
`VCE_DEV_BUILD_SHADERS`), `VK_EXT_headless_surface` is available, and the
selected device is the Intel UHD iGPU.

| Test | Result |
|---|---|
| `shape_outline_probe` | pass, 0.07 s wall (includes Renderer init) |
| `text_edge_probe` | pass, using the font-engine submodule face |
| `gpu_smoke_test` | pass, 6 frames; last frame CPU total 0.054 ms, fence wait 0.003 ms, record 0.004 ms |

`gpu_smoke_test` covers overlay curves, shapes, images, clipping, rotation,
MSDF and FrameStats, so no draw path is skipped. These are smoke numbers, not a
frame-rate claim: the frames are tiny (192x128) and the scene is one primitive
per frame.

Validation is clean on this configuration: Phase 3 pinned SPIR-V 1.3 for the
Vulkan 1.1 instance and fixed the two other findings the validation layer
exposed. `tools/audit.sh` fails on any `VUID-` or `Validation Error` in the four
GPU binaries; see [`RELIABILITY.md`](RELIABILITY.md).

To measure a real scene later:

1. Build with `-DVCE_DEV_BUILD_SHADERS=ON` (default) and a reachable `slangc`.
2. Run with `-DVCE_VK_VALIDATION=ON` while bringing up a path; the audit's
   validation stage is the same check and must stay clean.
3. Add a benchmark scene (shape count, glyph count, images, resolution) and
   use `Renderer::lastFrameStats()` plus GPU timestamps per pass.
4. Record the GPU/ICD used. Driver choice changes the result; never compare
   timings across ICDs silently.

## Allocation and steady-state goals

The frame-build target is now measured: `frame_alloc_test` overrides global
`operator new` and runs a complete `ui::Context` frame (label, toggle, radio,
slider, text field, scroll list) after four warm-up frames. It observes **0
allocations over 10 frames**. `text_fit_test` separately pins `wrapText` to one
allocation per output line instead of one per measured prefix.

Limits: both use the built-in stroke font and no renderer. They do not cover
MSDF/Raster glyph baking, atlas upload, image upload, or renderer command
recording, and a real app screen with many dynamic strings can still allocate
where it constructs those strings. Stable RSS over a long run is still the
lifecycle soak plus ASan, not a 10,000-frame RSS measurement.

## Targets and status

- 60 fps at 1080p with 2,000 SDF shapes + 5,000 glyphs on integrated graphics —
  **met for the shape + text part**: ~1,300 shapes + 3,400 glyph quads + 7 images
  take 1.4 to 2.7 ms per frame on the Intel UHD (`--no-map`). **Not met with the
  polygon map moving**: the compute overlay path takes 171 to 277 ms per frame
  (see below).
- CPU frame build under 1 ms for a typical screen — **met** on the benchmark
  scene: 0.26 to 0.42 ms to build ~1,300 shapes, ~310 strings (3,400 glyph
  quads), 7 images and a 4,800-edge polygon map (`canvas_bench`, below).
- Zero steady-state heap allocations in the UI frame build — **met for the
  measured context frame** (`frame_alloc_test`: 0 over 10 frames after
  warm-up); renderer/atlas/image paths are outside that test.
- Cold start to first frame under 100 ms on desktop (excluding asset decode) —
  **not measured**.
- Memory stable over 10,000 frames; no Vulkan object leaks at teardown — leak
  checks pass under ASan; a 10,000-frame RSS run is not recorded.
- Minimal UI binary under 1 MB stripped after module pruning — **met**:
  primitive-only Canvas 22,864 B; one drawn widget 928,296 B including the font
  engine; all widgets 961,104 B.
- Zero validation-layer errors in Debug — **met**: the validation stage is a
  gate and reports zero issues on the four GPU binaries.
- Zero unchecked Vulkan calls in Release — **not mechanically verified**: the
  three-policy rule is applied by review (ADR 0003), and no scanner proves its
  absence.

## Measured improvements (2026-12-19)

`dev/bench/canvas_bench` is the benchmark scene that the "needs a scene" items
above were waiting for. It renders one representative UI frame headless
(`HeadlessSurfaceProvider`, presentation off, 1920x1080) N times:

- ~1,300 rounded rects through the SDF shape path (list rows, cards, bars, a
  24 x 50 heat grid);
- ~310 strings in **Sharp** mode (`text`, `textCentered`, `textRight`, five
  sizes), 3,393 glyph quads;
- 7 textured images (one large, six thumbnails);
- a **polygon map**: 240 translucent, overlapping 20-gons, 4,800 curve records,
  `fillPolygons` on the compute overlay path.

Build and run (Release, any tree; not in CTest, a timing has no pass/fail):

```bash
cmake -S dev -B /tmp/minervarr-upgrade/vk-bench -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build /tmp/minervarr-upgrade/vk-bench --target canvas_bench
/tmp/minervarr-upgrade/vk-bench/bench/canvas_bench [--iters N] [--no-map] [--static-map] [--curve-ui] [--assets DIR]
```

Three loops are reported as p50 / p95 over `--iters` frames. **sync**: build the
scene (`record`), `Renderer::draw()` (`draw`), then wait for the GPU. That wait
starts from an idle GPU, so it carries the driver's wake-up latency; it is a
latency, not the cost of a frame. **pipe**: the same loop without the wait, the
interval an app sees when it keeps drawing. **redraw**: eight pre-built frames
cycled with no scene build, i.e. the GPU-bound interval. The Renderer has no GPU
timestamps, so GPU time is read as the pipe/redraw interval when it is GPU-bound
(it is, in every configuration below, as `record + draw` is 0.35 to 0.7 ms).

Machine: the reference laptop above (i7-11800H, Intel UHD TGL GT1 selected by
the Renderer as the first non-CPU device, Linux 7.3.8-arch1-1, GCC 16.2.1,
Release with the modules' `-O2`), uncommitted working tree on top of `HEAD`
`c8ec4a5` (the `deviceInterop()` accessor is the only engine change). The
NVIDIA ICD offers no `VK_EXT_headless_surface`, so this is the Intel part only.

**Noise warning.** The iGPU switches between two clock states: the same binary
gives 1.4 to 1.9 ms in one process and 2.7 to 2.95 ms in the next (shape-only and
static-map configurations), and 174 ms or 265 to 277 ms for the moving map. A
single run proves nothing. Every comparison below is **interleaved A/B**, 4 to 8
alternating runs, compared by the median of the per-run p50, and only runs in
the same clock state mean anything. An earlier A/B that showed -39% for "no
second fence wait" was exactly this artifact: the variant happened to land in
the fast state; repeated, it equalled the baseline.

### The frame, four configurations (p50 ms)

| Configuration | record (CPU) | draw (CPU) | pipe interval | redraw interval |
|---|---:|---:|---:|---:|
| default: map panning 0.37 px/frame, compute pass every frame | 0.42 | 0.23 | 173.8 (or 265 to 277) | 171.1 |
| `--static-map`: curve records unchanged, compute skipped | 0.35 | 0.10 | 2.0 to 2.9 | 2.2 to 2.95 |
| `--no-map`: shapes + text + images only (full 2-frame overlap) | 0.29 | 0.09 | 1.4 to 2.7 | 1.35 to 2.7 |
| `--curve-ui --no-map`: the heat grid (1,200 rects) on the curve path | 0.26 | 0.09 | 11.6 | 11.6 |

p95 stays within 3% of p50 for the 174 ms and 11.6 ms rows; the 1.4 to 2.9 ms rows
have p95 up to 2x p50 (clock state). Two findings that no earlier measurement
could give:

- **The moving polygon map is the frame.** 4,800 winding edges at 1080p cost
  ~174 ms of GPU compute on the Intel UHD, 65 to 125 times the entire rest of the
  frame (shapes, 3,400 glyphs, images: 1.4 to 2.7 ms). It is the only configuration
  that misses 60 fps. The winding path (`coverage.slang`, tile-row cell scan) is
  where a speed-up would have to come from; it is outside the three costs
  reviewed here and is not changed.
- The compute pass is skipped when the curve records are byte-identical to the
  previous frame (`OverlayRasterizer::uploadCurves`), so a static map costs the
  composite only (row 2).

### 1. Overlay single-buffering

Question: how much does a frame that runs the compute pass lose by waiting out
the other frame slot (`Renderer::draw`), and so how much would double-buffering
the overlay (~28 MB at 1080p, reviewed above) win? Upper bound: remove the second
fence wait entirely (temporary edit, output invalid, reverted) and A/B it.

| Scene | Baseline pipe p50 | No-wait pipe p50 | Change |
|---|---:|---:|---:|
| `--curve-ui --no-map` (6 alternating runs) | 11.690 | 11.659 | -0.3% |
| default, map panning (clock-state matched) | 174.4 | 173.9 to 174.3 | about 0% |
| `--static-map` (5 alternating runs) | 2.927 | 2.933 | +0.2% |

Verdict: **no measurable gain, not implemented.** When the compute pass runs the
frame is GPU-bound (11.6 or 174 ms against 0.35 ms of CPU record): the CPU
already overlaps the previous frame's GPU time, because `record` happens after
`draw()` submitted. What the wait removes is only the sliver between one frame's
end and the next submit. Double-buffering would spend 28 MB for under 1%.

A cheaper variant was also built and measured for real: skip the other-slot wait
when the curve records are unchanged (the frame then runs no compute pass).
`--static-map`, 6 alternating runs: pipe 2.945 baseline vs 2.834 (-3.8%), redraw
2.950 vs 2.886 (-2.2%), the difference carried by one fast-clock run. Below the
5% bar and not distinguishable from the clock noise, so it was reverted.

### 2. Coverage per-pixel sort

Question: what does `coverage.slang`'s insertion sort of up to 256 curve indices
per pixel cost? Upper bound: remove the sort (the SDF curves then composite in
tile-list order, so the output is wrong) and A/B the shader through
`--assets`; the binary is the same.

| Scene | With sort pipe p50 | Without sort | Change |
|---|---:|---:|---:|
| `--curve-ui --no-map` (6 alternating runs, 11.67 to 11.69 vs 11.13 to 11.15, every run) | 11.678 | 11.136 | **-4.6%** |
| default, map panning (4 alternating runs) | 174.49 | 177.01 | +1.4% (no effect: winding edges never reach the sort) |

Verdict: **at most 4.6% on the one scene that reaches the sort, so below the 5%
threshold, and removing it needs a tile-level ordering pass whose own cost is not
in that number. Not changed.** The sort only sees SDF curve records (rotated UI,
bitmap text, rect on the curve path); the benchmark's polygon map and all shape
or text quads never do.

### 3. Text: measure walk and emit walk

Question: `textCentered`/`textRight` walk the string once in `textWidth()` and
once to emit. A/B of 320 strings of ~14 characters, CPU only, buffers reused:

| Call | p50 ms / 320 strings | per string |
|---|---:|---:|
| `textCentered` (measure + emit) | 0.254 | 0.79 us |
| `text` at a pre-computed x (emit only) | 0.213 | 0.67 us |

The second walk costs 0.04 ms per 320 strings (0.13 us each). The benchmark frame
centres or right-aligns 85 of its 310 strings, so the extra walk is ~0.011 ms of
a 0.26 to 0.42 ms record (3 to 4%) and ~0.8% of the pipe interval even in the
fastest configuration (1.4 ms). **Not changed.**

### Summary

| Reviewed cost | Best case measured | Bar | Changed |
|---|---:|---:|---|
| Overlay single-buffering (28 MB double buffer) | 0.3% | 5% | no |
| Overlay: skip the other-slot wait on unchanged curves | 3.8% (noise) | 5% | no |
| Coverage per-pixel sort | 4.6% on curve-path UI, 0% elsewhere | 5% | no |
| Text measure + emit double walk | 0.8% of the frame | 5% | no |

No engine code changed for P1.11; the probes did not need to be re-run for it.
The only code added is `dev/bench/`.

## What to record for every future measurement

- Commit hash and build type.
- Machine/CPU/GPU/ICD and driver version.
- Compiler and flags.
- Scene: shape count, glyph count, images, overlay-vs-shape path, resolution.
- CPU build, CPU submit, GPU per-pass, frame interval, RSS/VRAM, binary size.
- Whether the run was headless or on a real surface.

## Text out of Canvas: size effect (2026-12-19)

Refactor phase 4 (`vk_canvas_text`, see `CHANGELOG.tex`) made `vk_canvas_draw`
link no font target. Measured with `tools/size_report.sh` on this machine, once
on `HEAD` extracted to a scratch tree (before) and once on the working tree
(after, the number `tools/audit.sh` printed); stripped bytes, Release:

| Probe | Before GC off | After GC off | Before GC on | After GC on |
|---|---:|---:|---:|---:|
| `size_canvas_rect` | 973,480 | 35,120 | 18,720 | 18,720 |
| `size_ui_geometry` | 1,002,200 | 1,002,224 | 14,616 | 14,616 |
| `size_ui_toggle` | 973,480 | 977,600 | 948,896 | 948,920 |
| `size_ui_all_widgets` | 1,010,392 | 1,014,512 | 977,608 | 977,632 |
| `size_gpu_renderer` | 126,280 | 126,280 | 72,744 | 72,744 |

| Archive (GC on) | Before | After |
|---|---:|---:|
| `libvk_canvas_draw.a` | 97,288 (`.text` 31,575) | 42,060 (`.text` 21,464) |
| `libvk_canvas_ui.a` | 177,104 | 180,328 |

Reading: with the shipped section GC nothing moves (the linker already dropped
the unused text code), so there is no re-baseline and **no budget in
`tools/size_budgets.txt` changed**. The gain is without GC and in the archive: a
shapes-only app no longer links the font engine at all (973,480 to 35,120 bytes
for `size_canvas_rect`), and `libvk_canvas_draw.a` is 57% smaller. The ui rows
grew by 24 bytes. `libvk_canvas_ui.a` +3,224 bytes
was not investigated further. `size_gpu_renderer` sits at 91% of its
80,000-byte budget (pre-existing; unchanged by this phase).

## P1.13: coverage pass and readback (2026-12-19)

Measured with the new `canvas_bench --gpu-timing` (timestamp queries around the
overlay's tiling / coverage / composite, `Renderer::setGpuTiming()` +
`gpuPassTimes()`, off by default), 1920x1080, p50 over 20 to 60 frames, each frame
waited out before the read. NVIDIA runs use `--x11` (an unmapped X11 window; the
NVIDIA ICD has no `VK_EXT_headless_surface`) with `VK_LOADER_DRIVERS_SELECT='nvidia*'`.
Scenes: **empty** = `--empty-overlay` (one transparent 2 px winding triangle, the
compute pass runs over an otherwise empty frame); **curve UI** = `--curve-ui --no-map`
(1,200 heat-grid rects on the curve path); **map** = the moving 4,800-edge polygon map.

| GPU, scene | tiling ms before / after | coverage ms before / after |
|---|---:|---:|
| Intel UHD, empty | 3.66 / 0.017 | 24.65 / 2.95 |
| Intel UHD, curve UI | 0.74 / 0.014 | 9.31 / 6.12 |
| Intel UHD, map | 3.67 / 0.067 | 169.4 / 188.6 (see below) |
| RTX 3050, empty | 0.230 / 0.009 | 9.12 / 0.31 |
| RTX 3050, curve UI | 0.060 / 0.019 | 0.90 / 0.66 |
| RTX 3050, map | 0.275 / 0.060 | 45.3 / 25.9 |

Empty-frame coverage after the change at other sizes (Intel): 480p 0.58 ms, 720p
1.28 ms, 1080p 2.95 ms (the remaining cost is writing the zero image).

What changed (output bit-identical, see below):
- **Tiling clear.** The two whole-buffer `vkCmdFillBuffer` calls (8 MB tile + 33 MB
  winding buffer at 1080p) are replaced by a mode of `tiling.slang` that zeroes one
  counter per cell. That was the whole 3.7 ms "tiling" on the Intel part.
- **Row counter.** Tiling records, per tile-row, 1 + the rightmost column holding a
  winding curve (a tail of the winding buffer). `coverage.slang` returns zero for a
  tile with no SDF curve and no winding curve reaching it, instead of every pixel
  walking up to 120 cells to the screen edge. This is the empty-frame fix.
- **Zero curves:** the coverage dispatch is replaced by a clear of the image.
- **Per-row lists.** Each tile builds, in groupshared memory (15.5 KB, under the
  Vulkan minimum of 16 KiB), one short list per pixel row (records overlapping the
  row, same order), with line crossings of the centre scanline resolved once per
  row and an "edge pixel" bit mask. A row with more than 120 entries keeps the old
  per-pixel walk. Colour is read only when a slot opens.

**Honest result for the map.** The map is dominated by the per-crossing slot
bookkeeping of `windApply` (about 70 to 100 M crossings per frame; with that function
reduced to a counter the whole pass dropped to 30 ms), not by the cell scan. On the
RTX 3050 the map got 1.75x faster; on the Intel UHD it did **not** improve: p50 169 ms
(first measurement) against 188.6 ms now, and an interleaved A/B of redraw
intervals of the HEAD build against this one gave 175 to 187 ms against 191 to 204 ms
(about +6%). Variants tried and dropped: early-out only (243 ms, slower), group id
stored in the list (needs 12 B/entry, 84-entry cap, rows overflow: 202 to 218 ms).
A real speed-up of the map needs the slot bookkeeping rewritten (registers instead of
dynamically indexed arrays, or per-group runs), which was not attempted here.

**Readback** (`readbackLastFrame`): persistent HOST_CACHED staging buffer (HOST_CACHED
+ COHERENT, then CACHED with an invalidate, then plain), kept command buffer and fence,
no `vkDeviceWaitIdle` (the copy waits on its own fence; queue order covers earlier
frames). Intel, 1080p: idle-GPU readback 4.71 ms to 4.08 ms; record + draw + readback
per frame (curve UI) 15.05 ms to 12.10 ms (the second figure includes the coverage
gain). RTX 3050 after: 1.35 ms idle, 2.56 ms per frame; no before figure (the bench
had no readback mode). The async/double-buffered API was not added.

**Identical output.** `canvas_bench --hash` renders eight fixed scenes (shape UI,
curve UI, map, 4x4 grid, mixed, and three overlay-only) at 1920x1080 and 1003x611
(partial tiles) and hashes the read-back frames. Before and after hashes are equal on
the Intel UHD (both sizes) and on the RTX 3050 (1080p). The stored hashes are
`dev/bench/golden_hashes.txt`; CTest `canvas_scene_hash` checks them (skips on an
unknown device).

**Fixed-point coverage: not adopted, and probably not the cause.** Intel against
NVIDIA, overlay-only scenes (no shapes, text or images): curve UI 0.62% of pixels
differ, max 1/255 (this scene has no winding accumulation at all); map with the 4x4
grid 3.74% differ, max 1/255; map with one centre sample 4.90% differ, max **34/255**
(edge pixels whose crossing test falls on opposite sides, from last-bit differences in
the crossing x). So the 1/255 differences exist without any coverage accumulation
(SDF smoothstep/sqrt and the sRGB encode differ per GPU), and the large ones are
hard-edge decisions that a fixed-point accumulator cannot change. Nothing was changed.

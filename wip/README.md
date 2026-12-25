# wip — unported prototypes

Only `archive.*` is left. It is **not compiled**, not part of any CMake target
and not a supported API. The other prototypes were deleted in refactor phase 6
(2026-12-19); erased code lives in git history, last present in the commit that
precedes the phase-6 landing (`git log -- wip/<file>`).

| File | What it is | Decision |
|---|---|---|
| `archive.*` | Generic `RecordStore`/`KeyValueStore` over `std::fstream`. Portable, but nothing in the engine uses it | **Kept, documented.** Persistence belongs to an app or App_shell. Port it only with a consumer and tests: `git mv` it into a module target, add its test, update `docs/MODULES.md` |

Deleted in phase 6, with the reason:

| Was | Why it went |
|---|---|
| `canvas_host.*` | Android-only camera-free host; fully subsumed by `Renderer` + `SurfaceProvider` + `HeadlessSurfaceProvider` |
| `vulkan_state.*` | Older Android Vulkan owner built on `CurveRasterizer`/`MsdfTextRenderer`, both erased from the font engine in phase 3 |
| `compute_context.*` | Unused standalone compute helper; the GPU-timestamp idea is a renderer/perf item, not this file |
| `text_editor.*`, `font_weight.hh` | Android text-editor prototype; `ui/` has `textarea` over `text_buffer` + `undo_redo` |

No file here should be added to `core/CMakeLists.txt` without tests. The
repository's AGPLv3 license applies.

# 0011 — vk_compute stays independent; the optional one-device seam

Status: accepted (2026-12-19)

## Context

`vk_compute` (`/home/nerio/code/minervarr/vk_compute`) is the author's local-only
Vulkan compute library: no external dependencies, AGPL-3.0-only, no remote, meant
to be added by the consumer next to its code. vk_canvas is a Vulkan graphics
library. Both open a Vulkan device, so an application that uses both may end up
with two `VkInstance`/`VkDevice` pairs. vk_compute documents a way out
(`docs/manual`, chapter 5, "Using vk_compute from another project"):
`vkc::import_device(const ExternalDevice&, ...)` adopts a device a host created, so
one application owns one device.

The question: does vk_canvas depend on vk_compute, and how does a consumer
that wants one device get it?

## Decision

1. **vk_compute stays an independent library. vk_canvas does not depend on it.**
   No `target_link_libraries`, no include in `core/`, `ui/`, `app_shell/` or
   `platform/`, no submodule, no vendored copy. `check_deps.py` already rejects
   any include or link edge that is not in `LAYER_GRAPH` / `TARGET_LINK_RULES`,
   and neither table mentions vk_compute. Layering follows the same rule as the
   font engine (ADR 0010, `FONT_ENGINE_DIR`): a sibling, found through one
   variable (`VKC_DIR`), never required.
2. **The seam is interop data, nothing more.** `core/gpu/renderer_vk.hh` (the
   Vulkan interop header, the only place raw handles live) exposes
   `vce::vk::deviceInterop(const Renderer&)`: `vkGetInstanceProcAddr`, the
   instance, physical device, device, queue, queue family and index, the
   queue count, the API versions and the set of optional features the Renderer
   actually enabled. A consumer maps this one struct onto `vkc::ExternalDevice`.
   vk_canvas includes no vk_compute header to offer it.
3. **The proof is a consumer-side test**, `dev/vkc_interop/vkc_interop_test.cc`,
   built through `${VKC_DIR}/cmake/vk_compute_optional.cmake`. It creates a
   headless Renderer, imports its device and runs a trivial kernel. It exits 77
   (skipped) without vk_compute (`VKC_DIR` unset or absent), without a headless
   surface, without the shaders, or without a GPU.

## Finding: today the import is refused, and that is accepted

Measured on this machine (Intel UHD TGL GT1 for the Renderer, RTX 3050 for
vk_compute's own device), the import returns `Code::Unsupported`:
`import_device: the host device must enable timeline semaphores`. The Renderer's
device differs from what vk_compute needs in three ways:

| Need of `import_device` | Renderer today | Why |
|---|---|---|
| Timeline semaphores enabled, Vulkan 1.2 or newer device | Instance created with `apiVersion` 1.1; no 1.2/KHR timeline feature chained into `vkCreateDevice` | 1.1 is the deliberate floor (Android minSdk 26; CLAUDE.md, "Shader Compilation"); the 1.2 feature structs are not valid under a 1.1 `apiVersion` |
| A queue reserved for vk_compute (`queue_index` distinct from the host's) | One queue (`queueCount = 1`), used by the Renderer | `vkQueueSubmit` needs external synchronisation; sharing the single queue would force a lock across `draw()` and every vk_compute submit |
| Optional features (fp64, int64, BDA, memory budget) | Not enabled | Pay for use (ADR 0004): the Renderer enables only the 1.0 sampler/storage-image features and `shaderDrawParameters` |

`deviceInterop()` reports exactly this (`enabled.timelineSemaphore == false`,
`queueCount == 1`, `instanceApiVersion == VK_API_VERSION_1_1`), so a consumer
sees the verdict before calling `import_device`, and the test asserts it. Nothing
is claimed that the device does not have: the struct never states a feature the
Renderer did not enable, because vk_compute would trust it and use it.

## Why two devices are acceptable

- A desktop driver supports several `VkDevice`s on one physical device (and on
  different ones: the measured run put vk_compute on the discrete GPU and the
  Renderer on the integrated one, which is each library's own default policy,
  ADR 0006 and CLAUDE.md "Device and queue selection": enumeration order, never silently the dGPU).
- The two libraries exchange data by explicit copies today. vk_compute cannot yet
  share buffers or images by handle with a host renderer (its own limitation,
  manual chapter 5), so a shared device would not remove the copies, only the
  second context.
- The cost of the second device is an idle `VkDevice` and one pipeline-cache
  directory, paid only by an application that links vk_compute. An application
  that does not pays nothing: vk_canvas never reaches it.
- Making the import clean would change the Renderer's device creation (a
  1.2 instance where available, a timeline feature chain, a second queue, optional
  features by request). That is a Renderer feature with its own risk on Android
  and its own size/behaviour measurements, not something to add speculatively
  for a consumer that does not exist yet.

## Consequences

- No new dependency, target or link edge in vk_canvas. Licences stay separate:
  vk_canvas is AGPLv3, vk_compute is AGPL-3.0-only; a consumer that links both
  distributes under AGPL-3.0.
- A consumer that wants one device has two routes. (a) Keep two devices (works
  now; the test's fallback path is the pattern). (b) Open a follow-up to give the
  Renderer an opt-in "compute-capable" device (`RendererOptions`: timeline
  semaphores through `VK_KHR_timeline_semaphore` or a 1.2 instance when the
  loader offers it, a second queue in the family, requested features). `deviceInterop()` then
  reports the new truth and `vkc_interop_test` takes its first branch
  ("import accepted") without edits.
- `deviceInterop().enabled` must be kept in step with
  `Renderer::Impl::create_logical_device()`; the comment in `renderer_vk.cc` says so.
- vk_compute is never a submodule of this repository (it is local-only, with no
  remote to pin).

## Alternatives considered

- **Depend on vk_compute.** Rejected: it makes a graphics library require a
  compute library, forces its build (glslc at build time) on every consumer, and
  breaks "no all-in-one library" (REFACTOR_ROADMAP, principle 1).
- **Make the Renderer enable everything vk_compute asks for, always.** Rejected:
  raises the Vulkan floor above Android's 1.1 and violates pay-for-use.
- **Copy the import logic into vk_canvas.** Rejected: one canonical place per fact.

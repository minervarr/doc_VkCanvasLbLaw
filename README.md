# vulkan_canvas_engine

Cross-platform Vulkan canvas engine (Android, Windows and Linux/Wayland). Text rendering comes from the separate [vulkan_font_engine](https://github.com/minervarr/vulkan_font_engine) repository, which is **not** vendored here: clone it beside this checkout (`../vulkan_font_engine`, the default) or add it as your own submodule and pass `-DFONT_ENGINE_DIR=<path>`. A shapes-only build (`-DVCE_WITH_TEXT=OFF`) does not need it.

Direction, quality goals and the current phase: [`docs/ROADMAP.md`](docs/ROADMAP.md).

## Setup

```bash
git clone --recurse-submodules https://github.com/minervarr/vulkan_font_engine ../vulkan_font_engine
# or elsewhere, then: cmake ... -DFONT_ENGINE_DIR=/path/to/vulkan_font_engine
# no text needed: cmake ... -DVCE_WITH_TEXT=OFF
```

## Build

```bash
# Android
cd platform/android && ./gradlew assembleDebug

# Windows (MSVC + Ninja + Vulkan SDK)
cd platform/windows && ./Build.bat
```
## License

Copyright (C) 2026 nava.

This library is free software: you can redistribute it and/or modify it under
the terms of the GNU Affero General Public License as published by the Free
Software Foundation, either version 3 of the License, or (at your option) any
later version. See the [`LICENSE`](LICENSE) file for the full text.

It is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY;
without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR
PURPOSE. See the GNU Affero General Public License for more details.

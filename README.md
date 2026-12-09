# unac External Build (Windows)

Builds verified unac 1.8.0 sources from Debian's original upstream archive,
SHA-256 `29d316e5b74615d49237556929e95e0d68c4b77a0a0cfc346dc61cf0684b90bf`.
The generated CMake driver leaves upstream sources unchanged.

Requires CMake 3.24+, Ninja and a staged shared `port/base/iconv` dependency.
`UNAC_ICONV_ROOT` defaults to the selected sibling storage profile. Headers
come from `include/iconv.h`; import libraries may be in `library` or legacy
`third/library`. Override `UNAC_ICONV_INCLUDE_DIR` and `UNAC_ICONV_LIBRARY`
for another staged SDK. Keep the matching iconv DLL beside unac at runtime.

From a Visual Studio x64 developer environment with Ninja on PATH:

```powershell
cmake --preset windows-debug
cmake --build --preset windows-debug
```

Presets: `windows-debug`, `windows-release`, `xp-debug`, `xp-release`.
XP presets require 32-bit MinGW using MSVCRT, without UCRT, and a compatible
32-bit iconv SDK. XP flags are guarded by `__REACTOS__`; MSVC options use
the compiler check. GCC builds disable strict aliasing for legacy iconv
pointer casts and link libgcc statically. Only shared unac is built.

The `unac_build` target downloads and verifies the archive under the shared
`operating_system/external_build` workspace. It installs and stages
`unac.dll`, `unac.lib` (MSVC) or `libunac.dll.a` (MinGW), `unac.h`, and the
MSVC Debug `unac.pdb` into
`storage-windows/<architecture>/<configuration>/{binary,library,include}`.
Override `EXTERNAL_BUILD_HEADER_STORAGE_ROOT` or `EXTERNAL_BUILD_ROOT` when
needed. Imported targets: `unac` and `Unac::Unac`.

Consumers declare `base/unac` in `_port.txt`; the build helper selects
`--install` or `--build` using the sibling build-storage marker.

Original repository history and legacy contents are retained separately in
[`cpp-port/collection-unac`](https://github.com/cpp-port/collection-unac).
The formula repository contains no `_collection` tree.

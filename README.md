# dokany-fuse

An **unofficial** build of the FUSE library of [Dokany](https://github.com/dokan-dev/dokany) with patches.
It is not made or supported by the Dokany project.

- Upstream version: `v2.3.1.1000` (commit `f1d5de68ff459af94e309cfdd171e4b8ca2af4dd`)
- Output: `dokanfuse2-patched.dll` (64-bit), its import library and the FUSE headers

## Status

**There are no patches yet.** The build produces the unchanged upstream library under a different name.

## Requirements

To build:

- Windows, Visual Studio 2022 with the C++ tools and a Windows SDK
- CMake (the one included in Visual Studio is found automatically) and Git
- network access for the first build, to clone the upstream source

The Dokany SDK is not needed to build.

To run a program that uses this library: **Dokany 2.3.1 must be installed** (its driver and `dokan2.dll`).
This repository replaces only the FUSE library. Do not put a copy of `dokan2.dll` next to your program.

## Build

```powershell
.\build.ps1
```

If PowerShell does not allow scripts:
`powershell -ExecutionPolicy Bypass -File build.ps1`.

The script clones the upstream source into `cloned/`, applies `patches/*.patch` in name order, builds the
Release configuration and writes the result to `out/`:

```
out/
  bin/              dokanfuse2-patched.dll and .pdb
  lib/              dokanfuse2-patched.lib
  include/fuse.h    includes fuse/fuse.h
  include/fuse/     FUSE headers
  licenses/
  build-info.txt    upstream commit and the applied patches
```

`.\build.ps1 -NoPatches` builds the unchanged upstream source, for comparison.

The script never resets or deletes `cloned/`. If the patches or the requested mode changed since `cloned/`
was prepared, it stops: save any work from `cloned/`, remove the folder and run the script again.

## Using the library

Add `out/include` to the include path, link `out/lib/dokanfuse2-patched.lib` and put
`out/bin/dokanfuse2-patched.dll` next to your program.

## Working on a patch

1. Run `.\build.ps1`.
2. Edit files in `cloned/`. For a new file also run `git -C cloned add <file>`.
3. Run `.\build.ps1` to build with your edits (it warns that they are not in `patches/`).
4. Export the change to `patches/`:
   `git -C cloned diff HEAD --output=../patches/0001-name.patch`
   `git diff HEAD` includes the patches applied before, so with several patches commit each applied one in
   `cloned/` first, or export only the files of the new patch.
5. Remove `cloned/` and run `.\build.ps1` again, to check that the patches apply to a fresh clone.

Mark what you changed in the patched file (a comment with a short description and the date).

## License

The library comes from Dokany and, in parts, from [libfuse](https://github.com/libfuse/libfuse), and is
covered by the GNU Lesser General Public License; see the notices in the upstream files. The patches in this
repository are under the same license as the files they change. The build files of this repository are under
the GNU LGPL version 3 or later.

License texts: [COPYING.LESSER](COPYING.LESSER) (LGPL v3) and [COPYING](COPYING) (GPL v3, which the LGPL
refers to).
